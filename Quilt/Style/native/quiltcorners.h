#pragma once

#include <QQuickItem>
#include <QtQml/qqmlregistration.h>

// WindowCorners: rounds off a window by erasing its corners. Lay it over
// everything else in a window whose `color` is "transparent"; whatever is
// under the corners, popups included, becomes see-through there.
//
//     WindowCorners { anchors.fill: parent; z: 1e9; radius: 10 }
//
// It draws only the four corners, so it costs next to nothing (clipping the
// window to a shape would mean drawing all of it into a texture first).
// TitleBar puts one in a frameless window; see Metrics.windowRadius.
class QuiltWindowCorners : public QQuickItem
{
    Q_OBJECT
    QML_NAMED_ELEMENT(WindowCorners)
    Q_PROPERTY(qreal radius READ radius WRITE setRadius NOTIFY radiusChanged)

public:
    explicit QuiltWindowCorners(QQuickItem *parent = nullptr);

    qreal radius() const { return m_radius; }
    void setRadius(qreal radius);

signals:
    void radiusChanged();

protected:
    void geometryChange(const QRectF &newGeometry, const QRectF &oldGeometry) override;
    QSGNode *updatePaintNode(QSGNode *old, UpdatePaintNodeData *) override;

private:
    qreal m_radius = 0;
};
