#include "notifications.h"

#include <QCoreApplication>
#include <QDBusConnection>
#include <QDBusMessage>
#include <QDBusPendingCallWatcher>
#include <QDBusPendingReply>
#include <QVariantMap>

namespace {

const QString kService = QStringLiteral("org.freedesktop.Notifications");
const QString kPath = QStringLiteral("/org/freedesktop/Notifications");
const QString kInterface = QStringLiteral("org.freedesktop.Notifications");

} // namespace

Notifications &Notifications::instance()
{
    // Owned by the application, so that it goes before the D-Bus connection does.
    static Notifications *notifications = [] {
        auto created = new Notifications();
        created->setParent(QCoreApplication::instance());
        return created;
    }();
    return *notifications;
}

Notifications::Notifications()
{
    QDBusConnection bus = QDBusConnection::sessionBus();
    bus.connect(kService, kPath, kInterface, QStringLiteral("ActionInvoked"), this, SLOT(onActionInvoked(uint,QString)));
}

void Notifications::show(QObject *source, const QString &title, const QString &body)
{
    QDBusMessage message = QDBusMessage::createMethodCall(kService, kPath, kInterface, QStringLiteral("Notify"));
    QVariantMap hints;
    hints.insert(QStringLiteral("desktop-entry"), QStringLiteral("carat"));
    // "default" is the click on the notification itself.
    message << QStringLiteral("carat") << quint32(0) << QStringLiteral("carat") << title << body
            << QStringList { QStringLiteral("default"), tr("Show") } << hints << qint32(-1);

    auto watcher = new QDBusPendingCallWatcher(QDBusConnection::sessionBus().asyncCall(message), this);
    QPointer<QObject> sender(source);
    connect(watcher, &QDBusPendingCallWatcher::finished, this, [this, watcher, sender] {
        QDBusPendingReply<uint> reply = *watcher;
        if (!reply.isError() && sender) {
            m_sources.insert(reply.value(), sender);
            while (m_sources.size() > 64)
                m_sources.erase(m_sources.begin());
        }
        watcher->deleteLater();
    });
}

void Notifications::onActionInvoked(uint id, const QString &action)
{
    const QPointer<QObject> source = m_sources.take(id);
    if (source && action == QLatin1String("default"))
        QMetaObject::invokeMethod(source, "notificationClicked");
}
