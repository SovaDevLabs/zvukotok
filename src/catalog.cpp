#include "catalog.h"

#include <QDateTime>
#include <QFutureWatcher>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QLocale>
#include <QNetworkAccessManager>
#include <QNetworkReply>
#include <QRegularExpression>
#include <QTimer>
#include <QUrl>
#include <QtConcurrent/QtConcurrentRun>
#include <algorithm>

namespace {
constexpr int pageSize = 50;
constexpr int maxBytes = 4 * 1024 * 1024;

const QHash<QString, QString> searchTypes{
    {"searchTracks", "track"}, {"searchAlbums", "album"},
    {"searchArtists", "artist"}, {"searchPlaylists", "playlist"}
};

bool numeric(const QString &key)
{
    static const QRegularExpression digits("^[0-9]{1,20}$");
    return digits.match(key).hasMatch();
}

QString playlistPath(QString key)
{
    static const QRegularExpression users(
        "^(?:/users/)?([a-zA-Z0-9][a-zA-Z0-9_.-]{0,127})(?::|/playlists/)([0-9]{1,20})/?$");
    static const QRegularExpression uuid(
        "^(?:/playlists/)?([a-zA-Z]{2,6}[.][a-fA-F0-9-]{32,40})/?$");
    if (key.startsWith("music.yandex."))
        key.prepend("https://");
    if (key.startsWith("https://") || key.startsWith('/')) {
        const QUrl link(key);
        if (!link.isValid() || (!link.host().isEmpty() && link.host() != "music.yandex.ru"
            && link.host() != "music.yandex.com" && link.host() != "music.yandex.kz"
            && link.host() != "music.yandex.by"))
            return {};
        key = link.path();
    }
    const auto owner = users.match(key);
    if (owner.hasMatch())
        return "/users/" + owner.captured(1) + "/playlists/" + owner.captured(2);
    const auto playlist = uuid.match(key);
    return playlist.hasMatch() ? "/playlist/" + playlist.captured(1) : QString();
}

QString resource(QString uri, const QString &size = QString())
{
    if (uri.isEmpty())
        return {};
    if (!size.isEmpty()) {
        uri.replace("%%", size);
        if (!uri.contains("://"))
            uri.prepend(uri.startsWith("//") ? "https:" : "https://");
    }
    const QUrl url(uri, QUrl::StrictMode);
    if (!url.isValid() || url.scheme() != "https" || !url.userInfo().isEmpty()
        || url.port(443) != 443 || !(url.host().endsWith(".yandex.net")
        || url.host().endsWith(".yandex.ru") || url.host().endsWith(".yandex.com")))
        return {};
    return url.toString(QUrl::FullyEncoded);
}

QString textId(const QJsonValue &value)
{
    return value.isDouble() ? QString::number(value.toDouble(), 'f', 0) : value.toString();
}

QVariantMap item(const QString &type, const QJsonObject &obj)
{
    QString id = textId(obj.value("id"));
    QString title = obj.value("title").toString();
    const auto artists = obj.value("artists").toArray();
    const auto artist = artists.at(0).toObject();
    const auto album = obj.value("albums").toArray().at(0).toObject();
    QStringList names;
    for (const auto &entry : artists) {
        const auto name = entry.toObject().value("name").toString();
        if (!name.isEmpty())
            names.append(name);
    }
    QString subtitle = names.join(", ");
    if (type == "concert") {
        const QLocale locale(QLocale::Russian);
        const auto timestamp = obj.value("datetime").toString();
        const auto date = QDateTime::fromString(timestamp, Qt::ISODate);
        const auto city = obj.value("city").toString();
        const auto place = obj.value("place").toString();
        const auto price = obj.value("minPrice").toObject();
        const auto url = resource(obj.value("afishaUrl").toString());
        title = obj.value("concertTitle").toString();
        if (title.isEmpty() || !date.isValid() || url.isEmpty())
            return {};
        auto image = obj.value("imageUrl").toString();
        if (image.endsWith("/orig") && image.contains("/get-afishanew/"))
            image.replace(image.size() - 4, 4, "400x400");
        const auto amount = price.value("value").toInt();
        const auto symbol = price.value("currencySymbol").toString(price.value("currency").toString());
        return {
            {"type", type}, {"id", id}, {"title", title}, {"city", city}, {"place", place},
            {"subtitle", locale.toString(date, "d MMM") + " · " + city + " · " + place},
            {"cover", resource(image)}, {"datetime", timestamp},
            {"price", amount > 0 ? QString("от %1 %2").arg(amount).arg(symbol) : QString()},
            {"url", url}
        };
    } else if (type == "playlist") {
        const auto owner = obj.value("owner").toObject();
        id = textId(obj.contains("uid") ? obj.value("uid") : owner.value("uid"))
             + ":" + textId(obj.value("kind"));
        if (playlistPath(id).isEmpty())
            return {};
        subtitle = owner.value("name").toString(owner.value("login").toString());
    } else if (type == "artist") {
        title = obj.value("name").toString();
        subtitle = "Исполнитель";
    } else if (type == "album" && obj.value("year").toInt() > 0) {
        if (!subtitle.isEmpty())
            subtitle += " · ";
        subtitle += QString::number(obj.value("year").toInt());
    }
    if (title.isEmpty() || id.isEmpty())
        return {};

    const auto cover = obj.value("coverUri").toString(obj.value("cover").toObject()
                           .value("uri").toString(obj.value("ogImage").toString(
                               album.value("coverUri").toString())));
    const auto colors = obj.value("derivedColors").toObject();
    const auto portrait = artist.value("cutoutCover").toObject().value("uri").toString();
    QVariantMap fields{
        {"type", type}, {"id", id}, {"title", title}, {"subtitle", subtitle},
        {"cover", resource(cover, "400x400")}, {"portrait", resource(portrait, "600x600")},
        {"artistId", textId(artist.value("id"))}, {"albumId", textId(album.value("id"))},
        {"albumTitle", album.value("title").toString()}, {"durationMs", obj.value("durationMs").toInt()},
        {"explicit", obj.value("explicit").toBool() || obj.value("contentWarning") == "explicit"
                     || obj.value("disclaimers").toArray().contains("explicit")},
        {"available", obj.value("available").toBool(true)},
        {"previewUrl", resource(obj.value("previewUrl").toString())},
        {"streamUrl", resource(obj.value("streamUrl").toString())},
        {"average", colors.value("average").toString()},
        {"miniPlayer", colors.value("miniPlayer").toString()},
        {"accent", colors.value("accent").toString()}
    };
    if (type == "playlist" || type == "album") {
        fields.insert("trackCount", obj.value("pager").toObject()
                      .value("total").toInt(obj.value("trackCount").toInt()));
        fields.insert("description", obj.value("description").toString());
    }
    return fields;
}

struct Page {
    QVariantList items;
    bool more;
    bool valid;
};

Page decode(const QString &kind, int page, const QByteArray &body)
{
    const auto result = QJsonDocument::fromJson(body).object().value("result");
    const auto obj = result.toObject();
    if (!result.isArray() && !result.isObject())
        return {};
    QJsonValue rows = result;
    QString type = "track";
    auto pager = obj.value("pager").toObject();
    if (searchTypes.contains(kind)) {
        type = searchTypes.value(kind);
        pager = obj.value(type + "s").toObject();
        rows = pager.value("results");
        if (rows.isUndefined() && obj.contains("type"))
            rows = QJsonArray();
    } else if (kind == "chart") {
        rows = obj.value("chart").toObject().value("tracks");
    } else if (kind == "concerts") {
        type = "concert";
        rows = obj.value("concerts");
    } else if (kind == "playlistInfo") {
        type = "playlist";
        rows = QJsonArray{obj};
        pager = {};
    } else if (kind == "similar") {
        rows = obj.value("similarTracks");
    } else if (kind == "album" && obj.value("volumes").isArray()) {
        QJsonArray flattened;
        for (const auto &volume : obj.value("volumes").toArray())
            for (const auto &song : volume.toArray())
                flattened.append(song);
        rows = flattened;
    } else if (kind == "artist" || kind == "playlist") {
        rows = obj.value("tracks");
    } else if (kind == "artistAlbums") {
        rows = obj.value("albums");
        type = "album";
    }
    if (!rows.isArray())
        return {};
    const auto values = rows.toArray();
    QVariantList items;
    items.reserve(values.size());
    for (const auto &value : values) {
        const auto row = value.toObject();
        const auto parsed = item(type, row.contains(type) ? row.value(type).toObject() : row);
        if (!parsed.isEmpty())
            items.append(parsed);
    }
    const int perPage = pager.value("perPage").toInt();
    const bool more = perPage > 0 && qint64(page + 1) * perPage < pager.value("total").toInt();
    return {items, more, true};
}

QString errorText(int status)
{
    switch (status) {
    case 401: return "Этот раздел недоступен в открытом каталоге.";
    case 403: return "Яндекс Музыка не разрешила доступ к этому разделу.";
    case 404: return "Ничего не найдено.";
    case 429: return "Слишком много запросов. Попробуйте чуть позже.";
    case 0: return "Не удалось подключиться. Проверьте интернет.";
    default: return "Не удалось загрузить данные Яндекс Музыки.";
    }
}
} // namespace

Catalog::Catalog(QObject *parent, QNetworkAccessManager *network)
    : QObject(parent), network(network ? network : new QNetworkAccessManager(this))
{
}

int Catalog::request(const QString &kind, const QString &key, int page)
{
    const int id = ++serial;
    pending.insert(id, nullptr);
    // Even validation errors must follow the return of the request ID to QML.
    QTimer::singleShot(0, this, [this, id, kind, key, page] {
        if (pending.remove(id))
            fetch(id, kind, key.trimmed(), page);
    });
    return id;
}

void Catalog::cancel(int id)
{
    if (auto *reply = pending.take(id))
        reply->abort();
}

void Catalog::fetch(int id, const QString &kind, const QString &key, int page)
{
    const QString pagination = QString("?page=%1&page-size=%2").arg(page).arg(pageSize);
    QString route;
    QByteArray form;
    if (searchTypes.contains(kind) && !key.isEmpty() && key.size() <= 512) {
        route = QString("/search?type=%1&page=%2&text=").arg(searchTypes.value(kind)).arg(page)
                + QString::fromLatin1(QUrl::toPercentEncoding(key));
    } else if (kind == "chart") {
        route = "/landing3/chart";
    } else if (kind == "album" && numeric(key)) {
        route = "/albums/" + key + "/with-tracks" + pagination;
    } else if (kind == "artist" && numeric(key)) {
        route = "/artists/" + key + "/tracks" + pagination;
    } else if (kind == "artistAlbums" && numeric(key)) {
        route = "/artists/" + key + "/direct-albums" + pagination;
    } else if (kind == "playlist" || kind == "playlistInfo") {
        route = playlistPath(key);
        if (!route.isEmpty())
            route += kind == "playlistInfo" ? QString("?page=0&page-size=1") : pagination;
    } else if (kind == "concerts" && numeric(key)) {
        route = "/artists/" + key + "/concerts";
    } else if (kind == "similar" && numeric(key)) {
        route = "/tracks/" + key + "/similar";
    } else if (kind == "tracks") {
        const auto ids = key.split(',');
        if (ids.size() <= 100 && std::all_of(ids.begin(), ids.end(), numeric)) {
            route = "/tracks";
            form = "track-ids=" + key.toLatin1();
        }
    }
    if (route.isEmpty() || page < 0 || page > 100000) {
        emit failed(id, "Проверьте параметры запроса.", 400);
        return;
    }

    QNetworkRequest req(QUrl("https://api.music.yandex.net" + route));
    req.setAttribute(QNetworkRequest::RedirectPolicyAttribute, QNetworkRequest::ManualRedirectPolicy);
    req.setAttribute(QNetworkRequest::CookieLoadControlAttribute, QNetworkRequest::Manual);
    req.setAttribute(QNetworkRequest::CookieSaveControlAttribute, QNetworkRequest::Manual);
    req.setRawHeader("Accept", "application/json");
    req.setRawHeader("Accept-Language", "ru");
    req.setRawHeader("User-Agent", "Zvukotok");
    if (!form.isEmpty())
        req.setHeader(QNetworkRequest::ContentTypeHeader, "application/x-www-form-urlencoded");

    auto *reply = form.isEmpty() ? network->get(req) : network->post(req, form);
    reply->setReadBufferSize(maxBytes + 1);
    pending.insert(id, reply);
    connect(reply, &QNetworkReply::readyRead, reply, [reply] {
        if (reply->bytesAvailable() > maxBytes)
            reply->abort();
    });
    QTimer::singleShot(15000, reply, [reply] {
        if (!reply->isFinished())
            reply->abort();
    });
    connect(reply, &QNetworkReply::finished, this, [this, id, kind, page, reply] {
        reply->deleteLater();
        if (!pending.remove(id))
            return;
        const int status = reply->attribute(QNetworkRequest::HttpStatusCodeAttribute).toInt();
        if (reply->error() != QNetworkReply::NoError || status != 200) {
            const int code = status == 200 ? 0 : status;
            emit failed(id, errorText(code), code);
            return;
        }

        // Parsing large charts should not interrupt a scroll or a player gesture.
        // The worker owns its input, so destroying the page never waits for it.
        pending.insert(id, nullptr);
        auto *watcher = new QFutureWatcher<Page>(this);
        connect(watcher, &QFutureWatcher<Page>::finished, this, [this, id, watcher] {
            watcher->deleteLater();
            if (!pending.remove(id))
                return;
            const auto result = watcher->result();
            if (result.valid)
                emit finished(id, result.items, result.more);
            else
                emit failed(id, "Неожиданный ответ Яндекс Музыки.", 502);
        });
        watcher->setFuture(QtConcurrent::run(decode, kind, page, reply->readAll()));
    });
}
