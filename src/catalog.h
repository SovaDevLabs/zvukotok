#pragma once

#include <QHash>
#include <QObject>
#include <QVariantList>

class QNetworkAccessManager;
class QNetworkReply;

class Catalog : public QObject
{
    Q_OBJECT

public:
    explicit Catalog(QObject *parent = nullptr, QNetworkAccessManager *network = nullptr);

    Q_INVOKABLE int request(const QString &kind, const QString &key = QString(), int page = 0);
    Q_INVOKABLE void cancel(int id);

signals:
    void finished(int id, const QVariantList &items, bool hasMore);
    void failed(int id, const QString &message, int status);

private:
    void fetch(int id, const QString &kind, const QString &key, int page);

    QNetworkAccessManager *network;
    QHash<int, QNetworkReply *> pending;
    int serial = 0;
};
