#ifndef CONFIGFILES_H
#define CONFIGFILES_H

#include <QObject>
#include <QString>
#include <QStringList>
#include <QUrl>

// Text files of carat's configuration, for Storage.qml:
//   configDir  ~/.config/carat         settings.json, profiles/*.json
//   stateDir   ~/.local/state/carat    session.json
// Writes are atomic (a temporary file renamed over the old one), so a crash never leaves
// half a file behind.
class ConfigFiles : public QObject
{
    Q_OBJECT
    Q_PROPERTY(QString configDir READ configDir CONSTANT)
    Q_PROPERTY(QString stateDir READ stateDir CONSTANT)

public:
    explicit ConfigFiles(QObject *parent = nullptr);

    QString configDir() const;
    QString stateDir() const;

    Q_INVOKABLE bool exists(const QString &path) const;
    /** The file's text, or an empty string if it cannot be read. */
    Q_INVOKABLE QString readText(const QString &path) const;
    /** Creates the folder if needed. */
    Q_INVOKABLE bool writeText(const QString &path, const QString &text) const;
    Q_INVOKABLE bool removeFile(const QString &path) const;
    /** Names (not paths) of the files of a folder matching a pattern such as "*.json", sorted. */
    Q_INVOKABLE QStringList listFiles(const QString &dir, const QString &pattern) const;
    /** The text of a file chosen in a file dialog, which gives a file:// URL. */
    Q_INVOKABLE QString readUrl(const QUrl &url) const;
    Q_INVOKABLE bool writeUrl(const QUrl &url, const QString &text) const;
    // An existing file that can be run (e.g. a shell from another machine's settings).
    Q_INVOKABLE bool isExecutable(const QString &path) const;
    Q_INVOKABLE bool dirExists(const QString &path) const;

private:
    QString m_configDir;
    QString m_stateDir;
};

#endif // CONFIGFILES_H
