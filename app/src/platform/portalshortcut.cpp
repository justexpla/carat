#include "portalshortcut.h"

#include <QDBusArgument>
#include <QDBusConnection>
#include <QDBusInterface>
#include <QDBusMessage>
#include <QDBusMetaType>
#include <QDBusPendingCallWatcher>
#include <QDBusPendingReply>
#include <QDBusVariant>
#include <QKeySequence>

namespace {

const QString kService = QStringLiteral("org.freedesktop.portal.Desktop");
const QString kPath = QStringLiteral("/org/freedesktop/portal/desktop");
const QString kInterface = QStringLiteral("org.freedesktop.portal.GlobalShortcuts");
const QString kShortcutId = QStringLiteral("toggle");

// One shortcut as the portal takes it: (sa{sv}).
struct PortalShortcutEntry
{
    QString id;
    QVariantMap properties;
};

QDBusArgument &operator<<(QDBusArgument &argument, const PortalShortcutEntry &entry)
{
    argument.beginStructure();
    argument << entry.id << entry.properties;
    argument.endStructure();
    return argument;
}

const QDBusArgument &operator>>(const QDBusArgument &argument, PortalShortcutEntry &entry)
{
    argument.beginStructure();
    argument >> entry.id >> entry.properties;
    argument.endStructure();
    return argument;
}

} // namespace

Q_DECLARE_METATYPE(PortalShortcutEntry)

namespace {

// A key in the format of the portal ("CTRL+SHIFT+F12", "LOGO+grave"), from Qt's ("Ctrl+Shift+F12").
QString portalTrigger(const QString &sequence)
{
    const QKeySequence keys = QKeySequence::fromString(sequence, QKeySequence::PortableText);
    if (keys.count() != 1)
        return QString();
    const QKeyCombination combination = keys[0];
    QStringList parts;
    const Qt::KeyboardModifiers modifiers = combination.keyboardModifiers();
    if (modifiers & Qt::ControlModifier)
        parts << QStringLiteral("CTRL");
    if (modifiers & Qt::AltModifier)
        parts << QStringLiteral("ALT");
    if (modifiers & Qt::ShiftModifier)
        parts << QStringLiteral("SHIFT");
    if (modifiers & Qt::MetaModifier)
        parts << QStringLiteral("LOGO");

    const int key = combination.key();
    QString name;
    if (key >= Qt::Key_F1 && key <= Qt::Key_F35)
        name = QStringLiteral("F%1").arg(key - Qt::Key_F1 + 1);
    else if ((key >= Qt::Key_A && key <= Qt::Key_Z) || (key >= Qt::Key_0 && key <= Qt::Key_9))
        name = QChar(key).toLower();
    else {
        static const QHash<int, QString> names = {
            { Qt::Key_QuoteLeft, QStringLiteral("grave") }, { Qt::Key_Space, QStringLiteral("space") },
            { Qt::Key_Return, QStringLiteral("Return") }, { Qt::Key_Escape, QStringLiteral("Escape") },
            { Qt::Key_Tab, QStringLiteral("Tab") }, { Qt::Key_PageUp, QStringLiteral("Page_Up") },
            { Qt::Key_PageDown, QStringLiteral("Page_Down") }, { Qt::Key_Home, QStringLiteral("Home") },
            { Qt::Key_End, QStringLiteral("End") }, { Qt::Key_Insert, QStringLiteral("Insert") },
            { Qt::Key_Delete, QStringLiteral("Delete") }, { Qt::Key_Pause, QStringLiteral("Pause") },
            { Qt::Key_Print, QStringLiteral("Print") }, { Qt::Key_Minus, QStringLiteral("minus") },
            { Qt::Key_Equal, QStringLiteral("equal") }, { Qt::Key_Comma, QStringLiteral("comma") },
            { Qt::Key_Period, QStringLiteral("period") }, { Qt::Key_Slash, QStringLiteral("slash") },
            { Qt::Key_Backslash, QStringLiteral("backslash") }, { Qt::Key_Semicolon, QStringLiteral("semicolon") },
            { Qt::Key_Apostrophe, QStringLiteral("apostrophe") },
            { Qt::Key_BracketLeft, QStringLiteral("bracketleft") },
            { Qt::Key_BracketRight, QStringLiteral("bracketright") },
        };
        name = names.value(key);
    }
    if (name.isEmpty())
        return QString();
    parts << name;
    return parts.join(QLatin1Char('+'));
}

// The object path where the portal answers a request made with this token.
QString requestPath(const QString &token)
{
    QString sender = QDBusConnection::sessionBus().baseService();
    sender.remove(0, 1).replace(QLatin1Char('.'), QLatin1Char('_'));
    return QStringLiteral("/org/freedesktop/portal/desktop/request/%1/%2").arg(sender, token);
}

// Waits for the Response of one portal request.
class PendingRequest : public QObject
{
    Q_OBJECT
public:
    PendingRequest(const QString &path, std::function<void(uint, const QVariantMap &)> done, QObject *parent)
        : QObject(parent), m_path(path), m_done(std::move(done))
    {
        listen(path);
    }

    // The portal may answer elsewhere than predicted (old versions): follow it there.
    void moveTo(const QString &path)
    {
        if (path == m_path)
            return;
        QDBusConnection::sessionBus().disconnect(QString(), m_path, QStringLiteral("org.freedesktop.portal.Request"),
                                                 QStringLiteral("Response"), this, SLOT(response(uint, QVariantMap)));
        m_path = path;
        listen(path);
    }

public slots:
    void response(uint code, const QVariantMap &results)
    {
        if (m_done)
            m_done(code, results);
        deleteLater();
    }

    void fail()
    {
        response(2, QVariantMap());
    }

private:
    void listen(const QString &path)
    {
        QDBusConnection::sessionBus().connect(QString(), path, QStringLiteral("org.freedesktop.portal.Request"),
                                              QStringLiteral("Response"), this, SLOT(response(uint, QVariantMap)));
    }

    QString m_path;
    std::function<void(uint, const QVariantMap &)> m_done;
};

} // namespace

PortalShortcut::PortalShortcut(QObject *parent)
    : QObject(parent)
{
    qDBusRegisterMetaType<PortalShortcutEntry>();
    qDBusRegisterMetaType<QList<PortalShortcutEntry>>();

    QDBusConnection bus = QDBusConnection::sessionBus();
    if (!bus.isConnected())
        return;

    // Outside a sandbox the portal knows the application only if it says who it is, and some
    // desktops (KDE) keep hotkeys per application. Portals before 1.19 do not have this; fine.
    QDBusMessage registerCall = QDBusMessage::createMethodCall(
            kService, kPath, QStringLiteral("org.freedesktop.host.portal.Registry"), QStringLiteral("Register"));
    registerCall << QStringLiteral("carat") << QVariantMap();
    bus.call(registerCall, QDBus::Block, 2000);

    QDBusMessage versionCall = QDBusMessage::createMethodCall(
            kService, kPath, QStringLiteral("org.freedesktop.DBus.Properties"), QStringLiteral("Get"));
    versionCall << kInterface << QStringLiteral("version");
    const QDBusMessage reply = bus.call(versionCall, QDBus::Block, 2000);
    if (reply.type() == QDBusMessage::ReplyMessage && !reply.arguments().isEmpty())
        m_version = reply.arguments().constFirst().value<QDBusVariant>().variant().toUInt();
    if (!available())
        return;

    bus.connect(kService, kPath, kInterface, QStringLiteral("Activated"), this,
                SLOT(onActivated(QDBusObjectPath, QString, qulonglong, QVariantMap)));
    bus.connect(kService, kPath, kInterface, QStringLiteral("ShortcutsChanged"), this,
                SLOT(onShortcutsChanged(QDBusMessage)));
}

void PortalShortcut::request(const QString &method, const QVariantList &arguments, const QVariantMap &options,
                             std::function<void(uint, const QVariantMap &)> done)
{
    const QString token = QStringLiteral("carat%1").arg(++m_nextToken);
    QVariantMap allOptions = options;
    allOptions.insert(QStringLiteral("handle_token"), token);

    auto *pending = new PendingRequest(requestPath(token), std::move(done), this);
    QDBusMessage call = QDBusMessage::createMethodCall(kService, kPath, kInterface, method);
    call.setArguments(arguments + QVariantList{ allOptions });
    auto *watcher = new QDBusPendingCallWatcher(QDBusConnection::sessionBus().asyncCall(call), pending);
    connect(watcher, &QDBusPendingCallWatcher::finished, pending, [pending](QDBusPendingCallWatcher *watcher) {
        const QDBusPendingReply<QDBusObjectPath> reply = *watcher;
        watcher->deleteLater();
        if (reply.isError())
            pending->fail();
        else
            pending->moveTo(reply.value().path());
    });
}

void PortalShortcut::createSession(std::function<void()> done)
{
    if (!m_session.isEmpty()) {
        done();
        return;
    }
    const QVariantMap options{ { QStringLiteral("session_handle_token"), QStringLiteral("carat") } };
    request(QStringLiteral("CreateSession"), {}, options, [this, done](uint code, const QVariantMap &results) {
        if (code != 0) {
            setError(tr("The desktop did not allow a global hotkey."));
            return;
        }
        const QVariant handle = results.value(QStringLiteral("session_handle"));
        m_session = handle.canConvert<QDBusObjectPath>() ? handle.value<QDBusObjectPath>().path() : handle.toString();
        done();
    });
}

void PortalShortcut::bind(const QString &preferredSequence)
{
    if (!available() || m_bindRequested)
        return;
    m_bindRequested = true;
    m_preferred = preferredSequence;
    createSession([this]() {
        // Already bound in an earlier run: the desktop kept it, and asks nothing.
        request(QStringLiteral("ListShortcuts"), { QVariant::fromValue(QDBusObjectPath(m_session)) }, {},
                [this](uint code, const QVariantMap &results) {
            if (code == 0)
                readShortcuts(results.value(QStringLiteral("shortcuts")));
            if (!m_trigger.isEmpty())
                return;

            QVariantMap properties{ { QStringLiteral("description"), tr("Show or hide the terminal") } };
            const QString trigger = portalTrigger(m_preferred);
            if (!trigger.isEmpty())
                properties.insert(QStringLiteral("preferred_trigger"), trigger);
            const QList<PortalShortcutEntry> shortcuts{ { kShortcutId, properties } };
            request(QStringLiteral("BindShortcuts"),
                    { QVariant::fromValue(QDBusObjectPath(m_session)), QVariant::fromValue(shortcuts), QString() }, {},
                    [this](uint code, const QVariantMap &results) {
                if (code == 0) {
                    setError(QString());
                    readShortcuts(results.value(QStringLiteral("shortcuts")));
                } else {
                    setError(tr("The hotkey was not set."));
                }
            });
        });
    });
}

void PortalShortcut::configure()
{
    if (!canConfigure() || m_session.isEmpty())
        return;
    QDBusMessage call = QDBusMessage::createMethodCall(kService, kPath, kInterface, QStringLiteral("ConfigureShortcuts"));
    call << QVariant::fromValue(QDBusObjectPath(m_session)) << QString() << QVariantMap();
    QDBusConnection::sessionBus().asyncCall(call);
}

void PortalShortcut::readShortcuts(const QVariant &shortcuts)
{
    QList<PortalShortcutEntry> entries;
    if (shortcuts.canConvert<QDBusArgument>())
        shortcuts.value<QDBusArgument>() >> entries;
    else
        entries = shortcuts.value<QList<PortalShortcutEntry>>();
    for (const PortalShortcutEntry &entry : entries) {
        if (entry.id != kShortcutId)
            continue;
        const QString trigger = entry.properties.value(QStringLiteral("trigger_description")).toString();
        if (trigger != m_trigger) {
            m_trigger = trigger;
            emit changed();
        }
    }
}

void PortalShortcut::onActivated(const QDBusObjectPath &session, const QString &id, qulonglong timestamp,
                                 const QVariantMap &options)
{
    Q_UNUSED(timestamp);
    Q_UNUSED(options);
    if (session.path() == m_session && id == kShortcutId)
        emit activated();
}

void PortalShortcut::onShortcutsChanged(const QDBusMessage &message)
{
    const QVariantList arguments = message.arguments();
    if (arguments.size() < 2 || arguments.at(0).value<QDBusObjectPath>().path() != m_session)
        return;
    readShortcuts(arguments.at(1));
}

void PortalShortcut::setError(const QString &error)
{
    if (m_errorString == error)
        return;
    m_errorString = error;
    emit changed();
}

#include "portalshortcut.moc"
