#include "catalog.h"

#include <QNetworkAccessManager>
#include <QNetworkReply>
#include <QSignalSpy>
#include <QTest>
#include <QTimer>
#include <cstring>

class Response : public QNetworkReply
{
public:
    Response(const QNetworkRequest &request, const QByteArray &data, QObject *parent)
        : QNetworkReply(parent), data(data)
    {
        setRequest(request);
        setUrl(request.url());
        setAttribute(QNetworkRequest::HttpStatusCodeAttribute, 200);
        open(QIODevice::ReadOnly);
        QTimer::singleShot(0, this, [this] {
            if (!isFinished()) {
                setFinished(true);
                emit finished();
            }
        });
    }

    void abort() override
    {
        setFinished(true);
        setError(OperationCanceledError, "Cancelled");
        emit finished();
    }

    qint64 readData(char *out, qint64 count) override
    {
        if (data.isEmpty())
            return -1;
        count = qMin(count, qint64(data.size()));
        std::memcpy(out, data.constData(), count);
        data.remove(0, int(count));
        return count;
    }

private:
    QByteArray data;
};

class FixtureNetwork : public QNetworkAccessManager
{
public:
    QList<QByteArray> responses;
    QList<QNetworkRequest> requests;
    QList<QByteArray> forms;

    QNetworkReply *createRequest(Operation, const QNetworkRequest &req, QIODevice *body) override
    {
        requests << req;
        forms << (body ? body->readAll() : QByteArray());
        return new Response(req, responses.isEmpty() ? QByteArray() : responses.takeFirst(), this);
    }
};

class CatalogTest : public QObject
{
    Q_OBJECT

private slots:
    void chart()
    {
        FixtureNetwork fake;
        Catalog catalog(nullptr, &fake);
        QSignalSpy done(&catalog, &Catalog::finished);
        fake.responses << "{\"result\":{\"chart\":{\"tracks\":["
                          "{\"id\":5,\"track\":{\"id\":\"5\",\"title\":\"Песня\",\"artists\":["
                          "{\"id\":42,\"name\":\"А\",\"cutoutCover\":{\"uri\":\"avatars.yandex.net/t/%%\"}},{\"name\":\"Б\"}],"
                          "\"durationMs\":123456,\"coverUri\":\"avatars.yandex.net/c/%%\",\"albums\":[{\"id\":30}],"
                          "\"contentWarning\":\"explicit\",\"previewUrl\":\"https://stream.yandex.ru/clip\","
                          "\"streamUrl\":\"https://invalid.example/test\",\"derivedColors\":{\"average\":\"#123456\"}}},"
                          "{\"id\":6,\"track\":null}"
                          "]}}}";
        int id = catalog.request("chart");
        QVERIFY(done.wait());
        QCOMPARE(done.first().at(0).toInt(), id);
        auto items = done.first().at(1).toList();
        QCOMPARE(items.size(), 1);
        auto track = items.first().toMap();
        QCOMPARE(track["subtitle"].toString(), QString("А, Б"));
        QCOMPARE(track["albumId"].toString(), QString("30"));
        QCOMPARE(track["portrait"].toString(), QString("https://avatars.yandex.net/t/600x600"));
        QCOMPARE(track["cover"].toString(), QString("https://avatars.yandex.net/c/400x400"));
        QCOMPARE(track["average"].toString(), QString("#123456"));
        QVERIFY(track["explicit"].toBool());
        QVERIFY(!track["previewUrl"].toString().isEmpty());
        QVERIFY(track["streamUrl"].toString().isEmpty());
        QVERIFY(!fake.requests.first().hasRawHeader("Authorization"));
    }

    void emptySearchAndCancellation()
    {
        FixtureNetwork fake;
        Catalog catalog(nullptr, &fake);
        QSignalSpy done(&catalog, &Catalog::finished);
        QSignalSpy errors(&catalog, &Catalog::failed);
        fake.responses << "{\"result\":{\"type\":\"artist\",\"page\":0}}";
        catalog.cancel(catalog.request("chart"));
        catalog.request("searchArtists", "a+b #&К");
        QVERIFY(done.wait());
        QCOMPARE(fake.requests.size(), 1);
        QVERIFY(fake.requests.first().url().toEncoded().endsWith("text=a%2Bb%20%23%26%D0%9A"));
        QVERIFY(done.first().at(1).toList().isEmpty());
        QVERIFY(!done.first().at(2).toBool());
        QVERIFY(errors.isEmpty());
    }

    void badData()
    {
        FixtureNetwork fake;
        Catalog catalog(nullptr, &fake);
        QSignalSpy errors(&catalog, &Catalog::failed);
        fake.responses << "broken";
        int id = catalog.request("playlist", "1:2/other");
        QVERIFY(errors.isEmpty());
        QVERIFY(errors.wait());
        QCOMPARE(errors.last().at(0).toInt(), id);
        QCOMPARE(errors.last().at(2).toInt(), 400);
        QVERIFY(fake.requests.isEmpty());
        catalog.request("album", "11");
        QVERIFY(errors.wait());
        QCOMPARE(errors.last().at(2).toInt(), 502);
    }

    void playlistsAndConcerts()
    {
        FixtureNetwork fake;
        Catalog catalog(nullptr, &fake);
        QSignalSpy done(&catalog, &Catalog::finished);
        fake.responses << "{\"result\":{\"owner\":{\"uid\":60},\"kind\":42,\"title\":\"Г\",\"pager\":{\"total\":100,\"perPage\":1}}}"
                       << "{\"result\":{\"concerts\":[{\"concertTitle\":\"Живой концерт\",\"place\":\"Зал\",\"city\":\"Москва\","
                          "\"datetime\":\"2026-12-16T20:00:00+03:00\",\"minPrice\":{\"value\":900,\"currencySymbol\":\"₽\"},"
                          "\"afishaUrl\":\"https://afisha.yandex.ru/test\"}]}}";
        catalog.request("playlistInfo", "https://music.yandex.ru/users/test/playlists/42?utm=share");
        QVERIFY(done.wait());
        QCOMPARE(fake.requests.first().url().path(), QString("/users/test/playlists/42"));
        QCOMPARE(done.last().at(1).toList().first().toMap()["id"].toString(), QString("60:42"));
        QVERIFY(!done.last().at(2).toBool());
        QCOMPARE(done.last().at(1).toList().first().toMap()["trackCount"].toInt(), 100);
        catalog.request("concerts", "42");
        QVERIFY(done.wait());
        const auto concert = done.last().at(1).toList().first().toMap();
        QCOMPARE(concert["price"].toString(), QString("от 900 ₽"));
        QVERIFY(concert["subtitle"].toString().contains("Москва"));
    }

    void batchAndPagination()
    {
        FixtureNetwork fake;
        Catalog catalog(nullptr, &fake);
        QSignalSpy done(&catalog, &Catalog::finished);
        fake.responses << "{\"result\":[{\"id\":4,\"title\":\"Test\"}]}"
                       << "{\"result\":{\"tracks\":[],\"pager\":{\"perPage\":50,\"total\":100}}}";
        catalog.request("tracks", "4,5");
        QVERIFY(done.wait());
        QCOMPARE(fake.forms.last(), QByteArray("track-ids=4,5"));
        catalog.request("playlist", "lk.7f7712c8-35e7-41f5-9e87-0c4d5ff53b92", 1);
        QVERIFY(done.wait());
        QCOMPARE(fake.requests.last().url().query(), QString("page=1&page-size=50"));
        QCOMPARE(fake.requests.last().url().path(), QString("/playlist/lk.7f7712c8-35e7-41f5-9e87-0c4d5ff53b92"));
        QVERIFY(!done.last().at(2).toBool());
    }

    void concurrentRequests()
    {
        FixtureNetwork fake;
        Catalog catalog(nullptr, &fake);
        QSignalSpy done(&catalog, &Catalog::finished);
        QSignalSpy errors(&catalog, &Catalog::failed);
        for (int i = 0; i < 50; ++i) {
            fake.responses << "{\"result\":{\"tracks\":[]}}";
            int id = catalog.request("artist", "4");
            if (id % 2 == 0)
                QTimer::singleShot(0, &catalog, [&catalog, id] { catalog.cancel(id); });
        }
        QTRY_COMPARE(done.size(), 25);
        QVERIFY(errors.isEmpty());
        for (const auto &signal : done)
            QVERIFY(signal.at(0).toInt() % 2 == 1);
    }

    void live_data()
    {
        if (!qEnvironmentVariableIsSet("ZVUKOTOK_LIVE"))
            QSKIP("Set ZVUKOTOK_LIVE=1 to test public catalog requests");
        QTest::addColumn<QString>("kind");
        QTest::addColumn<QString>("key");
        QTest::addColumn<QString>("type");
        for (const auto &type : QStringList{"track", "album", "artist", "playlist"}) {
            QString plural = type + "s";
            plural[0] = plural[0].toUpper();
            QTest::newRow(type.toUtf8().constData()) << QString("search" + plural) << QString("Кино") << type;
        }
        QTest::newRow("chart") << QString("chart") << QString() << QString("track");
        QTest::newRow("albumTracks") << QString("album") << QString("1983500") << QString("track");
        QTest::newRow("artistTracks") << QString("artist") << QString("41075") << QString("track");
        QTest::newRow("artistAlbums") << QString("artistAlbums") << QString("41075") << QString("album");
        QTest::newRow("playlistTracks") << QString("playlist") << QString("457553308:41075") << QString("track");
        QTest::newRow("playlistPage") << QString("playlist") << QString("/users/yamusic-top/playlists/1036") << QString("track");
        QTest::newRow("playlistInfo") << QString("playlistInfo") << QString("https://music.yandex.ru/playlists/ge.7f7712c8-35e7-41f5-9e87-0c4d5ff53b92") << QString("playlist");
        QTest::newRow("concerts") << QString("concerts") << QString("41075") << QString("concert");
        QTest::newRow("related") << QString("similar") << QString("158143476") << QString("track");
        QTest::newRow("tracks") << QString("tracks") << QString("158143476,145486974") << QString("track");
    }

    void live()
    {
        QFETCH(QString, kind);
        QFETCH(QString, key);
        QFETCH(QString, type);
        Catalog catalog;
        QSignalSpy done(&catalog, &Catalog::finished);
        QSignalSpy errors(&catalog, &Catalog::failed);
        catalog.request(kind, key, key.startsWith("/users/") ? 1 : 0);
        QTRY_VERIFY_WITH_TIMEOUT(!done.isEmpty() || !errors.isEmpty(), 17000);
        QVERIFY(errors.isEmpty());
        auto items = done.first().at(1).toList();
        if (kind == "concerts" && items.isEmpty())
            QSKIP("No upcoming shows for this artist");
        QVERIFY(!items.isEmpty());
        QCOMPARE(items.first().toMap()["type"].toString(), type);
        QVERIFY(!items.first().toMap()["title"].toString().isEmpty());
        if (kind == "artist")
            QVERIFY(done.first().at(2).toBool());
        if (kind == "tracks")
            QCOMPARE(items.size(), 2);
    }
};

QTEST_GUILESS_MAIN(CatalogTest)
#include "tst_catalog.moc"
