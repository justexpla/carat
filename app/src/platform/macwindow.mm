#include "macwindow.h"

#include <QWindow>

#import <AppKit/AppKit.h>

namespace {

NSWindow *nativeWindow(QWindow *window)
{
    return [reinterpret_cast<NSView *>(window->winId()) window];
}

} // namespace

void MacWindow::setDockIcon(bool visible)
{
    const NSApplicationActivationPolicy policy
            = visible ? NSApplicationActivationPolicyRegular : NSApplicationActivationPolicyAccessory;
    if ([NSApp activationPolicy] != policy)
        [NSApp setActivationPolicy:policy];
}

void MacWindow::showOnAllSpaces(QWindow *window)
{
    NSWindow *native = nativeWindow(window);
    NSWindowCollectionBehavior behavior = native.collectionBehavior;
    // Each of these excludes the ones added below.
    behavior &= ~(NSWindowCollectionBehaviorMoveToActiveSpace | NSWindowCollectionBehaviorFullScreenPrimary
                  | NSWindowCollectionBehaviorFullScreenNone);
    behavior |= NSWindowCollectionBehaviorCanJoinAllSpaces | NSWindowCollectionBehaviorFullScreenAuxiliary;
    native.collectionBehavior = behavior;
}

void MacWindow::unhideApplication()
{
    if ([NSApp isHidden])
        [NSApp unhideWithoutActivation];
}

void MacWindow::activate(QWindow *window)
{
    [NSApp activateIgnoringOtherApps:YES];
    [nativeWindow(window) makeKeyAndOrderFront:nil];
}

void MacWindow::hideApplication()
{
    if ([NSApp isActive])
        [NSApp hide:nil];
}
