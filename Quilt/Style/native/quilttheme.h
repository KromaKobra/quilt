#pragma once

#include "quiltpartstyle.h"
#include "quilttokens.h"

#include <QHash>
#include <QObject>
#include <QPointer>
#include <QQmlComponent>
#include <QQmlParserStatus>
#include <QUrl>
#include <QtQml/qqmlregistration.h>
#include <QtQuickControls2/qquickattachedpropertypropagator.h>

#include <functional>

class QQmlEngine;
class QJSEngine;

// ThemeSpec: one theme, as data. A palette for each mode it supports, its
// type, metrics and motion, and its Look: the materials and part styles,
// written once for both modes.
//
//     ThemeSpec {
//         name: "Soft"
//         light: Colors { surface: "#e6e8ef"; text: "#2f3445"; accent: "#ff5f2e" }
//         dark: Colors { dark: true; surface: "#2a2d35"; text: "#e4e6ee"; accent: "#ff7a45" }
//         type { fontSize: 13 }
//         metrics { gap: 20; radius: 28 }
//         motion { springFrequency: 5; springDamping: 0.45 }
//         look: Component { SoftLook { } }
//     }
//
// A spec without a look draws nothing: every part is unstyled. Apply one
// with `Theme.spec = mySpec`.
class QuiltThemeSpec : public QObject, public QQmlParserStatus
{
    Q_OBJECT
    Q_INTERFACES(QQmlParserStatus)
    QML_NAMED_ELEMENT(ThemeSpec)
    // About the theme (shown in theme pickers; not used for drawing)
    Q_PROPERTY(QString name MEMBER m_name NOTIFY aboutChanged)
    Q_PROPERTY(QString description MEMBER m_description NOTIFY aboutChanged)
    Q_PROPERTY(QString question MEMBER m_question NOTIFY aboutChanged)          // the UX question the theme is there to answer
    Q_PROPERTY(QString credits MEMBER m_credits NOTIFY aboutChanged)
    Q_PROPERTY(QList<QUrl> fonts READ fonts WRITE setFonts NOTIFY aboutChanged) // font files loaded with the theme
    Q_PROPERTY(QVariantMap contrastTargets MEMBER m_contrastTargets NOTIFY aboutChanged)  // deliberate exceptions to the contrast checks
    // Which modes there are: from the palettes given.
    Q_PROPERTY(Modes modes READ modes NOTIFY lookChanged)
    Q_PROPERTY(QuiltPalette *light READ light WRITE setLight NOTIFY lookChanged)
    Q_PROPERTY(QuiltPalette *dark READ dark WRITE setDark NOTIFY lookChanged)
    Q_PROPERTY(QQmlComponent *look READ look WRITE setLook NOTIFY lookChanged)
    Q_PROPERTY(QuiltTypography *type READ type CONSTANT)
    Q_PROPERTY(QuiltMetrics *metrics READ metrics CONSTANT)
    Q_PROPERTY(QuiltMotion *motion READ motion CONSTANT)

public:
    enum Modes { Both, DarkOnly, LightOnly };
    Q_ENUM(Modes)
    // The text cursor's shape (Motion.caretStyle).
    enum Caret { Line, Bar, Block, Underline };
    Q_ENUM(Caret)
    // Which pointer movement turns a Knob (Motion.knobDrag).
    enum KnobDrag { Vertical, Either, Rotary };
    Q_ENUM(KnobDrag)

    explicit QuiltThemeSpec(QObject *parent = nullptr);

    QList<QUrl> fonts() const { return m_fonts; }
    void setFonts(const QList<QUrl> &fonts);
    Modes modes() const;
    QuiltPalette *light() const { return m_light; }
    void setLight(QuiltPalette *p);
    QuiltPalette *dark() const { return m_dark; }
    void setDark(QuiltPalette *p);
    QQmlComponent *look() const { return m_look; }
    void setLook(QQmlComponent *c);
    QuiltTypography *type() const { return m_type; }
    QuiltMetrics *metrics() const { return m_metrics; }
    QuiltMotion *motion() const { return m_motion; }

    // The palette for a mode, and whether that mode is the one drawn.
    QuiltPalette *palette(bool dark) const;
    bool effectiveDark(bool wanted) const;

    void classBegin() override { }
    void componentComplete() override;

signals:
    void aboutChanged();
    void lookChanged();

private:
    void loadFonts();

    QString m_name, m_description, m_question, m_credits;
    QList<QUrl> m_fonts;
    QVariantMap m_contrastTargets;
    QPointer<QuiltPalette> m_light, m_dark;
    QPointer<QQmlComponent> m_look;
    QuiltTypography *m_type;
    QuiltMetrics *m_metrics;
    QuiltMotion *m_motion;
    bool m_complete = false;
};

// ThemeInstance: a ThemeSpec made concrete for one mode (and one set of
// overrides): its palette, type, metrics, motion and Look. What controls
// read; they get it from ThemeScope.instance:
//
//     readonly property ThemeInstance theme: ThemeScope.instance
//     color: control.theme.palette.text
//
// Instances are cached and shared, and never change: a new mode or theme is
// a new instance, so one notification restyles a control.
class QuiltThemeInstance : public QObject
{
    Q_OBJECT
    QML_NAMED_ELEMENT(ThemeInstance)
    QML_UNCREATABLE("Read ThemeScope.instance or Theme.instance")
    Q_PROPERTY(QuiltThemeSpec *spec READ spec CONSTANT)
    Q_PROPERTY(bool dark READ dark CONSTANT)
    Q_PROPERTY(QVariantMap overrides READ overrides CONSTANT)
    Q_PROPERTY(QuiltPalette *palette READ palette CONSTANT)
    Q_PROPERTY(QuiltPalette *tokens READ tokens CONSTANT)
    Q_PROPERTY(QuiltTypography *type READ type CONSTANT)
    Q_PROPERTY(QuiltMetrics *metrics READ metrics CONSTANT)
    Q_PROPERTY(QuiltMotion *motion READ motion CONSTANT)
    Q_PROPERTY(QuiltLook *look READ look CONSTANT)

public:
    QuiltThemeInstance(QuiltThemeSpec *spec, QuiltThemeSpec *feel, bool dark, const QVariantMap &overrides,
                       QObject *parent);

    QuiltThemeSpec *spec() const { return m_spec; }
    bool dark() const { return m_dark; }
    QVariantMap overrides() const { return m_overrides; }
    QuiltPalette *palette() const { return m_palette; }
    QuiltPalette *tokens() const { return m_tokens; }
    QuiltTypography *type() const { return m_type; }
    QuiltMetrics *metrics() const { return m_metrics; }
    QuiltMotion *motion() const { return m_motion; }
    QuiltLook *look() const { return m_look; }
    // Whether it was made from this spec, as the theme or as its feel.
    bool builtFrom(const QObject *spec) const { return spec && (m_specId == spec || m_feelId == spec); }

    Q_INVOKABLE QColor alpha(const QColor &c, qreal a) const { return QuiltPalette::alpha(c, a); }
    Q_INVOKABLE QColor mix(const QColor &a, const QColor &b, qreal t) const;

private:
    QPointer<QuiltThemeSpec> m_spec;
    const QObject *m_specId, *m_feelId;    // identities only, never followed: the specs may be gone
    bool m_dark;
    QVariantMap m_overrides;
    QPointer<QuiltPalette> m_palette, m_tokens;
    QPointer<QuiltTypography> m_type;
    QPointer<QuiltMetrics> m_metrics;
    QPointer<QuiltMotion> m_motion;
    QuiltLook *m_look = nullptr;
};

// Theme: the application's theme, and the preferences that hold under any.
//
//     Theme.spec = soft            // the theme (default: none, so nothing is styled)
//     Theme.dark = false           // the mode, where the theme has both
//     Theme.overrides = ({ accent: "#ff8a3d" })   // palette roles of your own
//
// Theme.instance (and its shortcuts Theme.palette, Theme.metrics, ...) is
// the result, for code outside any ThemeScope. ThemeScope themes a part of
// the item tree differently.
//
// Quilt has no theme of its own: an application links and imports the one
// it uses (Quilt.Themes.Soft, say) or writes its own, and sets Theme.spec.
class QuiltTheme : public QObject
{
    Q_OBJECT
    QML_NAMED_ELEMENT(Theme)
    QML_SINGLETON
    Q_PROPERTY(QuiltThemeSpec *spec READ spec WRITE setSpec NOTIFY specChanged)
    // Motion and metrics from another spec than the look (null: the look's own).
    Q_PROPERTY(QuiltThemeSpec *feel READ feel WRITE setFeel NOTIFY feelChanged)
    // The preferred mode; a one-mode theme draws its own whatever this says.
    Q_PROPERTY(bool dark READ dark WRITE setDark NOTIFY darkChanged)
    Q_PROPERTY(QVariantMap overrides READ overrides WRITE setOverrides NOTIFY overridesChanged)
    Q_PROPERTY(bool reduceMotion READ reduceMotion WRITE setReduceMotion NOTIFY reduceMotionChanged)
    Q_PROPERTY(bool reduceTransparency MEMBER m_reduceTransparency NOTIFY reduceTransparencyChanged)

    Q_PROPERTY(QuiltThemeInstance *instance READ instance NOTIFY instanceChanged)
    Q_PROPERTY(QuiltPalette *palette READ palette NOTIFY instanceChanged)
    Q_PROPERTY(QuiltTypography *type READ type NOTIFY instanceChanged)
    Q_PROPERTY(QuiltMetrics *metrics READ metrics NOTIFY instanceChanged)
    Q_PROPERTY(QuiltMotion *motion READ motion NOTIFY instanceChanged)
    Q_PROPERTY(QuiltLook *look READ look NOTIFY instanceChanged)

    // How every control behaves, under any theme.
    Q_PROPERTY(qreal dragThreshold MEMBER m_dragThreshold NOTIFY behaviourChanged)   // pixels before a press becomes a drag
    Q_PROPERTY(qreal coarseFactor MEMBER m_coarseFactor NOTIFY behaviourChanged)     // Shift
    Q_PROPERTY(qreal fineFactor MEMBER m_fineFactor NOTIFY behaviourChanged)         // Ctrl
    Q_PROPERTY(int toolTipDelay MEMBER m_toolTipDelay NOTIFY behaviourChanged)       // ms the pointer rests before a tooltip
    Q_PROPERTY(int popupType MEMBER m_popupType NOTIFY behaviourChanged)             // Popup.Item; Popup.Window lets popups leave the window
    Q_PROPERTY(double _toolTipSeen MEMBER m_toolTipSeen NOTIFY toolTipSeenChanged)   // internal: when a tooltip last showed

public:
    explicit QuiltTheme(QQmlEngine *engine, QObject *parent = nullptr);
    ~QuiltTheme() override;
    static QuiltTheme *create(QQmlEngine *engine, QJSEngine *);
    static QuiltTheme *current() { return s_current; }

    QuiltThemeSpec *spec() const { return m_spec; }
    void setSpec(QuiltThemeSpec *spec);
    QuiltThemeSpec *feel() const { return m_feel; }
    void setFeel(QuiltThemeSpec *feel);
    bool dark() const { return m_dark; }
    void setDark(bool dark);
    QVariantMap overrides() const { return m_overrides; }
    void setOverrides(const QVariantMap &o);
    bool reduceMotion() const { return m_reduceMotion; }
    void setReduceMotion(bool r);

    QuiltThemeInstance *instance();
    QuiltPalette *palette() { return instance()->palette(); }
    QuiltTypography *type() { return instance()->type(); }
    QuiltMetrics *metrics() { return instance()->metrics(); }
    QuiltMotion *motion() { return instance()->motion(); }
    QuiltLook *look() { return instance()->look(); }

    // The instance for a spec, mode and overrides: cached.
    QuiltThemeInstance *resolve(QuiltThemeSpec *spec, bool dark, const QVariantMap &overrides);

    Q_INVOKABLE QColor alpha(const QColor &c, qreal a) const { return QuiltPalette::alpha(c, a); }
    Q_INVOKABLE QColor mix(const QColor &a, const QColor &b, qreal t) const;
    // The speed multiplier for a drag, key or wheel step with these modifiers.
    Q_INVOKABLE qreal stepFactor(int modifiers) const;

    static bool motionReduced() { return s_current && s_current->m_reduceMotion; }
    static void onReduceMotionChanged(QObject *receiver, std::function<void()> f);

signals:
    void specChanged();
    void feelChanged();
    void darkChanged();
    void overridesChanged();
    void reduceMotionChanged();
    void reduceTransparencyChanged();
    void instanceChanged();
    void behaviourChanged();
    void toolTipSeenChanged();
    // Instances were dropped: every scope resolves again.
    void invalidated();

private:
    void invalidate();
    // Drops the instances made from a spec that is going away.
    void drop(const QObject *spec);
    // A spec that built instances is gone: drop them. Instances are cached
    // by the spec's address, and a new spec made at the same address must
    // not be handed them.
    void forget(QObject *spec);
    void updateInstance();
    // Warns once, after start-up, when parts are drawn with no theme.
    void checkThemed();

    static QuiltTheme *s_current;
    bool m_unthemedChecked = false;
    QPointer<QuiltThemeSpec> m_spec, m_feel;
    QMetaObject::Connection m_specGone;
    bool m_dark = true;
    QVariantMap m_overrides;
    bool m_reduceMotion = false;
    bool m_reduceTransparency = false;
    QHash<QString, QuiltThemeInstance *> m_cache;
    QPointer<QuiltThemeInstance> m_instance;
    qreal m_dragThreshold = 3;
    qreal m_coarseFactor = 10;
    qreal m_fineFactor = 0.1;
    int m_toolTipDelay = 600;
    int m_popupType = 0;
    double m_toolTipSeen = 0;
};

// ThemeScope: themes part of the item tree differently. Attached to any
// item (or popup, or window), it applies to that item and everything inside
// it, popups included:
//
//     DockPanel { ThemeScope.dark: true }                        // one dark panel
//     Card { ThemeScope.overrides: ({ accent: "#2fb67c" }) }     // its own accent
//     Item { ThemeScope.spec: soft }                             // another theme
//
// A null spec and an empty overrides map take the enclosing scope's.
//
// Controls read ThemeScope.instance, the result, once, at their root.
class QuiltThemeScope : public QQuickAttachedPropertyPropagator
{
    Q_OBJECT
    QML_NAMED_ELEMENT(ThemeScope)
    QML_UNCREATABLE("ThemeScope is an attached property: ThemeScope.dark: true")
    QML_ATTACHED(QuiltThemeScope)
    Q_PROPERTY(QuiltThemeSpec *spec READ spec WRITE setSpec RESET resetSpec NOTIFY specChanged)
    Q_PROPERTY(bool dark READ dark WRITE setDark RESET resetDark NOTIFY darkChanged)
    // Palette roles to replace here; merged over those of enclosing scopes.
    Q_PROPERTY(QVariantMap overrides READ overrides WRITE setOverrides RESET resetOverrides NOTIFY overridesChanged)
    Q_PROPERTY(QuiltThemeInstance *instance READ instance NOTIFY instanceChanged)

public:
    explicit QuiltThemeScope(QObject *parent = nullptr);
    ~QuiltThemeScope() override;
    static QuiltThemeScope *qmlAttachedProperties(QObject *object) { return new QuiltThemeScope(object); }

    QuiltThemeSpec *spec() const { return m_spec; }
    void setSpec(QuiltThemeSpec *spec);
    void resetSpec();
    bool dark() const { return m_dark; }
    void setDark(bool dark);
    void resetDark();
    QVariantMap overrides() const { return m_overrides; }
    void setOverrides(const QVariantMap &o);
    void resetOverrides();
    QuiltThemeInstance *instance();

    // Every scope with no enclosing scope; they follow Theme.
    static void refreshRoots();
    // Whether any of them draws with no theme.
    static bool anyUnthemedRoot();

signals:
    void specChanged();
    void darkChanged();
    void overridesChanged();
    void instanceChanged();

private slots:
    void refreshPopupParent();

protected:
    void attachedParentChange(QQuickAttachedPropertyPropagator *newParent,
                              QQuickAttachedPropertyPropagator *oldParent) override;

private:
    QuiltThemeScope *parentScope() const;
    // Takes what isn't set here from the enclosing scope (or Theme), and
    // passes the result on to the scopes inside.
    void refresh();
    // A popup's enclosing scope: the item it belongs to (Qt's propagation
    // would take its window's).
    void findPopupParent();
    void setRoot(bool root);

    QPointer<QuiltThemeSpec> m_spec;
    bool m_dark = true;
    QVariantMap m_overrides;        // the merged result
    QVariantMap m_ownOverrides;
    bool m_hasSpec = false, m_hasDark = false, m_hasOverrides = false;
    QPointer<QuiltThemeInstance> m_instance;
    bool m_root = false;
    QObject *m_popup = nullptr;
    QPointer<QuiltThemeScope> m_popupParent;
    QMetaObject::Connection m_popupParentConnection;
};
