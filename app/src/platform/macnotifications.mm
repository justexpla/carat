#include "macnotifications.h"

#include <QCoreApplication>
#include <QDebug>
#include <QMetaObject>

#import <Foundation/Foundation.h>
#import <UserNotifications/UserNotifications.h>

namespace {
std::function<void(uint)> clickHandler;
}

@interface CaratNotificationDelegate : NSObject <UNUserNotificationCenterDelegate>
@end

@implementation CaratNotificationDelegate
// Also while carat is the active application: the notification is of a tab out of sight.
- (void)userNotificationCenter:(UNUserNotificationCenter *)center
       willPresentNotification:(UNNotification *)notification
         withCompletionHandler:(void (^)(UNNotificationPresentationOptions))completionHandler
{
    Q_UNUSED(center);
    Q_UNUSED(notification);
    completionHandler(UNNotificationPresentationOptionBanner | UNNotificationPresentationOptionList
                      | UNNotificationPresentationOptionSound);
}

- (void)userNotificationCenter:(UNUserNotificationCenter *)center
        didReceiveNotificationResponse:(UNNotificationResponse *)response
                 withCompletionHandler:(void (^)(void))completionHandler
{
    Q_UNUSED(center);
    if ([response.actionIdentifier isEqualToString:UNNotificationDefaultActionIdentifier]) {
        const uint id = QString::fromNSString(response.notification.request.identifier).toUInt();
        QMetaObject::invokeMethod(QCoreApplication::instance(), [id] {
            if (clickHandler)
                clickHandler(id);
        }, Qt::QueuedConnection);
    }
    completionHandler();
}
@end

namespace {

// Null outside of carat.app, where macOS has no notifications.
UNUserNotificationCenter *notificationCenter()
{
    static UNUserNotificationCenter *const center = []() -> UNUserNotificationCenter * {
        if (![[NSBundle mainBundle] bundleIdentifier])
            return nullptr;
        UNUserNotificationCenter *created = [UNUserNotificationCenter currentNotificationCenter];
        created.delegate = [[CaratNotificationDelegate alloc] init]; // for as long as carat runs
        return created;
    }();
    return center;
}

} // namespace

void MacNotifications::setClickHandler(std::function<void(uint)> clicked)
{
    clickHandler = std::move(clicked);
    notificationCenter();
}

void MacNotifications::show(uint id, const QString &title, const QString &body)
{
    UNUserNotificationCenter *center = notificationCenter();
    if (!center)
        return;

    UNMutableNotificationContent *content = [[[UNMutableNotificationContent alloc] init] autorelease];
    content.title = title.toNSString();
    content.body = body.toNSString();
    content.sound = [UNNotificationSound defaultSound];
    UNNotificationRequest *request = [UNNotificationRequest requestWithIdentifier:QString::number(id).toNSString()
                                                                          content:content
                                                                          trigger:nil];
    // Asks the user only the first time; later it just tells the answer.
    [center requestAuthorizationWithOptions:UNAuthorizationOptionAlert | UNAuthorizationOptionSound
                          completionHandler:^(BOOL granted, NSError *error) {
        if (error)
            qWarning() << "Notifications:" << QString::fromNSString(error.localizedDescription);
        if (granted)
            [center addNotificationRequest:request withCompletionHandler:nil];
    }];
}
