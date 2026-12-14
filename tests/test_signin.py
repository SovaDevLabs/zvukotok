import base64
import hashlib
from pathlib import Path
from tempfile import TemporaryDirectory
import unittest
from unittest.mock import patch, Mock
from urllib.parse import parse_qs, urlsplit

import signin


class SignInTest(unittest.TestCase):
    def setUp(self):
        directory = TemporaryDirectory()
        self.addCleanup(directory.cleanup)
        self.storage = Path(directory.name) / "app" / "login.enc"
        self.override = patch.object(signin, "_STORAGE", self.storage)
        self.override.start()
        self.addCleanup(self.override.stop)
        self.addCleanup(signin.cancel)
        self.example = "example." + "a" * 36
        self.client = "0123456789abcdef" * 2

    def begin(self):
        url = urlsplit(signin.begin(self.client)["url"])
        self.assertEqual(url.netloc, "oauth.yandex.ru")
        self.params = parse_qs(url.query)
        return self.params["redirect_uri"][0] + "?code=1234567&state=" + self.params["state"][0]

    @patch.object(signin.account, "login")
    @patch.object(signin.requests, "post")
    def test_code_and_verifier(self, post, login):
        post.return_value = Mock(status_code=200)
        post.return_value.json.return_value = {"access_token": self.example}
        login.return_value = {"ok": True, "name": "Имя"}
        url = self.begin()
        self.assertEqual(signin.finish(url), login.return_value)
        login.assert_called_once_with(self.example)
        params = post.call_args.kwargs
        self.assertFalse(params["allow_redirects"])
        digest = hashlib.sha256(params["data"]["code_verifier"].encode()).digest()
        self.assertEqual(self.params["code_challenge"][0],
                         base64.urlsafe_b64encode(digest).decode().rstrip("="))
        self.assertFalse(signin.finish(url)["ok"])
        self.assertFalse(self.storage.exists())
        self.assertEqual(post.call_count, 1)

    @patch.object(signin.requests, "post")
    def test_reject_foreign_expired_and_cancelled(self, post):
        self.assertFalse(signin.begin("")["ok"])
        self.assertFalse(signin.finish(self.begin().replace("yandex.ru", "example.org"))["ok"])
        self.assertFalse(signin.finish(self.begin() + "&state=extra")["ok"])
        self.assertFalse(signin.finish(self.begin() + "bad")["ok"])
        url = self.begin()
        signin.cancel()
        self.assertFalse(signin.finish(url)["ok"])
        url = self.begin()
        with patch.object(signin.time, "monotonic", return_value=float("inf")):
            self.assertFalse(signin.finish(url)["ok"])
        post.assert_not_called()

    @patch.object(signin.account, "login")
    def test_unlock_forget_and_tamper(self, login):
        login.return_value = {"ok": True}
        phrase = "Пример пароля"
        self.assertTrue(signin.connect(self.example, phrase)["saved"])
        self.assertEqual(self.storage.stat().st_mode & 0o777, 0o600)
        self.assertNotIn(self.example.encode(), self.storage.read_bytes())
        self.assertTrue(signin.unlock(phrase)["ok"])
        self.assertFalse(signin.unlock("Другой пароль")["ok"])
        self.storage.write_bytes(self.storage.read_bytes() + b"x")
        self.assertFalse(signin.unlock(phrase)["ok"])
        self.assertEqual(login.call_count, 2)
        signin.logout()
        self.assertFalse(self.storage.exists())

    @patch.object(signin.account, "login")
    def test_never_save_failed_login(self, login):
        login.return_value = {"ok": False, "error": "auth"}
        self.assertFalse(signin.connect("short", "abcd")["ok"])
        self.assertFalse(signin.connect(self.example, "1234")["ok"])
        login.assert_not_called()
        self.assertFalse(signin.connect(self.example, "12345678")["ok"])
        self.assertFalse(self.storage.exists())
