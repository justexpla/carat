#include "autostart.h"

#include <QCoreApplication>
#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QRegularExpression>
#include <QSaveFile>
#include <QStandardPaths>

namespace {

// The program to start: the AppImage file when running from one (APPIMAGE is set by its runtime),
// otherwise the executable itself.
QString executablePath()
{
    const QString appImage = qEnvironmentVariable("APPIMAGE");
    return appImage.isEmpty() ? QCoreApplication::applicationFilePath() : appImage;
}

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
               "Comment=CRT-style drop-down terminal, waiting for its hotkey\n"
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
