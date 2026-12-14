"""Resolve what the public catalogue offers. Playback belongs to Media Hub."""
from time import monotonic
from urllib.parse import urlsplit

from yandex_music import Client

_client = Client()
_cache = {}


def resolve(track_id):
    if not track_id.isascii() or not track_id.isdigit() or len(track_id) > 20:
        return {}
    now = monotonic()
    if track_id in _cache and now < _cache[track_id][0]:
        return _cache[track_id][1]

    try:
        options = _client.tracks_download_info(track_id, timeout=7)
        mp3 = [entry for entry in options if entry.codec == 'mp3']
        if not mp3:
            return {}
        item = max(mp3, key=lambda x: (not x.preview, x.bitrate_in_kbps))
        url = item.get_direct_link(timeout=7)
        parts = urlsplit(url)
        if (parts.scheme != 'https' or parts.port not in (443, None)
                or parts.username is not None or not parts.hostname
                or not parts.hostname.endswith(('.yandex.net', '.yandex.ru', '.yandex.com'))):
            return {}
        result = {'source': url, 'preview': bool(item.preview)}
        if len(_cache) >= 5:
            del _cache[next(iter(_cache))]
        _cache[track_id] = (now + 90, result)
        return result
    except Exception:
        # Keep temporary media URLs out of error reports.
        return {}
