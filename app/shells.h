#ifndef SHELLS_H
#define SHELLS_H

#include <QObject>
#include <QString>
#include <QVariantList>

// The shells installed on this computer, for the Shell setting: those of /etc/shells and the
// usual other ones (fish, nushell, xonsh, elvish, PowerShell...) found in PATH or in the folders
// where they are often installed without the package manager. Only programs are listed: what a
// terminal draws (images, keyboard protocols) depends on the terminal, not on this list.
class Shells : public QObject
{
    Q_OBJECT
    // $SHELL, the user's login shell (or /bin/sh).
    Q_PROPERTY(QString systemShell READ systemShell CONSTANT)

public:
    explicit Shells(QObject *parent = nullptr);

    QString systemShell() const;

    // [{ "name": "zsh", "path": "/usr/bin/zsh" }], sorted by name; looked up again on every call.
    Q_INVOKABLE QVariantList available() const;
    // Arguments that start the shell as a login shell, or none if it has no such option.
    Q_INVOKABLE QStringList loginArguments(const QString &path) const;
    // The program a path leads to, e.g. "dash" for /bin/sh.
    Q_INVOKABLE QString name(const QString &path) const;
};

#endif // SHELLS_H
