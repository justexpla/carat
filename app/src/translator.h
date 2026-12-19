#ifndef TRANSLATOR_H
#define TRANSLATOR_H

#include <QObject>
#include <QStringList>
#include <QTranslator>

class QQmlEngine;

// The language of carat's interface: its own translations (resources/i18n, built from
// app/i18n/*.ts) and those of Qt's dialogs. Switches at once, without a restart.
class Translator : public QObject
{
    Q_OBJECT
    // The language in use: "en", "ru"...
    Q_PROPERTY(QString language READ language NOTIFY languageChanged)
    // The languages carat has, English first.
    Q_PROPERTY(QStringList available READ available CONSTANT)
    // The language "system" means here: one of available.
    Q_PROPERTY(QString systemLanguage READ systemLanguage CONSTANT)

public:
    explicit Translator(QObject *parent = nullptr);
    // The engine whose texts are refreshed when the language changes.
    void setEngine(QQmlEngine *engine) { m_engine = engine; }

    QString language() const { return m_language; }
    QStringList available() const { return m_available; }
    QString systemLanguage() const;

    // "system", or one of available.
    Q_INVOKABLE void setLanguage(const QString &choice);
    // The name of a language in that language: "English", "Русский".
    Q_INVOKABLE QString nativeName(const QString &code) const;

signals:
    void languageChanged();

private:
    QQmlEngine *m_engine = nullptr;
    QTranslator m_appTranslator;
    QTranslator m_qtTranslator;
    QStringList m_available;
    QString m_language = QStringLiteral("en");
};

#endif // TRANSLATOR_H
