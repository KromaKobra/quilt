#pragma once

#include <QColor>
#include <QFont>
#include <QJSValue>
#include <QObject>
#include <QVariantMap>
#include <QtQml/qqmlregistration.h>

// The plain values a theme is made of, in four groups. Type, metrics and
// motion have one `changed` signal each: they rarely change once a theme is
// built. A palette's roles have one each, because an application may change a
// colour while the user drags it, and every binding that reads a role would
// otherwise be worked out again for each role that moves.
//
//     ThemeSpec {
//         light: Colors { surface: "#e6e8ef"; accent: "#ff5f2e" }
//         type { fontSize: 13; titleCapitalization: Font.AllUppercase }
//         metrics { gap: 20; radius: 28 }
//         motion { springFrequency: 5; springDamping: 0.45 }
//     }

// Colors: the colours of one mode (light or dark), by role: a palette. A
// theme gives one per mode it supports; see docs/reference/style.md for the roles.
// The derived roles (selection, textSelection, rowHover, focus,
// fillInk, accent2, scrim) follow the others until set.
class QuiltPalette : public QObject
{
    Q_OBJECT
    QML_NAMED_ELEMENT(Colors)
    // Surfaces, furthest to nearest
    Q_PROPERTY(QColor canvas MEMBER m_canvas NOTIFY canvasChanged)
    Q_PROPERTY(QColor surface MEMBER m_surface NOTIFY surfaceChanged)
    Q_PROPERTY(QColor raised MEMBER m_raised NOTIFY raisedChanged)
    Q_PROPERTY(QColor control MEMBER m_control NOTIFY controlChanged)
    Q_PROPERTY(QColor controlHover MEMBER m_controlHover NOTIFY controlHoverChanged)
    Q_PROPERTY(QColor controlFill MEMBER m_controlFill NOTIFY controlFillChanged)
    Q_PROPERTY(QColor border MEMBER m_border NOTIFY borderChanged)
    Q_PROPERTY(QColor controlBorder MEMBER m_controlBorder NOTIFY controlBorderChanged)
    Q_PROPERTY(QColor panelOutline MEMBER m_panelOutline NOTIFY panelOutlineChanged)
    Q_PROPERTY(QColor shadow MEMBER m_shadow NOTIFY shadowChanged)
    Q_PROPERTY(QColor well MEMBER m_well NOTIFY wellChanged)
    // The two halves of a soft shadow pair: light from the top left, shade
    // to the bottom right. Transparent in a flat theme.
    Q_PROPERTY(QColor highlight MEMBER m_highlight NOTIFY highlightChanged)
    Q_PROPERTY(QColor lowlight MEMBER m_lowlight NOTIFY lowlightChanged)
    // Text
    Q_PROPERTY(QColor text MEMBER m_text NOTIFY textChanged)
    Q_PROPERTY(QColor textSecondary MEMBER m_textSecondary NOTIFY textSecondaryChanged)
    Q_PROPERTY(QColor textTertiary MEMBER m_textTertiary NOTIFY textTertiaryChanged)
    // Meaning
    Q_PROPERTY(QColor accent MEMBER m_accent NOTIFY accentChanged)
    Q_PROPERTY(QColor accentInk MEMBER m_accentInk NOTIFY accentInkChanged)
    Q_PROPERTY(QColor driven MEMBER m_driven NOTIFY drivenChanged)
    Q_PROPERTY(QColor error MEMBER m_error NOTIFY errorChanged)
    Q_PROPERTY(QColor warning MEMBER m_warning NOTIFY warningChanged)
    Q_PROPERTY(QColor success MEMBER m_success NOTIFY successChanged)
    Q_PROPERTY(QColor danger MEMBER m_danger NOTIFY dangerChanged)
    Q_PROPERTY(QColor dangerInk MEMBER m_dangerInk NOTIFY dangerInkChanged)
    // Derived
    Q_PROPERTY(QColor accent2 READ accent2 WRITE setAccent2 RESET resetAccent2 NOTIFY accent2Changed)  // the accent gradient's far end
    Q_PROPERTY(QColor selection READ selection WRITE setSelection RESET resetSelection NOTIFY selectionChanged)
    Q_PROPERTY(QColor textSelection READ textSelection WRITE setTextSelection RESET resetTextSelection NOTIFY textSelectionChanged)
    Q_PROPERTY(QColor rowHover READ rowHover WRITE setRowHover RESET resetRowHover NOTIFY rowHoverChanged)
    Q_PROPERTY(QColor focus READ focus WRITE setFocus RESET resetFocus NOTIFY focusChanged)
    Q_PROPERTY(QColor fillInk READ fillInk WRITE setFillInk RESET resetFillInk NOTIFY fillInkChanged)
    // What a window is dimmed with behind a modal popup.
    Q_PROPERTY(QColor scrim READ scrim WRITE setScrim RESET resetScrim NOTIFY scrimChanged)
    // Whether this is a dark palette (light text on dark surfaces).
    Q_PROPERTY(bool dark MEMBER m_dark NOTIFY darkChanged)

public:
    explicit QuiltPalette(QObject *parent = nullptr);

    QColor accent2() const { return m_accent2.isValid() ? m_accent2 : m_accent; }
    void setAccent2(const QColor &c) { set(m_accent2, c, &QuiltPalette::accent2Changed); }
    void resetAccent2() { set(m_accent2, QColor(), &QuiltPalette::accent2Changed); }
    QColor selection() const { return m_selection.isValid() ? m_selection : alpha(m_accent, 0.18); }
    void setSelection(const QColor &c) { set(m_selection, c, &QuiltPalette::selectionChanged); }
    void resetSelection() { set(m_selection, QColor(), &QuiltPalette::selectionChanged); }
    QColor textSelection() const { return m_textSelection.isValid() ? m_textSelection : alpha(m_accent, 0.38); }
    void setTextSelection(const QColor &c) { set(m_textSelection, c, &QuiltPalette::textSelectionChanged); }
    void resetTextSelection() { set(m_textSelection, QColor(), &QuiltPalette::textSelectionChanged); }
    QColor rowHover() const { return m_rowHover.isValid() ? m_rowHover : alpha(m_text, m_dark ? 0.035 : 0.045); }
    void setRowHover(const QColor &c) { set(m_rowHover, c, &QuiltPalette::rowHoverChanged); }
    void resetRowHover() { set(m_rowHover, QColor(), &QuiltPalette::rowHoverChanged); }
    QColor focus() const { return m_focus.isValid() ? m_focus : m_accent; }
    void setFocus(const QColor &c) { set(m_focus, c, &QuiltPalette::focusChanged); }
    void resetFocus() { set(m_focus, QColor(), &QuiltPalette::focusChanged); }
    QColor fillInk() const { return m_fillInk.isValid() ? m_fillInk : m_text; }
    void setFillInk(const QColor &c) { set(m_fillInk, c, &QuiltPalette::fillInkChanged); }
    void resetFillInk() { set(m_fillInk, QColor(), &QuiltPalette::fillInkChanged); }
    QColor scrim() const { return m_scrim.isValid() ? m_scrim : alpha(m_canvas, 0.6); }
    void setScrim(const QColor &c) { set(m_scrim, c, &QuiltPalette::scrimChanged); }
    void resetScrim() { set(m_scrim, QColor(), &QuiltPalette::scrimChanged); }

    QColor text() const { return m_text; }
    QColor textSecondary() const { return m_textSecondary; }
    QColor textTertiary() const { return m_textTertiary; }

    // Takes every role from another palette, derived ones as set (not as
    // computed), with `overrides` (by role name) on top. Only the roles that
    // end up different are announced.
    void copyFrom(const QuiltPalette *other, const QVariantMap &overrides);

    static QColor alpha(const QColor &c, qreal a)
    {
        QColor out = c;
        out.setAlphaF(a);
        return out;
    }

signals:
    void changed();     // after any role's own signal
    void canvasChanged();
    void surfaceChanged();
    void raisedChanged();
    void controlChanged();
    void controlHoverChanged();
    void controlFillChanged();
    void borderChanged();
    void controlBorderChanged();
    void panelOutlineChanged();
    void shadowChanged();
    void wellChanged();
    void highlightChanged();
    void lowlightChanged();
    void textChanged();
    void textSecondaryChanged();
    void textTertiaryChanged();
    void accentChanged();
    void accentInkChanged();
    void drivenChanged();
    void errorChanged();
    void warningChanged();
    void successChanged();
    void dangerChanged();
    void dangerInkChanged();
    void accent2Changed();
    void selectionChanged();
    void textSelectionChanged();
    void rowHoverChanged();
    void focusChanged();
    void fillInkChanged();
    void scrimChanged();
    void darkChanged();

private:
    void set(QColor &member, const QColor &c, void (QuiltPalette::*notify)())
    {
        if (member == c)
            return;
        member = c;
        emit (this->*notify)();
    }

    QColor m_canvas, m_surface, m_raised, m_control, m_controlHover, m_controlFill, m_border;
    QColor m_controlBorder = QColor(Qt::transparent);
    QColor m_panelOutline = QColor(Qt::transparent);
    QColor m_shadow = QColor(Qt::transparent);
    QColor m_well;
    QColor m_highlight = QColor(Qt::transparent);
    QColor m_lowlight = QColor(Qt::transparent);
    QColor m_text, m_textSecondary, m_textTertiary;
    QColor m_accent, m_accentInk, m_driven, m_error, m_warning, m_success;
    QColor m_danger = QColor(0xe5, 0x48, 0x4d);
    QColor m_dangerInk = QColor(Qt::white);
    QColor m_accent2, m_selection, m_textSelection, m_rowHover, m_focus, m_fillInk, m_scrim;
    bool m_dark = false;
};

// Typography: fonts, title style and icons. An empty title or value
// family, and a zero title size, follow fontFamily and fontSize.
class QuiltTypography : public QObject
{
    Q_OBJECT
    QML_NAMED_ELEMENT(Typography)
    QML_UNCREATABLE("Set a ThemeSpec's type group instead: type { fontSize: 13 }")
    Q_PROPERTY(QString fontFamily READ fontFamily WRITE setFontFamily NOTIFY changed)
    Q_PROPERTY(QString fontFamilyTitle READ fontFamilyTitle WRITE setFontFamilyTitle NOTIFY changed)   // section titles, tabs, window titles
    Q_PROPERTY(QString fontFamilyValue READ fontFamilyValue WRITE setFontFamilyValue NOTIFY changed)   // numbers and values
    Q_PROPERTY(int fontSize MEMBER m_fontSize NOTIFY changed)
    Q_PROPERTY(int fontSizeSmall MEMBER m_fontSizeSmall NOTIFY changed)
    Q_PROPERTY(int fontSizeTitle READ fontSizeTitle WRITE setFontSizeTitle NOTIFY changed)
    Q_PROPERTY(int fontWeight MEMBER m_fontWeight NOTIFY changed)
    Q_PROPERTY(int fontWeightStrong MEMBER m_fontWeightStrong NOTIFY changed)
    Q_PROPERTY(int titleCapitalization MEMBER m_titleCapitalization NOTIFY changed)
    Q_PROPERTY(qreal titleLetterSpacing MEMBER m_titleLetterSpacing NOTIFY changed)
    Q_PROPERTY(int textRenderType MEMBER m_textRenderType NOTIFY changed)   // Text.NativeRendering: crisper at 12 px
    // Icons (see Icon.qml and Icons.js)
    Q_PROPERTY(qreal iconStrokeWidth MEMBER m_iconStrokeWidth NOTIFY changed)  // in units of a 12-unit grid, whatever the glyph's grid
    Q_PROPERTY(int iconCap READ iconCap WRITE setIconCap NOTIFY changed)   // ShapePath.RoundCap, FlatCap or SquareCap
    Q_PROPERTY(int iconJoin READ iconJoin NOTIFY changed)                  // follows the cap: round, or mitred
    Q_PROPERTY(QVariantMap icons READ icons WRITE setIcons NOTIFY changed)  // name → SVG path data or markup, on the iconGrid
    Q_PROPERTY(int iconGrid READ iconGrid WRITE setIconGrid NOTIFY changed)  // the grid the theme's own glyphs are drawn on
    // Internal: counts changes to `icons` and `iconGrid`, so Icon can keep
    // what it made from them until they change.
    Q_PROPERTY(int _iconsRevision READ iconsRevision NOTIFY changed)
    // Internal: an object for Icons.js to keep that in. It is the same one
    // for as long as this Typography exists.
    Q_PROPERTY(QJSValue _iconCache READ iconCache CONSTANT)

public:
    explicit QuiltTypography(QObject *parent = nullptr);

    QString fontFamily() const { return m_fontFamily; }
    void setFontFamily(const QString &f);
    QString fontFamilyTitle() const { return m_fontFamilyTitle.isEmpty() ? m_fontFamily : m_fontFamilyTitle; }
    void setFontFamilyTitle(const QString &f);
    QString fontFamilyValue() const { return m_fontFamilyValue.isEmpty() ? m_fontFamily : m_fontFamilyValue; }
    void setFontFamilyValue(const QString &f);
    int fontSizeTitle() const { return m_fontSizeTitle > 0 ? m_fontSizeTitle : m_fontSize; }
    void setFontSizeTitle(int s);
    int fontSize() const { return m_fontSize; }
    int fontSizeSmall() const { return m_fontSizeSmall; }
    int fontWeight() const { return m_fontWeight; }
    int fontWeightStrong() const { return m_fontWeightStrong; }
    int titleCapitalization() const { return m_titleCapitalization; }
    qreal titleLetterSpacing() const { return m_titleLetterSpacing; }
    int iconCap() const { return m_iconCap; }
    void setIconCap(int cap);
    int iconJoin() const;
    QVariantMap icons() const { return m_icons; }
    void setIcons(const QVariantMap &icons);
    int iconGrid() const { return m_iconGrid; }
    void setIconGrid(int grid);
    int iconsRevision() const { return m_iconsRevision; }
    QJSValue iconCache();

signals:
    void changed();

private:
    QString m_fontFamily, m_fontFamilyTitle, m_fontFamilyValue;
    int m_fontSize = 12;
    int m_fontSizeSmall = 11;
    int m_fontSizeTitle = 0;
    int m_fontWeight = QFont::Normal;
    int m_fontWeightStrong = QFont::Medium;
    int m_titleCapitalization = QFont::MixedCase;
    qreal m_titleLetterSpacing = 0;
    int m_textRenderType = 1;   // Text.NativeRendering
    qreal m_iconStrokeWidth = 1.3;
    int m_iconCap = Qt::RoundCap;
    QVariantMap m_icons;
    int m_iconsRevision = 0;
    QJSValue m_iconCache;
    int m_iconGrid = 12;
};

// Metrics: sizes, in pixels on a 4 px grid, and the default corner radii.
// A part's PartStyle can choose its own radius.
class QuiltMetrics : public QObject
{
    Q_OBJECT
    QML_NAMED_ELEMENT(Metrics)
    QML_UNCREATABLE("Set a ThemeSpec's metrics group instead: metrics { gap: 8 }")
    Q_PROPERTY(qreal controlHeight MEMBER m_controlHeight NOTIFY changed)
    Q_PROPERTY(qreal rowHeight MEMBER m_rowHeight NOTIFY changed)          // a property row: the control plus air
    Q_PROPERTY(qreal tabHeight MEMBER m_tabHeight NOTIFY changed)
    Q_PROPERTY(qreal titleBarHeight MEMBER m_titleBarHeight NOTIFY changed)
    Q_PROPERTY(qreal gap MEMBER m_gap NOTIFY changed)                      // between panels
    // The space between things inside a panel, smallest to largest.
    Q_PROPERTY(qreal spacingTiny MEMBER m_spacingTiny NOTIFY changed)
    Q_PROPERTY(qreal spacingSmall MEMBER m_spacingSmall NOTIFY changed)
    Q_PROPERTY(qreal spacing MEMBER m_spacing NOTIFY changed)              // the usual space
    Q_PROPERTY(qreal spacingLarge MEMBER m_spacingLarge NOTIFY changed)
    Q_PROPERTY(qreal spacingHuge MEMBER m_spacingHuge NOTIFY changed)
    Q_PROPERTY(qreal dockMargin MEMBER m_dockMargin NOTIFY changed)        // between the panels and a dock area's edges
    Q_PROPERTY(qreal panelPadding MEMBER m_panelPadding NOTIFY changed)
    Q_PROPERTY(qreal gutter MEMBER m_gutter NOTIFY changed)                // left of a row; holds the modified dot
    Q_PROPERTY(qreal controlPadding MEMBER m_controlPadding NOTIFY changed)
    Q_PROPERTY(qreal glyphSize MEMBER m_glyphSize NOTIFY changed)
    // The sizes of the small controls' parts
    Q_PROPERTY(qreal trackThickness MEMBER m_trackThickness NOTIFY changed)  // a slider's groove, a progress bar
    Q_PROPERTY(qreal thumbSize MEMBER m_thumbSize NOTIFY changed)            // a slider's thumb
    Q_PROPERTY(qreal switchWidth MEMBER m_switchWidth NOTIFY changed)
    Q_PROPERTY(qreal switchHeight MEMBER m_switchHeight NOTIFY changed)
    Q_PROPERTY(qreal checkSize MEMBER m_checkSize NOTIFY changed)            // a checkbox's box
    Q_PROPERTY(qreal knobSize MEMBER m_knobSize NOTIFY changed)              // a knob's dial, unless the knob sets its own
    Q_PROPERTY(qreal dialStroke MEMBER m_dialStroke NOTIFY changed)          // the width of a knob's arcs
    Q_PROPERTY(qreal radius MEMBER m_radius NOTIFY changed)                // panels and popups
    Q_PROPERTY(qreal controlRadius MEMBER m_controlRadius NOTIFY changed)
    Q_PROPERTY(qreal innerRadius MEMBER m_innerRadius NOTIFY changed)      // a segment, a swatch, a checkbox
    Q_PROPERTY(qreal windowRadius MEMBER m_windowRadius NOTIFY changed)    // a frameless window's corners
    Q_PROPERTY(qreal focusWidth MEMBER m_focusWidth NOTIFY changed)
    Q_PROPERTY(qreal focusOffset MEMBER m_focusOffset NOTIFY changed)      // the focus ring's distance outside a control
    Q_PROPERTY(qreal outlineWidth MEMBER m_outlineWidth NOTIFY changed)    // panelOutline, a frameless window's edge
    // How far a part may draw outside itself (shadows, glows). Clipping
    // containers keep this much room around their content.
    Q_PROPERTY(qreal paintOverflow MEMBER m_paintOverflow NOTIFY changed)

public:
    explicit QuiltMetrics(QObject *parent = nullptr) : QObject(parent) { }

    qreal controlHeight() const { return m_controlHeight; }
    qreal radius() const { return m_radius; }
    qreal controlRadius() const { return m_controlRadius; }
    qreal innerRadius() const { return m_innerRadius; }
    qreal focusOffset() const { return m_focusOffset; }
    qreal focusWidth() const { return m_focusWidth; }

signals:
    void changed();

private:
    qreal m_controlHeight = 24;
    qreal m_rowHeight = 28;
    qreal m_tabHeight = 32;
    qreal m_titleBarHeight = 36;
    qreal m_gap = 6;
    qreal m_spacingTiny = 2;
    qreal m_spacingSmall = 4;
    qreal m_spacing = 8;
    qreal m_spacingLarge = 12;
    qreal m_spacingHuge = 20;
    qreal m_dockMargin = 0;
    qreal m_panelPadding = 12;
    qreal m_gutter = 16;
    qreal m_controlPadding = 8;
    qreal m_glyphSize = 12;
    qreal m_trackThickness = 4;
    qreal m_thumbSize = 12;
    qreal m_switchWidth = 26;
    qreal m_switchHeight = 14;
    qreal m_checkSize = 14;
    qreal m_knobSize = 32;
    qreal m_dialStroke = 3;
    qreal m_radius = 8;
    qreal m_controlRadius = 4;
    qreal m_innerRadius = 3;
    qreal m_windowRadius = 0;
    qreal m_focusWidth = 1.5;
    qreal m_focusOffset = 1;
    qreal m_outlineWidth = 1;
    qreal m_paintOverflow = 12;
};

// Motion: durations, the press spring, and small behavioural choices. With
// Theme.reduceMotion on, every duration reads 0 and the spring is off.
class QuiltMotion : public QObject
{
    Q_OBJECT
    QML_NAMED_ELEMENT(Motion)
    QML_UNCREATABLE("Set a ThemeSpec's motion group instead: motion { duration: 200 }")
    Q_PROPERTY(int durationFast READ durationFast WRITE setDurationFast NOTIFY changed)
    Q_PROPERTY(int duration READ duration WRITE setDuration NOTIFY changed)
    Q_PROPERTY(int durationLayout READ durationLayout WRITE setDurationLayout NOTIFY changed)
    Q_PROPERTY(int durationSlow READ durationSlow WRITE setDurationSlow NOTIFY changed)   // a larger change: a page, an expanding pane
    Q_PROPERTY(int easing MEMBER m_easing NOTIFY changed)                  // every transition's curve
    // The spring that moves a part's elevation and scale between states. A
    // frequency of 0 jumps; a damping under 1 overshoots (soft rubber).
    Q_PROPERTY(qreal springFrequency READ springFrequency WRITE setSpringFrequency NOTIFY changed)  // Hz
    Q_PROPERTY(qreal springDamping MEMBER m_springDamping NOTIFY changed)  // 1: no overshoot
    Q_PROPERTY(qreal pressTravel MEMBER m_pressTravel NOTIFY changed)      // pixels a pressed button's face sinks
    Q_PROPERTY(bool hoverReveal MEMBER m_hoverReveal NOTIFY changed)       // dock buttons show on hover only
    Q_PROPERTY(bool hoverFadeIn READ hoverFadeIn WRITE setHoverFadeIn NOTIFY changed)   // hovered things fade in, not only out
    Q_PROPERTY(int caretStyle MEMBER m_caretStyle NOTIFY changed)          // ThemeSpec.Line, Bar, Block, Underline
    Q_PROPERTY(int knobDrag MEMBER m_knobDrag NOTIFY changed)              // ThemeSpec.Vertical, Either, Rotary
    Q_PROPERTY(bool drawIn READ drawIn WRITE setDrawIn NOTIFY changed)     // painters may animate when they first appear

public:
    explicit QuiltMotion(QObject *parent = nullptr);

    int durationFast() const { return reduced() ? 0 : m_durationFast; }
    void setDurationFast(int d) { setInt(m_durationFast, d); }
    int duration() const { return reduced() ? 0 : m_duration; }
    void setDuration(int d) { setInt(m_duration, d); }
    int durationLayout() const { return reduced() ? 0 : m_durationLayout; }
    void setDurationLayout(int d) { setInt(m_durationLayout, d); }
    int durationSlow() const { return reduced() ? 0 : m_durationSlow; }
    void setDurationSlow(int d) { setInt(m_durationSlow, d); }
    qreal springFrequency() const { return reduced() ? 0 : m_springFrequency; }
    void setSpringFrequency(qreal f);
    qreal springDamping() const { return m_springDamping; }
    bool hoverFadeIn() const { return m_hoverFadeIn && !reduced(); }
    void setHoverFadeIn(bool b);
    bool drawIn() const { return m_drawIn && !reduced(); }
    void setDrawIn(bool b);

signals:
    void changed();

private:
    static bool reduced();
    void setInt(int &member, int v)
    {
        if (member == v)
            return;
        member = v;
        emit changed();
    }

    int m_durationFast = 80;
    int m_duration = 120;
    int m_durationLayout = 160;
    int m_durationSlow = 240;
    int m_easing = 7;   // Easing.OutCubic
    qreal m_springFrequency = 0;
    qreal m_springDamping = 1;
    qreal m_pressTravel = 0;
    bool m_hoverReveal = true;
    bool m_hoverFadeIn = false;
    int m_caretStyle = 0;
    int m_knobDrag = 0;
    bool m_drawIn = false;
};
