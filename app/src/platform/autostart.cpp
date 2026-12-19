#include "autostart.h"

#include <QCoreApplication>
#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QRegularExpression>
#include <QSaveFile>
#include <QStandardPaths>

namespace {

QString executablePath()
{
    return Autostart::programPath();
}

// Marks the applications menu entry written by carat (see Autostart::addToApplicationsMenu()).
const QLatin1String kMenuEntryMark("X-carat-AppImage=true");

// Quoting rules of the Exec key in the Desktop Entry Specification.
QString quoteForExec(const QString &argument)
{
    QString escaped = argument;
    escaped.replace(QLatin1Char('\\'), QLatin1String("\\\\"));
    escaped.replace(QLatin1Char('"'), QLatin1String("\\\""));
    escaped.replace(QLatin1Char('`'), QLatin1String("\\`"));
    escaped.replace(QLatin1Char('$'), QLatin1String("\\$"));
    escaped.replace(QLatin1Char('%'), QLatin1String("%%"));
    return QLatin1Char('"') + escaped + QLatin1Char('"');
}

// The program an entry written by quoteForExec() starts; empty if the entry looks different.
QString programOfEntry(const QString &entry)
{
    static const QRegularExpression execLine(QStringLiteral("^Exec=\"((?:[^\"\\\\]|\\\\.)*)\""),
                                             QRegularExpression::MultilineOption);
    const QRegularExpressionMatch match = execLine.match(entry);
    if (!match.hasMatch())
        return QString();
    QString program = match.captured(1);
    program.replace(QRegularExpression(QStringLiteral("\\\\(.)")), QStringLiteral("\\1"));
    program.replace(QLatin1String("%%"), QLatin1String("%"));
    return program;
}

} // namespace

QString Autostart::programPath()
{
    // APPIMAGE is set by the runtime of the AppImage.
    static const QString path = [] {
        const QString appImage = qEnvironmentVariable("APPIMAGE");
        return appImage.isEmpty() ? QCoreApplication::applicationFilePath() : appImage;
    }();
    return path;
}

void Autostart::forgetAppImageEnvironment()
{
    programPath();
    for (const char *name : { "APPIMAGE", "APPDIR", "ARGV0", "OWD" })
        qunsetenv(name);
}

void Autostart::addToApplicationsMenu()
{
#if defined(Q_OS_LINUX)
    if (qEnvironmentVariableIsEmpty("APPIMAGE"))
        return;
    const QString dataDir = QStandardPaths::writableLocation(QStandardPaths::GenericDataLocation);
    const QString entryPath = dataDir + QLatin1String("/applications/carat.desktop");

    bool entryUpToDate = false;
    QFile existing(entryPath);
    if (existing.open(QIODevice::ReadOnly)) {
        const QString entry = QString::fromUtf8(existing.readAll());
        existing.close();
        if (!entry.contains(kMenuEntryMark))
            return; // the user's own entry: it and its icon are left alone
        const QString program = programOfEntry(entry);
        entryUpToDate = !program.isEmpty() && QFileInfo::exists(program);
    }

    // The icon, in the sizes carat has, where the desktop looks for "carat". Written again when
    // this carat has another one than is there: the theme's "carat" wins over the built-in icon
    // (see main.cpp), so an icon left by an older carat would stay.
    for (int size : { 32, 64, 128, 256 }) {
        QFile resource(QStringLiteral(":/icons/carat-%1.png").arg(size));
        if (!resource.open(QIODevice::ReadOnly))
            continue;
        const QByteArray icon = resource.readAll();
        const QString iconDir = dataDir + QStringLiteral("/icons/hicolor/%1x%1/apps").arg(size);
        const QString iconPath = iconDir + QLatin1String("/carat.png");
        QFile installed(iconPath);
        if (installed.open(QIODevice::ReadOnly) && installed.readAll() == icon)
            continue;
        installed.close();
        QDir().mkpath(iconDir);
        QSaveFile file(iconPath);
        if (file.open(QIODevice::WriteOnly) && file.write(icon) == icon.size() && file.commit())
            QFile::setPermissions(iconPath, QFileDevice::ReadOwner | QFileDevice::WriteOwner
                                            | QFileDevice::ReadGroup | QFileDevice::ReadOther);
    }

    if (entryUpToDate)
        return;

    const QString program = quoteForExec(programPath());
    const QString entry = QStringLiteral(
            "[Desktop Entry]\n"
            "Type=Application\n"
            "Name=carat\n"
            "GenericName=Terminal emulator\n"
            "GenericName[ru]=Эмулятор терминала\n"
            "Comment=Drop-down terminal with retro CRT effects\n"
            "Comment[ru]=Выпадающий терминал с ретро-эффектами\n"
            "Exec=%1\n"
            "Icon=carat\n"
            "Terminal=false\n"
            "Categories=System;TerminalEmulator;\n"
            "Keywords=shell;prompt;command;commandline;terminal;\n"
            "StartupWMClass=carat\n"
            "Actions=toggle;\n"
            "%2\n"
            "\n"
            "[Desktop Action toggle]\n"
            "Name=Show / hide\n"
            "Name[ru]=Показать / скрыть\n"
            "Exec=%1 --toggle\n").arg(program, kMenuEntryMark);
    QDir().mkpath(QFileInfo(entryPath).absolutePath());
    QSaveFile file(entryPath);
    if (file.open(QIODevice::WriteOnly) && file.write(entry.toUtf8()) >= 0)
        file.commit();
#endif
}

Autostart::Autostart(QObject *parent)
    : QObject(parent)
{
    // The entry points at the AppImage that enabled it. If that file is gone (moved, or replaced
    // by a build with another name), point it at the program running now. A file that still
    // exists is left alone: running a test build must not take autostart over.
    if (enabled()) {
        QFile file(filePath());
        if (file.open(QIODevice::ReadOnly)) {
            const QString program = programOfEntry(QString::fromUtf8(file.readAll()));
            file.close();
            if (program.isEmpty() || !QFileInfo::exists(program))
                writeEntry();
        }
    }
}

bool Autostart::supported() const
{
#if defined(Q_OS_LINUX)
    return true;
#else
    return false;
#endif
}

QString Autostart::filePath() const
{
    return QStandardPaths::writableLocation(QStandardPaths::GenericConfigLocation)
            + QLatin1String("/autostart/carat.desktop");
}

QString Autostart::desktopEntry() const
{
    return QStringLiteral(
               "[Desktop Entry]\n"
               "Type=Application\n"
               "Name=carat\n"
               "Comment=Drop-down terminal with retro CRT effects, waiting for its hotkey\n"
               "Comment[ru]=Выпадающий терминал с ретро-эффектами, ждёт горячую клавишу\n"
               "Exec=%1 --hidden\n"
               "Icon=carat\n"
               "Terminal=false\n"
               "X-GNOME-Autostart-enabled=true\n")
            .arg(quoteForExec(executablePath()));
}

bool Autostart::enabled() const
{
    return supported() && QFileInfo::exists(filePath());
}

void Autostart::setEnabled(bool enabled)
{
    if (!supported() || enabled == this->enabled())
        return;

    if (enabled) {
        if (!writeEntry())
            return;
    } else if (!QFile::remove(filePath())) {
        setErrorString(tr("Could not remove %1").arg(filePath()));
        return;
    }
    setErrorString(QString());
    emit enabledChanged();
}

bool Autostart::writeEntry()
{
    const QString path = filePath();
    QDir().mkpath(QFileInfo(path).absolutePath());

    QSaveFile file(path);
    if (!file.open(QIODevice::WriteOnly) || file.write(desktopEntry().toUtf8()) < 0 || !file.commit()) {
        setErrorString(tr("Could not write %1").arg(path));
        return false;
    }
    return true;
}

QString Autostart::errorString() const
{
    return m_errorString;
}

void Autostart::setErrorString(const QString &errorString)
{
    if (m_errorString == errorString)
        return;
    m_errorString = errorString;
    emit errorStringChanged();
}
