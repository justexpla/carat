#include "macwindow.h"

#include <QWindow>

#import <AppKit/AppKit.h>

// The "reopen" event macOS sends to an application that is opened while running.
@interface CaratReopenHandler : NSObject {
@public
    std::function<void()> handler;
}
- (void)install;
- (void)reopen:(NSAppleEventDescriptor *)event withReply:(NSAppleEventDescriptor *)reply;
@end

@implementation CaratReopenHandler
- (void)install
{
    [[NSAppleEventManager sharedAppleEventManager] setEventHandler:self
                                                       andSelector:@selector(reopen:withReply:)
                                                     forEventClass:kCoreEventClass
                                                        andEventID:kAEReopenApplication];
}
- (void)reopen:(NSAppleEventDescriptor *)event withReply:(NSAppleEventDescriptor *)reply
{
    Q_UNUSED(event);
    Q_UNUSED(reply);
    handler();
}
@end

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

void MacWindow::disableSystemResize(QWindow *window)
{
    NSWindow *native = nativeWindow(window);
    native.styleMask &= ~NSWindowStyleMaskResizable;
}

void MacWindow::unhideApplication()
{
    if ([NSApp isHidden])
        [NSApp unhideWithoutActivation];
}

void MacWindow::activate(QWindow *window)
{
    // Hidden with Cmd+H, its window is still a visible one for Qt.
    if ([NSApp isHidden])
        [NSApp unhide:nil];
    [NSApp activateIgnoringOtherApps:YES];
    [nativeWindow(window) makeKeyAndOrderFront:nil];
}

void MacWindow::hideApplication()
{
    if ([NSApp isActive])
        [NSApp hide:nil];
}

void MacWindow::onReopen(std::function<void()> handler)
{
    static CaratReopenHandler *reopenHandler = [[CaratReopenHandler alloc] init];
    reopenHandler->handler = std::move(handler);
    // Once launched: at the end of the launch NSApplication sets a handler of its own.
    if ([[NSRunningApplication currentApplication] isFinishedLaunching]) {
        [reopenHandler install];
        return;
    }
    [[NSNotificationCenter defaultCenter] addObserverForName:NSApplicationDidFinishLaunchingNotification
                                                      object:nil
                                                       queue:nil
                                                  usingBlock:^(NSNotification *) { [reopenHandler install]; }];
}

bool MacWindow::optionPressed()
{
    NSEvent *event = [NSApp currentEvent];
    return event && (event.type == NSEventTypeKeyDown || event.type == NSEventTypeKeyUp)
            && (event.modifierFlags & NSEventModifierFlagOption);
}

void MacWindow::preventAppNap()
{
    // Lasts for as long as the returned object does: until carat quits.
    [[[NSProcessInfo processInfo] beginActivityWithOptions:NSActivityUserInitiatedAllowingIdleSystemSleep
                                                    reason:@"Reading the output of programs"] retain];
}
