#include "configfiles.h"

#include <QDebug>
#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QSaveFile>
#include <QStandardPaths>

ConfigFiles::ConfigFiles(QObject *parent)
    : QObject(parent)
    , m_configDir(QStandardPaths::writableLocation(QStandardPaths::GenericConfigLocation) + QStringLiteral("/carat"))
    , m_stateDir(QStandardPaths::writableLocation(QStandardPaths::GenericStateLocation) + QStringLiteral("/carat"))
{
}

QString ConfigFiles::configDir() const
{
    return m_configDir;
}

QString ConfigFiles::stateDir() const
{
    return m_stateDir;
}

bool ConfigFiles::exists(const QString &path) const
{
    return QFileInfo::exists(path);
}

QString ConfigFiles::readText(const QString &path) const
{
    QFile file(path);
    if (!file.open(QIODevice::ReadOnly | QIODevice::Text))
        return QString();
    return QString::fromUtf8(file.readAll());
}

bool ConfigFiles::writeText(const QString &path, const QString &text) const
{
    if (!QDir().mkpath(QFileInfo(path).absolutePath())) {
        qWarning() << "carat: cannot create the folder of" << path;
        return false;
    }

    QSaveFile file(path);
    if (!file.open(QIODevice::WriteOnly | QIODevice::Text)) {
        qWarning() << "carat: cannot write" << path << file.errorString();
        return false;
    }
    file.write(text.toUtf8());
    if (!file.commit()) {
        qWarning() << "carat: cannot write" << path << file.errorString();
        return false;
    }
    return true;
}

bool ConfigFiles::removeFile(const QString &path) const
{
    return QFile::remove(path);
}

QStringList ConfigFiles::listFiles(const QString &dir, const QString &pattern) const
{
    return QDir(dir).entryList(QStringList() << pattern, QDir::Files, QDir::Name);
}

QString ConfigFiles::readUrl(const QUrl &url) const
{
    return readText(url.toLocalFile());
}

bool ConfigFiles::writeUrl(const QUrl &url, const QString &text) const
{
    return writeText(url.toLocalFile(), text);
}

bool ConfigFiles::isExecutable(const QString &path) const
{
    const QFileInfo info(path);
    return !path.isEmpty() && info.isFile() && info.isExecutable();
}

bool ConfigFiles::dirExists(const QString &path) const
{
    return !path.isEmpty() && QFileInfo(path).isDir();
}
