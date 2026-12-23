#include "updater.h"

#include "autostart.h"

#include <QCoreApplication>
#include <QDir>
#include <QFileInfo>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QNetworkReply>
#include <QNetworkRequest>
#include <QProcess>
#include <QStandardPaths>
#include <QTemporaryFile>
#include <QVersionNumber>

namespace {

const QLatin1String kLatestRelease("https://api.github.com/repos/justexpla/carat/releases/latest");
const QLatin1String kAppImageName("carat.AppImage"); // see scripts/build-appimage.sh
constexpr int kTimeoutMs = 30000; // without any data

// $1: the downloaded file, $2: the AppImage, $3: SHA-256. The running AppImage is still read from
// its file, so that is not written to: a new one takes its name. Checked again here, as root may
// be the one who installs it.
const QLatin1String kReplaceScript(R"sh(
set -e
new="$2.new"
trap 'rm -f "$new"' EXIT
cp "$1" "$new"
[ "$(sha256sum < "$new")" = "$3  -" ]
chown --reference="$2" "$new" || true
chmod --reference="$2" "$new"
mv -f "$new" "$2"
)sh");

// Waits for the process $1 (10 seconds at most), then starts $2.
const QLatin1String kRestartScript(R"sh(
i=0
while kill -0 "$1" 2>/dev/null && [ $i -lt 100 ]; do sleep 0.1; i=$((i + 1)); done
exec "$2"
)sh");

bool isAppImage()
{
#if defined(Q_OS_LINUX)
    return Autostart::programPath() != QCoreApplication::applicationFilePath();
#else
    return false;
#endif
}

QNetworkRequest request(const QUrl &url)
{
    QNetworkRequest request(url);
    request.setHeader(QNetworkRequest::UserAgentHeader, QStringLiteral("carat"));
    request.setTransferTimeout(kTimeoutMs);
    return request;
}

} // namespace

Updater::Updater(QObject *parent)
    : QObject(parent)
    , m_latestReleaseUrl(kLatestRelease)
{
}

Updater::~Updater()
{
    if (m_download)
        m_download->disconnect(this);
}

void Updater::setState(State state, const QString &errorString)
{
    m_state = state;
    m_errorString = errorString;
    emit changed();
}

void Updater::check()
{
    if (m_state == Checking || m_state >= Downloading)
        return;
    setState(Checking);

    QNetworkReply *reply = m_network.get(request(m_latestReleaseUrl));
    connect(reply, &QNetworkReply::finished, this, [this, reply] {
        reply->deleteLater();
        if (reply->error() != QNetworkReply::NoError)
            setState(Idle, tr("Could not check: %1").arg(reply->errorString()));
        else
            readRelease(reply->readAll());
    });
}

void Updater::readRelease(const QByteArray &json)
{
    const QJsonObject release = QJsonDocument::fromJson(json).object();
    QString version = release.value(QLatin1String("tag_name")).toString();
    if (version.startsWith(QLatin1Char('v')))
        version.remove(0, 1);
    const QVersionNumber latest = QVersionNumber::fromString(version);
    if (latest.isNull()) {
        setState(Idle, tr("Could not check: %1").arg(tr("unexpected answer from GitHub")));
        return;
    }

    m_latestVersion = version;
    m_releasePage = QUrl(release.value(QLatin1String("html_url")).toString());
    m_downloadUrl.clear();
    m_sha256.clear();
    // A build of a version not released yet is not offered the older release.
    if (latest <= QVersionNumber::fromString(QCoreApplication::applicationVersion())) {
        setState(UpToDate);
        return;
    }

    if (isAppImage()) {
        const QLatin1String sha256("sha256:");
        const QJsonArray assets = release.value(QLatin1String("assets")).toArray();
        for (const QJsonValue &value : assets) {
            const QJsonObject asset = value.toObject();
            const QString digest = asset.value(QLatin1String("digest")).toString();
            if (asset.value(QLatin1String("name")).toString() == kAppImageName && digest.startsWith(sha256)) {
                m_sha256 = digest.mid(sha256.size());
                m_downloadUrl = QUrl(asset.value(QLatin1String("browser_download_url")).toString());
            }
        }
    }
    setState(Available);
}

void Updater::install()
{
    if (m_state != Available || !canInstall())
        return;

    const QString folder = QStandardPaths::writableLocation(QStandardPaths::CacheLocation);
    QDir().mkpath(folder);
    m_file = std::make_unique<QTemporaryFile>(folder + QLatin1String("/update-XXXXXX"));
    if (!m_file->open()) {
        m_file.reset();
        setState(Available, tr("Could not write %1").arg(folder));
        return;
    }
    m_hash.reset();
    m_progress = 0;
    emit progressChanged();

    m_download = m_network.get(request(m_downloadUrl));
    connect(m_download, &QNetworkReply::readyRead, this, &Updater::saveChunk);
    connect(m_download, &QNetworkReply::finished, this, &Updater::finishDownload);
    connect(m_download, &QNetworkReply::downloadProgress, this, [this](qint64 received, qint64 total) {
        m_progress = total > 0 ? qreal(received) / total : 0;
        emit progressChanged();
    });
    setState(Downloading);
}

void Updater::cancelDownload()
{
    if (m_state == Downloading && m_download)
        m_download->abort();
}

void Updater::saveChunk()
{
    const QByteArray chunk = m_download->readAll();
    m_hash.addData(chunk);
    if (m_file->write(chunk) != chunk.size())
        m_download->abort();
}

void Updater::finishDownload()
{
    QNetworkReply *reply = m_download;
    m_download.clear();
    reply->deleteLater();
    const QNetworkReply::NetworkError networkError = reply->error();

    QString error;
    if (m_file->error() != QFileDevice::NoError || !m_file->flush())
        error = tr("Could not write %1").arg(m_file->fileName());
    else if (networkError != QNetworkReply::NoError && networkError != QNetworkReply::OperationCanceledError)
        error = tr("Could not download: %1").arg(reply->errorString());
    else if (networkError == QNetworkReply::NoError && QString::fromLatin1(m_hash.result().toHex()) != m_sha256)
        error = tr("Could not download: %1").arg(tr("the file is damaged"));

    if (!error.isEmpty() || networkError != QNetworkReply::NoError) {
        m_file.reset();
        setState(Available, error);
        return;
    }
    replaceProgram();
}

void Updater::replaceProgram()
{
    const QString program = Autostart::programPath();
    QStringList command{ QStringLiteral("/bin/sh"), QStringLiteral("-c"), kReplaceScript, QStringLiteral("sh"),
                         m_file->fileName(), program, m_sha256 };
    // E.g. in /opt: the desktop asks for the password.
    const bool asRoot = !QFileInfo(QFileInfo(program).absolutePath()).isWritable();
    if (asRoot)
        command.prepend(QStringLiteral("pkexec"));

    auto *process = new QProcess(this);
    auto finish = [this, process, program](bool ok, bool dismissed) {
        process->deleteLater();
        m_file.reset();
        if (ok)
            setState(Installed);
        else
            setState(Available, dismissed ? QString() : tr("Could not replace %1").arg(program));
    };
    connect(process, &QProcess::finished, this, [finish, asRoot](int code, QProcess::ExitStatus status) {
        // 126: the password dialog of pkexec was closed.
        finish(status == QProcess::NormalExit && code == 0, asRoot && code == 126);
    });
    connect(process, &QProcess::errorOccurred, this, [finish](QProcess::ProcessError error) {
        if (error == QProcess::FailedToStart)
            finish(false, false);
    });
    setState(Installing);
    const QString executable = command.takeFirst();
    process->start(executable, command);
}

void Updater::startAfterQuit()
{
    QProcess process;
    process.setProgram(QStringLiteral("/bin/sh"));
    process.setArguments({ QStringLiteral("-c"), kRestartScript, QStringLiteral("sh"),
                           QString::number(QCoreApplication::applicationPid()), Autostart::programPath() });
    // The old AppImage stays mounted while anyone has the descriptor its runtime left open.
    process.setUnixProcessParameters(QProcess::UnixProcessFlag::CloseFileDescriptors);
    process.startDetached();
}
