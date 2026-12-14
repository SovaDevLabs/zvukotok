"""Authenticated catalogue, library and My Wave operations for PyOtherSide."""

from functools import partial, wraps
from math import isfinite
import re
from threading import RLock
from time import monotonic

import requests
from yandex_music import Client
from yandex_music.exceptions import BadRequestError, NetworkError, NotFoundError, UnauthorizedError
from yandex_music.utils.request import Request

import streams

_PAGE = 50
_TIMEOUT = 7
_id = re.compile(r'[0-9]{1,20}')
_lock = RLock()
_client = None
_id_client = None
_checked_at = None
_liked = None
_radio = None


def _error(code):
    return {'ok': False, 'error': code}


def _identity(token, client_id):
    """Confirm the subject and audience directly with the OAuth issuer."""
    try:
        response = requests.get('https://login.yandex.ru/info', params={'format': 'json'},
                                headers={'Authorization': 'OAuth ' + token},
                                allow_redirects=False, timeout=(4, _TIMEOUT))
        if response.status_code in (401, 403):
            return _error('auth')
        if response.status_code != 200:
            return _error('network')
        info = response.json()
    except (requests.RequestException, ValueError):
        return _error('network')
    if not isinstance(info, dict) or info.get('client_id') != client_id:
        return _error('auth')
    uid = str(info.get('id'))
    if not _id.fullmatch(uid) or not int(uid):
        return _error('auth')
    return {'ok': True, 'uid': uid}


def _request(operation=None, *, guest=False):
    """Serialize account changes and keep exception details out of the QML log."""
    if operation is None:
        return partial(_request, guest=guest)

    @wraps(operation)
    def run(*args, **kwargs):
        global _checked_at
        with _lock:
            if _client is None and not guest:
                return _error('auth')
            try:
                return operation(*args, **kwargs)
            except UnauthorizedError:
                # The SDK maps both 401 and 403 here. A private playlist can be
                # inaccessible even when the account itself is still valid.
                if guest or _client is None:
                    return _error('auth')
                if operation.__name__ == 'feedback':
                    return _error('unavailable')
                if _id_client:
                    if _checked_at is not None and monotonic() - _checked_at < 60:
                        return _error('restricted')
                    check = _identity(_client.token, _id_client)
                    if not check['ok']:
                        return check
                    if check['uid'] != str(_client.account_uid):
                        return _error('auth')
                    _checked_at = monotonic()
                    return _error('restricted')
                try:
                    status = _client.account_status(timeout=_TIMEOUT)
                except UnauthorizedError:
                    return _error('auth')
                except Exception:
                    return _error('network')
                if status and status.account and str(status.account.uid) == str(_client.account_uid):
                    return _error('unavailable')
                return _error('auth')
            except (BadRequestError, NotFoundError):
                return _error('unavailable')
            except (NetworkError, OSError):
                return _error('network')
            except Exception:
                return _error('unavailable')
    return run


def logout():
    global _client, _id_client, _checked_at, _liked, _radio
    with _lock:
        streams.use_client()
        _client = _id_client = _checked_at = _liked = _radio = None
    return {'ok': True}


@_request(guest=True)
def login(token, client_id=None):
    global _client, _id_client, _checked_at
    logout()
    if not isinstance(token, str) or not token or not token.isascii() or not token.isprintable() or ' ' in token:
        return _error('auth')
    # Identify this client explicitly instead of using the SDK's Android defaults.
    candidate = Client(token, request=Request(headers={'X-Yandex-Music-Client': 'Zvukotok/0.3'}))
    try:
        candidate.init(timeout=_TIMEOUT)
    except UnauthorizedError:
        if not client_id:
            raise
    profile = candidate.me and candidate.me.account
    if not profile or not profile.uid or not _id.fullmatch(str(profile.uid)):
        if not client_id:
            return _error('auth')
        # A Music status response can be anonymous even after successful OAuth.
        # Only the issuer may supply the account id in this case.
        identity = _identity(token, client_id)
        if not identity['ok']:
            return identity
        candidate.account_uid = int(identity['uid'])
        _client, _id_client = candidate, client_id
        _checked_at = monotonic()
        streams.use_client(candidate)
        return dict(identity, name='Яндекс ID', plus=False, statusUnknown=True)
    if profile.service_available is False:
        return _error('unavailable')
    _client = candidate
    _id_client = client_id
    streams.use_client(candidate)
    return {
        'ok': True, 'uid': str(profile.uid),
        'name': profile.display_name or profile.first_name or profile.login or '',
        'plus': bool(candidate.me.plus and candidate.me.plus.has_plus),
    }


def _picture(uri, size='400x400'):
    if not uri:
        return ''
    if '://' not in uri:
        uri = 'https://' + uri.lstrip('/')
    return streams.media_url(uri.replace('%%', size))


def _owned(playlist):
    owners = [playlist.uid, getattr(playlist.owner, 'uid', None)]
    return any(owners) and all(str(uid) == str(_client.account_uid) for uid in owners if uid is not None)


def _item(obj, kind='track'):
    """Match the native catalogue's QML fields, never serializing a client object."""
    if obj is None:
        return None
    artists = getattr(obj, 'artists', None) or []
    albums = getattr(obj, 'albums', None) or []
    album = albums[0] if albums else None
    artist = artists[0] if artists else None
    cover = getattr(obj, 'cover', None)
    image = (getattr(obj, 'cover_uri', None) or getattr(cover, 'uri', None)
             or getattr(obj, 'og_image', None) or getattr(album, 'cover_uri', None))
    if not image and cover and cover.items_uri:
        image = cover.items_uri[0]
    colors = obj.derived_colors or getattr(cover, 'derived_colors', None)
    portrait = getattr(artist, 'cutout_cover', None) or getattr(obj, 'cutout_cover', None)
    subtitle = ', '.join(a.name for a in artists if a.name)
    title = obj.name if kind == 'artist' else obj.title
    if not title:
        return None
    if kind == 'playlist':
        uid = obj.uid or getattr(obj.owner, 'uid', None)
        if not _id.fullmatch(str(uid)) or not _id.fullmatch(str(obj.kind)):
            return None
        key = f'{uid}:{obj.kind}'
        subtitle = getattr(obj.owner, 'name', None) or getattr(obj.owner, 'login', None) or ''
    else:
        key = str(obj.id)
        if not _id.fullmatch(key):
            return None
        if kind == 'artist':
            subtitle = 'Исполнитель'
        elif kind == 'album' and obj.year:
            subtitle = ' · '.join(filter(None, [subtitle, str(obj.year)]))
    fields = {
        'type': kind, 'id': key, 'title': title, 'subtitle': subtitle,
        'cover': _picture(image), 'portrait': _picture(getattr(portrait, 'uri', None), '600x600'),
        'artistId': str(artist.id) if artist and artist.id else '',
        'albumId': str(album.id) if album and album.id else '',
        'albumTitle': (album.title or '') if album else '',
        'durationMs': getattr(obj, 'duration_ms', None) or 0,
        'explicit': bool(getattr(obj, 'explicit', False) or getattr(obj, 'content_warning', None) == 'explicit'
                         or 'explicit' in (getattr(obj, 'disclaimers', None) or [])),
        'available': getattr(obj, 'available', None) is not False,
        'average': getattr(colors, 'average', None) or '',
        'miniPlayer': getattr(colors, 'mini_player', None) or '',
        'accent': getattr(colors, 'accent', None) or '',
    }
    if kind in ('album', 'playlist'):
        fields.update(trackCount=obj.track_count or 0, description=getattr(obj, 'description', None) or '')
    if kind == 'playlist':
        fields.update(owned=_owned(obj))
    return fields


def _tracks(ids):
    if not ids:
        return []
    records = _client.tracks(ids, timeout=_TIMEOUT)
    by_id = {row['id']: row for record in records if (row := _item(record))}
    return [by_id[key] for key in ids if key in by_id]


def _page_number(page):
    return isinstance(page, (float, int)) and 0 <= page <= 100000 and int(page) == page


@_request
def likes(page=0):
    global _liked
    if not _page_number(page):
        return _error('invalid')
    if not page or _liked is None:
        library = _client.users_likes_tracks(timeout=_TIMEOUT)
        if library is None:
            return _error('unavailable')
        _liked = [str(row.id) for row in library.tracks if _id.fullmatch(str(row.id))]
    start = int(page) * _PAGE
    reply = {'ok': True, 'items': _tracks(_liked[start:start + _PAGE]), 'more': start + _PAGE < len(_liked)}
    if not page:
        reply['ids'] = _liked.copy()
    return reply


@_request
def liked_tracks(ids):
    if not isinstance(ids, (list, tuple)) or len(ids) > 100 or any(not _id.fullmatch(str(i)) for i in ids):
        return _error('invalid')
    return {'ok': True, 'items': _tracks(list(map(str, ids)))}


@_request
def like(track_id, liked):
    key = str(track_id)
    if not _id.fullmatch(key) or not isinstance(liked, bool):
        return _error('invalid')
    change = _client.users_likes_tracks_add if liked else _client.users_likes_tracks_remove
    if not change(key, timeout=_TIMEOUT):
        return _error('unavailable')
    if _liked is not None:
        if key in _liked:
            _liked.remove(key)
        if liked:
            _liked.insert(0, key)
    return {'ok': True}


def _collection(kind, records):
    unique = {}
    for record in records:
        row = _item(record, kind)
        if row:
            unique.setdefault(row['id'], row)
    return {'ok': True, 'items': list(unique.values())}


@_request
def albums():
    return _collection('album', (like.album for like in _client.users_likes_albums(timeout=_TIMEOUT)))


@_request
def artists():
    return _collection('artist', (like.artist for like in _client.users_likes_artists(timeout=_TIMEOUT)))


@_request
def playlists():
    records = list(_client.users_playlists_list(timeout=_TIMEOUT))
    records.extend(like.playlist for like in _client.users_likes_playlists(timeout=_TIMEOUT))
    return _collection('playlist', records)


@_request
def playlist(key, page=0):
    uid, _, kind = str(key).partition(':')
    if not _id.fullmatch(uid) or not _id.fullmatch(kind) or not _page_number(page):
        return _error('invalid')
    page = int(page)
    result = _client.users_playlists(kind, user_id=uid, params={'page': page, 'page-size': _PAGE}, timeout=_TIMEOUT)
    if result is None:
        return _error('unavailable')
    rows = result.tracks
    if result.pager:
        more = (page + 1) * (result.pager.per_page or _PAGE) < result.pager.total
    else:
        more = (page + 1) * _PAGE < len(rows)
        rows = rows[page * _PAGE:(page + 1) * _PAGE]
    missing = [str(row.id) for row in rows if not row.track and _id.fullmatch(str(row.id))]
    fetched = {item['id']: item for item in _tracks(missing)}
    items = []
    for row in rows:
        item = _item(row.track) if row.track else fetched.get(str(row.id))
        if item:
            items.append(dict(item, albumId=str(row.album_id)) if row.album_id else item)
    return {'ok': True, 'items': items, 'more': more}


@_request
def create_playlist(title):
    if not isinstance(title, str) or not title.strip():
        return _error('invalid')
    created = _client.users_playlists_create(title.strip(), visibility='private', timeout=_TIMEOUT)
    item = _item(created, 'playlist')
    if not item or not item['owned']:
        return _error('unavailable')
    return {'ok': True, 'item': item}


@_request
def change_playlist(key, track_id, album_id, remove):
    uid, _, kind = str(key).partition(':')
    track, album = str(track_id), str(album_id or '')
    if (uid != str(_client.account_uid) or not _id.fullmatch(kind) or not _id.fullmatch(track)
            or not isinstance(remove, bool) or ((album or not remove) and not _id.fullmatch(album))):
        return _error('invalid')
    # Read the current revision and positions together. Never retry a stale
    # positional deletion against a different revision.
    current = _client.users_playlists(kind, timeout=_TIMEOUT)
    if (not current or not _owned(current) or str(current.kind) != kind
            or current.revision is None or (current.pager and current.pager.page != 0)):
        return _error('unavailable')
    revision = current.revision
    if remove:
        position = next((i for i, row in enumerate(current.tracks) if str(row.id) == track
                         and (not album or not row.album_id or str(row.album_id) == album)), None)
        if position is None:
            return _error('conflict')
        changed = _client.users_playlists_delete_track(kind, position, position + 1,
                                                       revision=revision, timeout=_TIMEOUT)
    else:
        if any(str(row.id) == track for row in current.tracks):
            return {'ok': True}
        changed = _client.users_playlists_insert_track(kind, track, album, revision=revision, timeout=_TIMEOUT)
    if not changed or not _owned(changed) or str(changed.kind) != kind or changed.revision is None:
        return _error('unavailable')
    if changed.revision <= revision:
        return _error('conflict')
    return {'ok': True}


class _Wave:
    def __init__(self):
        self.session = None
        self.batches = {}
        self.started = None
        self.playing = None

    def next(self, last_id):
        queue = list(self.batches)[-20:]
        if last_id and last_id not in queue:
            queue.append(last_id)
        if self.session:
            batch = _client.rotor_session_tracks(self.session, queue=queue, timeout=_TIMEOUT)
            if batch is None:
                return _error('unavailable')
            if batch.unknown_session or (batch.terminated and not batch.sequence):
                self.session = None
        if not self.session:
            batch = _client.rotor_session_new('user:onyourwave', queue=queue, include_tracks_in_response=True,
                                              timeout=_TIMEOUT)
            if not batch or not batch.radio_session_id:
                return _error('unavailable')
            self.session = batch.radio_session_id
            if not batch.sequence and not batch.terminated:
                batch = _client.rotor_session_tracks(self.session, queue=queue, timeout=_TIMEOUT)
                if batch is None or batch.unknown_session:
                    self.session = None
                    return _error('unavailable')
        items = []
        for entry in batch.sequence or []:
            item = _item(entry.track)
            if not item or not item['available'] or item['id'] in self.batches:
                continue
            # A prefetch can run before the last song of the previous batch ends.
            self.batches[item['id']] = (self.session, batch.batch_id)
            items.append(item)
        while len(self.batches) > 100:
            del self.batches[next(iter(self.batches))]
        if batch.terminated:
            self.session = None
        return {'ok': True, 'items': items} if items else _error('unavailable')


@_request
def wave(last_id=''):
    global _radio
    if last_id and not _id.fullmatch(str(last_id)):
        return _error('invalid')
    radio = _radio if last_id and _radio else _Wave()
    reply = radio.next(str(last_id))
    if reply['ok']:
        _radio = radio
    return reply


@_request
def feedback(event, track_id, seconds=0):
    key = str(track_id)
    if not _radio or key not in _radio.batches or event not in ('start', 'finish', 'skip'):
        return _error('invalid')
    if not isinstance(seconds, (float, int)) or not isfinite(seconds) or seconds < 0:
        return _error('invalid')
    session, batch = _radio.batches[key]
    if event == 'start':
        if _radio.playing == key:
            return {'ok': True}
        if session != _radio.started:
            _client.rotor_session_feedback_radio_started(session, batch_id=batch, timeout=_TIMEOUT)
            _radio.started = session
        sent = _client.rotor_session_feedback_track_started(session, key, batch_id=batch, timeout=_TIMEOUT)
        if sent:
            _radio.playing = key
    else:
        if _radio.playing == key:
            _radio.playing = None
        send = _client.rotor_session_feedback_skip if event == 'skip' else _client.rotor_session_feedback_track_finished
        sent = send(session, key, seconds, batch_id=batch, timeout=_TIMEOUT)
    return {'ok': True} if sent else _error('unavailable')
