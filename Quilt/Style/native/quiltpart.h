#pragma once

#include "quiltbox.h"
#include "quiltpartstyle.h"
#include "quilttheme.h"

#include <QPointer>
#include <QtQml/qqmlregistration.h>

class QuiltSpring;
class QSequentialAnimationGroup;

// Part: one themed surface of the interface. A control says which kind of
// part it is and what state it is in; the theme decides how that looks:
//
//     background: Part {
//         kind: Part.Button
//         theme: control.theme
//         hovered: control.hovered
//         pressed: control.down
//         focused: control.visualFocus
//         focusRing: true
//     }
//
// The part draws itself as a Box in the material its PartStyle gives for the
// current state, and moves between states on the theme's spring (Motion:
// springFrequency, springDamping). `ink` is the colour for text and glyphs
// on it. A style's painter, if it has one, is created inside the part.
//
// Every docked panel, popup and control in Quilt draws through Parts, so a
// theme's Look restyles the whole interface.
//
// An application's own components can have kinds of their own: give the
// Part a `name`, and the Look a PartStyle of that name (see Look). `kind`
// still says what the part is: where the theme has no style of that name it
// draws as that kind, and it gives the default radius and height.
//
//     Part { kind: Part.PrimaryButton; name: "playButton"; pressed: mouse.pressed }
class QuiltPart : public QuiltBox
{
    Q_OBJECT
    QML_NAMED_ELEMENT(Part)
    Q_PROPERTY(Kind kind READ kind WRITE setKind NOTIFY kindChanged)
    // A custom kind: the name of a PartStyle in the theme's Look. Empty: the
    // style for `kind`, as without a name.
    Q_PROPERTY(QString name READ name WRITE setName NOTIFY nameChanged)
    // Which theme to draw in. Unset: the ThemeScope the part sits in.
    Q_PROPERTY(QuiltThemeInstance *theme READ theme WRITE setTheme RESET resetTheme NOTIFY themeChanged)
    Q_PROPERTY(bool hovered READ hovered WRITE setHovered NOTIFY stateChanged)
    Q_PROPERTY(bool pressed READ pressed WRITE setPressed NOTIFY stateChanged)
    Q_PROPERTY(bool checked READ checked WRITE setChecked NOTIFY stateChanged)     // on, selected, current
    Q_PROPERTY(bool focused READ focused WRITE setFocused NOTIFY stateChanged)     // has keyboard focus
    Q_PROPERTY(bool invalid READ invalid WRITE setInvalid NOTIFY stateChanged)     // the value can't be used
    Q_PROPERTY(bool driven READ driven WRITE setDriven NOTIFY stateChanged)        // the value is computed elsewhere
    Q_PROPERTY(bool danger READ danger WRITE setDanger NOTIFY stateChanged)        // a destructive action
    Q_PROPERTY(bool flat READ flat WRITE setFlat NOTIFY stateChanged)              // no fill: read-only, a flat button
    Q_PROPERTY(bool marked READ marked WRITE setMarked NOTIFY stateChanged)        // today in a calendar
    // Whether the part draws its face. A part that doesn't still resolves
    // its style: its ink and fill colour what the control draws itself.
    Q_PROPERTY(bool showFace READ showFace WRITE setShowFace NOTIFY showFaceChanged)
    // Ring the part (Part.FocusRing) while it is focused or invalid.
    Q_PROPERTY(bool focusRing READ focusRing WRITE setFocusRing NOTIFY focusRingChanged)
    // Further out than the theme puts rings (Metrics.focusOffset).
    Q_PROPERTY(qreal ringOffset READ ringOffset WRITE setRingOffset NOTIFY focusRingChanged)
    // For painters of ranged fields: how far along its range the value is.
    Q_PROPERTY(bool leveled MEMBER m_leveled NOTIFY levelChanged)
    Q_PROPERTY(qreal level MEMBER m_level NOTIFY levelChanged)
    Q_PROPERTY(bool levelActive MEMBER m_levelActive NOTIFY levelChanged)

    // What the style resolved to, for the part's contents and painter.
    Q_PROPERTY(QuiltPartStyle *style READ style NOTIFY lookChanged)
    // Whether the theme has a style of this `name`, so the part draws with
    // it rather than as its `kind`.
    Q_PROPERTY(bool named READ named NOTIFY lookChanged)
    Q_PROPERTY(QColor ink READ ink NOTIFY lookChanged)       // text and glyphs on the part
    Q_PROPERTY(QColor fill READ fill NOTIFY lookChanged)     // the face's colour
    Q_PROPERTY(qreal squish READ squish NOTIFY squishChanged)    // the face's scale now, spring included

public:
    // Every kind of part; the Look property of the same name styles it.
    enum Kind {
        Canvas, Panel, PanelDivider, TabStrip, Tab, TitleBar, SplitHandle, DropIndicator, Overlay,
        Popup, ToolTip, Item,
        Field, FieldLevel, Button, PrimaryButton, ToolButton, StepButton, SegmentTrack, Segment,
        CheckBox, CheckMark, SwitchTrack, SwitchThumb, SliderTrack, SliderFill, SliderThumb,
        ProgressTrack, ProgressFill, ScrollThumb, DialGroove, DialFace, DialValue,
        Spinner, FocusRing, Rule, Section
    };
    Q_ENUM(Kind)

    // The kind whose style a kind borrows when a Look leaves it unset; -1: none.
    static int fallback(int kind);

    explicit QuiltPart(QQuickItem *parent = nullptr);
    ~QuiltPart() override;

    Kind kind() const { return m_kind; }
    void setKind(Kind kind);
    QString name() const { return m_name; }
    void setName(const QString &name);
    QuiltThemeInstance *theme() const { return m_theme; }
    void setTheme(QuiltThemeInstance *theme);
    void resetTheme();
    bool hovered() const { return m_flags & QuiltPartStyle::Hovered; }
    void setHovered(bool b) { setFlag(QuiltPartStyle::Hovered, b); }
    bool pressed() const { return m_flags & QuiltPartStyle::Pressed; }
    void setPressed(bool b) { setFlag(QuiltPartStyle::Pressed, b); }
    bool checked() const { return m_flags & QuiltPartStyle::Checked; }
    void setChecked(bool b) { setFlag(QuiltPartStyle::Checked, b); }
    bool focused() const { return m_flags & QuiltPartStyle::Focused; }
    void setFocused(bool b) { setFlag(QuiltPartStyle::Focused, b); }
    bool invalid() const { return m_flags & QuiltPartStyle::Invalid; }
    void setInvalid(bool b) { setFlag(QuiltPartStyle::Invalid, b); }
    bool driven() const { return m_flags & QuiltPartStyle::Driven; }
    void setDriven(bool b) { setFlag(QuiltPartStyle::Driven, b); }
    bool danger() const { return m_flags & QuiltPartStyle::Danger; }
    void setDanger(bool b) { setFlag(QuiltPartStyle::Danger, b); }
    bool flat() const { return m_flags & QuiltPartStyle::Flat; }
    void setFlat(bool b) { setFlag(QuiltPartStyle::Flat, b); }
    bool marked() const { return m_flags & QuiltPartStyle::Marked; }
    void setMarked(bool b) { setFlag(QuiltPartStyle::Marked, b); }
    bool showFace() const { return m_showFace; }
    void setShowFace(bool b);
    bool focusRing() const { return m_focusRing; }
    void setFocusRing(bool b);
    qreal ringOffset() const { return m_ringOffset; }
    void setRingOffset(qreal o);

    QuiltPartStyle *style() const { return m_style; }
    bool named() const { return m_named; }
    QColor ink() const { return m_ink; }
    QColor fill() const { return m_fill; }
    qreal squish() const { return m_squish; }

    // A brief flash in the accent: Quilt corrected what the user entered.
    Q_INVOKABLE void flash();

    // For the spring.
    void stepSpring(qreal dt);

signals:
    void kindChanged();
    void nameChanged();
    void themeChanged();
    void stateChanged();
    void showFaceChanged();
    void focusRingChanged();
    void levelChanged();
    void lookChanged();
    void squishChanged();

protected:
    void componentComplete() override;
    void itemChange(ItemChange change, const ItemChangeData &value) override;
    void geometryChange(const QRectF &newGeometry, const QRectF &oldGeometry) override;

private:
    void setFlag(int flag, bool on);
    void connectTheme();
    // Resolves the style again. Only a change of state springs; a new theme
    // or style takes effect at once.
    void restyle(bool animate = false);
    void applyFace();
    void updatePainter();
    void updateRing();
    void layoutRing();
    qreal defaultRadius() const;
    // Where the style puts the face (inset, edge); empty: the whole part.
    QRectF faceRect() const;

    Kind m_kind = Field;
    QString m_name;
    QPointer<QuiltThemeInstance> m_theme;
    bool m_themeSet = false;
    QPointer<QuiltThemeScope> m_scope;
    QList<QMetaObject::Connection> m_themeConnections;
    QMetaObject::Connection m_styleConnection;
    int m_flags = 0;
    bool m_showFace = true;
    bool m_focusRing = false;
    qreal m_ringOffset = 0;
    bool m_leveled = false;
    qreal m_level = 0;
    bool m_levelActive = false;
    bool m_complete = false;

    QPointer<QuiltPartStyle> m_style;
    bool m_named = false;
    bool m_styleChanged = false;    // since lookChanged was last emitted
    QColor m_ink, m_fill;
    Override m_face;

    // Where the spring is taking elevation and scale, and where they are now.
    qreal m_targetElevation = 1, m_targetScale = 1;
    qreal m_elevationNow = 1, m_scaleNow = 1;
    qreal m_elevationVelocity = 0, m_scaleVelocity = 0;
    qreal m_squish = 1;
    QuiltSpring *m_spring = nullptr;

    QPointer<QQmlComponent> m_painterComponent;
    QPointer<QQuickItem> m_painter;
    QuiltPart *m_ring = nullptr;
    QuiltBox *m_flash = nullptr;
    QSequentialAnimationGroup *m_flashAnimation = nullptr;
};
