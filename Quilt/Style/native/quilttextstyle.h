#pragma once

#include "quilttokens.h"

#include <QColor>
#include <QList>
#include <QObject>
#include <QPointer>
#include <QString>
#include <optional>
#include <QtQml/qqmlregistration.h>

class QuiltLook;

// TextStyle: a named look for text, like a paragraph style in a word
// processor. Declared inside a Look, next to its named part styles; a
// Label shows it by name:
//
//     Look {
//         id: look
//         TextStyle { name: "caption"; size: 12; color: look.palette.textSecondary }
//         TextStyle { name: "heading"; size: 19; weight: Font.DemiBold }
//     }
//
//     Label { text: album.title; textStyle: "heading" }
//
// Every value is optional. One a style leaves unset comes from Quilt's
// standard style of the same name (body, secondary, caption, title), or,
// for a name of the theme's own, from body text: the theme's fontFamily,
// fontSize, fontWeight and text colour. So a theme can redefine a standard
// style by naming only what differs, and edit its type in one place.
//
// The standard styles exist in every Look, made from the theme's
// Typography and palette:
//
//     body        fontFamily, fontSize, fontWeight, text
//     secondary   as body, in textSecondary
//     caption     fontSizeSmall, in textSecondary
//     title       fontFamilyTitle, fontSizeTitle, fontWeightStrong,
//                 titleCapitalization, titleLetterSpacing, text
//
// Editing a style's values changes the text that uses it at once.
class QuiltTextStyle : public QObject
{
    Q_OBJECT
    QML_NAMED_ELEMENT(TextStyle)
    // The name a Label asks for it by. With two of one name, the first.
    Q_PROPERTY(QString name READ name WRITE setName NOTIFY nameChanged)
    Q_PROPERTY(QString family READ family WRITE setFamily RESET resetFamily NOTIFY changed)
    Q_PROPERTY(int size READ size WRITE setSize RESET resetSize NOTIFY changed)            // pixels
    Q_PROPERTY(int weight READ weight WRITE setWeight RESET resetWeight NOTIFY changed)      // Font.Normal, Font.DemiBold, ...
    Q_PROPERTY(bool italic READ italic WRITE setItalic RESET resetItalic NOTIFY changed)
    Q_PROPERTY(qreal letterSpacing READ letterSpacing WRITE setLetterSpacing RESET resetLetterSpacing NOTIFY changed)   // pixels
    Q_PROPERTY(int capitalization READ capitalization WRITE setCapitalization RESET resetCapitalization NOTIFY changed) // Font.AllUppercase, ...
    Q_PROPERTY(QColor color READ color WRITE setColor RESET resetColor NOTIFY changed)

public:
    explicit QuiltTextStyle(QObject *parent = nullptr) : QObject(parent) { }

    QString name() const { return m_name; }
    void setName(const QString &name);
    QString family() const;
    void setFamily(const QString &f) { setOpt(m_family, f); }
    void resetFamily() { resetOpt(m_family); }
    int size() const;
    void setSize(int s) { setOpt(m_size, s); }
    void resetSize() { resetOpt(m_size); }
    int weight() const;
    void setWeight(int w) { setOpt(m_weight, w); }
    void resetWeight() { resetOpt(m_weight); }
    bool italic() const { return m_italic.value_or(false); }
    void setItalic(bool i) { setOpt(m_italic, i); }
    void resetItalic() { resetOpt(m_italic); }
    qreal letterSpacing() const;
    void setLetterSpacing(qreal s) { setOpt(m_letterSpacing, s); }
    void resetLetterSpacing() { resetOpt(m_letterSpacing); }
    int capitalization() const;
    void setCapitalization(int c) { setOpt(m_capitalization, c); }
    void resetCapitalization() { resetOpt(m_capitalization); }
    QColor color() const;
    void setColor(const QColor &c) { setOpt(m_color, c); }
    void resetColor() { resetOpt(m_color); }

    // The names of Quilt's standard styles, which every Look has.
    static const QStringList &standardNames();

    // The Look whose type and palette fill in what this style leaves
    // unset. Set by the Look it is declared in (or made by).
    void setLook(QuiltLook *look);

signals:
    void changed();
    void nameChanged();

private:
    enum Standard { Body, Secondary, Caption, Title };
    Standard standard() const;
    const QuiltTypography *type() const;
    const QuiltPalette *palette() const;
    // Follows the Look's current palette and type, whose values fill in
    // what this style leaves unset.
    void follow();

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

    QString m_name;
    std::optional<QString> m_family;
    std::optional<int> m_size, m_weight, m_capitalization;
    std::optional<bool> m_italic;
    std::optional<qreal> m_letterSpacing;
    std::optional<QColor> m_color;
    QPointer<QuiltLook> m_look;
    QList<QMetaObject::Connection> m_following;
};
