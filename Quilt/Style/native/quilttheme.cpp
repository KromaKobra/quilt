#include "quilttheme.h"

#include <QFontDatabase>
#include <QJsonDocument>
#include <QQmlContext>
#include <QQmlEngine>
#include <QQuickItem>
#include <QSet>
#include <QTimer>

// --- ThemeSpec ---------------------------------------------------------------

QuiltThemeSpec::QuiltThemeSpec(QObject *parent)
    : QObject(parent),
      m_type(new QuiltTypography(this)),
      m_metrics(new QuiltMetrics(this)),
      m_motion(new QuiltMotion(this))
{
}

void QuiltThemeSpec::setFonts(const QList<QUrl> &fonts)
{
    if (m_fonts == fonts)
        return;
    m_fonts = fonts;
    if (m_complete)
        loadFonts();
    emit aboutChanged();
}

QuiltThemeSpec::Modes QuiltThemeSpec::modes() const
{
    if (m_light && m_dark)
        return Both;
    return m_dark ? DarkOnly : LightOnly;
}

void QuiltThemeSpec::setLight(QuiltPalette *p)
{
    if (m_light == p)
        return;
    m_light = p;
    emit lookChanged();
}

void QuiltThemeSpec::setDark(QuiltPalette *p)
{
    if (m_dark == p)
        return;
    m_dark = p;
    emit lookChanged();
}

void QuiltThemeSpec::setLook(QQmlComponent *c)
{
    if (m_look == c)
        return;
    m_look = c;
    emit lookChanged();
}

bool QuiltThemeSpec::effectiveDark(bool wanted) const
{
    if (wanted)
        return m_dark || !m_light;
    return !m_light && m_dark;
}

QuiltPalette *QuiltThemeSpec::palette(bool dark) const
{
    return effectiveDark(dark) ? m_dark.data() : m_light.data();
}

void QuiltThemeSpec::componentComplete()
{
    m_complete = true;
    loadFonts();
}

void QuiltThemeSpec::loadFonts()
{
    for (const QUrl &url : std::as_const(m_fonts)) {
        const QString path = url.scheme() == QLatin1String("qrc") ? QLatin1Char(':') + url.path()
                           : url.isLocalFile() ? url.toLocalFile() : url.toString();
        if (QFontDatabase::addApplicationFont(path) < 0)
            qWarning("Quilt: theme \"%s\" can't load the font %s", qPrintable(m_name), qPrintable(path));
    }
}

// --- ThemeInstance -----------------------------------------------------------

QuiltThemeInstance::QuiltThemeInstance(QuiltThemeSpec *spec, QuiltThemeSpec *feel, bool dark,
                                       const QVariantMap &overrides, QObject *parent)
    : QObject(parent), m_spec(spec), m_specId(spec), m_feelId(feel),
      m_dark(spec ? spec->effectiveDark(dark) : dark), m_overrides(overrides)
{
    // No spec: no theme at all. Every value is a default and nothing is styled.
    const QString name = spec ? spec->property("name").toString() : QString();
    QuiltPalette *source = spec ? spec->palette(dark) : nullptr;
    if (!source) {
        if (spec)
            qWarning("Quilt: theme \"%s\" has no palette", qPrintable(name));
        source = new QuiltPalette(this);
    }
    m_tokens = source;
    if (overrides.isEmpty()) {
        m_palette = source;
    } else {
        // A palette of its own: the spec's, followed, with the overrides on top.
        auto *own = new QuiltPalette(this);
        auto apply = [own, source, overrides] {
            own->copyFrom(source);
            for (auto it = overrides.cbegin(); it != overrides.cend(); ++it) {
                if (!own->setProperty(it.key().toUtf8(), it.value()))
                    qWarning("Quilt: no palette role \"%s\" to override", qPrintable(it.key()));
            }
        };
        apply();
        connect(source, &QuiltPalette::changed, own, apply);
        m_palette = own;
    }
    QuiltThemeSpec *sizes = feel ? feel : spec;
    m_type = spec ? spec->type() : new QuiltTypography(this);
    m_metrics = sizes ? sizes->metrics() : new QuiltMetrics(this);
    m_motion = sizes ? sizes->motion() : new QuiltMotion(this);

    QQmlComponent *component = spec ? spec->look() : nullptr;
    if (spec && !component)
        qWarning("Quilt: theme \"%s\" has no look, so nothing is drawn", qPrintable(name));
    if (component) {
        if (component->isError())
            qWarning("Quilt: the look of theme \"%s\" failed to load: %s", qPrintable(name), qPrintable(component->errorString()));
        QVariantMap props {
            { QStringLiteral("palette"), QVariant::fromValue(m_palette.data()) },
            { QStringLiteral("tokens"), QVariant::fromValue(m_tokens.data()) },
            { QStringLiteral("metrics"), QVariant::fromValue(m_metrics.data()) },
            { QStringLiteral("type"), QVariant::fromValue(m_type.data()) },
            { QStringLiteral("dark"), m_dark },
        };
        QObject *object = component->createWithInitialProperties(props, component->creationContext());
        m_look = qobject_cast<QuiltLook *>(object);
        if (!m_look) {
            if (object) {
                qWarning("Quilt: the look of theme \"%s\" must be a Look", qPrintable(name));
                delete object;
            } else {
                qWarning("Quilt: the look of theme \"%s\" failed to load: %s", qPrintable(name), qPrintable(component->errorString()));
            }
        }
    }
    if (!m_look) {
        // Nothing styled, but the standard text styles still read the theme's type.
        m_look = new QuiltLook(this);
        m_look->setPalette(m_palette);
        m_look->setTokens(m_tokens);
        m_look->setMetrics(m_metrics);
        m_look->setType(m_type);
        m_look->setDark(m_dark);
    } else {
        m_look->setParent(this);
    }
    QQmlEngine::setObjectOwnership(m_look, QQmlEngine::CppOwnership);
}

QColor QuiltThemeInstance::mix(const QColor &a, const QColor &b, qreal t) const
{
    return m_look->mix(a, b, t);
}

// --- Theme ---------------------------------------------------------------------

QuiltTheme *QuiltTheme::s_current = nullptr;

QuiltTheme::QuiltTheme(QQmlEngine *, QObject *parent) : QObject(parent)
{
    s_current = this;
}

QuiltTheme::~QuiltTheme()
{
    if (s_current == this)
        s_current = nullptr;
}

QuiltTheme *QuiltTheme::create(QQmlEngine *engine, QJSEngine *)
{
    return new QuiltTheme(engine);
}

void QuiltTheme::setSpec(QuiltThemeSpec *spec)
{
    if (m_spec == spec)
        return;
    // Only the connections made for the current spec: the one that drops its
    // instances when it goes (see resolve) holds while any are cached.
    if (m_spec)
        disconnect(m_spec, &QuiltThemeSpec::lookChanged, this, &QuiltTheme::invalidate);
    disconnect(m_specGone);
    m_spec = spec;
    if (spec) {
        connect(spec, &QuiltThemeSpec::lookChanged, this, &QuiltTheme::invalidate);
        m_specGone = connect(spec, &QObject::destroyed, this, [this, spec] {
            emit specChanged();
            drop(spec);
        });
    }
    emit specChanged();
    updateInstance();
}

void QuiltTheme::setFeel(QuiltThemeSpec *feel)
{
    if (m_feel == feel)
        return;
    m_feel = feel;
    emit feelChanged();
    invalidate();
}

void QuiltTheme::setDark(bool dark)
{
    if (m_dark == dark)
        return;
    m_dark = dark;
    emit darkChanged();
    updateInstance();
}

void QuiltTheme::setOverrides(const QVariantMap &o)
{
    if (m_overrides == o)
        return;
    m_overrides = o;
    emit overridesChanged();
    updateInstance();
}

void QuiltTheme::setReduceMotion(bool r)
{
    if (m_reduceMotion == r)
        return;
    m_reduceMotion = r;
    emit reduceMotionChanged();
}

void QuiltTheme::onReduceMotionChanged(QObject *receiver, std::function<void()> f)
{
    if (s_current)
        connect(s_current, &QuiltTheme::reduceMotionChanged, receiver, f);
}

QuiltThemeInstance *QuiltTheme::instance()
{
    if (!m_instance)
        m_instance = resolve(spec(), m_dark, m_overrides);
    return m_instance;
}

QuiltThemeInstance *QuiltTheme::resolve(QuiltThemeSpec *spec, bool dark, const QVariantMap &overrides)
{
    if (!spec && !m_unthemedChecked) {
        // An application usually sets its theme once its window is complete,
        // after the controls first asked for one: look again once start-up
        // is over.
        m_unthemedChecked = true;
        QTimer::singleShot(0, this, &QuiltTheme::checkThemed);
    }
    const bool effective = spec ? spec->effectiveDark(dark) : dark;
    QString key = QString::number(quintptr(spec), 16) + QLatin1Char(effective ? 'd' : 'l')
                + QString::number(quintptr(m_feel.data()), 16);
    if (!overrides.isEmpty())
        key += QString::fromUtf8(QJsonDocument::fromVariant(overrides).toJson(QJsonDocument::Compact));
    if (QuiltThemeInstance *cached = m_cache.value(key))
        return cached;
    auto *instance = new QuiltThemeInstance(spec, m_feel, effective, overrides, this);
    QQmlEngine::setObjectOwnership(instance, QQmlEngine::CppOwnership);
    m_cache.insert(key, instance);
    for (QuiltThemeSpec *from : { spec, m_feel.data() })
        if (from)
            connect(from, &QObject::destroyed, this, &QuiltTheme::forget, Qt::UniqueConnection);
    return instance;
}

void QuiltTheme::updateInstance()
{
    QuiltThemeInstance *now = resolve(spec(), m_dark, m_overrides);
    if (now != m_instance) {
        m_instance = now;
        emit instanceChanged();
    }
    QuiltThemeScope::refreshRoots();
}

void QuiltTheme::checkThemed()
{
    if (!m_spec && QuiltThemeScope::anyUnthemedRoot())
        qWarning("Quilt: no theme is set, so nothing is styled. Link and import a theme module "
                 "(Quilt.Themes.Soft, say) or write a ThemeSpec, and set Theme.spec to it.");
}

void QuiltTheme::drop(const QObject *spec)
{
    // Only the instances made from it: the others (a ThemeScope's theme, say)
    // are still good, and rebuilding them now could be in a QML context that
    // is going away with it, as when the application quits.
    QList<QuiltThemeInstance *> old;
    for (auto it = m_cache.begin(); it != m_cache.end();) {
        if ((*it)->builtFrom(spec)) {
            old << *it;
            it = m_cache.erase(it);
        } else {
            ++it;
        }
    }
    if (old.contains(m_instance))
        m_instance = nullptr;
    updateInstance();
    emit invalidated();
    for (QuiltThemeInstance *i : std::as_const(old))
        i->deleteLater();
}

void QuiltTheme::forget(QObject *spec)
{
    for (const QuiltThemeInstance *i : std::as_const(m_cache)) {
        if (i->builtFrom(spec)) {
            drop(spec);
            return;
        }
    }
}

void QuiltTheme::invalidate()
{
    // Drop every instance: what they were built from changed. Scopes pick up
    // new ones before the old ones go.
    const QList<QuiltThemeInstance *> old = m_cache.values();
    m_cache.clear();
    m_instance = nullptr;
    updateInstance();
    emit invalidated();
    for (QuiltThemeInstance *i : old)
        i->deleteLater();
}

QColor QuiltTheme::mix(const QColor &a, const QColor &b, qreal t) const
{
    const QColor x = a.toRgb(), y = b.toRgb();
    return QColor::fromRgbF(float(x.redF() + (y.redF() - x.redF()) * t),
                            float(x.greenF() + (y.greenF() - x.greenF()) * t),
                            float(x.blueF() + (y.blueF() - x.blueF()) * t),
                            float(x.alphaF() + (y.alphaF() - x.alphaF()) * t));
}

qreal QuiltTheme::stepFactor(int modifiers) const
{
    if (modifiers & Qt::ShiftModifier)
        return m_coarseFactor;
    if (modifiers & Qt::ControlModifier)
        return m_fineFactor;
    return 1;
}

// --- ThemeScope ----------------------------------------------------------------

namespace {
QSet<QuiltThemeScope *> &roots()
{
    static QSet<QuiltThemeScope *> set;
    return set;
}

// The Theme of the engine `object` lives in, created if need be.
QuiltTheme *themeFor(QObject *object)
{
    if (QuiltTheme *t = QuiltTheme::current())
        return t;
    if (QQmlEngine *engine = qmlEngine(object))
        return engine->singletonInstance<QuiltTheme *>("Quilt.Style", "Theme");
    return nullptr;
}
} // namespace

QuiltThemeScope::QuiltThemeScope(QObject *parent) : QQuickAttachedPropertyPropagator(parent)
{
    themeFor(parent);
    if (parent && parent->inherits("QQuickPopup")) {
        m_popup = parent;
        // Find the popup's item again whenever it may have moved.
        connect(parent, SIGNAL(parentChanged()), this, SLOT(refreshPopupParent()));
        connect(parent, SIGNAL(aboutToShow()), this, SLOT(refreshPopupParent()));
    }
    initialize();
    if (m_popup)
        findPopupParent();
    else if (!attachedParent() && !m_root)
        setRoot(true);
    refresh();
}

void QuiltThemeScope::setRoot(bool root)
{
    m_root = root;
    if (root)
        roots().insert(this);
    else
        roots().remove(this);
}

void QuiltThemeScope::refreshPopupParent()
{
    findPopupParent();
    refresh();
}

void QuiltThemeScope::findPopupParent()
{
    QuiltThemeScope *found = nullptr;
    auto scopeOf = [](QObject *o) {
        return qobject_cast<QuiltThemeScope *>(qmlAttachedPropertiesObject<QuiltThemeScope>(o, false));
    };
    QQuickItem *item = m_popup->property("parent").value<QQuickItem *>();
    while (item && !found) {
        found = scopeOf(item);
        if (found)
            break;
        // Up out of a popup's content: on to that popup, then its item.
        QObject *owner = item->parent();
        if (owner && owner->inherits("QQuickPopup") && owner != m_popup) {
            found = scopeOf(owner);
            item = owner->property("parent").value<QQuickItem *>();
        } else {
            item = item->parentItem();
        }
    }
    if (found == m_popupParent && !m_popupParentConnection == !found)
        return;
    disconnect(m_popupParentConnection);
    m_popupParent = found;
    if (found)
        m_popupParentConnection = connect(found, &QuiltThemeScope::instanceChanged, this, &QuiltThemeScope::refresh);
    setRoot(!found);
}

QuiltThemeScope::~QuiltThemeScope()
{
    roots().remove(this);
}

QuiltThemeScope *QuiltThemeScope::parentScope() const
{
    if (m_popup)
        return m_popupParent;
    return qobject_cast<QuiltThemeScope *>(attachedParent());
}

void QuiltThemeScope::attachedParentChange(QQuickAttachedPropertyPropagator *newParent,
                                           QQuickAttachedPropertyPropagator *)
{
    if (m_popup)
        return;     // a popup follows its item (findPopupParent), not its window
    setRoot(!newParent);
    refresh();
}

void QuiltThemeScope::refreshRoots()
{
    const QList<QuiltThemeScope *> list = roots().values();
    for (QuiltThemeScope *scope : list)
        scope->refresh();
}

bool QuiltThemeScope::anyUnthemedRoot()
{
    for (QuiltThemeScope *scope : std::as_const(roots())) {
        if (scope->m_instance && !scope->m_instance->spec())
            return true;
    }
    return false;
}

void QuiltThemeScope::refresh()
{
    QuiltTheme *theme = QuiltTheme::current();
    QuiltThemeScope *up = parentScope();

    QuiltThemeSpec *spec = m_hasSpec ? m_spec.data() : up ? up->m_spec.data() : theme ? theme->spec() : nullptr;
    bool dark = m_hasDark ? m_dark : up ? up->m_dark : theme ? theme->dark() : true;
    QVariantMap overrides = up ? up->m_overrides : theme ? theme->overrides() : QVariantMap();
    if (m_hasOverrides) {
        for (auto it = m_ownOverrides.cbegin(); it != m_ownOverrides.cend(); ++it)
            overrides.insert(it.key(), it.value());
    }

    const bool specChange = m_spec != spec;
    const bool darkChange = m_dark != dark;
    const bool overridesChange = m_overrides != overrides;
    m_spec = spec;
    m_dark = dark;
    m_overrides = overrides;

    QuiltThemeInstance *now = !theme ? nullptr
        : (!m_hasSpec && !m_hasDark && !m_hasOverrides && !up) ? theme->instance()
        : theme->resolve(spec, dark, overrides);
    const bool instanceChange = m_instance != now;
    m_instance = now;

    if (specChange)
        emit specChanged();
    if (darkChange)
        emit darkChanged();
    if (overridesChange)
        emit overridesChanged();
    if (instanceChange)
        emit instanceChanged();

    const QList<QQuickAttachedPropertyPropagator *> children = attachedChildren();
    for (QQuickAttachedPropertyPropagator *child : children) {
        if (auto *scope = qobject_cast<QuiltThemeScope *>(child))
            scope->refresh();
    }
}

QuiltThemeInstance *QuiltThemeScope::instance()
{
    if (!m_instance)
        refresh();
    return m_instance;
}

void QuiltThemeScope::setSpec(QuiltThemeSpec *spec)
{
    if (!spec) {
        resetSpec();
        return;
    }
    m_hasSpec = true;
    m_spec = spec;
    refresh();
    emit specChanged();
}

void QuiltThemeScope::resetSpec()
{
    m_hasSpec = false;
    refresh();
}

void QuiltThemeScope::setDark(bool dark)
{
    m_hasDark = true;
    m_dark = dark;
    refresh();
    emit darkChanged();
}

void QuiltThemeScope::resetDark()
{
    m_hasDark = false;
    refresh();
}

void QuiltThemeScope::setOverrides(const QVariantMap &o)
{
    m_hasOverrides = true;
    m_ownOverrides = o;
    refresh();
}

void QuiltThemeScope::resetOverrides()
{
    m_hasOverrides = false;
    m_ownOverrides.clear();
    refresh();
}
