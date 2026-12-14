"""Use the real SDK's model conversions with an in-memory transport."""
import json
import unittest
from unittest.mock import Mock, patch

from yandex_music import Client
from yandex_music.exceptions import TimedOutError, UnauthorizedError

import account
import streams


def track(key):
    return {'id': key, 'title': f'Песня {key}', 'durationMs': 215000,
            'artists': [{'id': 42, 'name': 'Анна', 'cutoutCover': {'uri': 'img.yandex.net/artist/%%'}}],
            'albums': [{'id': 13, 'title': 'Альбом'}], 'derivedColors': {'miniPlayer': '#ffeedd'},
            'coverUri': 'img.yandex.net/cover/%%', 'disclaimers': ['explicit']}


def short(key):
    return {'id': key, 'albumId': 13, 'timestamp': '2025-01-01T00:00:00Z'}


def playlist(uid=9, revision=7, **kwargs):
    return dict(uid=uid, owner={'uid': uid}, title='Утро', kind=4, revision=revision, **kwargs)


def batch(keys, number, sid=None):
    rows = [{'type': 'track', 'track': track(key), 'liked': False} for key in keys]
    result = {'sequence': rows, 'batchId': str(number)}
    if sid:
        result['radioSessionId'] = sid
    return result


class AccountTest(unittest.TestCase):
    def setUp(self):
        self.addCleanup(account.logout)
        self.client = Client()
        self.get = self.enterContext(patch.object(self.client.request, 'get'))
        self.post = self.enterContext(patch.object(self.client.request, 'post'))
        self.enterContext(patch.object(account, 'Client', return_value=self.client))
        self.get.return_value = {
            'account': {'uid': 9, 'displayName': 'Лена', 'serviceAvailable': True, 'now': '2025-01-01'},
            'plus': {'hasPlus': True, 'isTutorialCompleted': True},
            'permissions': {'values': [], 'default': [], 'until': '2025-02-01'},
        }
        self.assertEqual(account.login('fixture'), {'ok': True, 'name': 'Лена', 'uid': '9', 'plus': True})
        self.get.reset_mock()

    def test_denied_operation_does_not_invalidate_account(self):
        self.get.side_effect = [UnauthorizedError('not permitted'), self.get.return_value]
        self.assertEqual(account.playlist('123:4')['error'], 'unavailable')
        self.assertEqual(self.get.call_count, 2)
        self.assertIs(streams._client, self.client)

    @patch.object(account.requests, 'get')
    def test_yandex_id_with_restricted_status(self, info):
        self.client.me = None
        self.client.token = 'fixture'
        self.get.side_effect = UnauthorizedError('status denied')
        info.return_value = Mock(status_code=200)
        info.return_value.json.return_value = {'client_id': 'app', 'id': '52', 'login': 'private'}
        result = account.login('fixture', 'app')
        self.assertEqual(result, {'ok': True, 'uid': '52', 'name': 'Яндекс ID',
                                  'plus': False, 'statusUnknown': True})
        self.assertEqual(info.call_args.args, ('https://login.yandex.ru/info',))
        self.assertFalse(info.call_args.kwargs['allow_redirects'])
        self.assertEqual(info.call_args.kwargs['headers']['Authorization'], 'OAuth fixture')
        self.assertEqual(info.call_args.kwargs['params'], {'format': 'json'})
        self.assertEqual(account.likes()['error'], 'restricted')
        self.assertTrue(self.get.call_args.args[0].endswith('/users/52/likes/tracks'))
        self.assertEqual(info.call_count, 1)
        self.get.side_effect = None
        self.get.return_value = {'library': {'uid': 52, 'revision': 7, 'tracks': [short(7)]}}
        self.post.return_value = [track('7')]
        self.assertEqual(account.likes()['ids'], ['7'])
        self.get.side_effect = UnauthorizedError('expired')
        info.return_value.status_code = 401
        with patch.object(account, 'monotonic', return_value=account._checked_at + 70):
            self.assertEqual(account.likes()['error'], 'auth')
        account.logout()
        self.assertIsNone(account._checked_at)
        self.assertIsNone(account._id_client)

    @patch.object(account.requests, 'get')
    def test_reject_unverified_or_other_client(self, info):
        self.get.return_value['account']['uid'] = None
        info.return_value = Mock(status_code=200)
        for data in [{'id': '52', 'client_id': 'other'}, {'id': '0', 'client_id': 'app'},
                     {'client_id': 'app'}, None]:
            info.return_value.json.return_value = data
            self.assertEqual(account.login('fixture', 'app')['error'], 'auth')
            self.assertIsNone(account._client)
        info.return_value.status_code = 302
        self.assertEqual(account.login('fixture', 'app')['error'], 'network')
        self.assertIsNone(account._client)

    def test_guest_and_expired_identity(self):
        self.get.side_effect = UnauthorizedError('private detail')
        self.assertEqual(account.likes(), {'ok': False, 'error': 'auth'})
        self.get.side_effect = TimedOutError()
        self.assertEqual(account.likes(), {'ok': False, 'error': 'network'})
        self.get.side_effect = None
        self.get.return_value['account']['uid'] = None
        self.assertEqual(account.login('invalid'), {'ok': False, 'error': 'auth'})
        self.assertIsNot(self.client, streams._client)
        self.assertEqual(account.playlists()['error'], 'auth')

    def test_audio_resets_at_logout_and_ignores_late_results(self):
        item = Mock(codec='mp3', preview=False, bitrate_in_kbps=320)
        item.get_direct_link.return_value = 'https://cdn.yandex.net/full'
        with patch.object(self.client, 'tracks_download_info', return_value=[item]) as audio:
            self.assertEqual(streams.resolve('5'), {'preview': False, 'source': 'https://cdn.yandex.net/full'})
            self.assertEqual(audio.call_count, 1)
            item.get_direct_link.side_effect = lambda **kwargs: account.logout() and 'https://cdn.yandex.net/stale'
            self.assertEqual(streams.resolve('6'), {})
        self.assertFalse(streams._cache)
        self.assertEqual(account.like('5', True)['error'], 'auth')
        self.assertEqual(account.wave()['error'], 'auth')

    def test_favourites_page_order_and_fields(self):
        self.get.return_value = {'library': {'uid': 9, 'revision': 7, 'tracks': [short(i) for i in range(1, 53)]}}
        self.post.side_effect = lambda url, data, **kw: [track(i) for i in reversed(data['track-ids'])]
        reply = account.likes()
        self.assertTrue(reply['more'])
        self.assertEqual(len(reply['items']), 50)
        self.assertEqual(len(reply['ids']), 52)
        first = reply['items'][0]
        self.assertEqual(first['id'], '1')
        self.assertEqual(first['subtitle'], 'Анна')
        self.assertEqual(first['albumId'], '13')
        self.assertEqual(first['cover'], 'https://img.yandex.net/cover/400x400')
        self.assertEqual(first['portrait'], 'https://img.yandex.net/artist/600x600')
        self.assertEqual(first['miniPlayer'], '#ffeedd')
        self.assertTrue(first['explicit'])
        self.assertEqual(account.likes(1)['items'][1]['id'], '52')
        subset = account.liked_tracks(['8', '3', '8'])
        self.assertEqual([song['id'] for song in subset['items']], ['8', '3', '8'])
        self.assertEqual(self.get.call_count, 1)
        self.assertEqual(account.liked_tracks(['3/1'])['error'], 'invalid')
        self.assertEqual(account.liked_tracks(['1'] * 101)['error'], 'invalid')

    def test_like_and_unlike(self):
        self.post.return_value = {'revision': 8}
        self.assertTrue(account.like('3', True)['ok'])
        self.assertTrue(self.post.call_args.args[0].endswith('/users/9/likes/tracks/add-multiple'))
        self.assertTrue(account.like('3', False)['ok'])
        self.assertTrue(self.post.call_args.args[0].endswith('/users/9/likes/tracks/remove'))
        self.post.return_value = {}
        self.assertFalse(account.like('4', True)['ok'])
        self.assertFalse(account.like('local:5', True)['ok'])
        self.assertEqual(self.post.call_count, 3)

    def test_collection_objects(self):
        self.get.side_effect = [
            [{'artist': {'id': 2, 'name': 'Москва', 'cover': {'uri': 'file:///invalid'}}}],
            [{'album': {'id': 3, 'title': 'Альбом', 'trackCount': 11}}],
            [playlist()], [{'playlist': playlist()}, {'playlist': playlist(uid=8)}],
        ]
        artist = account.artists()['items'][0]
        self.assertEqual(artist['title'], 'Москва')
        self.assertFalse(artist['cover'])
        self.assertEqual(account.albums()['items'][0]['trackCount'], 11)
        playlists = account.playlists()['items']
        self.assertEqual([(i['id'], i['owned']) for i in playlists], [('9:4', True), ('8:4', False)])

    def test_private_playlist_paging(self):
        self.get.return_value = playlist(tracks=[dict(short('2'), track=track('2'))],
                                         pager={'page': 1, 'perPage': 50, 'total': 51})
        reply = account.playlist('9:4', 1)
        self.assertFalse(reply['more'])
        self.assertEqual(reply['items'][0]['id'], '2')
        self.assertEqual(self.get.call_args.kwargs['params'], {'page': 1, 'page-size': 50})
        self.post.assert_not_called()
        self.assertFalse(account.playlist('9/other:4')['ok'])
        self.assertFalse(account.playlist('9:4', -1)['ok'])
        self.assertEqual(self.get.call_count, 1)

    def test_partial_playlist_uses_single_lookup_for_missing_metadata(self):
        self.get.return_value = playlist(tracks=[dict(short('2'), track=track('2')),
                                                  dict(short('3'), albumId=91), short('3')])
        self.post.return_value = [track('3')]
        reply = account.playlist('9:4')
        self.assertEqual([(i['id'], i['albumId']) for i in reply['items']], [('2', '13'), ('3', '91'), ('3', '13')])
        self.assertEqual(self.post.call_count, 1)

    def test_create_private_playlist(self):
        self.post.return_value = playlist()
        self.assertEqual(account.create_playlist(' Утро ')['item']['id'], '9:4')
        self.assertEqual(self.post.call_args.args[1], {'title': 'Утро', 'visibility': 'private'})
        self.assertEqual(account.create_playlist(' ')['error'], 'invalid')
        self.assertEqual(self.post.call_count, 1)

    def test_insert_and_remove_at_current_revision(self):
        self.get.return_value = playlist(tracks=[short('1'), short('3')])
        self.post.return_value = playlist(revision=8)
        self.assertTrue(account.change_playlist('9:4', '7', '13', False)['ok'])
        data = self.post.call_args.args[1]
        self.assertEqual(data['revision'], 7)
        self.assertEqual(json.loads(data['diff'])[0]['tracks'], [{'id': '7', 'albumId': '13'}])
        self.assertTrue(account.change_playlist('9:4', '3', '13', True)['ok'])
        data = self.post.call_args.args[1]
        self.assertEqual(data['revision'], 7)
        self.assertEqual(json.loads(data['diff']), [{'op': 'delete', 'from': 1, 'to': 2}])

    def test_no_writes_without_ownership_or_matching_track(self):
        self.assertFalse(account.change_playlist('8:4', '3', '13', False)['ok'])
        self.get.assert_not_called()
        self.get.side_effect = [playlist(uid=8), playlist(revision=None), playlist(tracks=[short('3')]),
                                playlist(tracks=[short('1')])]
        for remove in [False, False, True, True]:
            self.assertFalse(account.change_playlist('9:4', '3', '12', remove)['ok'])
        self.post.assert_not_called()

    def test_stale_playlist_changes_are_never_retried(self):
        self.get.return_value = playlist(tracks=[short('1'), short('3')])
        self.post.return_value = playlist(revision=7)
        self.assertEqual(account.change_playlist('9:4', '1', '13', True)['error'], 'conflict')
        self.assertEqual(self.post.call_count, 1)
        self.get.return_value = playlist(tracks=[short('3')])
        self.assertEqual(account.change_playlist('9:4', '1', '13', True)['error'], 'conflict')
        self.assertEqual(self.post.call_count, 1)

    def test_wave_prefetch_and_feedback(self):
        self.post.side_effect = [batch(['1', '2'], 11, 'radio'), batch(['2', '3'], 12), {}, {}, {}, {}, {}]
        self.assertEqual(len(account.wave()['items']), 2)
        self.assertEqual(self.post.call_args.kwargs['json']['seeds'], ['user:onyourwave'])
        self.assertEqual([x['id'] for x in account.wave('2')['items']], ['3'])
        self.assertTrue(self.post.call_args.args[0].endswith('/rotor/session/radio/tracks'))
        self.assertEqual(self.post.call_args.kwargs['json']['queue'], ['1', '2'])
        self.assertTrue(account.feedback('start', '1')['ok'])
        self.assertTrue(account.feedback('start', '1')['ok'])
        self.assertTrue(account.feedback('finish', '1', 17.5)['ok'])
        data = self.post.call_args.kwargs['json']
        self.assertEqual(data['batchId'], '11')
        self.assertEqual(data['event']['totalPlayedSeconds'], 17.5)
        self.assertTrue(account.feedback('start', '3')['ok'])
        self.assertTrue(account.feedback('skip', '3', 2)['ok'])
        self.assertEqual(self.post.call_args.kwargs['json']['batchId'], '12')
        self.assertFalse(account.feedback('skip', '22', 1)['ok'])
        self.assertEqual(self.post.call_count, 7)

    def test_wave_recovers_unknown_session(self):
        self.post.side_effect = [batch(['1'], 13, 'first'), {'unknownSession': True},
                                 batch(['1', '2'], 14, 'second'), batch(['3'], 15)]
        self.assertTrue(account.wave()['ok'])
        self.assertEqual(account.wave('1')['items'][0]['id'], '2')
        self.assertEqual(self.post.call_args.kwargs['json']['queue'], ['1'])
        self.assertTrue(account.wave('2')['ok'])
        self.assertTrue(self.post.call_args.args[0].endswith('/rotor/session/second/tracks'))
        account.logout()
        self.assertEqual(account.feedback('start', '1')['error'], 'auth')

    def test_wave_handles_delayed_first_batch_and_terminated_session(self):
        self.post.side_effect = [batch([], 1, 'first'), dict(batch(['7'], 2), terminated=True),
                                 batch(['8'], 3, 'second')]
        self.assertEqual(account.wave()['items'][0]['id'], '7')
        self.assertTrue(self.post.call_args.args[0].endswith('/rotor/session/first/tracks'))
        self.assertEqual(account.wave('7')['items'][0]['id'], '8')
        self.assertTrue(self.post.call_args.args[0].endswith('/rotor/session/new'))
        self.assertEqual(self.post.call_args.kwargs['json']['queue'], ['7'])
