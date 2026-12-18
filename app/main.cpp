#include <QApplication>
#include <QDebug>
#include <QDir>
#include <QIcon>
#include <QQmlApplicationEngine>
#include <QQmlContext>
#include <QQuickStyle>
#include <QTextStream>

#include <cstdlib>
#include <cstring>

#include <kdsingleapplication.h>

#include "apptheme.h"
#include "autostart.h"
#include "configfiles.h"
#include "fontlistmodel.h"
#include "fontmanager.h"
#include "globalshortcut.h"
#include "shells.h"
#include "taskbarhint.h"
#include "trayicon.h"

#if defined(Q_OS_MAC)
#include <CoreFoundation/CoreFoundation.h>
#include <QMenu>
#endif

// The value after an option such as "--workdir", or the default without the option (or its value).
static QString optionValue(const QStringList &args, const QString &name, const QString &defaultValue)
{
    const int index = args.indexOf(name);
    return index != -1 && index + 1 < args.size() ? args[index + 1] : defaultValue;
}

// Commands for a carat that is already running; without one, a new launch shows the terminal.
static QByteArray commandFromArguments(int argc, char *argv[])
{
    for (int i = 1; i < argc; i++) {
        if (!strcmp(argv[i], "-e"))
            break;
        if (!strcmp(argv[i], "--toggle"))
            return "toggle";
        if (!strcmp(argv[i], "--show"))
            return "show";
        if (!strcmp(argv[i], "--hide"))
            return "hide";
    }
    return "show";
}

int main(int argc, char *argv[])
{
    // On Wayland carat runs through XWayland: only there can a window put itself at the edge of the
    // screen, above the others and out of the taskbar, as a drop-down terminal does. (QT_QPA_PLATFORM
    // set by the user wins: QT_QPA_PLATFORM=wayland runs it natively, without those.)
    if (GlobalShortcut::isWaylandSession() && qEnvironmentVariableIsEmpty("QT_QPA_PLATFORM")
            && !qEnvironmentVariableIsEmpty("DISPLAY"))
        qputenv("QT_QPA_PLATFORM", "xcb");

    QGuiApplication::setHighDpiScaleFactorRoundingPolicy(Qt::HighDpiScaleFactorRoundingPolicy::Round);

#if defined(Q_OS_MAC)
    // This allows UTF-8 characters usage in OSX.
    setenv("LC_CTYPE", "UTF-8", 1);

    // Ensure key repeat works for letter keys (disable macOS press-and-hold for this app).
    CFPreferencesSetAppValue(CFSTR("ApplePressAndHoldEnabled"), kCFBooleanFalse, kCFPreferencesCurrentApplication);
    CFPreferencesAppSynchronize(kCFPreferencesCurrentApplication);

    // Qt6 macOS default look is still lacking, so let's force Fusion for now
    QQuickStyle::setStyle(QStringLiteral("Fusion"));
#endif

    if (argc>1 && (!strcmp(argv[1],"-h") || !strcmp(argv[1],"--help"))) {
        QTextStream cout(stdout, QIODevice::WriteOnly);
        cout << "Usage: " << argv[0] << " [--toggle|--show|--hide] [--default-settings] [--workdir <dir>] [-p|--profile <prof>] [--hidden] [--verbose] [-h|--help] [-v|--version] [-e <cmd>]" << Qt::endl;
        cout << "  --toggle            Show or hide the running carat (to bind to a key in the system settings, e.g. on Wayland)." << Qt::endl;
        cout << "  --show, --hide      Show or hide the running carat." << Qt::endl;
        cout << "  --default-settings  Run carat with the default settings; the saved ones are left alone." << Qt::endl;
        cout << "  --workdir <dir>     Change working directory to 'dir'" << Qt::endl;
        cout << "  -e <cmd>            Command to execute. This option will catch all following arguments, so use it as the last option." << Qt::endl;
        cout << "  --hidden            Start in the background: the hotkey shows the terminal." << Qt::endl;
        cout << "  -p|--profile <prof> Run carat with the given profile." << Qt::endl;
        cout << "  -h|--help           Print this help." << Qt::endl;
        cout << "  -v|--version        Print the version." << Qt::endl;
        cout << "  --verbose           Print additional information such as profiles and settings." << Qt::endl;
        return 0;
    }

    QString appVersion(QStringLiteral(APP_VERSION));

    if (argc>1 && (!strcmp(argv[1],"-v") || !strcmp(argv[1],"--version"))) {
        QTextStream cout(stdout, QIODevice::WriteOnly);
        cout << "carat " << appVersion << Qt::endl;
        return 0;
    }

    QApplication app(argc, argv);
    app.setAttribute(Qt::AA_MacDontSwapCtrlAndMeta, true);
    app.setApplicationName(QStringLiteral("carat"));
    app.setOrganizationName(QStringLiteral("carat"));
    app.setOrganizationDomain(QStringLiteral("carat"));
    app.setApplicationVersion(appVersion);
    // Terminal windows may be hidden by the hotkey: closing Settings must not quit the app then.
    // The app quits by itself when its last terminal window is closed (ApplicationSettings.close()).
    app.setQuitOnLastWindowClosed(false);

    // Before the shells start: they must not inherit the variables of carat's AppImage.
    Autostart::addToApplicationsMenu();
    Autostart::forgetAppImageEnvironment();

    KDSingleApplication singleApp(QStringLiteral("carat"));

    const QByteArray instanceCommand = commandFromArguments(argc, argv);
    if (!singleApp.isPrimaryInstance()) {
        if (singleApp.sendMessage(instanceCommand))
            return 0;
        qWarning() << "KDSingleApplication: primary not reachable, continuing as independent instance.";
    }

    // Objects given to QML are created before the engine, so that they outlive it: QML bindings
    // using them run until the engine is destroyed.
    ConfigFiles configFiles;
    Shells shells;
    QQmlApplicationEngine engine;

    qmlRegisterType<FontManager>("CoolRetroTerm", 1, 0, "FontManager");
    qmlRegisterType<GlobalShortcut>("CoolRetroTerm", 1, 0, "GlobalShortcut");
    qmlRegisterType<AppTheme>("CoolRetroTerm", 1, 0, "AppTheme");
    qmlRegisterType<Autostart>("CoolRetroTerm", 1, 0, "Autostart");
    qmlRegisterType<TrayIcon>("CoolRetroTerm", 1, 0, "TrayIcon");
    qmlRegisterType<TaskbarHint>("CoolRetroTerm", 1, 0, "TaskbarHint");
    qmlRegisterUncreatableType<FontListModel>("CoolRetroTerm", 1, 0, "FontListModel", "FontListModel is created by FontManager");

    // Window, taskbar and tray icon (for now the one of cool-retro-term), in all its sizes so that
    // each place picks the sharpest one. An icon named "carat" in the desktop theme wins.
    QIcon appIcon;
    for (int size : {32, 64, 128, 256})
        appIcon.addFile(QStringLiteral(":/icons/carat-%1.png").arg(size), QSize(size, size));
#if !defined(Q_OS_MAC)
    app.setWindowIcon(QIcon::fromTheme("carat", appIcon));
#if defined(Q_OS_LINUX)
    QGuiApplication::setDesktopFileName(QStringLiteral("carat"));
#endif
#else
    app.setWindowIcon(appIcon);
#endif

    // Manage command line arguments from the cpp side
    QStringList args = app.arguments();

    // Manage default command
    QStringList cmdList;
    if (args.contains("-e")) {
        cmdList << args.mid(args.indexOf("-e") + 1);
    }
    QVariant command(cmdList.empty() ? QVariant() : cmdList[0]);
    QVariant commandArgs(cmdList.size() <= 1 ? QVariant() : QVariant(cmdList.mid(1)));
    engine.rootContext()->setContextProperty("appVersion", appVersion);
    engine.rootContext()->setContextProperty("defaultCmd", command);
    engine.rootContext()->setContextProperty("defaultCmdArgs", commandArgs);

    engine.rootContext()->setContextProperty("workdir", optionValue(args, "--workdir", QDir::currentPath()));
    engine.rootContext()->setContextProperty("homeDir", QDir::homePath());
    engine.rootContext()->setContextProperty("configFiles", &configFiles);
    engine.rootContext()->setContextProperty("shells", &shells);

    // Manage import paths for Linux and OSX.
    QStringList importPathList = engine.importPathList();
    importPathList.append(QCoreApplication::applicationDirPath() + "/qmltermwidget");
    importPathList.append(QCoreApplication::applicationDirPath() + "/../PlugIns");
    importPathList.append(QCoreApplication::applicationDirPath() + "/../../../qmltermwidget");
    engine.setImportPathList(importPathList);

    engine.load(QUrl(QStringLiteral ("qrc:/main.qml")));

    if (engine.rootObjects().isEmpty()) {
        qDebug() << "Cannot load QML interface";
        return EXIT_FAILURE;
    }

    // Quit the application when the engine closes.
    QObject::connect(&engine, &QQmlApplicationEngine::quit, &app, &QCoreApplication::quit);

    // `carat` launched while already running: the running one shows its window, or does what
    // --toggle, --show or --hide asks.
    auto runCommand = [&engine](const QByteArray &message) {
        QMetaObject::invokeMethod(engine.rootObjects().constFirst(), "runCommand", Qt::QueuedConnection,
                                  Q_ARG(QVariant, QString::fromUtf8(message)));
    };
    QObject::connect(&singleApp, &KDSingleApplication::messageReceived, &app, runCommand);

#if defined(Q_OS_MAC)
    QMenu *dockMenu = new QMenu(nullptr);
    dockMenu->addAction(QObject::tr("Show"), [runCommand]() { runCommand("show"); });
    dockMenu->setAsDockMenu();
#endif

    return app.exec();
}
