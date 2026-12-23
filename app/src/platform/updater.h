#ifndef UPDATER_H
#define UPDATER_H

#include <QtQml/qqmlregistration.h>
#include <QCryptographicHash>
#include <QNetworkAccessManager>
#include <QObject>
#include <QPointer>
#include <QString>
#include <QUrl>

#include <memory>

class QNetworkReply;
class QTemporaryFile;

// Looks for a newer release of carat on GitHub, only when asked. An AppImage can also replace
// itself with it; elsewhere there is only the page of the release.
class Updater : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    Q_PROPERTY(State state READ state NOTIFY changed)
    Q_PROPERTY(QString latestVersion READ latestVersion NOTIFY changed)
    Q_PROPERTY(QUrl releasePage READ releasePage NOTIFY changed)
    Q_PROPERTY(bool canInstall READ canInstall NOTIFY changed)
    Q_PROPERTY(QString errorString READ errorString NOTIFY changed)
    // Of the download, 0 to 1.
    Q_PROPERTY(qreal progress READ progress NOTIFY progressChanged)

public:
    enum State { Idle, Checking, UpToDate, Available, Downloading, Installing, Installed };
    Q_ENUM(State)

    explicit Updater(QObject *parent = nullptr);
    ~Updater() override;

    State state() const { return m_state; }
    QString latestVersion() const { return m_latestVersion; }
    QUrl releasePage() const { return m_releasePage; }
    bool canInstall() const { return !m_downloadUrl.isEmpty(); }
    QString errorString() const { return m_errorString; }
    qreal progress() const { return m_progress; }
    // Another server, for the tests.
    void setLatestReleaseUrl(const QUrl &url) { m_latestReleaseUrl = url; }

    Q_INVOKABLE void check();
    Q_INVOKABLE void install();
    Q_INVOKABLE void cancelDownload();
    // Starts carat again once this one, which has to quit next, is gone.
    Q_INVOKABLE void startAfterQuit();

signals:
    void changed();
    void progressChanged();

private:
    void setState(State state, const QString &errorString = QString());
    void readRelease(const QByteArray &json);
    void saveChunk();
    void finishDownload();
    void replaceProgram();

    QUrl m_latestReleaseUrl;
    QNetworkAccessManager m_network;
    QPointer<QNetworkReply> m_download;
    std::unique_ptr<QTemporaryFile> m_file;
    QCryptographicHash m_hash{QCryptographicHash::Sha256};
    State m_state = Idle;
    QString m_latestVersion;
    QUrl m_releasePage;
    QUrl m_downloadUrl;
    QString m_sha256;
    QString m_errorString;
    qreal m_progress = 0;
};

#endif // UPDATER_H
