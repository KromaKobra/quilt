#include "quiltpart.h"

#include <QAbstractAnimation>
#include <QPropertyAnimation>
#include <QQmlContext>
#include <QQmlEngine>
#include <QQuickWindow>
#include <QSequentialAnimationGroup>

#include <cmath>

// Drives a part's spring from Qt's animation clock, which runs in step with
// the frames Qt Quick draws. Runs only while a part is moving.
class QuiltSpring : public QAbstractAnimation
{
public:
    explicit QuiltSpring(QuiltPart *part) : QAbstractAnimation(part), m_part(part) { }
    int duration() const override { return -1; }

protected:
    void updateCurrentTime(int time) override
    {
        const qreal dt = (time - m_last) / 1000.0;
        m_last = time;
        if (dt > 0)
            m_part->stepSpring(dt);
    }
    void updateState(State newState, State) override
    {
        if (newState == Running)
            m_last = 0;
    }

private:
    QuiltPart *m_part;
    int m_last = 0;
};

int QuiltPart::fallback(int kind)
{
    switch (kind) {
    case PrimaryButton: return Button;
    case ToolButton: return Button;
    case StepButton: return ToolButton;
    case Segment: return Button;
    case ToolTip: return Popup;
    case ProgressTrack: return SliderTrack;
    case ProgressFill: return SliderFill;
    case DialGroove: return SliderTrack;
    case DialValue: return SliderFill;
    case SwitchThumb: return SliderThumb;
    default: return -1;
    }
}

QuiltPart::QuiltPart(QQuickItem *parent) : QuiltBox(parent) { }

QuiltPart::~QuiltPart() = default;

void QuiltPart::setKind(Kind kind)
{
    if (m_kind == kind)
        return;
    m_kind = kind;
    emit kindChanged();
    if (m_complete)
        connectTheme();
}

void QuiltPart::setName(const QString &name)
{
    if (m_name == name)
        return;
    m_name = name;
    emit nameChanged();
    if (m_complete)
        connectTheme();
}

void QuiltPart::setTheme(QuiltThemeInstance *theme)
{
    m_themeSet = true;
    if (m_scope) {
        disconnect(m_scope, nullptr, this, nullptr);
        m_scope = nullptr;
    }
    if (m_theme == theme)
        return;
    m_theme = theme;
    emit themeChanged();
    if (m_complete)
        connectTheme();
}

void QuiltPart::resetTheme()
{
    m_themeSet = false;
    if (!m_complete)
        return;
    m_scope = qobject_cast<QuiltThemeScope *>(qmlAttachedPropertiesObject<QuiltThemeScope>(this, true));
    if (!m_scope)
        return;
    connect(m_scope, &QuiltThemeScope::instanceChanged, this, [this] {
        m_theme = m_scope->instance();
        emit themeChanged();
        connectTheme();
    });
    m_theme = m_scope->instance();
    emit themeChanged();
    connectTheme();
}

void QuiltPart::componentComplete()
{
    QuiltBox::componentComplete();
    m_complete = true;
    if (!m_themeSet)
        resetTheme();
    else
        connectTheme();
    updateRing();
}

void QuiltPart::connectTheme()
{
    for (const auto &c : std::as_const(m_themeConnections))
        disconnect(c);
    m_themeConnections.clear();
    QuiltPartStyle *style = nullptr;
    bool named = false;
    if (m_theme) {
        // A custom kind the theme styles; otherwise the built-in kind's style.
        style = m_theme->look()->named(m_name);
        named = style != nullptr;
        if (!style)
            style = m_theme->look()->style(m_kind);
        // The ink of a style that sets none. Its other colours arrive through the style.
        m_themeConnections << connect(m_theme->palette(), &QuiltPalette::textChanged, this, [this] { restyle(); });
        m_themeConnections << connect(m_theme->metrics(), &QuiltMetrics::changed, this, [this] {
            restyle();
            layoutRing();
        });
        m_themeConnections << connect(m_theme->look(), &QuiltLook::changed, this, &QuiltPart::connectTheme);
    }
    if (m_named != named) {
        m_named = named;
        m_styleChanged = true;
    }
    if (m_style != style) {
        disconnect(m_styleConnection);
        m_style = style;
        m_styleChanged = true;
        if (style)
            m_styleConnection = connect(style, &QuiltPartStyle::changed, this, [this] {
                restyle();
                updatePainter();
            });
    }
    if (m_ring)
        m_ring->setTheme(m_theme);
    restyle();
    updatePainter();
}

void QuiltPart::setFlag(int flag, bool on)
{
    const int flags = on ? (m_flags | flag) : (m_flags & ~flag);
    if (flags == m_flags)
        return;
    m_flags = flags;
    emit stateChanged();
    if (m_complete) {
        restyle(true);
        if (flag & (QuiltPartStyle::Focused | QuiltPartStyle::Invalid))
            updateRing();
    }
}

void QuiltPart::setShowFace(bool b)
{
    if (m_showFace == b)
        return;
    m_showFace = b;
    emit showFaceChanged();
    restyle();
}

void QuiltPart::setFocusRing(bool b)
{
    if (m_focusRing == b)
        return;
    m_focusRing = b;
    emit focusRingChanged();
    if (m_complete)
        updateRing();
}

void QuiltPart::setRingOffset(qreal o)
{
    if (m_ringOffset == o)
        return;
    m_ringOffset = o;
    emit focusRingChanged();
    layoutRing();
}

qreal QuiltPart::defaultRadius() const
{
    const QuiltMetrics *m = m_theme ? m_theme->metrics() : nullptr;
    if (!m)
        return 0;
    switch (m_kind) {
    case Panel:
    case Popup:
    case DropIndicator:
        return m->radius();
    case Item:
    case Field:
    case FieldLevel:
    case Button:
    case PrimaryButton:
    case ToolButton:
    case SegmentTrack:
    case ToolTip:
    case Section:
        return m->controlRadius();
    case StepButton:
    case Segment:
    case CheckBox:
        return m->innerRadius();
    case SplitHandle:
    case SwitchTrack:
    case SwitchThumb:
    case SliderTrack:
    case SliderFill:
    case SliderThumb:
    case ProgressTrack:
    case ProgressFill:
    case ScrollThumb:
    case DialGroove:
    case DialFace:
    case DialValue:
        return 1e4;     // round ends
    default:
        return 0;
    }
}

void QuiltPart::restyle(bool animate)
{
    if (!m_complete)
        return;
    const int flags = m_flags | (isEnabled() ? 0 : QuiltPartStyle::Disabled);
    const QuiltPartState::Resolved r = m_style ? m_style->resolve(flags) : QuiltPartState::Resolved();

    setMaterial(r.material);
    m_face.fill = r.fill;
    m_face.fill2 = r.fill2;
    m_face.border = r.border;
    m_face.borderWidth = r.borderWidth;
    m_face.opacity = m_showFace ? r.opacity : 0;
    const qreal styled = m_style ? m_style->radius() : -1;
    m_face.radius = styled >= 0 ? styled : defaultRadius();

    const QColor ink = r.ink.isValid() ? r.ink
                     : m_theme ? m_theme->palette()->text() : QColor(Qt::black);
    const QColor fill = r.fill.isValid() ? r.fill
                      : r.material ? r.material->fill() : QColor(Qt::transparent);
    // A new style is news even when its colours are the same.
    const bool changed = ink != m_ink || fill != m_fill || m_styleChanged;
    m_styleChanged = false;
    m_ink = ink;
    m_fill = fill;

    switch (m_kind) {
    case Field:
    case Button:
    case PrimaryButton:
    case ToolButton:
    case SegmentTrack:
        if (m_theme)
            setImplicitHeight(m_theme->metrics()->controlHeight());
        break;
    default:
        break;
    }

    // Elevation and scale travel on the spring; everything else switches.
    m_targetElevation = r.elevation;
    m_targetScale = r.scale;
    const qreal frequency = m_theme ? m_theme->motion()->springFrequency() : 0;
    const bool moving = m_elevationNow != m_targetElevation || m_scaleNow != m_targetScale;
    if (moving && animate && frequency > 0 && isVisible() && window()) {
        if (!m_spring)
            m_spring = new QuiltSpring(this);
        if (m_spring->state() != QAbstractAnimation::Running)
            m_spring->start();
    } else if (moving) {
        if (m_spring)
            m_spring->stop();
        m_elevationNow = m_targetElevation;
        m_scaleNow = m_targetScale;
        m_elevationVelocity = m_scaleVelocity = 0;
    }
    setElevation(m_elevationNow);
    applyFace();
    layoutRing();
    if (changed)
        emit lookChanged();
}

QRectF QuiltPart::faceRect() const
{
    if (!m_style)
        return QRectF();
    const qreal inset = m_style->inset();
    const int edge = m_style->edge();
    if (!edge && inset <= 0)
        return QRectF();
    const qreal w = width(), h = height(), t = m_style->edgeWidth();
    switch (edge) {
    case Qt::TopEdge: return QRectF(inset, 0, std::max(w - 2 * inset, 0.0), t);
    case Qt::BottomEdge: return QRectF(inset, h - t, std::max(w - 2 * inset, 0.0), t);
    case Qt::LeftEdge: return QRectF(0, inset, t, std::max(h - 2 * inset, 0.0));
    case Qt::RightEdge: return QRectF(w - t, inset, t, std::max(h - 2 * inset, 0.0));
    default: return QRectF(inset, inset, std::max(w - 2 * inset, 0.0), std::max(h - 2 * inset, 0.0));
    }
}

void QuiltPart::applyFace()
{
    Override o = m_face;
    o.scale = m_scaleNow;
    o.rect = faceRect();
    setOverride(o);
    if (m_squish != m_scaleNow) {
        m_squish = m_scaleNow;
        emit squishChanged();
    }
}

void QuiltPart::stepSpring(qreal dt)
{
    const qreal frequency = m_theme ? m_theme->motion()->springFrequency() : 0;
    const qreal damping = m_theme ? m_theme->motion()->springDamping() : 1;
    bool settled = frequency <= 0;
    if (!settled) {
        // A damped spring, integrated in small steps (semi-implicit Euler).
        const qreal omega = 2 * M_PI * frequency;
        dt = std::min(dt, 0.1);
        const int steps = std::max(1, int(std::ceil(dt / (1.0 / 480))));
        const qreal h = dt / steps;
        for (int i = 0; i < steps; ++i) {
            m_elevationVelocity += (-omega * omega * (m_elevationNow - m_targetElevation)
                                    - 2 * damping * omega * m_elevationVelocity) * h;
            m_elevationNow += m_elevationVelocity * h;
            m_scaleVelocity += (-omega * omega * (m_scaleNow - m_targetScale)
                                - 2 * damping * omega * m_scaleVelocity) * h;
            m_scaleNow += m_scaleVelocity * h;
        }
        settled = std::abs(m_elevationNow - m_targetElevation) < 1e-3 && std::abs(m_elevationVelocity) < 1e-2
               && std::abs(m_scaleNow - m_targetScale) < 1e-4 && std::abs(m_scaleVelocity) < 1e-3;
    }
    if (settled) {
        m_elevationNow = m_targetElevation;
        m_scaleNow = m_targetScale;
        m_elevationVelocity = m_scaleVelocity = 0;
        if (m_spring)
            m_spring->stop();
    }
    setElevation(m_elevationNow);
    applyFace();
}

void QuiltPart::updatePainter()
{
    QQmlComponent *component = m_style ? m_style->painter() : nullptr;
    if (component == m_painterComponent && (m_painter || !component))
        return;
    if (m_painter)
        m_painter->deleteLater();
    m_painter = nullptr;
    m_painterComponent = component;
    if (!component)
        return;
    QQmlContext *context = component->creationContext() ? component->creationContext() : qmlContext(this);
    QObject *object = component->beginCreate(context);
    auto *item = qobject_cast<QQuickItem *>(object);
    if (!item) {
        if (object) {
            component->completeCreate();
            delete object;
        }
        qWarning().noquote() << "Quilt: a theme's painter failed to load:" << component->errorString();
        return;
    }
    item->setParentItem(this);
    item->setEnabled(false);
    item->setSize(size());
    component->completeCreate();
    m_painter = item;
}

void QuiltPart::updateRing()
{
    const bool shown = m_focusRing && (focused() || invalid());
    if (!m_ring && !shown)
        return;
    if (!m_ring) {
        // Made on first focus: most controls never get one.
        m_ring = new QuiltPart(this);
        m_ring->m_kind = FocusRing;
        m_ring->m_themeSet = true;
        m_ring->m_theme = m_theme;
        m_ring->m_complete = true;
        m_ring->setZ(2);
        m_ring->setEnabled(false);
        m_ring->m_flags = QuiltPartStyle::Focused;
        m_ring->connectTheme();
        connect(this, &QuiltBox::radiusChanged, this, &QuiltPart::layoutRing);
    }
    m_ring->setInvalid(invalid());
    m_ring->setVisible(shown);
    layoutRing();
}

void QuiltPart::layoutRing()
{
    if (!m_ring)
        return;
    const qreal offset = (m_theme ? m_theme->metrics()->focusOffset() : 1) + m_ringOffset;
    m_ring->setPosition(QPointF(-offset, -offset));
    m_ring->setSize(QSizeF(width() + 2 * offset, height() + 2 * offset));
    m_ring->setRadius(std::max(effectiveRadius() + offset, 0.0));
}

void QuiltPart::flash()
{
    if (!m_flash) {
        m_flash = new QuiltBox(this);
        m_flash->setZ(1);
        m_flash->setOpacity(0);
        m_flash->setEnabled(false);
        m_flashAnimation = new QSequentialAnimationGroup(this);
        auto *in = new QPropertyAnimation(m_flash, "opacity", m_flashAnimation);
        in->setStartValue(0.0);
        in->setEndValue(0.4);
        auto *out = new QPropertyAnimation(m_flash, "opacity", m_flashAnimation);
        out->setEndValue(0.0);
        m_flashAnimation->addAnimation(in);
        m_flashAnimation->addAnimation(out);
    }
    const QuiltMotion *motion = m_theme ? m_theme->motion() : nullptr;
    const int fast = motion ? motion->durationFast() : 80;
    auto *in = static_cast<QPropertyAnimation *>(m_flashAnimation->animationAt(0));
    auto *out = static_cast<QPropertyAnimation *>(m_flashAnimation->animationAt(1));
    in->setDuration(int(fast * 0.75));
    out->setDuration(fast * 4);
    out->setEasingCurve(QEasingCurve(QEasingCurve::Type(motion ? motion->property("easing").toInt() : QEasingCurve::OutCubic)));
    m_flash->setSize(size());
    m_flash->setRadius(effectiveRadius());
    m_flash->setColor(m_theme ? m_theme->palette()->property("accent").value<QColor>() : QColor(Qt::blue));
    m_flashAnimation->stop();
    if (fast > 0)
        m_flashAnimation->start();
}

void QuiltPart::itemChange(ItemChange change, const ItemChangeData &value)
{
    QuiltBox::itemChange(change, value);
    if (change == ItemEnabledHasChanged)
        restyle(true);
}

void QuiltPart::geometryChange(const QRectF &newGeometry, const QRectF &oldGeometry)
{
    QuiltBox::geometryChange(newGeometry, oldGeometry);
    if (newGeometry.size() == oldGeometry.size())
        return;
    if (m_painter)
        m_painter->setSize(newGeometry.size());
    if (m_style && (m_style->edge() || m_style->inset() > 0))
        applyFace();
    if (m_flash) {
        m_flash->setSize(newGeometry.size());
        m_flash->setRadius(effectiveRadius());
    }
    layoutRing();
}
