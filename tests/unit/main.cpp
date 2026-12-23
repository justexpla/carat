// carat_tests <suite> [options of Qt Test]
// Every suite runs in a home folder of its own: the tests write carat's files.

#include "suites.h"

#include "configfiles.h"
#include "shells.h"
#include "translator.h"

#include <QApplication>
#include <QDir>
#include <QFile>
#include <QQmlContext>
#include <QQmlEngine>
#include <QTemporaryDir>
#include <QtQuickTest>

// What main.cpp gives to QML.
class QmlSetup : public QObject
{
    Q_OBJECT

public slots:
    void qmlEngineAvailable(QQmlEngine *engine)
    {
        engine->rootContext()->setContextProperty("appVersion", "0.6.0");
        engine->rootContext()->setContextProperty("homeDir", QDir::homePath());
        engine->rootContext()->setContextProperty("configFiles", &m_configFiles);
        engine->rootContext()->setContextProperty("shells", &m_shells);
        engine->rootContext()->setContextProperty("translator", &m_translator);
    }

private:
    ConfigFiles m_configFiles;
    Shells m_shells;
    Translator m_translator;
};

int main(int argc, char *argv[])
{
    const QByteArray suite = argc > 1 ? argv[1] : "";
    for (int i = 1; i + 1 < argc; i++)
        argv[i] = argv[i + 1];
    argc = qMax(1, argc - 1);

    QTemporaryDir home;
    qputenv("HOME", QFile::encodeName(home.path()));
    for (const char *name : { "XDG_CONFIG_HOME", "XDG_STATE_HOME", "XDG_DATA_HOME", "XDG_CACHE_HOME" })
        qunsetenv(name);
    qputenv("QT_QPA_PLATFORM", "offscreen");
    qputenv("QT_QUICK_BACKEND", "software");

    if (suite == "qml") {
        QmlSetup setup;
        return quick_test_main_with_setup(argc, argv, "qml", QML_TESTS_DIR, &setup);
    }
    // Before Autostart::programPath() is first asked for.
    if (suite == "updater")
        qputenv("APPIMAGE", QFile::encodeName(home.filePath("apps/carat.AppImage")));

    QApplication app(argc, argv);
    app.setApplicationName("carat");
    app.setApplicationVersion("0.6.0");
    if (suite == "platform")
        return runPlatformTests(argc, argv);
    if (suite == "terminal")
        return runTerminalTests(argc, argv);
    if (suite == "updater")
        return runUpdaterTests(argc, argv);
    qCritical("Usage: carat_tests platform|terminal|updater|qml [options]");
    return 2;
}

#include "main.moc"
