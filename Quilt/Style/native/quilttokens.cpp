#include "quilttokens.h"
#include "quilttheme.h"

#include <QGuiApplication>
#include <QJSEngine>
#include <QMetaProperty>
#include <QSignalBlocker>

QuiltPalette::QuiltPalette(QObject *parent) : QObject(parent)
{
    // A derived role changes with the one it follows, until it is set.
    const auto follow = [this](void (QuiltPalette::*source)(), const QColor &set, void (QuiltPalette::*notify)()) {
        connect(this, source, this, [this, &set, notify] {
            if (!set.isValid())
                emit (this->*notify)();
        });
    };
    follow(&QuiltPalette::accentChanged, m_accent2, &QuiltPalette::accent2Changed);
    follow(&QuiltPalette::accentChanged, m_selection, &QuiltPalette::selectionChanged);
    follow(&QuiltPalette::accentChanged, m_textSelection, &QuiltPalette::textSelectionChanged);
    follow(&QuiltPalette::accentChanged, m_focus, &QuiltPalette::focusChanged);
    follow(&QuiltPalette::textChanged, m_rowHover, &QuiltPalette::rowHoverChanged);
    follow(&QuiltPalette::darkChanged, m_rowHover, &QuiltPalette::rowHoverChanged);
    follow(&QuiltPalette::textChanged, m_fillInk, &QuiltPalette::fillInkChanged);
    follow(&QuiltPalette::canvasChanged, m_scrim, &QuiltPalette::scrimChanged);

    // Every role's signal, passed on as `changed`.
    const QMetaMethod changed = QMetaMethod::fromSignal(&QuiltPalette::changed);
    for (int i = staticMetaObject.propertyOffset(); i < staticMetaObject.propertyCount(); ++i)
        connect(this, staticMetaObject.property(i).notifySignal(), this, changed);
}

void QuiltPalette::copyFrom(const QuiltPalette *o, const QVariantMap &overrides)
{
    // Quietly first: an overridden role would change to the other palette's
    // colour and back.
    const int first = staticMetaObject.propertyOffset(), end = staticMetaObject.propertyCount();
    QVariantList before;
    for (int i = first; i < end; ++i)
        before << staticMetaObject.property(i).read(this);
    QSignalBlocker quiet(this);
    m_canvas = o->m_canvas;
    m_surface = o->m_surface;
    m_raised = o->m_raised;
    m_control = o->m_control;
    m_controlHover = o->m_controlHover;
    m_controlFill = o->m_controlFill;
    m_border = o->m_border;
    m_controlBorder = o->m_controlBorder;
    m_panelOutline = o->m_panelOutline;
    m_shadow = o->m_shadow;
    m_well = o->m_well;
    m_highlight = o->m_highlight;
    m_lowlight = o->m_lowlight;
    m_text = o->m_text;
    m_textSecondary = o->m_textSecondary;
    m_textTertiary = o->m_textTertiary;
    m_accent = o->m_accent;
    m_accentInk = o->m_accentInk;
    m_driven = o->m_driven;
    m_error = o->m_error;
    m_warning = o->m_warning;
    m_success = o->m_success;
    m_danger = o->m_danger;
    m_dangerInk = o->m_dangerInk;
    m_accent2 = o->m_accent2;
    m_selection = o->m_selection;
    m_textSelection = o->m_textSelection;
    m_rowHover = o->m_rowHover;
    m_focus = o->m_focus;
    m_fillInk = o->m_fillInk;
    m_scrim = o->m_scrim;
    m_dark = o->m_dark;
    for (auto it = overrides.cbegin(); it != overrides.cend(); ++it) {
        if (!setProperty(it.key().toUtf8(), it.value()))
            qWarning("Quilt: no palette role \"%s\" to override", qPrintable(it.key()));
    }
    quiet.unblock();
    for (int i = first; i < end; ++i) {
        const QMetaProperty role = staticMetaObject.property(i);
        if (role.read(this) != before.at(i - first))
            role.notifySignal().invoke(this, Qt::DirectConnection);
    }
}

QuiltTypography::QuiltTypography(QObject *parent)
    : QObject(parent), m_fontFamily(QGuiApplication::font().family())
{
}

void QuiltTypography::setFontFamily(const QString &f)
{
    if (m_fontFamily == f)
        return;
    m_fontFamily = f;
    emit changed();
}

void QuiltTypography::setFontFamilyTitle(const QString &f)
{
    if (m_fontFamilyTitle == f)
        return;
    m_fontFamilyTitle = f;
    emit changed();
}

void QuiltTypography::setFontFamilyValue(const QString &f)
{
    if (m_fontFamilyValue == f)
        return;
    m_fontFamilyValue = f;
    emit changed();
}

void QuiltTypography::setFontSizeTitle(int s)
{
    if (m_fontSizeTitle == s)
        return;
    m_fontSizeTitle = s;
    emit changed();
}

void QuiltTypography::setIcons(const QVariantMap &icons)
{
    if (m_icons == icons)
        return;
    m_icons = icons;
    ++m_iconsRevision;
    emit changed();
}

void QuiltTypography::setIconGrid(int grid)
{
    if (m_iconGrid == grid)
        return;
    m_iconGrid = grid;
    ++m_iconsRevision;
    emit changed();
}

QJSValue QuiltTypography::iconCache()
{
    if (m_iconCache.isUndefined()) {
        if (QJSEngine *engine = qjsEngine(this))
            m_iconCache = engine->newObject();
    }
    return m_iconCache;
}

void QuiltTypography::setIconCap(int cap)
{
    if (m_iconCap == cap)
        return;
    m_iconCap = cap;
    emit changed();
}

int QuiltTypography::iconJoin() const
{
    // ShapePath's joins: round for round caps, mitred otherwise.
    return m_iconCap == Qt::RoundCap ? Qt::RoundJoin : Qt::MiterJoin;
}

QuiltMotion::QuiltMotion(QObject *parent) : QObject(parent)
{
    QuiltTheme::onReduceMotionChanged(this, [this] { emit changed(); });
}

bool QuiltMotion::reduced()
{
    return QuiltTheme::motionReduced();
}

void QuiltMotion::setSpringFrequency(qreal f)
{
    if (m_springFrequency == f)
        return;
    m_springFrequency = f;
    emit changed();
}

void QuiltMotion::setHoverFadeIn(bool b)
{
    if (m_hoverFadeIn == b)
        return;
    m_hoverFadeIn = b;
    emit changed();
}

void QuiltMotion::setDrawIn(bool b)
{
    if (m_drawIn == b)
        return;
    m_drawIn = b;
    emit changed();
}
