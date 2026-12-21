#pragma once

#include "quiltmaterial.h"
#include "quilttextstyle.h"
#include "quilttokens.h"

#include <QColor>
#include <QObject>
#include <QPointer>
#include <QQmlComponent>
#include <QQmlListProperty>
#include <optional>
#include <QtQml/qqmlregistration.h>

class QQmlPropertyMap;

// How a part looks in one state. Every value is optional: a state sets only
// what differs, and the states that apply are layered (see PartStyle).
class QuiltPartState : public QObject
{
    Q_OBJECT
    QML_NAMED_ELEMENT(PartState)
    QML_UNCREATABLE("A PartState is a group of a PartStyle: rest { fill: \"white\" }")
    Q_PROPERTY(QuiltMaterial *material READ material WRITE setMaterial RESET resetMaterial NOTIFY changed)
    Q_PROPERTY(QColor fill READ fill WRITE setFill RESET resetFill NOTIFY changed)          // replaces the material's fill
    Q_PROPERTY(QColor fill2 READ fill2 WRITE setFill2 RESET resetFill2 NOTIFY changed)      // and its gradient's far end
    Q_PROPERTY(QColor border READ border WRITE setBorder RESET resetBorder NOTIFY changed)
    Q_PROPERTY(qreal borderWidth READ borderWidth WRITE setBorderWidth RESET resetBorderWidth NOTIFY changed)
    Q_PROPERTY(qreal elevation READ elevation WRITE setElevation RESET resetElevation NOTIFY changed)  // +1 raised .. -1 pressed in
    Q_PROPERTY(QColor ink READ ink WRITE setInk RESET resetInk NOTIFY changed)              // text and glyphs on the part
    Q_PROPERTY(qreal scale READ scale WRITE setScale RESET resetScale NOTIFY changed)       // the face drawn smaller (a squeeze) or larger
    Q_PROPERTY(qreal opacity READ opacity WRITE setOpacity RESET resetOpacity NOTIFY changed)

public:
    using QObject::QObject;

    QuiltMaterial *material() const { return m_material.value_or(nullptr); }
    void setMaterial(QuiltMaterial *m) { setOpt(m_material, m); }
    void resetMaterial() { resetOpt(m_material); }
    QColor fill() const { return m_fill.value_or(QColor()); }
    void setFill(const QColor &c) { setOpt(m_fill, c); }
    void resetFill() { resetOpt(m_fill); }
    QColor fill2() const { return m_fill2.value_or(QColor()); }
    void setFill2(const QColor &c) { setOpt(m_fill2, c); }
    void resetFill2() { resetOpt(m_fill2); }
    QColor border() const { return m_border.value_or(QColor()); }
    void setBorder(const QColor &c) { setOpt(m_border, c); }
    void resetBorder() { resetOpt(m_border); }
    qreal borderWidth() const { return m_borderWidth.value_or(-1); }
    void setBorderWidth(qreal w) { setOpt(m_borderWidth, w); }
    void resetBorderWidth() { resetOpt(m_borderWidth); }
    qreal elevation() const { return m_elevation.value_or(1); }
    void setElevation(qreal e) { setOpt(m_elevation, e); }
    void resetElevation() { resetOpt(m_elevation); }
    QColor ink() const { return m_ink.value_or(QColor()); }
    void setInk(const QColor &c) { setOpt(m_ink, c); }
    void resetInk() { resetOpt(m_ink); }
    qreal scale() const { return m_scale.value_or(1); }
    void setScale(qreal s) { setOpt(m_scale, s); }
    void resetScale() { resetOpt(m_scale); }
    qreal opacity() const { return m_opacity.value_or(1); }
    void setOpacity(qreal o) { setOpt(m_opacity, o); }
    void resetOpacity() { resetOpt(m_opacity); }

    // The values this state sets, laid over `r`.
    struct Resolved
    {
        QuiltMaterial *material = nullptr;
        QColor fill, fill2, border;
        qreal borderWidth = -1;
        qreal elevation = 1;
        QColor ink;
        qreal scale = 1;
        qreal opacity = 1;
    };
    void layOver(Resolved &r) const
    {
        if (m_material) r.material = *m_material;
        if (m_fill) r.fill = *m_fill;
        if (m_fill2) r.fill2 = *m_fill2;
        if (m_border) r.border = *m_border;
        if (m_borderWidth) r.borderWidth = *m_borderWidth;
        if (m_elevation) r.elevation = *m_elevation;
        if (m_ink) r.ink = *m_ink;
        if (m_scale) r.scale = *m_scale;
        if (m_opacity) r.opacity = *m_opacity;
    }
    bool isEmpty() const
    {
        return !m_material && !m_fill && !m_fill2 && !m_border && !m_borderWidth && !m_elevation
            && !m_ink && !m_scale && !m_opacity;
    }

signals:
    void changed();

private:
    template<typename T, typename V> void setOpt(std::optional<T> &o, const V &v)
    {
        if (o && *o == v)
            return;
        o = v;
        emit changed();
    }
    template<typename T> void resetOpt(std::optional<T> &o)
    {
        if (!o)
            return;
        o.reset();
        emit changed();
    }

    std::optional<QuiltMaterial *> m_material;
    std::optional<QColor> m_fill, m_fill2, m_border, m_ink;
    std::optional<qreal> m_borderWidth, m_elevation, m_scale, m_opacity;
};

// PartStyle: how one kind of part looks in each of its states.
//
//     button: PartStyle {
//         radius: 999                                   // a pill
//         rest { material: raised; ink: palette.text }
//         hovered.fill: Qt.lighter(palette.surface, 1.02)
//         pressed { elevation: -0.6; scale: 0.97 }
//         disabled.opacity: 0.5
//     }
//
// The states that apply are laid over each other, lowest first:
//
//     rest, flat, hovered, marked, checked, checkedHovered, focused, driven,
//     pressed, checkedPressed, invalid, danger (hovered or pressed), disabled
//
// so a pressed, checked button takes `rest`, then `checked`, then `pressed`;
// a value one sets replaces what the ones below set. `base` starts from
// another style: its states lie under this one's, state by state.
//
// A style with a `name`, declared directly inside a Look, is a custom kind:
// a Part with the same `name` draws with it (see Look and Part).
class QuiltPartStyle : public QObject
{
    Q_OBJECT
    QML_NAMED_ELEMENT(PartStyle)
    // A custom kind's name, which Parts ask for by their `name`. Only read on
    // a style declared directly inside a Look.
    Q_PROPERTY(QString name READ name WRITE setName NOTIFY nameChanged)
    Q_PROPERTY(QuiltPartStyle *base READ base WRITE setBase NOTIFY changed)
    // Corner radius; negative: the part's default (Theme metrics). Larger
    // than half the part's short side: a pill or a circle.
    Q_PROPERTY(qreal radius READ radius WRITE setRadius NOTIFY changed)
    // Where the face is drawn within the part. `inset` keeps it in from every
    // side; with an `edge` (Qt.BottomEdge, ...) the face is a bar along that
    // side, `edgeWidth` thick, `inset` in from its ends: a tab's underline.
    Q_PROPERTY(qreal inset READ inset WRITE setInset NOTIFY changed)
    Q_PROPERTY(int edge READ edge WRITE setEdge NOTIFY changed)
    Q_PROPERTY(qreal edgeWidth READ edgeWidth WRITE setEdgeWidth NOTIFY changed)
    // Draws on top of the part's material, at the part's size: anything a
    // material can't (ticks, scanlines). Its parent is the Part; it reads the
    // Part's states and colours. Created only while this style is in use.
    Q_PROPERTY(QQmlComponent *painter READ painter WRITE setPainter NOTIFY changed)
    Q_PROPERTY(QuiltPartState *rest READ rest CONSTANT)
    Q_PROPERTY(QuiltPartState *flat READ flat CONSTANT)                    // no fill: read-only, a flat button
    Q_PROPERTY(QuiltPartState *hovered READ hovered CONSTANT)
    Q_PROPERTY(QuiltPartState *marked READ marked CONSTANT)                // a mark of its own: today in a calendar
    Q_PROPERTY(QuiltPartState *checked READ checked CONSTANT)              // on, selected, current
    Q_PROPERTY(QuiltPartState *checkedHovered READ checkedHovered CONSTANT)
    Q_PROPERTY(QuiltPartState *focused READ focused CONSTANT)              // has keyboard focus
    Q_PROPERTY(QuiltPartState *driven READ driven CONSTANT)                // the value is computed elsewhere
    Q_PROPERTY(QuiltPartState *pressed READ pressed CONSTANT)
    Q_PROPERTY(QuiltPartState *checkedPressed READ checkedPressed CONSTANT)
    Q_PROPERTY(QuiltPartState *invalid READ invalid CONSTANT)              // the value can't be used
    Q_PROPERTY(QuiltPartState *danger READ danger CONSTANT)                // a destructive action, hovered or pressed
    Q_PROPERTY(QuiltPartState *disabled READ disabled CONSTANT)

public:
    enum Flag {
        Hovered = 0x1, Pressed = 0x2, Checked = 0x4, Focused = 0x8, Invalid = 0x10, Driven = 0x20,
        Danger = 0x40, Flat = 0x80, Marked = 0x100, Disabled = 0x200
    };

    explicit QuiltPartStyle(QObject *parent = nullptr);

    QString name() const { return m_name; }
    void setName(const QString &name);
    QuiltPartStyle *base() const { return m_base; }
    void setBase(QuiltPartStyle *base);
    qreal radius() const;
    void setRadius(qreal r);
    qreal inset() const;
    void setInset(qreal i);
    int edge() const;
    void setEdge(int e);
    qreal edgeWidth() const;
    void setEdgeWidth(qreal w);
    QQmlComponent *painter() const;
    void setPainter(QQmlComponent *painter);

    QuiltPartState *rest() const { return m_states[0]; }
    QuiltPartState *flat() const { return m_states[1]; }
    QuiltPartState *hovered() const { return m_states[2]; }
    QuiltPartState *marked() const { return m_states[3]; }
    QuiltPartState *checked() const { return m_states[4]; }
    QuiltPartState *checkedHovered() const { return m_states[5]; }
    QuiltPartState *focused() const { return m_states[6]; }
    QuiltPartState *driven() const { return m_states[7]; }
    QuiltPartState *pressed() const { return m_states[8]; }
    QuiltPartState *checkedPressed() const { return m_states[9]; }
    QuiltPartState *invalid() const { return m_states[10]; }
    QuiltPartState *danger() const { return m_states[11]; }
    QuiltPartState *disabled() const { return m_states[12]; }

    // The look for a combination of Flags.
    QuiltPartState::Resolved resolve(int flags) const;

signals:
    void changed();
    void nameChanged();

private:
    static constexpr int StateCount = 13;
    static bool matches(int state, int flags);
    void collect(QList<const QuiltPartStyle *> &chain) const;

    QString m_name;
    QPointer<QuiltPartStyle> m_base;
    qreal m_radius = -1;
    qreal m_inset = -1;         // -1: the base's, or 0
    int m_edge = -1;
    qreal m_edgeWidth = -1;
    QPointer<QQmlComponent> m_painter;
    QuiltPartState *m_states[StateCount];
};

// Look: a theme's materials and part styles for one mode. A ThemeSpec's
// `look` is a Component holding a Look; Quilt creates it once for each mode
// (and for each set of scoped overrides) with `palette` set, so one Look
// file serves light and dark alike:
//
//     Look {
//         id: look
//         Material { id: raised; fill: look.palette.surface; raiseA { ... } }
//         button: PartStyle { rest.material: raised }
//         field: PartStyle { rest { material: raised; elevation: -1 } }
//     }
//
// A part whose style is left null falls back to a related part's (a primary
// button to a button, a tooltip to a popup, ...; see Part), or draws nothing.
//
// An application adds kinds of its own as named styles inside the Look. A
// Part asks for one by `name`, and keeps its `kind` for themes without it:
//
//     Look {
//         id: look
//         primaryButton: PartStyle { ... }
//         PartStyle {
//             name: "playButton"
//             base: look.primaryButton
//             radius: 999
//             hovered.scale: 1.06
//         }
//     }
//
//     Part { kind: Part.PrimaryButton; name: "playButton" }
//
// Its named text styles sit beside them (see TextStyle), for a Label's
// `textStyle`:
//
//     TextStyle { name: "heading"; size: 19; weight: Font.DemiBold }
class QuiltLook : public QObject
{
    Q_OBJECT
    QML_NAMED_ELEMENT(Look)
    Q_PROPERTY(QuiltPalette *palette READ palette WRITE setPalette NOTIFY paletteChanged)
    // The spec's own palette object, for a theme's extra roles (a Colors
    // subclass); `palette` holds the shared roles, with overrides applied.
    Q_PROPERTY(QuiltPalette *tokens READ tokens WRITE setTokens NOTIFY paletteChanged)
    Q_PROPERTY(QuiltMetrics *metrics READ metrics WRITE setMetrics NOTIFY paletteChanged)
    Q_PROPERTY(QuiltTypography *type READ type WRITE setType NOTIFY paletteChanged)
    Q_PROPERTY(bool dark READ dark WRITE setDark NOTIFY paletteChanged)
    Q_PROPERTY(QQmlListProperty<QObject> data READ data CONSTANT)
    Q_CLASSINFO("DefaultProperty", "data")
    // Every text style, by name: the standard ones (body, secondary,
    // caption, title) and those declared inside the Look, which replace a
    // standard one of the same name. A binding that reads
    // `look.textStyles[name]` follows styles that are added or renamed.
    Q_PROPERTY(QObject *textStyles READ textStyleMap CONSTANT)

    // Window and docking chrome
    Q_PROPERTY(QuiltPartStyle *canvas MEMBER m_canvas NOTIFY changed)               // behind everything in a window
    Q_PROPERTY(QuiltPartStyle *panel MEMBER m_panel NOTIFY changed)                 // a docked panel, tab strip included
    Q_PROPERTY(QuiltPartStyle *panelDivider MEMBER m_panelDivider NOTIFY changed)   // the line between panels that touch (gap 0)
    Q_PROPERTY(QuiltPartStyle *tabStrip MEMBER m_tabStrip NOTIFY changed)           // a panel's tab strip, over the panel
    Q_PROPERTY(QuiltPartStyle *tab MEMBER m_tab NOTIFY changed)                     // one tab; checked: current, focused: its panel is active
    Q_PROPERTY(QuiltPartStyle *titleBar MEMBER m_titleBar NOTIFY changed)           // a frameless window's title bar
    Q_PROPERTY(QuiltPartStyle *splitHandle MEMBER m_splitHandle NOTIFY changed)     // a split line, hovered or dragged
    Q_PROPERTY(QuiltPartStyle *dropIndicator MEMBER m_dropIndicator NOTIFY changed) // where a dragged tab will land
    Q_PROPERTY(QuiltPartStyle *overlay MEMBER m_overlay NOTIFY changed)             // over a whole window (never takes input)
    // Popups
    Q_PROPERTY(QuiltPartStyle *popup MEMBER m_popup NOTIFY changed)                 // menus, dropdown lists, pickers
    Q_PROPERTY(QuiltPartStyle *toolTip MEMBER m_toolTip NOTIFY changed)
    Q_PROPERTY(QuiltPartStyle *item MEMBER m_item NOTIFY changed)                   // a row in a menu or list; a day in a calendar
    // Controls
    Q_PROPERTY(QuiltPartStyle *field MEMBER m_field NOTIFY changed)                 // number, text, dropdown, date and colour fields
    Q_PROPERTY(QuiltPartStyle *fieldLevel MEMBER m_fieldLevel NOTIFY changed)       // the level of a ranged number field
    Q_PROPERTY(QuiltPartStyle *button MEMBER m_button NOTIFY changed)
    Q_PROPERTY(QuiltPartStyle *primaryButton MEMBER m_primaryButton NOTIFY changed) // the one main action of a view
    Q_PROPERTY(QuiltPartStyle *toolButton MEMBER m_toolButton NOTIFY changed)       // borderless: icons, menu titles, window buttons
    Q_PROPERTY(QuiltPartStyle *stepButton MEMBER m_stepButton NOTIFY changed)       // the − and + inside a number field
    Q_PROPERTY(QuiltPartStyle *segmentTrack MEMBER m_segmentTrack NOTIFY changed)   // the groove of a segmented button
    Q_PROPERTY(QuiltPartStyle *segment MEMBER m_segment NOTIFY changed)             // a segment; checked: the selected one
    Q_PROPERTY(QuiltPartStyle *checkBox MEMBER m_checkBox NOTIFY changed)           // a checkbox's box; checked: ticked
    Q_PROPERTY(QuiltPartStyle *checkMark MEMBER m_checkMark NOTIFY changed)         // the tick (its ink)
    Q_PROPERTY(QuiltPartStyle *switchTrack MEMBER m_switchTrack NOTIFY changed)     // checked: on
    Q_PROPERTY(QuiltPartStyle *switchThumb MEMBER m_switchThumb NOTIFY changed)
    Q_PROPERTY(QuiltPartStyle *sliderTrack MEMBER m_sliderTrack NOTIFY changed)
    Q_PROPERTY(QuiltPartStyle *sliderFill MEMBER m_sliderFill NOTIFY changed)
    Q_PROPERTY(QuiltPartStyle *sliderThumb MEMBER m_sliderThumb NOTIFY changed)
    Q_PROPERTY(QuiltPartStyle *progressTrack MEMBER m_progressTrack NOTIFY changed)
    Q_PROPERTY(QuiltPartStyle *progressFill MEMBER m_progressFill NOTIFY changed)
    Q_PROPERTY(QuiltPartStyle *scrollThumb MEMBER m_scrollThumb NOTIFY changed)
    Q_PROPERTY(QuiltPartStyle *dialGroove MEMBER m_dialGroove NOTIFY changed)       // a knob's ring
    Q_PROPERTY(QuiltPartStyle *dialFace MEMBER m_dialFace NOTIFY changed)           // the disc inside it
    Q_PROPERTY(QuiltPartStyle *dialValue MEMBER m_dialValue NOTIFY changed)         // the value arc and pointer (ink, fill)
    Q_PROPERTY(QuiltPartStyle *spinner MEMBER m_spinner NOTIFY changed)             // a busy indicator (its ink)
    Q_PROPERTY(QuiltPartStyle *focusRing MEMBER m_focusRing NOTIFY changed)         // around a focused control; invalid: an error
    Q_PROPERTY(QuiltPartStyle *rule MEMBER m_rule NOTIFY changed)                   // separators and dividers
    Q_PROPERTY(QuiltPartStyle *section MEMBER m_section NOTIFY changed)             // an inspector section's header

public:
    explicit QuiltLook(QObject *parent = nullptr);

    QuiltPalette *palette() const { return m_palette; }
    void setPalette(QuiltPalette *p);
    QuiltPalette *tokens() const { return m_tokens ? m_tokens.data() : m_palette.data(); }
    void setTokens(QuiltPalette *p);
    QuiltMetrics *metrics() const { return m_metrics; }
    void setMetrics(QuiltMetrics *m);
    QuiltTypography *type() const { return m_type; }
    void setType(QuiltTypography *t);
    bool dark() const { return m_dark; }
    void setDark(bool dark);
    QQmlListProperty<QObject> data();

    // The style for a Part kind (QuiltPart::Kind), fallbacks applied; may be null.
    QuiltPartStyle *style(int kind) const;
    // The custom kind declared inside this Look under `name`; null if none.
    // With two of one name, the first.
    QuiltPartStyle *named(const QString &name) const;
    // The text style of that name: declared here (the first, with two of
    // one name), or standard; null if neither.
    QuiltTextStyle *textStyle(const QString &name) const;
    QObject *textStyleMap() const;

    // `c` with its opacity replaced by `a`; `a` blended towards `b` by t.
    Q_INVOKABLE QColor alpha(const QColor &c, qreal a) const { return QuiltPalette::alpha(c, a); }
    Q_INVOKABLE QColor mix(const QColor &a, const QColor &b, qreal t) const;

signals:
    void paletteChanged();
    void changed();

private:
    QuiltPartStyle *own(int kind) const;
    // Brings `textStyles` up to date with the styles declared and their names.
    void updateTextStyles();
    // The `data` list's functions: a named style that is added or renamed
    // changes which style a Part (or Label) with that name draws with.
    static void appendData(QQmlListProperty<QObject> *list, QObject *object);
    static qsizetype dataCount(QQmlListProperty<QObject> *list);
    static QObject *dataAt(QQmlListProperty<QObject> *list, qsizetype index);
    static void clearData(QQmlListProperty<QObject> *list);

    QPointer<QuiltPalette> m_palette, m_tokens;
    QPointer<QuiltMetrics> m_metrics;
    QPointer<QuiltTypography> m_type;
    bool m_dark = false;
    QList<QObject *> m_data;
    QList<QuiltTextStyle *> m_standardStyles;
    QQmlPropertyMap *m_textStyles;

    QuiltPartStyle *m_canvas = nullptr, *m_panel = nullptr, *m_panelDivider = nullptr, *m_tabStrip = nullptr, *m_tab = nullptr;
    QuiltPartStyle *m_titleBar = nullptr, *m_splitHandle = nullptr, *m_dropIndicator = nullptr, *m_overlay = nullptr;
    QuiltPartStyle *m_popup = nullptr, *m_toolTip = nullptr, *m_item = nullptr;
    QuiltPartStyle *m_field = nullptr, *m_fieldLevel = nullptr, *m_button = nullptr, *m_primaryButton = nullptr;
    QuiltPartStyle *m_toolButton = nullptr, *m_stepButton = nullptr, *m_segmentTrack = nullptr, *m_segment = nullptr;
    QuiltPartStyle *m_checkBox = nullptr, *m_checkMark = nullptr, *m_switchTrack = nullptr, *m_switchThumb = nullptr;
    QuiltPartStyle *m_sliderTrack = nullptr, *m_sliderFill = nullptr, *m_sliderThumb = nullptr;
    QuiltPartStyle *m_progressTrack = nullptr, *m_progressFill = nullptr, *m_scrollThumb = nullptr;
    QuiltPartStyle *m_dialGroove = nullptr, *m_dialFace = nullptr, *m_dialValue = nullptr;
    QuiltPartStyle *m_spinner = nullptr, *m_focusRing = nullptr, *m_rule = nullptr, *m_section = nullptr;
};
