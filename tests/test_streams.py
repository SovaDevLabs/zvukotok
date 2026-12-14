import unittest
from unittest.mock import Mock, patch
import streams


def source(preview=True, rate=128, url="https://api.music.yandex.net/example"):
    entry = Mock(codec="mp3", preview=preview, bitrate_in_kbps=rate)
    entry.get_direct_link.return_value = url
    return entry


@patch.object(streams, "_client")
class ResolverTest(unittest.TestCase):
    def setUp(self):
        streams._cache.clear()

    def test_preview(self, client):
        client.tracks_download_info.return_value = [source()]
        self.assertTrue(streams.resolve("1")["preview"])
        self.assertTrue(streams.resolve("1")["preview"])
        self.assertEqual(client.tracks_download_info.call_count, 1)

    def test_prefer_full_stream_if_provided(self, client):
        client.tracks_download_info.return_value = [source(rate=320), source(False)]
        self.assertFalse(streams.resolve("1")["preview"])

    def test_reject_invalid_uris(self, client):
        for url in ["http://api.music.yandex.net/x", "https://yandex.ru.example.com/x",
                    "https://a@api.music.yandex.net/", "file:///tmp/test", "https://"]:
            client.tracks_download_info.return_value = [source(url=url)]
            self.assertEqual(streams.resolve("2"), {})

    def test_bad_id(self, client):
        for key in ["1/2", "abc", "١٢", "", "2" * 50]:
            self.assertEqual(streams.resolve(key), {})
        client.tracks_download_info.assert_not_called()

    def test_unavailable(self, client):
        client.tracks_download_info.return_value = []
        self.assertEqual(streams.resolve("3"), {})
        client.tracks_download_info.side_effect = TimeoutError()
        self.assertEqual(streams.resolve("3"), {})
