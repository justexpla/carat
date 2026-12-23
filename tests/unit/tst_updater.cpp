#include "suites.h"

#include "autostart.h"
#include "updater.h"

#include <QCryptographicHash>
#include <QFileInfo>
#include <QHash>
#include <QTcpServer>
#include <QTcpSocket>
#include <QtTest>

// A GitHub of its own: answers GET with what is under the path.
class Server : public QTcpServer
{
public:
    QHash<QByteArray, QByteArray> files;
    bool stall = false; // send only a part of the file

    Server()
    {
        listen(QHostAddress::LocalHost);
        connect(this, &QTcpServer::newConnection, this, [this] {
            QTcpSocket *socket = nextPendingConnection();
            connect(socket, &QTcpSocket::disconnected, socket, &QObject::deleteLater);
            connect(socket, &QTcpSocket::readyRead, this, [this, socket] {
                const QByteArray path = socket->readAll().split(' ').value(1);
                const bool found = files.contains(path);
                const QByteArray body = files.value(path);
                socket->write((found ? "HTTP/1.1 200 OK" : "HTTP/1.1 404 Not Found")
                              + QByteArray("\r\nContent-Length: ") + QByteArray::number(body.size()) + "\r\n\r\n");
                if (stall && path != "/latest")
                    socket->write(body.left(1));
                else
                    socket->write(body);
            });
        });
    }

    QString url(const QString &path) const { return QStringLiteral("http://127.0.0.1:%1%2").arg(serverPort()).arg(path); }
};

class UpdaterTests : public QObject
{
    Q_OBJECT

    std::unique_ptr<Server> m_server;
    std::unique_ptr<Updater> m_updater;
    QByteArray m_path;
    const QByteArray m_oldProgram = "the old program";
    const QByteArray m_newProgram = "the new program";

    static QByteArray contents(const QString &path)
    {
        QFile file(path);
        return file.open(QIODevice::ReadOnly) ? file.readAll() : QByteArray();
    }

    static void write(const QString &path, const QByteArray &text)
    {
        QDir().mkpath(QFileInfo(path).path());
        QFile file(path);
        QVERIFY(file.open(QIODevice::WriteOnly));
        file.write(text);
        file.close();
        file.setPermissions(QFile::ReadOwner | QFile::WriteOwner | QFile::ExeOwner);
    }

    static QString folder() { return QFileInfo(Autostart::programPath()).path(); }

    void release(const QByteArray &tag, const QByteArray &sha256, const QByteArray &file = "carat.AppImage")
    {
        m_server->files["/latest"] = "{\"tag_name\": \"" + tag + "\", \"html_url\": \"https://example.org/release\", "
                "\"assets\": [{\"name\": \"" + file + "\", \"digest\": \"sha256:" + sha256 + "\", "
                "\"browser_download_url\": \"" + m_server->url("/file").toLatin1() + "\"}]}";
        m_server->files["/file"] = m_newProgram;
    }

    QByteArray newHash() const { return QCryptographicHash::hash(m_newProgram, QCryptographicHash::Sha256).toHex(); }

    void check(Updater::State expected)
    {
        m_updater->check();
        QCOMPARE(m_updater->state(), Updater::Checking);
        QTRY_COMPARE(m_updater->state(), expected);
    }

    // Stands for pkexec, the password dialog of the desktop.
    void fakePkexec(const QByteArray &script)
    {
        const QString bin = QDir::homePath() + "/bin";
        write(bin + "/pkexec", "#!/bin/sh\n" + script + "\n");
        qputenv("PATH", QFile::encodeName(bin) + ":" + m_path);
        QFile::setPermissions(folder(), QFile::ReadOwner | QFile::ExeOwner);
    }

private slots:
    void init()
    {
        m_path = qgetenv("PATH");
        m_server = std::make_unique<Server>();
        m_updater = std::make_unique<Updater>();
        m_updater->setLatestReleaseUrl(QUrl(m_server->url("/latest")));
        write(Autostart::programPath(), m_oldProgram);
    }

    void cleanup()
    {
        m_updater.reset();
        m_server.reset();
        qputenv("PATH", m_path);
        QFile::setPermissions(folder(), QFile::ReadOwner | QFile::WriteOwner | QFile::ExeOwner);
        // Nothing is left behind, whatever happened.
        QCOMPARE(QDir(folder()).entryList(QDir::Files), QStringList("carat.AppImage"));
        const QString cache = QStandardPaths::writableLocation(QStandardPaths::CacheLocation);
        QCOMPARE(QDir(cache).entryList({ "update-*" }, QDir::Files), QStringList());
    }

    void comparesVersions_data()
    {
        QTest::addColumn<QByteArray>("tag");
        QTest::addColumn<bool>("newer");
        QTest::newRow("newer") << QByteArray("0.6.1") << true;
        QTest::newRow("with v") << QByteArray("v0.7.0") << true;
        QTest::newRow("numbers, not text") << QByteArray("0.10.0") << true;
        QTest::newRow("the same") << QByteArray("0.6.0") << false;
        QTest::newRow("older") << QByteArray("0.5.9") << false;
    }

    void comparesVersions()
    {
        QFETCH(QByteArray, tag);
        QFETCH(bool, newer);
        release(tag, newHash());
        check(newer ? Updater::Available : Updater::UpToDate);
        QCOMPARE(m_updater->canInstall(), newer);
        QCOMPARE(m_updater->errorString(), QString());
    }

    void reportsProblems_data()
    {
        QTest::addColumn<QByteArray>("answer");
        QTest::newRow("not JSON") << QByteArray("<html>");
        QTest::newRow("no version") << QByteArray("{\"tag_name\": \"latest\"}");
        QTest::newRow("not found") << QByteArray();
    }

    void reportsProblems()
    {
        QFETCH(QByteArray, answer);
        if (!answer.isEmpty())
            m_server->files["/latest"] = answer;
        check(Updater::Idle);
        QVERIFY(!m_updater->errorString().isEmpty());
    }

    void releaseWithoutOurFile()
    {
        release("0.7.0", newHash(), "carat-arm64.dmg");
        check(Updater::Available);
        QVERIFY(!m_updater->canInstall());
        QCOMPARE(m_updater->releasePage(), QUrl("https://example.org/release"));
        m_updater->install();
        QCOMPARE(m_updater->state(), Updater::Available);
    }

    void installs()
    {
        release("0.7.0", newHash());
        check(Updater::Available);
        m_updater->install();
        QTRY_COMPARE(m_updater->state(), Updater::Installed);
        QCOMPARE(contents(Autostart::programPath()), m_newProgram);
        QVERIFY(QFileInfo(Autostart::programPath()).isExecutable());
    }

    void damagedFileIsNotInstalled()
    {
        release("0.7.0", QByteArray(64, '0'));
        check(Updater::Available);
        m_updater->install();
        QTRY_VERIFY(!m_updater->errorString().isEmpty());
        QCOMPARE(m_updater->state(), Updater::Available);
        QCOMPARE(contents(Autostart::programPath()), m_oldProgram);
    }

    void cancels()
    {
        release("0.7.0", newHash());
        m_server->stall = true;
        check(Updater::Available);
        m_updater->install();
        QCOMPARE(m_updater->state(), Updater::Downloading);
        QTest::qWait(200); // some of the file has come
        m_updater->cancelDownload();
        QTRY_COMPARE(m_updater->state(), Updater::Available);
        QCOMPARE(m_updater->errorString(), QString());
        QCOMPARE(contents(Autostart::programPath()), m_oldProgram);
    }

    void asksForThePasswordInAFolderOfRoot()
    {
        release("0.7.0", newHash());
        check(Updater::Available);
        fakePkexec("chmod u+w '" + QFile::encodeName(folder()) + "'; exec \"$@\"");
        m_updater->install();
        QTRY_COMPARE(m_updater->state(), Updater::Installed);
        QCOMPARE(contents(Autostart::programPath()), m_newProgram);
    }

    void passwordDialogClosed()
    {
        release("0.7.0", newHash());
        check(Updater::Available);
        fakePkexec("exit 126");
        QSignalSpy states(m_updater.get(), &Updater::changed);
        m_updater->install();
        // Downloading, Installing, and back.
        QTRY_COMPARE(states.count(), 3);
        QCOMPARE(m_updater->state(), Updater::Available);
        QCOMPARE(m_updater->errorString(), QString());
        QCOMPARE(contents(Autostart::programPath()), m_oldProgram);
    }
};

int runUpdaterTests(int argc, char *argv[])
{
    UpdaterTests tests;
    return QTest::qExec(&tests, argc, argv);
}

#include "tst_updater.moc"
