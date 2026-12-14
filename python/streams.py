"""Resolve the MP3 streams available to the current listener."""
from threading import Lock
from time import monotonic
from urllib.parse import urlsplit

from yandex_music import Client

_client = Client()
_cache = {}
_lock = Lock()


def use_client(client=None):
    """Drop signed links whenever the active account changes."""
    global _client
    with _lock:
        _client = client if client is not None else Client()
        _cache.clear()


def media_url(url):
    if not isinstance(url, str) or '\\' in url or any(c.isspace() for c in url):
        return ''
    try:
        parts = urlsplit(url)
        if (parts.scheme == 'https' and parts.port in (None, 443)
                and parts.username is None and parts.hostname
                and parts.hostname.endswith(('.yandex.net', '.yandex.ru', '.yandex.com'))):
            return url
    except ValueError:
        pass
    return ''


def resolve(track_id):
    if not isinstance(track_id, str) or not track_id.isascii() or not track_id.isdigit() or len(track_id) > 20:
        return {}
    now = monotonic()
    with _lock:
        client = _client
        if track_id in _cache and now < _cache[track_id][0]:
            return _cache[track_id][1]

    try:
        options = client.tracks_download_info(track_id, timeout=7)
        mp3 = [entry for entry in options if entry.codec == 'mp3']
        if not mp3:
            return {}
        item = max(mp3, key=lambda x: (x.preview is False, x.bitrate_in_kbps or 0))
        url = media_url(item.get_direct_link(timeout=7))
        if not url:
            return {}
        result = {'source': url, 'preview': item.preview is not False}
        with _lock:
            if client is not _client:
                return {}
            if len(_cache) >= 5:
                del _cache[next(iter(_cache))]
            _cache[track_id] = (now + 90, result)
            return result
    except Exception:
        # Keep temporary media URLs out of error reports.
        return {}
