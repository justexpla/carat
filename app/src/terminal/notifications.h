#pragma once

#include <QMap>
#include <QObject>
#include <QPointer>

// Desktop notifications of the programs in the terminals (OSC 9, OSC 777), through the
// org.freedesktop.Notifications service, or those of macOS (MacNotifications). A click on one calls back the terminal that sent it.
class Notifications : public QObject
{
    Q_OBJECT

public:
    static Notifications &instance();

    // source gets its invokeMethod("notificationClicked") when the notification is clicked.
    void show(QObject *source, const QString &title, const QString &body);

private slots:
    void onActionInvoked(uint id, const QString &action);

private:
    Notifications();
    void remember(uint id, QObject *source);
    // Kept after the notification closes: some servers report the click after the closing.
    // Ids grow, so the oldest go first.
    QMap<uint, QPointer<QObject>> m_sources;
};
