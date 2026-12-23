#pragma once

#include "quiltboxpaint.h"
#include "quiltmaterial.h"

#include <QPointer>
#include <QQuickItem>
#include <QtQml/qqmlregistration.h>

// Box: a rounded rectangle drawn in a Material, with soft shadows outside
// and inside it. The one drawing primitive under every themed part.
//
//     Box { material: soft.raised; elevation: pressed ? -0.6 : 1; radius: 12 }
//
// Without a material it is a plain rounded rectangle in `color`. `color`,
// `borderColor` and `borderWidth`, when set, replace the material's.
//
// Every Box in a window shares one GPU material whose parameters travel in
// the vertices, so the scene graph draws them in a handful of calls. Under
// the software renderer it rasterises itself with the same formulas.
class QuiltBox : public QQuickItem
{
    Q_OBJECT
    QML_NAMED_ELEMENT(Box)
    Q_PROPERTY(QuiltMaterial *material READ material WRITE setMaterial NOTIFY materialChanged)
    // +1 raised (the raise shadows), -1 pressed in (the inset shadows), 0 flat.
    Q_PROPERTY(qreal elevation READ elevation WRITE setElevation NOTIFY elevationChanged)
    // Negative: the material's, or 0. Larger than half the short side: a pill.
    Q_PROPERTY(qreal radius READ radius WRITE setRadius NOTIFY radiusChanged)
    // Single corners; negative: `radius`.
    Q_PROPERTY(qreal topLeftRadius READ topLeftRadius WRITE setTopLeftRadius NOTIFY radiusChanged)
    Q_PROPERTY(qreal topRightRadius READ topRightRadius WRITE setTopRightRadius NOTIFY radiusChanged)
    Q_PROPERTY(qreal bottomRightRadius READ bottomRightRadius WRITE setBottomRightRadius NOTIFY radiusChanged)
    Q_PROPERTY(qreal bottomLeftRadius READ bottomLeftRadius WRITE setBottomLeftRadius NOTIFY radiusChanged)
    Q_PROPERTY(QColor color READ color WRITE setColor RESET resetColor NOTIFY colorChanged)
    Q_PROPERTY(QColor borderColor READ borderColor WRITE setBorderColor RESET resetBorderColor NOTIFY borderColorChanged)
    Q_PROPERTY(qreal borderWidth READ borderWidth WRITE setBorderWidth RESET resetBorderWidth NOTIFY borderWidthChanged)
    // The radius drawn: `radius`, or the theme's, fitted to the item.
    Q_PROPERTY(qreal effectiveRadius READ effectiveRadius NOTIFY radiusChanged)
    // How far the drawing reaches outside the item (shadows), in pixels.
    Q_PROPERTY(qreal overflow READ overflow NOTIFY overflowChanged)

public:
    explicit QuiltBox(QQuickItem *parent = nullptr);

    QuiltMaterial *material() const { return m_material; }
    void setMaterial(QuiltMaterial *material);
    qreal elevation() const { return m_elevation; }
    void setElevation(qreal elevation);
    qreal radius() const { return m_radius; }
    void setRadius(qreal radius);
    qreal topLeftRadius() const { return m_corners[0]; }
    void setTopLeftRadius(qreal r) { setCorner(0, r); }
    qreal topRightRadius() const { return m_corners[1]; }
    void setTopRightRadius(qreal r) { setCorner(1, r); }
    qreal bottomRightRadius() const { return m_corners[2]; }
    void setBottomRightRadius(qreal r) { setCorner(2, r); }
    qreal bottomLeftRadius() const { return m_corners[3]; }
    void setBottomLeftRadius(qreal r) { setCorner(3, r); }
    QColor color() const { return m_color; }
    void setColor(const QColor &color);
    void resetColor() { setColor(QColor()); }
    QColor borderColor() const { return m_borderColor; }
    void setBorderColor(const QColor &color);
    void resetBorderColor() { setBorderColor(QColor()); }
    qreal borderWidth() const { return m_borderWidth; }
    void setBorderWidth(qreal width);
    void resetBorderWidth() { setBorderWidth(-1); }
    qreal overflow() const { return m_overflow; }

    // The radius actually drawn.
    qreal effectiveRadius() const;

signals:
    void materialChanged();
    void elevationChanged();
    void radiusChanged();
    void colorChanged();
    void borderColorChanged();
    void borderWidthChanged();
    void overflowChanged();

protected:
    QSGNode *updatePaintNode(QSGNode *old, UpdatePaintNodeData *) override;
    void geometryChange(const QRectF &newGeometry, const QRectF &oldGeometry) override;

    // What a subclass (Part) resolves for the box, in place of the material's
    // own values; applied before the item's own color, border and radius.
    struct Override
    {
        QColor fill, fill2, border;
        qreal borderWidth = -1;
        qreal radius = -1;
        qreal opacity = 1;
        qreal scale = 1;            // the face drawn smaller or larger, about its centre
        QRectF rect;                // where the face is drawn; empty: the whole item

        bool operator==(const Override &o) const
        {
            return fill == o.fill && fill2 == o.fill2 && border == o.border && borderWidth == o.borderWidth
                && radius == o.radius && opacity == o.opacity && scale == o.scale && rect == o.rect;
        }
    };
    void setOverride(const Override &o);
    const Override &boxOverride() const { return m_override; }

    void markDirty();

private:
    QuiltBoxPaint::Params params() const;
    void setCorner(int corner, qreal r);
    void updateOverflow(const QuiltBoxPaint::Params &p);

    QPointer<QuiltMaterial> m_material;
    QMetaObject::Connection m_materialConnection;
    qreal m_elevation = 1;
    qreal m_radius = -1;
    qreal m_corners[4] = { -1, -1, -1, -1 };
    QColor m_color;
    QColor m_borderColor;
    qreal m_borderWidth = -1;
    qreal m_overflow = 0;
    Override m_override;
};
