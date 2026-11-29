#pragma once

#include <QColor>
#include <QObject>
#include <QtQml/qqmlregistration.h>

// One soft shadow: an offset copy of a Box's shape, blurred, in one colour.
// Written in QML as a value, like a font or a point:
//
//     raiseA { x: -6; y: -6; blur: 16; color: "#e6ffffff" }
//     raiseB: ({ x: 6, y: 6, blur: 16, color: "#99a3b1c6" })
//
// `blur` is the CSS blur radius (twice the Gaussian's sigma); `spread` grows
// the shape before blurring (shrinks it, for an inner shadow). A shadow whose
// colour is fully transparent is off.
class QuiltShadow
{
    Q_GADGET
    QML_VALUE_TYPE(shadow)
    QML_STRUCTURED_VALUE
    Q_PROPERTY(qreal x MEMBER x)
    Q_PROPERTY(qreal y MEMBER y)
    Q_PROPERTY(qreal blur MEMBER blur)
    Q_PROPERTY(qreal spread MEMBER spread)
    Q_PROPERTY(QColor color MEMBER color)

public:
    qreal x = 0;
    qreal y = 0;
    qreal blur = 0;
    qreal spread = 0;
    QColor color = QColor(Qt::transparent);

    bool isOff() const { return color.alpha() == 0; }
    bool operator==(const QuiltShadow &o) const
    {
        return x == o.x && y == o.y && blur == o.blur && spread == o.spread && color == o.color;
    }
    bool operator!=(const QuiltShadow &o) const { return !(*this == o); }
};
