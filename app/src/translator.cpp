#include "translator.h"

#include <QCoreApplication>
#include <QDir>
#include <QLibraryInfo>
#include <QLocale>
#include <QQmlEngine>

Translator::Translator(QObject *parent)
    : QObject(parent)
{
    // English is in the sources; the others are the files built from app/i18n/carat_<code>.ts.
    m_available << QStringLiteral("en");
    const QStringList files = QDir(QStringLiteral(":/i18n")).entryList({ QStringLiteral("carat_*.qm") });
    for (QString file : files) {
        const QString code = file.remove(QStringLiteral("carat_")).remove(QStringLiteral(".qm"));
        if (code != QLatin1String("en"))
            m_available << code;
    }
}

QString Translator::systemLanguage() const
{
    const QStringList languages = QLocale::system().uiLanguages();
    for (const QString &language : languages) {
        const QString code = language.section(QLatin1Char('-'), 0, 0).section(QLatin1Char('_'), 0, 0);
        if (m_available.contains(code))
            return code;
    }
    return QStringLiteral("en");
}

void Translator::setLanguage(const QString &choice)
{
    const QString code = m_available.contains(choice) ? choice : systemLanguage();
    if (code == m_language)
        return;

    QCoreApplication::removeTranslator(&m_appTranslator);
    QCoreApplication::removeTranslator(&m_qtTranslator);
    if (code != QLatin1String("en")) {
        if (m_appTranslator.load(QStringLiteral(":/i18n/carat_") + code))
            QCoreApplication::installTranslator(&m_appTranslator);
        // Buttons and dialogs of Qt itself (Cancel, the file and color dialogs).
        if (m_qtTranslator.load(QStringLiteral("qtbase_") + code, QLibraryInfo::path(QLibraryInfo::TranslationsPath)))
            QCoreApplication::installTranslator(&m_qtTranslator);
    }
    m_language = code;
    if (m_engine)
        m_engine->retranslate();
    emit languageChanged();
}

QString Translator::nativeName(const QString &code) const
{
    if (code == QLatin1String("en"))
        return QStringLiteral("English");
    QString name = QLocale(code).nativeLanguageName();
    if (!name.isEmpty())
        name[0] = name[0].toUpper();
    return name;
}
