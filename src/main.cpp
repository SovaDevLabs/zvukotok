#include "catalog.h"
#include "icons.h"
#include "localsongs.h"

#include <QDir>
#include <QGuiApplication>
#include <QLoggingCategory>
#include <QNetworkAccessManager>
#include <QNetworkDiskCache>
#include <QQmlApplicationEngine>
#include <QQmlContext>
#include <QQmlNetworkAccessManagerFactory>
#include <QStandardPaths>

class ArtworkNetwork final : public QQmlNetworkAccessManagerFactory
{
public:
    QNetworkAccessManager *create(QObject *parent) override
    {
        auto *manager = new QNetworkAccessManager(parent);
        auto *cache = new QNetworkDiskCache(manager);
        cache->setCacheDirectory(QStandardPaths::writableLocation(QStandardPaths::CacheLocation)
                                 + "/covers");
        cache->setMaximumCacheSize(32 * 1024 * 1024);
        manager->setCache(cache);
        manager->setRedirectPolicy(QNetworkRequest::NoLessSafeRedirectPolicy);
        manager->setTransferTimeout(15000);
        return manager;
    }
};

int main(int argc, char **argv)
{
    // The Ubuntu Touch multimedia plugin includes the complete stream URL in qDebug().
    QLoggingCategory::setFilterRules(QStringLiteral("default.debug=false"));
    qputenv("PYTHONDONTWRITEBYTECODE", "1");
    QCoreApplication::setAttribute(Qt::AA_ShareOpenGLContexts);
    QGuiApplication app(argc, argv);
    app.setApplicationName("zvukotok.sovadev");
    app.setApplicationDisplayName("Звукоток");
    app.setOrganizationName("zvukotok.sovadev");
    QDir base(QCoreApplication::applicationDirPath());
    if (!base.exists("qml/Main.qml"))
        base.cd("../../..");

    ArtworkNetwork artwork;
    Catalog catalog;
    LocalSongs deviceMusic;
    QQmlApplicationEngine engine;
    engine.addImageProvider("glyph", new IconProvider);
    engine.setNetworkAccessManagerFactory(&artwork);
    engine.rootContext()->setContextProperty("catalog", &catalog);
    engine.rootContext()->setContextProperty("modulesDirectory", base.absoluteFilePath("python"));
    engine.rootContext()->setContextProperty("deviceMusic", &deviceMusic);
    engine.load(QUrl::fromLocalFile(base.absoluteFilePath("qml/Main.qml")));
    if (engine.rootObjects().isEmpty())
        return 1;
    return app.exec();
}
