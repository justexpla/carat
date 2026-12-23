#include <QApplication>
#include <QDebug>
#include <QDir>
#include <QIcon>
#include <QQmlApplicationEngine>
#include <QQmlContext>
#include <QQuickStyle>
#include <QTextStream>

#include <cstdio>
#include <cstdlib>
#include <cstring>

#include <kdsingleapplication.h>

#include "autostart.h"
#include "configfiles.h"
#include "globalshortcut.h"
#include "shells.h"
#include "translator.h"

#if defined(Q_OS_MAC)
#include <CoreFoundation/CoreFoundation.h>
#include <QLocale>
#include <QMenu>
#include <xlocale.h>
#include "macwindow.h"

// Applications get no locale from macOS, only the terminals give one to their shells. A full name
// such as ru_RU.UTF-8, as Terminal does: ssh passes it on, and Linux knows no "UTF-8" alone.
static void setLocaleOfShells()
{
    for (const char *name : { "LC_ALL", "LC_CTYPE", "LANG" }) {
        if (!qEnvironmentVariableIsEmpty(name))
            return;
    }
    QByteArray name = QLocale::system().name().toLatin1() + ".UTF-8";
    // Not every pair of a language and a region is a locale, e.g. English in Russia.
    if (locale_t locale = newlocale(LC_ALL_MASK, name.constData(), nullptr))
        freelocale(locale);
    else
        name = "en_US.UTF-8";
    qputenv("LANG", name);
}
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

// The logo of --help: block and box drawing characters only, which carat draws itself (see
// terminal/boxdrawing.cpp) and other terminals have too.
static const char *const kHelpTitle[] = {
    " ██████╗ █████╗ ██████╗  █████╗ ████████╗",
    "██╔════╝██╔══██╗██╔══██╗██╔══██╗╚══██╔══╝",
    "██║     ███████║██████╔╝███████║   ██║",
    "██║     ██╔══██║██╔══██╗██╔══██║   ██║",
    "╚██████╗██║  ██║██║  ██║██║  ██║   ██║",
    " ╚═════╝╚═╝  ╚═╝╚═╝  ╚═╝╚═╝  ╚═╝   ╚═╝",
};

static const char *const kHelpDiamond[] = {
    "           ▄▄▄▄▄▄▄▄▄▄▄▄▄▄",
    "          ▗▛▙  ▝▀▀▗▄▄    ▟▀▀▚▄▖",
    "          ▟ ▜▖       ▝▀██     ▝▀▄▖",
    "         ▗▌  ▙      ▗▄▀ ▝▙       ▝▜▄",
    "         ▟   ▐▖   ▗▟▀    ▝▙        ▝▜▄",
    "        ▗▌    ▙ ▗▞▘      ▗▄█▖        ▝▚",
    "        ▟     ▐██ ▝▀▀▀▀▀▘ ▗▛▝▚▖        ▜▖",
    "       ▗▌    ▗▛▝▙        ▗▘   ▝▚▖       ▜▖",
    "       ▟    ▗▛   ▀▄     ▟▘   ▄▖▀▛▀▄▖     █▖",
    "      ▗▌   ▗▛     ▝▚▖  ▟▘▗▄▝▀  ▐▌   ▀▚▄▄▀▐▌",
    "      ▟   ▗▛        ▝▙▟▌▀▘     ▐     ▄▀▙  ▌",
    "     ▗▌  ▗▛         ▄▀▀▚▖      █   ▄▛  ▝▌ █",
    "     ▟   ▛        ▄▀    ▝▜▄   ▗▌ ▗▞▘    ▜▖█",
    "    ▗▌  ▞       ▄▀         ▀▄▖▐▙▞▘       ▙▐",
    "    █  ▟      ▄▀             ▟█▙▄▄       ▝█▖",
    "   ▐▌ ▟▘    ▄▀          ▗▄▞▀▘     ▝▀▀▀▗▄▄▖▜▌",
    "   █ ▟▘   ▄▀        ▗▄▝▀▘           ▗▄▄▄▝▀▀▘",
    "  ▐▌▟▘  ▄▀      ▄▄▀▀         ▄▄▄ ▀▀▀",
    "  █▟▘ ▄▀    ▄▖▀▀     ▄▄▄▖▀▀▀",
    " ▐█▘▄▀ ▗▄▞▀▘ ▗▄▄▖▀▀▀▘",
    " █▙█▄▟█▙▖▝▀▀▘",
    "▝▀▀▀▀",
};

static const char *const kHelpOptions =
    "Usage: carat [options] [-e <cmd>]\n"
    "\n"
    "  --toggle             Show or hide the running carat (bind it to a key in the\n"
    "                       system settings, e.g. on Wayland)\n"
    "  --show, --hide       Show or hide the running carat\n"
    "  --hidden             Start in the background: the hotkey shows the terminal\n"
    "  -p, --profile <prof> Run carat with the given profile\n"
    "  --workdir <dir>      Start in the directory <dir>\n"
    "  --default-settings   Run with the default settings\n"
    "  --no-welcome         Do not show the window of the first start\n"
    "  -e <cmd>             Run <cmd>; takes all the following arguments\n"
    "  --verbose            Print more: profiles, settings\n"
    "  -v, --version        Print the version\n"
    "  -h, --help           Print this help\n";

// Columns of a UTF-8 line whose characters are all one column wide, as the logo's are.
static int columns(const char *line)
{
    int n = 0;
    for (const char *c = line; *c; c++)
        n += (*c & 0xC0) != 0x80; // count the first byte of each character
    return n;
}

template <size_t N>
static void printLines(const char *const (&lines)[N])
{
    for (const char *line : lines)
        std::printf("%s\n", line);
}

static void printHelp()
{
    std::printf("\n");
    printLines(kHelpTitle);
    std::printf("\n");
    printLines(kHelpDiamond);
    std::printf("\n");
    int width = 0; // the separator is as wide as the diamond
    for (const char *line : kHelpDiamond)
        width = qMax(width, columns(line));
    for (int i = 0; i < width; i++)
        std::printf("─");
    std::printf("\n\n%s", kHelpOptions);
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
    setLocaleOfShells();

    // Ensure key repeat works for letter keys (disable macOS press-and-hold for this app).
    CFPreferencesSetAppValue(CFSTR("ApplePressAndHoldEnabled"), kCFBooleanFalse, kCFPreferencesCurrentApplication);
    CFPreferencesAppSynchronize(kCFPreferencesCurrentApplication);

    // Qt6 macOS default look is still lacking, so let's force Fusion for now
    QQuickStyle::setStyle(QStringLiteral("Fusion"));
#endif

    if (argc>1 && (!strcmp(argv[1],"-h") || !strcmp(argv[1],"--help"))) {
        printHelp();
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
    Translator translator;
    QQmlApplicationEngine engine;
    translator.setEngine(&engine);

#if !defined(Q_OS_MAC) // there it is the icon of carat.app
    // Window, taskbar and tray icon, in all its sizes so that
    // each place picks the sharpest one. An icon named "carat" in the desktop theme wins.
    QIcon appIcon;
    for (int size : {32, 64, 128, 256})
        appIcon.addFile(QStringLiteral(":/icons/carat-%1.png").arg(size), QSize(size, size));
    app.setWindowIcon(QIcon::fromTheme("carat", appIcon));
#if defined(Q_OS_LINUX)
    QGuiApplication::setDesktopFileName(QStringLiteral("carat"));
#endif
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
    engine.rootContext()->setContextProperty("engineVersion", QStringLiteral(GHOSTTY_VT_VERSION));
    engine.rootContext()->setContextProperty("qtVersion", QString::fromLatin1(qVersion()));
    engine.rootContext()->setContextProperty("defaultCmd", command);
    engine.rootContext()->setContextProperty("defaultCmdArgs", commandArgs);

    QString startFolder = QDir::currentPath();
#if defined(Q_OS_MAC)
    // Started from Finder, the Dock or Spotlight.
    if (startFolder == QLatin1String("/"))
        startFolder = QDir::homePath();
#endif
    engine.rootContext()->setContextProperty("workdir", optionValue(args, "--workdir", startFolder));
    engine.rootContext()->setContextProperty("homeDir", QDir::homePath());
    engine.rootContext()->setContextProperty("configFiles", &configFiles);
    engine.rootContext()->setContextProperty("shells", &shells);
    engine.rootContext()->setContextProperty("translator", &translator);

    engine.loadFromModule("Carat", "Main");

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
    MacWindow::onReopen([runCommand]() { runCommand("show"); });
    MacWindow::preventAppNap();

    QMenu *dockMenu = new QMenu(nullptr);
    dockMenu->addAction(QObject::tr("Show"), [runCommand]() { runCommand("show"); });
    dockMenu->setAsDockMenu();
#endif

    return app.exec();
}
