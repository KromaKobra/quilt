#include "quilttextstyle.h"
#include "quiltpartstyle.h"

#include <QFont>

const QStringList &QuiltTextStyle::standardNames()
{
    static const QStringList names { QStringLiteral("body"), QStringLiteral("secondary"),
                                     QStringLiteral("caption"), QStringLiteral("title") };
    return names;
}

void QuiltTextStyle::setName(const QString &name)
{
    if (m_name == name)
        return;
    m_name = name;
    emit nameChanged();
    emit changed();     // the standard style it starts from may be another
}

QuiltTextStyle::Standard QuiltTextStyle::standard() const
{
    switch (standardNames().indexOf(m_name)) {
    case 1: return Secondary;
    case 2: return Caption;
    case 3: return Title;
    default: return Body;
    }
}

const QuiltTypography *QuiltTextStyle::type() const
{
    return m_look ? m_look->type() : nullptr;
}

const QuiltPalette *QuiltTextStyle::palette() const
{
    return m_look ? m_look->palette() : nullptr;
}

QString QuiltTextStyle::family() const
{
    if (m_family)
        return *m_family;
    const QuiltTypography *t = type();
    if (!t)
        return QString();
    return standard() == Title ? t->fontFamilyTitle() : t->fontFamily();
}

int QuiltTextStyle::size() const
{
    if (m_size)
        return *m_size;
    const QuiltTypography *t = type();
    if (!t)
        return 12;
    switch (standard()) {
    case Caption: return t->fontSizeSmall();
    case Title: return t->fontSizeTitle();
    default: return t->fontSize();
    }
}

int QuiltTextStyle::weight() const
{
    if (m_weight)
        return *m_weight;
    const QuiltTypography *t = type();
    if (!t)
        return QFont::Normal;
    return standard() == Title ? t->fontWeightStrong() : t->fontWeight();
}

qreal QuiltTextStyle::letterSpacing() const
{
    if (m_letterSpacing)
        return *m_letterSpacing;
    const QuiltTypography *t = type();
    return t && standard() == Title ? t->titleLetterSpacing() : 0;
}

int QuiltTextStyle::capitalization() const
{
    if (m_capitalization)
        return *m_capitalization;
    const QuiltTypography *t = type();
    return t && standard() == Title ? t->titleCapitalization() : int(QFont::MixedCase);
}

QColor QuiltTextStyle::color() const
{
    if (m_color)
        return *m_color;
    const QuiltPalette *p = palette();
    if (!p)
        return QColor();
    const Standard s = standard();
    return s == Secondary || s == Caption ? p->textSecondary() : p->text();
}

void QuiltTextStyle::setLook(QuiltLook *look)
{
    if (m_look == look)
        return;
    if (m_look)
        disconnect(m_look, &QuiltLook::paletteChanged, this, &QuiltTextStyle::follow);
    m_look = look;
    if (look)
        connect(look, &QuiltLook::paletteChanged, this, &QuiltTextStyle::follow);
    follow();
}

void QuiltTextStyle::follow()
{
    for (const auto &c : std::as_const(m_following))
        disconnect(c);
    m_following.clear();
    if (m_look) {
        if (QuiltPalette *p = m_look->palette()) {
            const auto recolour = [this] {
                if (!m_color)
                    emit changed();
            };
            m_following << connect(p, &QuiltPalette::textChanged, this, recolour)
                        << connect(p, &QuiltPalette::textSecondaryChanged, this, recolour);
        }
        if (QuiltTypography *t = m_look->type())
            m_following << connect(t, &QuiltTypography::changed, this, &QuiltTextStyle::changed);
    }
    emit changed();
}
