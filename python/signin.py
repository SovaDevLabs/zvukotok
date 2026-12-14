"""User-authorized Music access. No browser session data enters the client."""
import base64
import hashlib
import hmac
import os
from pathlib import Path
import re
import secrets
import tempfile
import time
from urllib.parse import parse_qs, urlencode, urlsplit

import requests

import account

# Public identifier of Звукоток registered with Yandex ID. The client uses PKCE.
_PUBLIC_CLIENT_ID = "6119a0b3c5a546b9bab24edb010f970d"
_MUSIC_SCOPE = "music:api-public"
# Registered for this application. WebEngine intercepts the navigation locally.
_REDIRECT = "http://127.0.0.1:48239/zvukotok/callback"
_STORAGE = Path(os.getenv("XDG_DATA_HOME") or Path.home() / ".local/share") / "zvukotok.sovadev" / "login.enc"
_CONTEXT = b"zvukotok.sovadev/login/v1"
_flow = None


def _error(name):
    return {"ok": False, "error": name}


def start(restore=False, use_saved=True):
    """Continue an existing grant, or show Yandex ID for explicit sign-in."""
    cancel()
    if use_saved and _STORAGE.is_file() and not restore:
        return {"ok": True, "saved": True}
    config = Path(__file__).with_name("oauth-client")
    try:
        identifier = config.read_text("ascii").strip() if config.is_file() else _PUBLIC_CLIENT_ID
    except (OSError, UnicodeError):
        return _error("client")
    return begin(identifier, choose_account=not restore)


def _key(phrase, salt):
    return hashlib.scrypt(phrase.encode("utf-8"), salt=salt, n=2**15, r=8, p=1,
                          maxmem=64 * 1024 * 1024, dklen=32)


def _save(token, phrase):
    from cryptography.hazmat.primitives.ciphers.aead import AESGCM

    salt, nonce = secrets.token_bytes(16), secrets.token_bytes(12)
    cipher = AESGCM(_key(phrase, salt)).encrypt(nonce, token.encode("ascii"), _CONTEXT)
    _STORAGE.parent.mkdir(mode=0o700, parents=True, exist_ok=True)
    with tempfile.NamedTemporaryFile(dir=_STORAGE.parent, delete=False) as file:
        try:
            file.write(salt + nonce + cipher)
            file.flush()
            os.fsync(file.fileno())
            os.replace(file.name, _STORAGE)
        finally:
            Path(file.name).unlink(missing_ok=True)


def connect(token, phrase="", client_id=None):
    """Accept an access token explicitly supplied for this app. Never echo it to QML."""
    token = token.strip()
    if not re.fullmatch(r"[a-zA-Z0-9._~+/-]{20,2048}={0,2}", token):
        return _error("token")
    if phrase and len(phrase) < 8:
        return _error("phrase")
    result = account.login(token, client_id) if client_id else account.login(token)
    if result.get("ok") and phrase:
        try:
            _save(token, phrase)
            result["saved"] = True
        except (OSError, ValueError, ImportError, AttributeError):
            result["saveFailed"] = True
    return result


def unlock(phrase):
    try:
        from cryptography.hazmat.primitives.ciphers.aead import AESGCM
        from cryptography.exceptions import InvalidTag
    except ImportError:
        return _error("storage")
    try:
        data = _STORAGE.read_bytes()
        if not 44 < len(data) < 4096:
            return _error("unlock")
        token = AESGCM(_key(phrase, data[:16])).decrypt(data[16:28], data[28:], _CONTEXT)
        return connect(token.decode("ascii"))
    except (OSError, InvalidTag, ValueError):
        return _error("unlock")


def cancel():
    global _flow
    _flow = None
    return {"ok": True}


def logout():
    cancel()
    account.logout()
    try:
        _STORAGE.unlink(missing_ok=True)
    except OSError:
        return _error("storage")
    return {"ok": True}


def begin(client_id, choose_account=True):
    """Start an authorization code grant for a registered public client."""
    global _flow
    cancel()
    client_id = client_id.strip()
    if not re.fullmatch(r"[a-zA-Z0-9_-]{16,128}", client_id):
        return _error("client")
    state, verifier = secrets.token_urlsafe(32), secrets.token_urlsafe(48)
    digest = hashlib.sha256(verifier.encode("ascii")).digest()
    _flow = (client_id, state, verifier, time.monotonic() + 600)
    params = {"client_id": client_id, "redirect_uri": _REDIRECT, "state": state,
              "response_type": "code", "code_challenge_method": "S256", "scope": _MUSIC_SCOPE,
              "code_challenge": base64.urlsafe_b64encode(digest).rstrip(b"=").decode("ascii")}
    if choose_account:
        params["force_confirm"] = "yes"
    return {"ok": True, "url": "https://oauth.yandex.ru/authorize?" + urlencode(params)}


def finish(callback, phrase=""):
    """Redeem a single, matching, first-party callback. Reject redirects on the token POST."""
    pending = _flow
    if not pending or pending[3] < time.monotonic():
        cancel()
        return _error("expired")
    client_id, state, verifier, _ = pending
    if not callback.startswith(_REDIRECT + "?") or len(callback) > 4096:
        return _error("callback")
    try:
        parts = urlsplit(callback)
        if parts.fragment:
            return _error("callback")
        params = parse_qs(parts.query, keep_blank_values=True, max_num_fields=16)
    except ValueError:
        return _error("callback")
    received = params.get("state", [])
    if not received:
        return _error("state_missing")
    if len(received) != 1 or not hmac.compare_digest(received[0].encode(), state.encode()):
        return _error("callback")
    # A redirect from a closed window cannot consume a newer sign-in attempt.
    cancel()
    if "error" in params:
        return _error("denied")
    codes = params.get("code", [])
    # An authorization code is opaque. Never interpret it as a numeric PIN.
    if len(codes) != 1 or not re.fullmatch(r"[!-~]{1,2048}", codes[0]):
        return _error("invalid_code")
    try:
        response = requests.post("https://oauth.yandex.ru/token", timeout=(4, 8),
                                 allow_redirects=False, data={
                                     "grant_type": "authorization_code", "client_id": client_id,
                                     "code": codes[0], "code_verifier": verifier})
        if response.status_code != 200:
            return _error("exchange")
        reply = response.json()
        scope = reply.get("scope")
        if scope is not None and (not isinstance(scope, str) or _MUSIC_SCOPE not in scope.split()):
            return _error("scope")
        token = reply.get("access_token")
    except (requests.RequestException, ValueError, AttributeError):
        return _error("network")
    if not isinstance(token, str):
        return _error("denied")
    return connect(token, phrase, client_id)
