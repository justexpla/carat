#ifndef MACNOTIFICATIONS_H
#define MACNOTIFICATIONS_H

#include <QString>

#include <functional>

// Notifications of macOS. The first one makes macOS ask the user whether carat may show them.
// Used by Notifications.
namespace MacNotifications {

// clicked gets the id of a notification that was clicked, in the main thread.
void setClickHandler(std::function<void(uint id)> clicked);

void show(uint id, const QString &title, const QString &body);

} // namespace MacNotifications

#endif // MACNOTIFICATIONS_H
