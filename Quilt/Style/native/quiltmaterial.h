#pragma once

#include "quiltshadow.h"

#include <QColor>
#include <QObject>
#include <QtQml/qqmlregistration.h>

// What a Box is made of: its fill (a colour, or a two-colour gradient), its
// edge, and two pairs of soft shadows. A theme declares its materials once
// and its parts share them; changing a material restyles every Box that
// uses it.
//
//     Material {
//         fill: "#e6e8ef"
//         raiseA { x: -6; y: -6; blur: 16; color: "#e6ffffff" }   // light, top left
//         raiseB { x: 6; y: 6; blur: 16; color: "#99a3b1c6" }     // shade, bottom right
//         insetA { x: 4; y: 4; blur: 8; color: "#99a3b1c6" }
//         insetB { x: -4; y: -4; blur: 8; color: "#e6ffffff" }
//     }
//
// The raise pair is drawn outside the shape and the inset pair inside it.
// Which pair shows, and how strongly, is the Box's `elevation`: +1 is fully
// raised, -1 fully pressed in, 0 flat. Glows are raise shadows with no
// offset.
class QuiltMaterial : public QObject
{
    Q_OBJECT
    QML_NAMED_ELEMENT(Material)
    Q_PROPERTY(QColor fill MEMBER m_fill NOTIFY changed)
    // The gradient's far colour; unset: a flat fill.
    Q_PROPERTY(QColor fill2 MEMBER m_fill2 NOTIFY changed)
    // Degrees, as in CSS: 180 runs top to bottom, 90 left to right.
    Q_PROPERTY(qreal gradientAngle MEMBER m_gradientAngle NOTIFY changed)
    Q_PROPERTY(QColor border MEMBER m_border NOTIFY changed)
    Q_PROPERTY(qreal borderWidth MEMBER m_borderWidth NOTIFY changed)
    Q_PROPERTY(QuiltShadow raiseA MEMBER m_raiseA NOTIFY changed)
    Q_PROPERTY(QuiltShadow raiseB MEMBER m_raiseB NOTIFY changed)
    Q_PROPERTY(QuiltShadow insetA MEMBER m_insetA NOTIFY changed)
    Q_PROPERTY(QuiltShadow insetB MEMBER m_insetB NOTIFY changed)

public:
    using QObject::QObject;

    QColor fill() const { return m_fill; }
    QColor fill2() const { return m_fill2; }
    qreal gradientAngle() const { return m_gradientAngle; }
    QColor border() const { return m_border; }
    qreal borderWidth() const { return m_borderWidth; }
    const QuiltShadow &raiseA() const { return m_raiseA; }
    const QuiltShadow &raiseB() const { return m_raiseB; }
    const QuiltShadow &insetA() const { return m_insetA; }
    const QuiltShadow &insetB() const { return m_insetB; }

    // Whether any shadow is on: only then is a change of elevation visible.
    bool hasDepth() const
    {
        return !m_raiseA.isOff() || !m_raiseB.isOff() || !m_insetA.isOff() || !m_insetB.isOff();
    }

signals:
    void changed();

private:
    QColor m_fill = QColor(Qt::transparent);
    QColor m_fill2;
    qreal m_gradientAngle = 180;
    QColor m_border = QColor(Qt::transparent);
    qreal m_borderWidth = 0;
    QuiltShadow m_raiseA;
    QuiltShadow m_raiseB;
    QuiltShadow m_insetA;
    QuiltShadow m_insetB;
};
