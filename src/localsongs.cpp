#include "localsongs.h"

#include <QCoreApplication>
#include <QCryptographicHash>
#include <QDir>
#include <QFile>
#include <QFutureWatcher>
#include <QMimeDatabase>
#include <QRegularExpression>
#include <QSet>
#include <QStandardPaths>
#include <QTemporaryFile>
#include <QUrl>
#include <QtConcurrent/QtConcurrentRun>

#include <fcntl.h>
#include <sys/stat.h>
#include <unistd.h>

namespace {
struct Result {
    QVariantList items;
    QString error;
    int added = 0;
};

bool supported(const QString &extension)
{
    static const QSet<QString> formats{
        "mp3", "m4a", "aac", "wav", "flac", "ogg", "oga", "opus"
    };
    return formats.contains(extension);
}

bool openIncoming(const QUrl &url, QFile &file)
{
    if (!url.isLocalFile() || !url.authority().isEmpty() || url.hasQuery() || url.hasFragment())
        return false;
    const QString path = url.toLocalFile();
    if (path.contains(QChar::Null) || path != QDir::cleanPath(path) || !QDir::isAbsolutePath(path))
        return false;

    // Lomiri uses the package name. Qt may also include the organization in CacheLocation.
    const QStringList roots{
        QStandardPaths::writableLocation(QStandardPaths::CacheLocation),
        QStandardPaths::writableLocation(QStandardPaths::GenericCacheLocation)
            + "/" + QCoreApplication::applicationName()
    };
    for (const QString &root : roots) {
        const QString incoming = root + "/HubIncoming/";
        if (!path.startsWith(incoming))
            continue;

        // Open each component relative to the preceding directory without following links.
        const QDir origin(incoming);
        if (origin.canonicalPath() != origin.absolutePath())
            return false;
        const auto parts = path.mid(incoming.size()).split('/');
        int fd = ::open(QFile::encodeName(origin.absolutePath()).constData(),
                        O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC);
        for (int i = 0; fd >= 0 && i < parts.size(); ++i) {
            const int flags = O_RDONLY | O_CLOEXEC | O_NOFOLLOW
                              | (i + 1 == parts.size() ? O_NONBLOCK : O_DIRECTORY);
            const int child = ::openat(fd, QFile::encodeName(parts.at(i)).constData(), flags);
            ::close(fd);
            fd = child;
        }
        if (fd < 0)
            return false;
        struct stat st {};
        if (::fstat(fd, &st) == 0 && S_ISREG(st.st_mode) && st.st_size > 0
            && file.open(fd, QIODevice::ReadOnly, QFileDevice::AutoCloseHandle))
            return true;
        ::close(fd);
        return false;
    }
    return false;
}

enum class Outcome { Added, Duplicate, Invalid, Failed };

Outcome copySong(const QUrl &url, const QDir &library, QSet<QString> &known)
{
    const QFileInfo original(url.toLocalFile());
    const QString extension = original.suffix().toLower();
    QFile source;
    if (!supported(extension) || !openIncoming(url, source))
        return Outcome::Invalid;

    const auto mime = QMimeDatabase().mimeTypeForData(source.peek(16384)).name();
    if (!mime.startsWith("audio/") && mime != "application/ogg"
        && !(extension == "m4a" && mime == "video/mp4"))
        return Outcome::Invalid;

    QTemporaryFile output(library.filePath(".import-XXXXXX"));
    if (!output.open())
        return Outcome::Failed;
    QCryptographicHash hash(QCryptographicHash::Sha256);
    QByteArray chunk(128 * 1024, Qt::Uninitialized);
    for (;;) {
        const qint64 n = source.read(chunk.data(), chunk.size());
        if (n == 0)
            break;
        if (n < 0 || output.write(chunk.constData(), n) != n)
            return Outcome::Failed;
        hash.addData(chunk.constData(), int(n));
    }
    const QString digest = QString::fromLatin1(hash.result().toHex());
    if (known.contains(digest))
        return Outcome::Duplicate;

    QString name = original.completeBaseName().simplified();
    if (name.isEmpty())
        name = "Трек";
    while (name.toUtf8().size() > 180)
        name.chop(name.at(name.size() - 1).isLowSurrogate() ? 2 : 1);
    const auto target = library.filePath(digest + "_" + name + "." + extension);
    if (!output.flush() || !output.rename(target))
        return Outcome::Failed;
    output.setAutoRemove(false);
    known.insert(digest);
    return Outcome::Added;
}

QVariantList scan(const QDir &library, QSet<QString> &known)
{
    static const QRegularExpression stored("^([0-9a-f]{64})_(.+)$");
    const auto files = library.entryInfoList(QDir::Files | QDir::NoSymLinks, QDir::Time);
    QVariantList items;
    for (const auto &file : files) {
        const auto match = stored.match(file.completeBaseName());
        if (!match.hasMatch() || !supported(file.suffix()) || !file.isFile() || file.size() <= 0)
            continue;
        const QString digest = match.captured(1);
        if (known.contains(digest))
            continue;
        known.insert(digest);
        QString title = match.captured(2);
        QString subtitle = "На устройстве";
        static const QRegularExpression separator(" [-–—] ");
        const int split = title.indexOf(separator);
        if (split > 0 && split + 3 < title.size()) {
            subtitle = title.left(split);
            title = title.mid(split + 3);
        }
        items.append(QVariantMap{
            {"type", "track"}, {"id", "local-" + digest},
            {"localUrl", QUrl::fromLocalFile(file.absoluteFilePath()).toString(QUrl::FullyEncoded)},
            {"title", title}, {"subtitle", subtitle}, {"cover", ""},
            {"artistId", ""}, {"albumId", ""}, {"available", true},
            {"durationMs", 0}, {"explicit", false}
        });
    }
    return items;
}

Result importBatch(const QVariantList &urls)
{
    Result result;
    const auto base = QStandardPaths::writableLocation(QStandardPaths::AppDataLocation);
    const QDir library(base + "/music");
    if (base.isEmpty() || !QDir().mkpath(library.absolutePath())
        || library.canonicalPath() != library.absolutePath()) {
        result.error = "Не удалось открыть папку с музыкой.";
        return result;
    }

    QSet<QString> known;
    result.items = scan(library, known);
    for (const QVariant &entry : urls) {
        switch (copySong(entry.toUrl(), library, known)) {
        case Outcome::Added: ++result.added; break;
        case Outcome::Duplicate: break;
        case Outcome::Invalid:
            result.error = "Некоторые файлы недоступны или имеют неподдерживаемый формат.";
            break;
        case Outcome::Failed:
            result.error = "Не удалось скопировать трек. Проверьте свободное место.";
            break;
        }
    }
    if (result.added) {
        known.clear();
        result.items = scan(library, known);
    }
    return result;
}
} // namespace

LocalSongs::LocalSongs(QObject *parent) : QObject(parent)
{
    pending.enqueue({});
    processNext(true);
}

void LocalSongs::importFiles(const QVariantList &urls)
{
    pending.enqueue(urls);
    if (pending.size() == 1)
        processNext();
}

void LocalSongs::processNext(bool startup)
{
    auto *watcher = new QFutureWatcher<Result>(this);
    connect(watcher, &QFutureWatcher<Result>::finished, this, [this, watcher, startup] {
        watcher->deleteLater();
        const auto result = watcher->result();
        if (songs != result.items) {
            songs = result.items;
            emit itemsChanged();
        }
        if (!result.error.isEmpty())
            emit problem(result.error);
        if (!startup)
            emit imported(result.added);
        pending.dequeue();
        if (!pending.isEmpty())
            processNext();
    });
    watcher->setFuture(QtConcurrent::run(importBatch, pending.head()));
}
