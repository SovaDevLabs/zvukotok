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

    def test_registered_app_requests_music_only(self):
        first = parse_qs(urlsplit(signin.start()["url"]).query)
        self.assertRegex(first["client_id"][0], "^[a-f0-9]{32}$")
        self.assertEqual(first["scope"], ["music:api-public"])
        self.assertEqual(first["force_confirm"], ["yes"])
        self.assertEqual(first["code_challenge_method"], ["S256"])
        self.assertEqual(first["redirect_uri"], ["http://127.0.0.1:48239/zvukotok/callback"])
        self.assertNotIn("client_secret", first)
        again = parse_qs(urlsplit(signin.start(True)["url"]).query)
        self.assertNotIn("force_confirm", again)
        self.assertNotEqual(first["code_challenge"], again["code_challenge"])
        self.assertNotEqual(first["state"], again["state"])

    def test_existing_vault_can_still_be_unlocked_or_skipped(self):
        self.storage.parent.mkdir()
        self.storage.touch()
        self.assertEqual(signin.start(), {"ok": True, "saved": True})
        self.assertIn("url", signin.start(False, False))
        self.assertTrue(self.storage.exists())

    @patch.object(signin.account, "login")
    @patch.object(signin.requests, "post")
    def test_profile_only_grant_is_rejected(self, post, login):
        post.return_value = Mock(status_code=200)
        post.return_value.json.return_value = {"scope": "login:info", "access_token": self.example}
        self.assertEqual(signin.finish(self.begin())["error"], "scope")
        login.assert_not_called()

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
        login.assert_called_once_with(self.example, self.client)
        params = post.call_args.kwargs
        self.assertFalse(params["allow_redirects"])
        digest = hashlib.sha256(params["data"]["code_verifier"].encode()).digest()
        self.assertEqual(self.params["code_challenge"][0],
                         base64.urlsafe_b64encode(digest).decode().rstrip("="))
        self.assertFalse(signin.finish(url)["ok"])
        self.assertFalse(self.storage.exists())
        self.assertEqual(post.call_count, 1)

    @patch.object(signin.requests, "post")
    def test_stale_callback_does_not_cancel_current_sign_in(self, post):
        stale = self.begin()
        current = self.begin().replace("code=1234567", "error=access_denied")
        self.assertEqual(signin.finish(stale)["error"], "callback")
        self.assertEqual(signin.finish(current)["error"], "denied")
        self.assertEqual(signin.finish(current)["error"], "expired")
        post.assert_not_called()

    @patch.object(signin.requests, "post")
    def test_reject_foreign_expired_and_cancelled(self, post):
        self.assertFalse(signin.begin("")["ok"])
        self.assertFalse(signin.finish(self.begin().replace("127.0.0.1", "example.org"))["ok"])
        self.assertFalse(signin.finish(self.begin() + "&state=extra")["ok"])
        self.assertFalse(signin.finish(self.begin() + "bad")["ok"])
        url = self.begin()
        signin.cancel()
        self.assertFalse(signin.finish(url)["ok"])
        url = self.begin()
        with patch.object(signin.time, "monotonic", return_value=float("inf")):
            self.assertFalse(signin.finish(url)["ok"])
        post.assert_not_called()

    @patch.object(signin.requests, "post")
    def test_only_one_opaque_code_on_exact_callback(self, post):
        current = self.begin()
        for invalid in [current.replace(":48239/", ":48238/"), current.replace("callback?", "callback/more?"),
                        current + "#code=1234567", current.split("&")[0], current + "&state=duplicate"]:
            self.assertFalse(signin.finish(invalid)["ok"])
        self.assertEqual(signin.finish(current + "&code=second")["error"], "invalid_code")
        self.assertEqual(signin.finish(self.begin().replace("1234567", "a%00b"))["error"], "invalid_code")
        post.assert_not_called()
        post.return_value = Mock(status_code=400)
        opaque = self.begin().replace("1234567", "opaque_4-3.A%2BB%3D") + "#"
        self.assertEqual(signin.finish(opaque)["error"], "exchange")
        self.assertEqual(post.call_args.kwargs["data"]["code"], "opaque_4-3.A+B=")
        self.assertEqual(signin.finish(opaque)["error"], "expired")
        self.assertEqual(post.call_count, 1)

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
