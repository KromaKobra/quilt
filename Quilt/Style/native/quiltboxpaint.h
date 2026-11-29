#pragma once

#include <QColor>
#include <QImage>
#include <QPointF>
#include <QSizeF>

#include <algorithm>
#include <cmath>

// What one Box draws, fully resolved: the material with the item's own
// colours and elevation already applied. The GPU path packs this into
// vertices (quiltbox.cpp, shaders/box.frag); the software path rasterises it
// on the CPU with the same formulas (render() below). Keep the two in step.
namespace QuiltBoxPaint {

struct Shadow
{
    float x = 0, y = 0;
    float sigma = 0;        // the Gaussian's sigma: half the CSS blur radius
    float spread = 0;
    QColor color = QColor(Qt::transparent);
    bool off() const { return color.alpha() == 0; }
};

struct Params
{
    float cx = 0, cy = 0;           // the centre, in the item
    float width = 0, height = 0;
    float radii[4] = { 0, 0, 0, 0 };    // top left, top right, bottom right, bottom left
    QColor fill = QColor(Qt::transparent);
    QColor fill2 = QColor(Qt::transparent);
    float gradAngle = 3.14159265f;  // the gradient's direction, radians as in CSS (pi: downwards)
    float gradX = 0, gradY = 1;     // the same, as a unit vector
    QColor border = QColor(Qt::transparent);
    float borderWidth = 0;
    Shadow raise[2];                // drawn outside the shape; [0] over [1]
    Shadow inset[2];                // drawn inside it

    // Whether anything at all would show.
    bool empty() const
    {
        if (width <= 0 || height <= 0)
            return true;
        if (fill.alpha() || fill2.alpha() || (borderWidth > 0 && border.alpha()))
            return false;
        for (const Shadow &s : raise)
            if (!s.off())
                return false;
        for (const Shadow &s : inset)
            if (!s.off())
                return false;
        return true;
    }

    // How far the drawing reaches outside the item: the outer shadows'
    // offset, spread and blur (3 sigma holds all but 0.3% of a Gaussian).
    float overflow() const
    {
        float e = 0;
        for (const Shadow &s : raise)
            if (!s.off())
                e = std::max(e, std::max(std::abs(s.x), std::abs(s.y)) + s.spread + 3 * s.sigma);
        return std::ceil(e) + 1;
    }
};

// --- The formulas (mirrored in shaders/box.frag) ---------------------------

// Signed distance from p to a box of half-size (bx, by) centred on 0, with
// corner radii r (y grows downwards), grown by `grow`.
inline float sdBox(float px, float py, float bx, float by, const float *r, float grow)
{
    bx = std::max(bx + grow, 0.f);
    by = std::max(by + grow, 0.f);
    float c = px > 0 ? (py > 0 ? r[2] : r[1]) : (py > 0 ? r[3] : r[0]);
    c = std::min(std::max(c + grow, 0.f), std::min(bx, by));
    const float qx = std::abs(px) - bx + c;
    const float qy = std::abs(py) - by + c;
    const float ox = std::max(qx, 0.f), oy = std::max(qy, 0.f);
    return std::sqrt(ox * ox + oy * oy) + std::min(std::max(qx, qy), 0.f) - c;
}

// A cheap, smooth erf.
inline float erfApprox(float x)
{
    const float y = x * (1.1283792f + 0.1009f * x * x);
    return std::tanh(std::clamp(y, -10.f, 10.f));
}

// Outer shadow coverage at p: the blurred shape, dimmed when the shape is
// small next to the blur (as a true Gaussian of a small box is).
inline float outer(float px, float py, float bx, float by, const float *r, const Shadow &s)
{
    const float sigma = std::max(s.sigma, 1e-3f);
    const float k = 1.f / (sigma * 1.4142136f);
    const float d = sdBox(px - s.x, py - s.y, bx, by, r, s.spread);
    const float peak = erfApprox((bx + s.spread) * k) * erfApprox((by + s.spread) * k);
    return (0.5f - 0.5f * erfApprox(d * k)) * std::max(peak, 0.f);
}

// Inner shadow coverage at p (before masking by the shape).
inline float inner(float px, float py, float bx, float by, const float *r, const Shadow &s)
{
    const float sigma = std::max(s.sigma, 1e-3f);
    const float d = sdBox(px - s.x, py - s.y, bx, by, r, -s.spread);
    return 0.5f + 0.5f * erfApprox(d / (sigma * 1.4142136f));
}

// Premultiplied RGBA, components 0..1.
struct Rgba
{
    float r = 0, g = 0, b = 0, a = 0;
    static Rgba of(const QColor &c, float k = 1)
    {
        const float a = float(c.alphaF()) * k;
        return { float(c.redF()) * a, float(c.greenF()) * a, float(c.blueF()) * a, a };
    }
    Rgba over(const Rgba &under) const
    {
        const float t = 1 - a;
        return { r + under.r * t, g + under.g * t, b + under.b * t, a + under.a * t };
    }
};

// The colour of the box at p (relative to its centre), `aa` being the size of
// one device pixel in item units.
inline Rgba shade(const Params &p, float px, float py, float aa)
{
    const float bx = p.width / 2, by = p.height / 2;
    const float d = sdBox(px, py, bx, by, p.radii, 0);
    const float cov = std::clamp(0.5f - d / aa, 0.f, 1.f);
    Rgba out;
    // Outer shadows, under the shape, only where it isn't.
    for (int i = 1; i >= 0; --i) {
        const Shadow &s = p.raise[i];
        if (!s.off())
            out = Rgba::of(s.color, outer(px, py, bx, by, p.radii, s) * (1 - cov)).over(out);
    }
    if (cov > 0) {
        float t = ((px / std::max(bx, 1e-4f)) * p.gradX + (py / std::max(by, 1e-4f)) * p.gradY) * 0.5f + 0.5f;
        t = std::clamp(t, 0.f, 1.f);
        const Rgba a = Rgba::of(p.fill), b = Rgba::of(p.fill2);
        Rgba f { (a.r + (b.r - a.r) * t) * cov, (a.g + (b.g - a.g) * t) * cov,
                 (a.b + (b.b - a.b) * t) * cov, (a.a + (b.a - a.a) * t) * cov };
        out = f.over(out);
        for (int i = 1; i >= 0; --i) {
            const Shadow &s = p.inset[i];
            if (!s.off())
                out = Rgba::of(s.color, inner(px, py, bx, by, p.radii, s) * cov).over(out);
        }
        if (p.borderWidth > 0 && p.border.alpha()) {
            const float in = std::clamp(0.5f - (d + p.borderWidth) / aa, 0.f, 1.f);
            out = Rgba::of(p.border, cov - in).over(out);
        }
    }
    return out;
}

// Rasterises the box, overflow included, at `dpr` device pixels per unit.
// The image's top-left is at (cx - width/2 - overflow, cy - height/2 -
// overflow) in item units.
inline QImage render(const Params &p, qreal dpr)
{
    const float o = p.overflow();
    const int w = int(std::ceil((p.width + 2 * o) * dpr));
    const int h = int(std::ceil((p.height + 2 * o) * dpr));
    QImage img(std::max(w, 1), std::max(h, 1), QImage::Format_RGBA8888_Premultiplied);
    img.setDevicePixelRatio(dpr);
    const float aa = float(1.0 / dpr);
    const float cx = p.width / 2 + o, cy = p.height / 2 + o;
    for (int y = 0; y < img.height(); ++y) {
        uchar *line = img.scanLine(y);
        const float py = (y + 0.5f) * aa - cy;
        for (int x = 0; x < img.width(); ++x) {
            const Rgba c = shade(p, (x + 0.5f) * aa - cx, py, aa);
            line[4 * x + 0] = uchar(std::lround(std::clamp(c.r, 0.f, 1.f) * 255));
            line[4 * x + 1] = uchar(std::lround(std::clamp(c.g, 0.f, 1.f) * 255));
            line[4 * x + 2] = uchar(std::lround(std::clamp(c.b, 0.f, 1.f) * 255));
            line[4 * x + 3] = uchar(std::lround(std::clamp(c.a, 0.f, 1.f) * 255));
        }
    }
    return img;
}

} // namespace QuiltBoxPaint
