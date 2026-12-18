#include "quiltcorners.h"

#include <QPainter>
#include <QPainterPath>
#include <QQuickWindow>
#include <QSGGeometryNode>
#include <QSGMaterial>
#include <QSGMaterialShader>
#include <QSGRenderNode>
#include <QSGRendererInterface>

#include <algorithm>
#include <cstring>

namespace {

// One vertex of a corner's square: its place in the item, its offset from the
// centre of the corner's arc, and the arc's radius.
struct Vertex
{
    float x, y;
    float dx, dy, radius;
};

const QSGGeometry::AttributeSet &cornerAttributes()
{
    using A = QSGGeometry::Attribute;
    static const A attributes[] = {
        A::createWithAttributeType(0, 2, QSGGeometry::FloatType, QSGGeometry::PositionAttribute),
        A::createWithAttributeType(1, 3, QSGGeometry::FloatType, QSGGeometry::UnknownAttribute),
    };
    static const QSGGeometry::AttributeSet set = { 2, int(sizeof(Vertex)), attributes };
    return set;
}

class CornersShader : public QSGMaterialShader
{
public:
    CornersShader()
    {
        setFlag(UpdatesGraphicsPipelineState);
        setShaderFileName(VertexStage, QStringLiteral(":/qt/qml/Quilt/Style/native/shaders/corners.vert.qsb"));
        setShaderFileName(FragmentStage, QStringLiteral(":/qt/qml/Quilt/Style/native/shaders/corners.frag.qsb"));
    }

    bool updateUniformData(RenderState &state, QSGMaterial *, QSGMaterial *) override
    {
        if (!state.isMatrixDirty())
            return false;
        const QMatrix4x4 m = state.combinedMatrix();
        std::memcpy(state.uniformData()->data(), m.constData(), 64);
        return true;
    }

    // Erase instead of paint: what is already there is kept only as far as the
    // shader's alpha (how far outside the arc a pixel is) falls short of 1.
    bool updateGraphicsPipelineState(RenderState &, GraphicsPipelineState *ps, QSGMaterial *, QSGMaterial *) override
    {
        ps->blendEnable = true;
        ps->srcColor = GraphicsPipelineState::Zero;
        ps->dstColor = GraphicsPipelineState::OneMinusSrcAlpha;
        return true;
    }
};

class CornersMaterial : public QSGMaterial
{
public:
    CornersMaterial() { setFlag(Blending); }
    QSGMaterialType *type() const override
    {
        static QSGMaterialType type;
        return &type;
    }
    QSGMaterialShader *createShader(QSGRendererInterface::RenderMode) const override { return new CornersShader; }
    int compare(const QSGMaterial *) const override { return 0; }
};

class CornersNode : public QSGGeometryNode
{
public:
    CornersNode() : m_geometry(cornerAttributes(), 16, 24, QSGGeometry::UnsignedShortType)
    {
        m_geometry.setDrawingMode(QSGGeometry::DrawTriangles);
        quint16 *index = m_geometry.indexDataAsUShort();
        for (int corner = 0; corner < 4; ++corner)
            for (int i : { 0, 1, 2, 2, 1, 3 })
                *index++ = quint16(corner * 4 + i);
        setGeometry(&m_geometry);
        setMaterial(&m_material);
    }

    void update(float width, float height, float r)
    {
        Vertex *v = static_cast<Vertex *>(m_geometry.vertexData());
        for (int corner = 0; corner < 4; ++corner) {
            const bool right = corner & 1, bottom = corner & 2;
            for (int i = 0; i < 4; ++i, ++v) {
                v->dx = (i & 1) ? r : 0;        // 0 at the arc's centre, r at the window's edge
                v->dy = (i & 2) ? r : 0;
                v->radius = r;
                v->x = right ? width - r + v->dx : r - v->dx;
                v->y = bottom ? height - r + v->dy : r - v->dy;
            }
        }
        markDirty(QSGNode::DirtyGeometry);
    }

private:
    QSGGeometry m_geometry;
    CornersMaterial m_material;
};

// The same for the software renderer, which has no shaders.
class SoftwareCornersNode : public QSGRenderNode
{
public:
    explicit SoftwareCornersNode(QQuickWindow *window) : m_window(window) { }

    void update(const QRectF &rect, qreal r)
    {
        m_rect = rect;
        QPainterPath inside;
        inside.addRoundedRect(rect, r, r);
        m_corners = QPainterPath();
        m_corners.addRect(rect);
        m_corners = m_corners.subtracted(inside);
        markDirty(QSGNode::DirtyMaterial);
    }

    void render(const RenderState *state) override
    {
        auto *painter = static_cast<QPainter *>(
            m_window->rendererInterface()->getResource(m_window, QSGRendererInterface::PainterResource));
        if (!painter)
            return;
        painter->save();
        if (const QRegion *clip = state->clipRegion(); clip && !clip->isEmpty())
            painter->setClipRegion(*clip, Qt::ReplaceClip);     // before the transform
        painter->setTransform(matrix()->toTransform());
        painter->setRenderHint(QPainter::Antialiasing);
        painter->setCompositionMode(QPainter::CompositionMode_DestinationOut);
        painter->fillPath(m_corners, Qt::black);
        painter->restore();
    }

    RenderingFlags flags() const override { return BoundedRectRendering; }
    QRectF rect() const override { return m_rect; }

private:
    QQuickWindow *m_window;
    QRectF m_rect;
    QPainterPath m_corners;
};

} // namespace

QuiltWindowCorners::QuiltWindowCorners(QQuickItem *parent) : QQuickItem(parent)
{
    setFlag(ItemHasContents);
}

void QuiltWindowCorners::setRadius(qreal radius)
{
    if (m_radius == radius)
        return;
    m_radius = radius;
    update();
    emit radiusChanged();
}

void QuiltWindowCorners::geometryChange(const QRectF &newGeometry, const QRectF &oldGeometry)
{
    QQuickItem::geometryChange(newGeometry, oldGeometry);
    if (newGeometry.size() != oldGeometry.size())
        update();
}

QSGNode *QuiltWindowCorners::updatePaintNode(QSGNode *old, UpdatePaintNodeData *)
{
    const qreal r = std::min(m_radius, std::min(width(), height()) / 2);
    if (r <= 0) {
        delete old;
        return nullptr;
    }
    if (window()->rendererInterface()->graphicsApi() == QSGRendererInterface::Software) {
        auto *node = static_cast<SoftwareCornersNode *>(old);
        if (!node)
            node = new SoftwareCornersNode(window());
        node->update(boundingRect(), r);
        return node;
    }
    auto *node = static_cast<CornersNode *>(old);
    if (!node)
        node = new CornersNode;
    node->update(float(width()), float(height()), float(r));
    return node;
}
