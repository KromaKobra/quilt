#include "quiltbox.h"

#include <QQuickWindow>
#include <QSGGeometryNode>
#include <QSGImageNode>
#include <QSGMaterial>
#include <QSGMaterialShader>
#include <QSGRendererInterface>
#include <QSGTexture>

#include <cstring>

namespace {

// One vertex. All four vertices of a box carry the same parameters; only
// the position and its offset from the centre differ. The attribute list in
// boxAttributes() must match this layout, field for field; its locations
// skip 7, which the scene graph's batchable shader variant takes.
struct Vertex
{
    float x, y;                 // position in the item
    float lx, ly, hw, hh;       // from the centre; half size
    float angle, bw, unused[2]; // gradient angle (radians), border width
    float radii[4];             // top left, top right, bottom right, bottom left
    uchar fill[4], fill2[4], border[4];
    struct { float params[4]; uchar color[4]; } shadows[4];    // raise A, raise B, inset A, inset B: x, y, sigma, spread
};
static_assert(sizeof(Vertex) == 148, "Vertex must be tightly packed");

// Sixteen inputs, the most every graphics API guarantees; 7 is the batchable
// shader's. Colours are normalised bytes (integer inputs don't reach the GPU
// through the scene graph).
const QSGGeometry::AttributeSet &boxAttributes()
{
    using A = QSGGeometry::Attribute;
    static const A attributes[] = {
        A::createWithAttributeType(0, 2, QSGGeometry::FloatType, QSGGeometry::PositionAttribute),
        A::createWithAttributeType(1, 4, QSGGeometry::FloatType, QSGGeometry::UnknownAttribute),
        A::createWithAttributeType(2, 4, QSGGeometry::FloatType, QSGGeometry::UnknownAttribute),
        A::createWithAttributeType(3, 4, QSGGeometry::FloatType, QSGGeometry::UnknownAttribute),
        A::createWithAttributeType(4, 4, QSGGeometry::UnsignedByteType, QSGGeometry::ColorAttribute),
        A::createWithAttributeType(5, 4, QSGGeometry::UnsignedByteType, QSGGeometry::ColorAttribute),
        A::createWithAttributeType(6, 4, QSGGeometry::UnsignedByteType, QSGGeometry::ColorAttribute),
        A::createWithAttributeType(8, 4, QSGGeometry::FloatType, QSGGeometry::UnknownAttribute),
        A::createWithAttributeType(9, 4, QSGGeometry::UnsignedByteType, QSGGeometry::ColorAttribute),
        A::createWithAttributeType(10, 4, QSGGeometry::FloatType, QSGGeometry::UnknownAttribute),
        A::createWithAttributeType(11, 4, QSGGeometry::UnsignedByteType, QSGGeometry::ColorAttribute),
        A::createWithAttributeType(12, 4, QSGGeometry::FloatType, QSGGeometry::UnknownAttribute),
        A::createWithAttributeType(13, 4, QSGGeometry::UnsignedByteType, QSGGeometry::ColorAttribute),
        A::createWithAttributeType(14, 4, QSGGeometry::FloatType, QSGGeometry::UnknownAttribute),
        A::createWithAttributeType(15, 4, QSGGeometry::UnsignedByteType, QSGGeometry::ColorAttribute),
    };
    static const QSGGeometry::AttributeSet set = { 15, int(sizeof(Vertex)), attributes };
    return set;
}

class BoxShader : public QSGMaterialShader
{
public:
    BoxShader()
    {
        setShaderFileName(VertexStage, QStringLiteral(":/qt/qml/Quilt/Style/native/shaders/box.vert.qsb"));
        setShaderFileName(FragmentStage, QStringLiteral(":/qt/qml/Quilt/Style/native/shaders/box.frag.qsb"));
    }

    bool updateUniformData(RenderState &state, QSGMaterial *, QSGMaterial *) override
    {
        QByteArray *buf = state.uniformData();
        bool changed = false;
        if (state.isMatrixDirty()) {
            const QMatrix4x4 m = state.combinedMatrix();
            std::memcpy(buf->data(), m.constData(), 64);
            changed = true;
        }
        if (state.isOpacityDirty()) {
            const float opacity = state.opacity();
            std::memcpy(buf->data() + 64, &opacity, 4);
            changed = true;
        }
        return changed;
    }
};

// No per-box state: every box compares equal, so the renderer may merge them.
class BoxMaterial : public QSGMaterial
{
public:
    BoxMaterial() { setFlag(Blending); }
    QSGMaterialType *type() const override
    {
        static QSGMaterialType type;
        return &type;
    }
    QSGMaterialShader *createShader(QSGRendererInterface::RenderMode) const override { return new BoxShader; }
    int compare(const QSGMaterial *) const override { return 0; }
};

class BoxNode : public QSGGeometryNode
{
public:
    BoxNode() : m_geometry(boxAttributes(), 4, 6, QSGGeometry::UnsignedShortType)
    {
        m_geometry.setDrawingMode(QSGGeometry::DrawTriangles);
        quint16 *index = m_geometry.indexDataAsUShort();
        const quint16 indices[] = { 0, 1, 2, 2, 1, 3 };
        std::memcpy(index, indices, sizeof(indices));
        setGeometry(&m_geometry);
        setMaterial(&m_material);
    }

    void update(const QuiltBoxPaint::Params &p)
    {
        auto rgba = [](uchar *out, const QColor &c) {
            const QColor rgb = c.toRgb();
            out[0] = uchar(rgb.red());
            out[1] = uchar(rgb.green());
            out[2] = uchar(rgb.blue());
            out[3] = uchar(rgb.alpha());
        };
        Vertex base = {};
        base.hw = p.width / 2;
        base.hh = p.height / 2;
        base.angle = p.gradAngle;
        base.bw = p.borderWidth;
        std::copy(std::begin(p.radii), std::end(p.radii), base.radii);
        rgba(base.fill, p.fill);
        rgba(base.fill2, p.fill2);
        rgba(base.border, p.border);
        const QuiltBoxPaint::Shadow *shadows[] = { &p.raise[0], &p.raise[1], &p.inset[0], &p.inset[1] };
        for (int i = 0; i < 4; ++i) {
            base.shadows[i].params[0] = shadows[i]->x;
            base.shadows[i].params[1] = shadows[i]->y;
            base.shadows[i].params[2] = shadows[i]->sigma;
            base.shadows[i].params[3] = shadows[i]->spread;
            rgba(base.shadows[i].color, shadows[i]->color);
        }

        const float o = p.overflow();
        Vertex *v = static_cast<Vertex *>(m_geometry.vertexData());
        for (int i = 0; i < 4; ++i) {
            v[i] = base;
            const float lx = (i & 1) ? base.hw + o : -base.hw - o;
            const float ly = (i & 2) ? base.hh + o : -base.hh - o;
            v[i].lx = lx;
            v[i].ly = ly;
            v[i].x = p.cx + lx;
            v[i].y = p.cy + ly;
        }
        markDirty(QSGNode::DirtyGeometry);
    }

private:
    QSGGeometry m_geometry;
    BoxMaterial m_material;
};

bool isSoftware(QQuickWindow *window)
{
    return window && window->rendererInterface()->graphicsApi() == QSGRendererInterface::Software;
}

} // namespace

QuiltBox::QuiltBox(QQuickItem *parent) : QQuickItem(parent)
{
    setFlag(ItemHasContents);
}

void QuiltBox::setMaterial(QuiltMaterial *material)
{
    if (m_material == material)
        return;
    disconnect(m_materialConnection);
    m_material = material;
    if (material)
        m_materialConnection = connect(material, &QuiltMaterial::changed, this, &QuiltBox::markDirty);
    markDirty();
    emit materialChanged();
}

void QuiltBox::setElevation(qreal elevation)
{
    if (m_elevation == elevation)
        return;
    m_elevation = elevation;
    if (m_material && m_material->hasDepth())
        markDirty();
    emit elevationChanged();
}

void QuiltBox::setRadius(qreal radius)
{
    if (m_radius == radius)
        return;
    m_radius = radius;
    markDirty();
    emit radiusChanged();
}

void QuiltBox::setCorner(int corner, qreal r)
{
    if (m_corners[corner] == r)
        return;
    m_corners[corner] = r;
    markDirty();
    emit radiusChanged();
}

void QuiltBox::setColor(const QColor &color)
{
    if (m_color == color)
        return;
    m_color = color;
    markDirty();
    emit colorChanged();
}

void QuiltBox::setBorderColor(const QColor &color)
{
    if (m_borderColor == color)
        return;
    m_borderColor = color;
    markDirty();
    emit borderColorChanged();
}

void QuiltBox::setBorderWidth(qreal width)
{
    if (m_borderWidth == width)
        return;
    m_borderWidth = width;
    markDirty();
    emit borderWidthChanged();
}

void QuiltBox::setOverride(const Override &o)
{
    if (o == m_override)
        return;         // a part restyled to what it already is draws nothing again
    const bool radius = o.radius != m_override.radius;
    m_override = o;
    markDirty();
    if (radius)
        emit radiusChanged();
}

qreal QuiltBox::effectiveRadius() const
{
    const qreal r = m_radius >= 0 ? m_radius : m_override.radius >= 0 ? m_override.radius : 0;
    return std::min(r, std::min(width(), height()) / 2);
}

void QuiltBox::markDirty()
{
    updateOverflow(params());
    update();
}

void QuiltBox::updateOverflow(const QuiltBoxPaint::Params &p)
{
    const qreal o = p.empty() ? 0 : p.overflow() - 1;
    if (o != m_overflow) {
        m_overflow = o;
        emit overflowChanged();
    }
}

void QuiltBox::geometryChange(const QRectF &newGeometry, const QRectF &oldGeometry)
{
    QQuickItem::geometryChange(newGeometry, oldGeometry);
    if (newGeometry.size() != oldGeometry.size()) {
        update();
        emit radiusChanged();       // the effective radius is fitted to the size
    }
}

QuiltBoxPaint::Params QuiltBox::params() const
{
    using namespace QuiltBoxPaint;
    Params p;
    const QRectF r = m_override.rect.isValid() ? m_override.rect : QRectF(0, 0, width(), height());
    p.cx = float(r.center().x());
    p.cy = float(r.center().y());
    p.width = float(r.width());
    p.height = float(r.height());
    const qreal base = m_radius >= 0 ? m_radius : m_override.radius >= 0 ? m_override.radius : 0;
    // (Radii larger than the face are fitted to it when drawn.)
    for (int i = 0; i < 4; ++i)
        p.radii[i] = float(m_corners[i] >= 0 ? m_corners[i] : base);

    const QuiltMaterial *m = m_material.data();
    const Override &o = m_override;
    QColor fill = m ? m->fill() : QColor(Qt::transparent);
    QColor fill2 = m && m->fill2().isValid() ? m->fill2() : fill;
    if (o.fill.isValid()) {
        fill = o.fill;
        fill2 = o.fill2.isValid() ? o.fill2 : fill;
    } else if (o.fill2.isValid()) {
        fill2 = o.fill2;
    }
    if (m_color.isValid())
        fill = fill2 = m_color;
    p.fill = fill;
    p.fill2 = fill2;
    if (m) {
        const qreal a = qDegreesToRadians(m->gradientAngle());
        p.gradAngle = float(a);
        p.gradX = float(std::sin(a));
        p.gradY = float(-std::cos(a));
    }

    p.border = m_borderColor.isValid() ? m_borderColor
             : o.border.isValid() ? o.border
             : m ? m->border() : QColor(Qt::transparent);
    p.borderWidth = float(m_borderWidth >= 0 ? m_borderWidth
                        : o.borderWidth >= 0 ? o.borderWidth
                        : m ? m->borderWidth() : 0);

    if (m) {
        const qreal up = std::max(m_elevation, 0.0);
        const qreal down = std::max(-m_elevation, 0.0);
        auto scaled = [](const QuiltShadow &s, qreal k) {
            Shadow out;
            if (s.isOff() || k <= 0)
                return out;
            out.x = float(s.x * k);
            out.y = float(s.y * k);
            out.sigma = float(s.blur * k / 2);
            out.spread = float(s.spread * k);
            out.color = s.color;
            out.color.setAlphaF(s.color.alphaF() * std::min(k, 1.0));
            return out;
        };
        p.raise[0] = scaled(m->raiseA(), up);
        p.raise[1] = scaled(m->raiseB(), up);
        p.inset[0] = scaled(m->insetA(), down);
        p.inset[1] = scaled(m->insetB(), down);
    }

    if (o.scale != 1) {
        const float k = float(std::max(o.scale, 0.0));
        p.width *= k;
        p.height *= k;
        for (float &r : p.radii)
            r *= k;
        p.borderWidth *= k;
        for (Shadow *s : { &p.raise[0], &p.raise[1], &p.inset[0], &p.inset[1] }) {
            s->x *= k;
            s->y *= k;
            s->sigma *= k;
            s->spread *= k;
        }
    }
    if (o.opacity < 1) {
        auto fade = [&](QColor &c) { c.setAlphaF(c.alphaF() * std::max(o.opacity, 0.0)); };
        fade(p.fill);
        fade(p.fill2);
        fade(p.border);
        for (Shadow &s : p.raise)
            fade(s.color);
        for (Shadow &s : p.inset)
            fade(s.color);
    }
    return p;
}

QSGNode *QuiltBox::updatePaintNode(QSGNode *old, UpdatePaintNodeData *)
{
    const QuiltBoxPaint::Params p = params();
    if (p.empty()) {
        delete old;
        return nullptr;
    }

    if (isSoftware(window())) {
        auto *node = static_cast<QSGImageNode *>(old);
        if (!node) {
            node = window()->createImageNode();
            node->setOwnsTexture(true);
        }
        const qreal dpr = window()->effectiveDevicePixelRatio();
        const QImage image = QuiltBoxPaint::render(p, dpr);
        node->setTexture(window()->createTextureFromImage(image));
        const qreal o = p.overflow();
        node->setRect(QRectF(p.cx - p.width / 2 - o, p.cy - p.height / 2 - o, image.width() / dpr, image.height() / dpr));
        return node;
    }

    auto *node = static_cast<BoxNode *>(old);
    if (!node)
        node = new BoxNode;
    node->update(p);
    return node;
}
