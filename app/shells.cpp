#include "shells.h"

#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QSet>
#include <QStandardPaths>
#include <QTextStream>

#include <algorithm>

namespace {

// Shells that are not always in /etc/shells, mostly the newer ones.
const QStringList kKnownShells = {
    QStringLiteral("bash"), QStringLiteral("zsh"), QStringLiteral("fish"), QStringLiteral("nu"),
    QStringLiteral("xonsh"), QStringLiteral("elvish"), QStringLiteral("pwsh"), QStringLiteral("ksh"),
    QStringLiteral("mksh"), QStringLiteral("tcsh"), QStringLiteral("dash"), QStringLiteral("ion"),
    QStringLiteral("murex"), QStringLiteral("osh"), QStringLiteral("ysh"),
};

// Shells that take -l for a login shell (elvish, ion and murex have no such thing).
const QSet<QString> kLoginOption = {
    QStringLiteral("bash"), QStringLiteral("zsh"), QStringLiteral("fish"), QStringLiteral("nu"),
    QStringLiteral("xonsh"), QStringLiteral("pwsh"), QStringLiteral("ksh"), QStringLiteral("mksh"),
    QStringLiteral("tcsh"), QStringLiteral("csh"), QStringLiteral("dash"), QStringLiteral("sh"),
    QStringLiteral("osh"), QStringLiteral("ysh"),
};

// In /etc/shells, but not something to open a terminal with.
const QSet<QString> kSkipped = {
    QStringLiteral("rbash"), QStringLiteral("nologin"), QStringLiteral("false"),
    QStringLiteral("git-shell"),
};

// Where shells are installed besides PATH (cargo, pip and others install for the user only).
QStringList extraFolders()
{
    const QString home = QDir::homePath();
    return { home + QStringLiteral("/.cargo/bin"), home + QStringLiteral("/.local/bin"),
             home + QStringLiteral("/bin"), QStringLiteral("/usr/local/bin"),
             QStringLiteral("/home/linuxbrew/.linuxbrew/bin"), QStringLiteral("/opt/homebrew/bin"),
             QStringLiteral("/snap/bin") };
}

} // namespace

Shells::Shells(QObject *parent)
    : QObject(parent)
{
}

QString Shells::systemShell() const
{
    const QString shell = QString::fromLocal8Bit(qgetenv("SHELL"));
    return shell.isEmpty() ? QStringLiteral("/bin/sh") : shell;
}

QString Shells::name(const QString &path) const
{
    const QString target = QFileInfo(path).canonicalFilePath();
    return QFileInfo(target.isEmpty() ? path : target).fileName();
}

QVariantList Shells::available() const
{
    QStringList candidates;
    QFile file(QStringLiteral("/etc/shells"));
    if (file.open(QIODevice::ReadOnly | QIODevice::Text)) {
        QTextStream stream(&file);
        while (!stream.atEnd()) {
            const QString line = stream.readLine().trimmed();
            if (line.startsWith(QLatin1Char('/')))
                candidates << line;
        }
    }
    for (const QString &shell : kKnownShells) {
        QString path = QStandardPaths::findExecutable(shell);
        if (path.isEmpty())
            path = QStandardPaths::findExecutable(shell, extraFolders());
        if (!path.isEmpty())
            candidates << path;
    }

    // The same program under several paths (/bin/bash and /usr/bin/bash) is listed once, under
    // the first path met.
    QSet<QString> seen;
    QList<QPair<QString, QString>> shells;
    for (const QString &path : candidates) {
        const QFileInfo info(path);
        const QString target = info.canonicalFilePath();
        if (target.isEmpty() || !info.isExecutable() || seen.contains(target))
            continue;
        const QString shellName = name(path);
        if (kSkipped.contains(shellName) || kSkipped.contains(info.fileName()))
            continue;
        seen.insert(target);
        shells.append({ shellName, path });
    }
    std::sort(shells.begin(), shells.end());

    QVariantList result;
    for (const auto &shell : shells)
        result.append(QVariantMap{ { QStringLiteral("name"), shell.first }, { QStringLiteral("path"), shell.second } });
    return result;
}

QStringList Shells::loginArguments(const QString &path) const
{
    return kLoginOption.contains(name(path)) ? QStringList{ QStringLiteral("-l") } : QStringList();
}
