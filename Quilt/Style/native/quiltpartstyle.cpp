#include "quiltpartstyle.h"
#include "quiltpart.h"

#include <QQmlEngine>
#include <QQmlPropertyMap>

QuiltPartStyle::QuiltPartStyle(QObject *parent) : QObject(parent)
{
    for (auto &s : m_states) {
        s = new QuiltPartState(this);
        connect(s, &QuiltPartState::changed, this, &QuiltPartStyle::changed);
    }
}

void QuiltPartStyle::setName(const QString &name)
{
    if (m_name == name)
        return;
    m_name = name;
    emit nameChanged();
}

void QuiltPartStyle::setBase(QuiltPartStyle *base)
{
    if (m_base == base || base == this)
        return;
    if (m_base)
        disconnect(m_base, &QuiltPartStyle::changed, this, &QuiltPartStyle::changed);
    m_base = base;
    if (base)
        connect(base, &QuiltPartStyle::changed, this, &QuiltPartStyle::changed);
    emit changed();
}

qreal QuiltPartStyle::radius() const
{
    if (m_radius < 0 && m_base)
        return m_base->radius();
    return m_radius;
}

void QuiltPartStyle::setRadius(qreal r)
{
    if (m_radius == r)
        return;
    m_radius = r;
    emit changed();
}

qreal QuiltPartStyle::inset() const
{
    if (m_inset < 0)
        return m_base ? m_base->inset() : 0;
    return m_inset;
}

void QuiltPartStyle::setInset(qreal i)
{
    if (m_inset == i)
        return;
    m_inset = i;
    emit changed();
}

int QuiltPartStyle::edge() const
{
    if (m_edge < 0)
        return m_base ? m_base->edge() : 0;
    return m_edge;
}

void QuiltPartStyle::setEdge(int e)
{
    if (m_edge == e)
        return;
    m_edge = e;
    emit changed();
}

qreal QuiltPartStyle::edgeWidth() const
{
    if (m_edgeWidth < 0)
        return m_base ? m_base->edgeWidth() : 1;
    return m_edgeWidth;
}

void QuiltPartStyle::setEdgeWidth(qreal w)
{
    if (m_edgeWidth == w)
        return;
    m_edgeWidth = w;
    emit changed();
}

QQmlComponent *QuiltPartStyle::painter() const
{
    if (!m_painter && m_base)
        return m_base->painter();
    return m_painter;
}

void QuiltPartStyle::setPainter(QQmlComponent *painter)
{
    if (m_painter == painter)
        return;
    m_painter = painter;
    emit changed();
}

// Whether state `state` (an index into m_states) applies to `flags`.
bool QuiltPartStyle::matches(int state, int flags)
{
    switch (state) {
    case 0: return true;                                                    // rest
    case 1: return flags & Flat;
    case 2: return flags & Hovered;
    case 3: return flags & Marked;
    case 4: return flags & Checked;
    case 5: return (flags & Checked) && (flags & Hovered);
    case 6: return flags & Focused;
    case 7: return flags & Driven;
    case 8: return flags & Pressed;
    case 9: return (flags & Checked) && (flags & Pressed);
    case 10: return flags & Invalid;
    case 11: return (flags & Danger) && (flags & (Hovered | Pressed));
    case 12: return flags & Disabled;
    }
    return false;
}

void QuiltPartStyle::collect(QList<const QuiltPartStyle *> &chain) const
{
    if (m_base && !chain.contains(m_base.data()))
        m_base->collect(chain);
    chain.append(this);
}

QuiltPartState::Resolved QuiltPartStyle::resolve(int flags) const
{
    QList<const QuiltPartStyle *> chain;
    collect(chain);
    QuiltPartState::Resolved r;
    for (int state = 0; state < StateCount; ++state) {
        if (!matches(state, flags))
            continue;
        for (const QuiltPartStyle *s : std::as_const(chain))
            s->m_states[state]->layOver(r);
    }
    return r;
}

namespace {
QQmlPropertyMap *newPropertyMap(QObject *parent)
{
#if QT_VERSION >= QT_VERSION_CHECK(6, 11, 0)
    return QQmlPropertyMap::create(parent);
#else
    return new QQmlPropertyMap(parent);
#endif
}
} // namespace

QuiltLook::QuiltLook(QObject *parent) : QObject(parent), m_textStyles(newPropertyMap(this))
{
    QQmlEngine::setObjectOwnership(m_textStyles, QQmlEngine::CppOwnership);
    for (const QString &name : QuiltTextStyle::standardNames()) {
        auto *style = new QuiltTextStyle(this);
        style->setName(name);
        style->setLook(this);
        m_standardStyles << style;
    }
    updateTextStyles();
}

void QuiltLook::setPalette(QuiltPalette *p)
{
    if (m_palette == p)
        return;
    m_palette = p;
    emit paletteChanged();
}

void QuiltLook::setTokens(QuiltPalette *p)
{
    if (m_tokens == p)
        return;
    m_tokens = p;
    emit paletteChanged();
}

void QuiltLook::setMetrics(QuiltMetrics *m)
{
    if (m_metrics == m)
        return;
    m_metrics = m;
    emit paletteChanged();
}

void QuiltLook::setType(QuiltTypography *t)
{
    if (m_type == t)
        return;
    m_type = t;
    emit paletteChanged();
}

void QuiltLook::setDark(bool dark)
{
    if (m_dark == dark)
        return;
    m_dark = dark;
    emit paletteChanged();
}

QColor QuiltLook::mix(const QColor &a, const QColor &b, qreal t) const
{
    const QColor x = a.toRgb(), y = b.toRgb();
    return QColor::fromRgbF(float(x.redF() + (y.redF() - x.redF()) * t),
                            float(x.greenF() + (y.greenF() - x.greenF()) * t),
                            float(x.blueF() + (y.blueF() - x.blueF()) * t),
                            float(x.alphaF() + (y.alphaF() - x.alphaF()) * t));
}

QuiltPartStyle *QuiltLook::own(int kind) const
{
    using K = QuiltPart;
    switch (kind) {
    case K::Canvas: return m_canvas;
    case K::Panel: return m_panel;
    case K::PanelDivider: return m_panelDivider;
    case K::TabStrip: return m_tabStrip;
    case K::Tab: return m_tab;
    case K::TitleBar: return m_titleBar;
    case K::SplitHandle: return m_splitHandle;
    case K::DropIndicator: return m_dropIndicator;
    case K::Overlay: return m_overlay;
    case K::Popup: return m_popup;
    case K::ToolTip: return m_toolTip;
    case K::Item: return m_item;
    case K::Field: return m_field;
    case K::FieldLevel: return m_fieldLevel;
    case K::Button: return m_button;
    case K::PrimaryButton: return m_primaryButton;
    case K::ToolButton: return m_toolButton;
    case K::StepButton: return m_stepButton;
    case K::SegmentTrack: return m_segmentTrack;
    case K::Segment: return m_segment;
    case K::CheckBox: return m_checkBox;
    case K::CheckMark: return m_checkMark;
    case K::SwitchTrack: return m_switchTrack;
    case K::SwitchThumb: return m_switchThumb;
    case K::SliderTrack: return m_sliderTrack;
    case K::SliderFill: return m_sliderFill;
    case K::SliderThumb: return m_sliderThumb;
    case K::ProgressTrack: return m_progressTrack;
    case K::ProgressFill: return m_progressFill;
    case K::ScrollThumb: return m_scrollThumb;
    case K::DialGroove: return m_dialGroove;
    case K::DialFace: return m_dialFace;
    case K::DialValue: return m_dialValue;
    case K::Spinner: return m_spinner;
    case K::FocusRing: return m_focusRing;
    case K::Rule: return m_rule;
    case K::Section: return m_section;
    }
    return nullptr;
}

QuiltPartStyle *QuiltLook::style(int kind) const
{
    // A part a look leaves unstyled borrows a related part's style.
    for (int k = kind; k >= 0; k = QuiltPart::fallback(k)) {
        if (QuiltPartStyle *s = own(k))
            return s;
    }
    return nullptr;
}

QuiltPartStyle *QuiltLook::named(const QString &name) const
{
    if (name.isEmpty())
        return nullptr;
    for (QObject *object : m_data) {
        auto *style = qobject_cast<QuiltPartStyle *>(object);
        if (style && style->name() == name)
            return style;
    }
    return nullptr;
}

QuiltTextStyle *QuiltLook::textStyle(const QString &name) const
{
    return qobject_cast<QuiltTextStyle *>(m_textStyles->value(name).value<QObject *>());
}

QObject *QuiltLook::textStyleMap() const
{
    return m_textStyles;
}

void QuiltLook::updateTextStyles()
{
    // Declared styles first, so that one replaces the standard style of its name.
    QHash<QString, QuiltTextStyle *> table;
    auto add = [&table](QuiltTextStyle *style) {
        if (!style->name().isEmpty() && !table.contains(style->name()))
            table.insert(style->name(), style);
    };
    for (QObject *object : std::as_const(m_data))
        if (auto *style = qobject_cast<QuiltTextStyle *>(object))
            add(style);
    for (QuiltTextStyle *style : std::as_const(m_standardStyles))
        add(style);

    // Change only the entries that differ: each change re-evaluates the
    // bindings that read it.
    for (auto it = table.cbegin(); it != table.cend(); ++it) {
        const QVariant value = QVariant::fromValue<QObject *>(it.value());
        if (m_textStyles->value(it.key()) != value)
            m_textStyles->insert(it.key(), value);
    }
    const QStringList keys = m_textStyles->keys();
    for (const QString &key : keys)
        if (!table.contains(key) && m_textStyles->value(key).isValid())
            m_textStyles->clear(key);
}

QQmlListProperty<QObject> QuiltLook::data()
{
    return { this, &m_data, &QuiltLook::appendData, &QuiltLook::dataCount, &QuiltLook::dataAt,
             &QuiltLook::clearData };
}

void QuiltLook::appendData(QQmlListProperty<QObject> *list, QObject *object)
{
    auto *look = static_cast<QuiltLook *>(list->object);
    look->m_data.append(object);
    // Parts look custom kinds up again when one comes or is renamed. Other
    // children (Materials, unnamed base styles, painters) change nothing here.
    if (auto *style = qobject_cast<QuiltPartStyle *>(object)) {
        connect(style, &QuiltPartStyle::nameChanged, look, &QuiltLook::changed);
        if (!style->name().isEmpty())
            emit look->changed();
    } else if (auto *text = qobject_cast<QuiltTextStyle *>(object)) {
        // A text style fills in what it leaves unset from this Look's type and palette.
        text->setLook(look);
        connect(text, &QuiltTextStyle::nameChanged, look, [look] {
            look->updateTextStyles();
            emit look->changed();
        });
        look->updateTextStyles();
        if (!text->name().isEmpty())
            emit look->changed();
    }
}

qsizetype QuiltLook::dataCount(QQmlListProperty<QObject> *list)
{
    return static_cast<QuiltLook *>(list->object)->m_data.size();
}

QObject *QuiltLook::dataAt(QQmlListProperty<QObject> *list, qsizetype index)
{
    return static_cast<QuiltLook *>(list->object)->m_data.at(index);
}

void QuiltLook::clearData(QQmlListProperty<QObject> *list)
{
    auto *look = static_cast<QuiltLook *>(list->object);
    for (QObject *object : std::as_const(look->m_data)) {
        if (auto *style = qobject_cast<QuiltPartStyle *>(object))
            disconnect(style, &QuiltPartStyle::nameChanged, look, &QuiltLook::changed);
        else if (auto *text = qobject_cast<QuiltTextStyle *>(object))
            disconnect(text, &QuiltTextStyle::nameChanged, look, nullptr);
    }
    look->m_data.clear();
    look->updateTextStyles();
    emit look->changed();
}
