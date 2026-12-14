#include "localsongs.h"

#include <QDir>
#include <QSignalSpy>
#include <QStandardPaths>
#include <QTemporaryDir>
#include <QTest>
#include <QUrl>

class ImportTest : public QObject
{
    Q_OBJECT
private slots:
    void contentTransfer()
    {
        QTemporaryDir tmp;
        QVERIFY(tmp.isValid());
        qputenv("XDG_CACHE_HOME", tmp.filePath("cache").toUtf8());
        qputenv("XDG_DATA_HOME", tmp.filePath("data").toUtf8());
        QCoreApplication::setApplicationName("files-test");
        QDir incoming(QStandardPaths::writableLocation(QStandardPaths::CacheLocation)
                      + "/HubIncoming/21");
        QVERIFY(incoming.mkpath("."));
        const auto path = incoming.filePath("Группа - Песня.wav");
        QFile wave(path);
        QVERIFY(wave.open(QIODevice::WriteOnly));
        // Mono PCM at 8 kHz, 16 samples of silence.
        auto bytes = QByteArray::fromHex(
            "524946464400000057415645666d74201000000001000100401f0000803e0000"
            "020010006461746120000000") + QByteArray(32, 0);
        QCOMPARE(wave.write(bytes), qint64(bytes.size()));
        wave.close();
        const auto link = incoming.filePath("copy.wav");
        QVERIFY(QFile::link(path, link));
        const auto other = tmp.filePath("other.wav");
        QVERIFY(wave.copy(other));
        LocalSongs library;
        QSignalSpy added(&library, &LocalSongs::imported);
        QSignalSpy errors(&library, &LocalSongs::problem);
        library.importFiles({QUrl::fromLocalFile(link), QUrl::fromLocalFile(other)});
        library.importFiles({QUrl::fromLocalFile(path), QUrl::fromLocalFile(path)});
        QTRY_COMPARE(added.count(), 2);
        QCOMPARE(added[0][0].toInt(), 0);
        QCOMPARE(added[1][0].toInt(), 1);
        QCOMPARE(errors.count(), 1);
        QCOMPARE(library.items().size(), 1);
        const auto song = library.items().first().toMap();
        QCOMPARE(song["title"].toString(), QString("Песня"));
        QCOMPARE(song["subtitle"].toString(), QString("Группа"));
        QVERIFY(wave.remove());
        QFile saved(song["localUrl"].toUrl().toLocalFile());
        QVERIFY(saved.open(QIODevice::ReadOnly));
        QCOMPARE(saved.readAll(), bytes);
        LocalSongs restored;
        QTRY_COMPARE(restored.items(), library.items());
    }
};
QTEST_GUILESS_MAIN(ImportTest)
#include "tst_files.moc"
