#include "icons.h"

#include <QPainter>
#include <QPainterPath>
#include <QStringList>
#include <QtMath>

namespace {

QPainterPath heart()
{
    QPainterPath line;
    line.moveTo(11.6, 21);
    line.cubicTo(10, 17.6, 3, 15.4, 3, 8.7);
    line.cubicTo(3, 2.2, 10.1, 1.6, 12, 7.4);
    line.cubicTo(13.9, 1.6, 21, 2.2, 21, 8.7);
    line.cubicTo(21, 15.4, 14, 17.6, 12.4, 21);
    line.closeSubpath();
    return line;
}

void paintIcon(QPainter &p, const QString &name, const QColor &ink, int pixels, bool selected)
{
    const qreal scale = pixels / 24.;
    const int stroke = qMax(1, qRound(2 * scale));
    const auto edge = [scale](qreal x) { return qRound(x * scale) / scale; };
    const auto axis = [=](qreal x) { return edge(x - stroke / (2 * scale)) + stroke / (2 * scale); };
    p.scale(scale, scale);
    p.setPen(QPen(ink, stroke / scale, Qt::SolidLine, Qt::FlatCap, Qt::MiterJoin));
    p.setRenderHint(QPainter::Antialiasing);
    const auto dot = [&](qreal x, qreal y, qreal r) {
        QPainterPath circle;
        circle.addEllipse(QPointF(x, y), r, r);
        p.fillPath(circle, ink);
    };
    const auto bar = [&](qreal l, qreal t, qreal r, qreal b) {
        p.fillRect(QRectF(QPointF(edge(l), edge(t)), QPointF(edge(r), edge(b))), ink);
    };
    QPainterPath path;
    if (name == "wave") {
        const QPolygonF rays({
            {0, 9.5}, {10.5, 8.8}, {3, 3.2}, {12, 6.7}, {8.5, 0.6}, {14.8, 5.3},
            {14, 0}, {16.9, 5.4}, {19.4, 1.2}, {18.5, 6.9}, {22.6, 4.7},
            {20.1, 8.5}, {24, 9}, {20.1, 10.7}, {24, 13.8}, {19.1, 12.1},
            {22.9, 18.2}, {17.6, 13.5}, {19.3, 21.9}, {15.9, 14.1}, {11.7, 24},
            {13, 13.3}, {1.6, 19.9}, {10.7, 11.6}
        });
        path.addPolygon(rays);
        p.fillPath(path, ink);
    } else if (name == "discover") {
        if (selected) p.setBrush(ink);
        p.drawEllipse(QPointF(6, 18), 4, 4.25);
        p.drawEllipse(QPointF(18.5, 16.5), 3.75, 4.25);
        path.moveTo(axis(10), 18);
        path.lineTo(axis(10), axis(3.75));
        path.lineTo(17.2, 2.25);
        path.quadTo(axis(22.25), 1.3, axis(22.25), 6.9);
        path.lineTo(axis(22.25), 16.5);
        p.setBrush(Qt::NoBrush);
        p.drawPath(path);
    } else if (name == "ticket") {
        path.moveTo(axis(3), 9);
        path.lineTo(axis(3), axis(2.5));
        path.lineTo(8, axis(2.5));
        path.cubicTo(9.2, 5.9, 14.8, 5.9, 16, axis(2.5));
        path.lineTo(axis(21), axis(2.5));
        path.lineTo(axis(21), axis(21.5));
        path.lineTo(16, axis(21.5));
        path.cubicTo(14.8, 18.1, 9.2, 18.1, 8, axis(21.5));
        path.lineTo(axis(3), axis(21.5));
        path.lineTo(axis(3), 15.25);
        if (selected) {
            path.lineTo(11.5, 15.25);
            path.lineTo(11.5, 11.25);
            path.lineTo(7, 11.25);
            path.quadTo(3, 11.25, 3, 9);
            path.closeSubpath();
            p.fillPath(path, ink);
        } else {
            path.moveTo(axis(3), 9);
            path.quadTo(axis(3), axis(11.5), 7.5, axis(11.5));
            path.lineTo(12, axis(11.5));
        }
        p.drawPath(path);
    } else if (name == "library") {
        path.moveTo(1.75, 15);
        path.cubicTo(1.75, 21.7, 5, 22.4, 12, 22.4);
        path.cubicTo(19, 22.4, 22.25, 21.7, 22.25, 15);
        p.drawPath(path);
        p.translate(1.5, -1.35);
        p.scale(.875, .875);
        if (selected) p.setBrush(ink);
        p.drawPath(heart());
    } else if (name == "search") {
        p.drawEllipse(QPointF(10.5, 10.25), 7.1, 7.1);
        path.moveTo(15.85, 15.1);
        path.quadTo(17.4, 20.25, 22, 21);
        p.drawPath(path);
    } else if (name == "user") {
        p.drawEllipse(QPointF(12, 7.1), 4.15, 4.15);
        path.moveTo(3.25, 21);
        path.cubicTo(6.7, 14.1, 17.3, 14.1, 20.75, 21);
        p.drawPath(path);
    } else if (name == "play" || name == "next" || name == "prev") {
        if (name == "prev") { p.translate(24, 0); p.scale(-1, 1); }
        const bool skip = name != "play";
        const qreal x = edge(skip ? 4 : 6);
        const qreal tip = edge(skip ? 17 : 20);
        path.moveTo(x, edge(4.5));
        path.lineTo(x + 1.25, edge(4.5));
        path.quadTo(x + 7, 9.4, tip, 11.1);
        path.lineTo(tip, 12.9);
        path.quadTo(x + 7, 14.6, x + 1.25, edge(19.5));
        path.lineTo(x, edge(19.5));
        path.closeSubpath();
        p.fillPath(path, ink);
        if (skip) bar(17, 4.5, 20.5, 19.5);
    } else if (name == "pause") {
        bar(5, 3.5, 10, 20.5);
        bar(14, 3.5, 19, 20.5);
    } else if (name == "liked" || name == "heart") {
        if (name == "liked") p.setBrush(ink);
        p.drawPath(heart());
    } else if (name == "shuffle") {
        path.moveTo(2, 4.65);
        path.cubicTo(11.5, 6, 10, 18, 17.7, 18);
        path.lineTo(22, 18);
        path.moveTo(2, 19.35);
        path.quadTo(5.5, 19, 7.8, 15.7);
        path.moveTo(10, 11.2);
        path.cubicTo(13.9, 5.5, 13.4, 6, 17.7, 6);
        path.lineTo(22, 6);
        for (int y : {6, 18}) {
            path.moveTo(17.5, y - 4.2);
            path.quadTo(18.3, y, 22.4, y);
            path.moveTo(17.5, y + 4.2);
            path.quadTo(18.3, y, 22.4, y);
        }
        p.drawPath(path);
    } else if (name == "repeat") {
        path.moveTo(axis(3), 17);
        path.lineTo(axis(3), 10.25);
        path.quadTo(axis(3), axis(6), 7.9, axis(6));
        path.lineTo(16.9, axis(6));
        path.moveTo(12.6, 1.8);
        path.quadTo(13.5, axis(6), 17.1, axis(6));
        path.moveTo(12.6, 10.2);
        path.quadTo(13.5, axis(6), 17.1, axis(6));
        p.drawPath(path);
        p.translate(24, 24);
        p.rotate(180);
        p.drawPath(path);
    } else if (name == "clock") {
        p.drawEllipse(QPointF(12, 14), 8, 8);
        p.drawLine(QPointF(axis(12), 2), QPointF(axis(12), 6));
        p.drawLine(QPointF(axis(12), 9), QPointF(axis(12), 14));
        p.drawLine(QPointF(17.5, 8.5), QPointF(20.3, 5.7));
        path.moveTo(8.25, 2);
        path.quadTo(12, 3, 15.75, 2);
        p.drawPath(path);
        dot(12, 14, 1.9);
    } else if (name == "more") {
        for (int y : {4, 12, 20}) dot(12, y, 2.1);
    } else if (name == "queue" || name == "list") {
        for (int y : {6, 12, 18}) {
            if (name == "queue") dot(4, y, 1.9);
            bar(name == "queue" ? 9 : 3, y - 1, 22, y + 1);
        }
    } else if (name == "plus") {
        bar(3.5, 11, 20.5, 13);
        bar(11, 3.5, 13, 20.5);
    } else if (name == "down") {
        path.moveTo(4, 8); path.lineTo(12, 16); path.lineTo(20, 8);
        p.drawPath(path);
    } else if (name == "chevron") {
        path.moveTo(9, 5); path.lineTo(16, 12); path.lineTo(9, 19);
        p.drawPath(path);
    } else if (name == "back") {
        path.moveTo(11, 4); path.lineTo(3, 12); path.lineTo(11, 20);
        p.drawPath(path);
        bar(3, 11, 21, 13);
    } else if (name == "close") {
        p.drawLine(5, 5, 19, 19);
        p.drawLine(19, 5, 5, 19);
    } else if (name == "check") {
        path.moveTo(3, 12); path.lineTo(10, 19); path.lineTo(21, 5);
        p.drawPath(path);
    } else if (name == "note") {
        dot(8, 17, 4.5);
        bar(10.5, 4, 12.5, 17);
        path.moveTo(10.5, 4); path.lineTo(21, 2); path.lineTo(21, 7); path.lineTo(10.5, 9);
        p.fillPath(path, ink);
    } else if (name == "album") {
        p.drawEllipse(QPointF(12, 12), 9.5, 9.5);
        dot(12, 12, 1.6);
        for (int angle : {20, 200}) p.drawArc(QRectF(6, 6, 12, 12), 16 * angle, 16 * 50);
    } else if (name == "artist") {
        p.drawEllipse(QPointF(15.5, 8.5), 5.75, 5.75);
        path.moveTo(10.1, 10.4); path.lineTo(2.5, 19.25); path.lineTo(4.75, 21.5);
        path.lineTo(13.6, 13.9);
        p.drawPath(path);
        p.drawLine(12, 5, 19, 12);
    } else if (name == "link") {
        p.drawLine(5, 19, 19, 5);
        path.moveTo(6, 5); path.lineTo(19, 5); path.lineTo(19, 18);
        p.drawPath(path);
    } else if (name == "history") {
        p.drawArc(QRectF(4, 3.5, 17, 17), 180 * 16, -324 * 16);
        path.moveTo(1, 9); path.lineTo(4, 12); path.lineTo(7, 9);
        path.moveTo(12.5, 7); path.lineTo(12.5, 12); path.lineTo(16, 15);
        p.drawPath(path);
    } else if (name == "spark") {
        path.moveTo(12, 1);
        path.quadTo(13, 11, 23, 12); path.quadTo(13, 13, 12, 23);
        path.quadTo(11, 13, 1, 12); path.quadTo(11, 11, 12, 1);
        p.fillPath(path, ink);
    } else if (name == "radio") {
        dot(12, 12, 2.25);
        for (int r : {6, 10}) {
            const QRectF ring(12-r, 12-r, r*2, r*2);
            for (int angle : {-45, 135}) p.drawArc(ring, angle * 16, 90 * 16);
        }
    }
}

} // namespace

QImage IconProvider::requestImage(const QString &id, QSize *size, const QSize &)
{
    const auto parts = id.split('/');
    if (parts.size() != 4) return {};
    const int pixels = parts[0].toInt();
    auto ink = QColor(QStringLiteral("#") + parts[1]);
    if (pixels <= 0 || pixels > 512 || !ink.isValid()) return {};

    QImage image(pixels, pixels, QImage::Format_ARGB32_Premultiplied);
    image.fill(Qt::transparent);
    const int alpha = ink.alpha();
    ink.setAlpha(255);
    QPainter p(&image);
    paintIcon(p, parts[3], ink, pixels, parts[2] == "1");
    if (alpha != 255) {
        p.resetTransform();
        p.setCompositionMode(QPainter::CompositionMode_DestinationIn);
        p.fillRect(image.rect(), QColor(0, 0, 0, alpha));
    }
    p.end();
    if (size) *size = image.size();
    return image;
}
