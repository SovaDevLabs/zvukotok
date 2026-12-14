#pragma once

#include <QObject>
#include <QQueue>
#include <QVariantList>

class LocalSongs : public QObject
{
    Q_OBJECT
    Q_PROPERTY(QVariantList items READ items NOTIFY itemsChanged)

public:
    explicit LocalSongs(QObject *parent = nullptr);
    QVariantList items() const { return songs; }
    Q_INVOKABLE void importFiles(const QVariantList &urls);

signals:
    void itemsChanged();
    void problem(const QString &message);
    void imported(int count);

private:
    void processNext(bool startup = false);

    QVariantList songs;
    QQueue<QVariantList> pending;
};
