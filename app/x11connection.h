#ifndef X11CONNECTION_H
#define X11CONNECTION_H

#include <QGuiApplication>

// For the parts that talk to X11 directly (global hotkey, taskbar). CARAT_HAVE_XCB is defined
// where that is possible; x11Connection() is null when the application runs on Wayland.
#if defined(Q_OS_LINUX) && QT_CONFIG(xcb)
#define CARAT_HAVE_XCB 1
#include <xcb/xcb.h>

inline xcb_connection_t *x11Connection()
{
    auto *x11 = qGuiApp ? qGuiApp->nativeInterface<QNativeInterface::QX11Application>() : nullptr;
    return x11 ? x11->connection() : nullptr;
}

inline xcb_window_t x11RootWindow(xcb_connection_t *connection)
{
    return xcb_setup_roots_iterator(xcb_get_setup(connection)).data->root;
}
#endif

#endif // X11CONNECTION_H
