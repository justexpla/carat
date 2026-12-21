#include "taskbarhint.h"
#include "x11connection.h"
#ifdef Q_OS_MACOS
#include "macwindow.h"
#endif

#include <QEvent>
#include <QScreen>

#include <algorithm>
#include <cstdlib>
#include <cstring>
#include <vector>

namespace {

#ifdef CARAT_HAVE_XCB
xcb_atom_t internAtom(xcb_connection_t *connection, const char *name)
{
    xcb_intern_atom_reply_t *reply = xcb_intern_atom_reply(
            connection, xcb_intern_atom(connection, 0, uint16_t(strlen(name)), name), nullptr);
    if (!reply)
        return XCB_ATOM_NONE;
    const xcb_atom_t atom = reply->atom;
    free(reply);
    return atom;
}

// The window manager drops _NET_WM_STATE when a window is hidden. Before it is shown again the
// property is written directly; Qt merges its own states (above, fullscreen...) into it on show.
void setStateOnUnmappedWindow(xcb_connection_t *connection, xcb_window_t window, xcb_atom_t netWmState,
                              const std::vector<xcb_atom_t> &states, bool add)
{
    std::vector<xcb_atom_t> atoms;
    xcb_get_property_reply_t *reply = xcb_get_property_reply(
            connection,
            xcb_get_property(connection, 0, window, netWmState, XCB_ATOM_ATOM, 0, 1024),
            nullptr);
    if (reply) {
        if (reply->format == 32 && reply->type == XCB_ATOM_ATOM) {
            const auto *data = static_cast<const xcb_atom_t *>(xcb_get_property_value(reply));
            atoms.assign(data, data + xcb_get_property_value_length(reply) / sizeof(xcb_atom_t));
        }
        free(reply);
    }

    for (xcb_atom_t state : states) {
        auto it = std::find(atoms.begin(), atoms.end(), state);
        if (add && it == atoms.end())
            atoms.push_back(state);
        else if (!add && it != atoms.end())
            atoms.erase(it);
    }

    xcb_change_property(connection, XCB_PROP_MODE_REPLACE, window, netWmState, XCB_ATOM_ATOM, 32,
                        uint32_t(atoms.size()), atoms.data());
}

// A mapped window asks the window manager, as EWMH prescribes.
void requestState(xcb_connection_t *connection, xcb_window_t window, xcb_atom_t netWmState,
                  xcb_atom_t first, xcb_atom_t second, bool add)
{
    xcb_client_message_event_t event = {};
    event.response_type = XCB_CLIENT_MESSAGE;
    event.format = 32;
    event.window = window;
    event.type = netWmState;
    event.data.data32[0] = add ? 1 : 0; // _NET_WM_STATE_ADD / _NET_WM_STATE_REMOVE
    event.data.data32[1] = first;
    event.data.data32[2] = second;
    event.data.data32[3] = 1; // request from a normal application

    xcb_send_event(connection, 0, x11RootWindow(connection),
                   XCB_EVENT_MASK_SUBSTRUCTURE_REDIRECT | XCB_EVENT_MASK_SUBSTRUCTURE_NOTIFY,
                   reinterpret_cast<const char *>(&event));
}
#endif

} // namespace

TaskbarHint::TaskbarHint(QObject *parent)
    : QObject(parent)
{
}

QWindow *TaskbarHint::window() const
{
    return m_window;
}

void TaskbarHint::setWindow(QWindow *window)
{
    if (m_window == window)
        return;
    if (m_window) {
        m_window->removeEventFilter(this);
        m_window->disconnect(this);
    }
    m_window = window;
    if (m_window) {
        m_window->installEventFilter(this);
        connect(m_window, &QWindow::screenChanged, this, &TaskbarHint::watchScreen);
    }
    emit windowChanged();
    watchScreen();
    apply();
}

QRect TaskbarHint::availableArea() const
{
    return m_window && m_window->screen() ? m_window->screen()->availableGeometry() : QRect();
}

void TaskbarHint::watchScreen()
{
    disconnect(m_screenConnection);
    if (m_window && m_window->screen()) {
        m_screenConnection = connect(m_window->screen(), &QScreen::availableGeometryChanged,
                                     this, &TaskbarHint::availableAreaChanged);
    }
    emit availableAreaChanged();
}

bool TaskbarHint::skipTaskbar() const
{
    return m_skipTaskbar;
}

void TaskbarHint::setSkipTaskbar(bool skipTaskbar)
{
    if (m_skipTaskbar == skipTaskbar)
        return;
    m_skipTaskbar = skipTaskbar;
    emit skipTaskbarChanged();
    apply();
}

void TaskbarHint::componentComplete()
{
    m_complete = true;
    apply();
}

bool TaskbarHint::eventFilter(QObject *watched, QEvent *event)
{
    // QWindow gets the Show event before it is mapped: the state is in place before the window
    // manager sees the window, so no taskbar button flashes.
    if (watched == m_window && event->type() == QEvent::Show) {
#ifdef Q_OS_MACOS
        MacWindow::unhideApplication();
        MacWindow::showOnAllSpaces(m_window);
        MacWindow::disableSystemResize(m_window);
#endif
        apply();
        m_askWhenExposed = true;
    }
    // The very first time the window is shown the window manager (muffin, mutter) ignores that
    // state: once the window is on screen it is asked again, the way a mapped window should be.
    if (watched == m_window && event->type() == QEvent::Expose && m_askWhenExposed && m_window->isExposed()) {
        m_askWhenExposed = false;
        apply();
    }
#ifdef Q_OS_MACOS
    // Later: the window may be shown again at once, or be the first of several to close.
    if (watched == m_window && event->type() == QEvent::Hide) {
        QMetaObject::invokeMethod(this, []() {
            const auto windows = QGuiApplication::topLevelWindows();
            if (std::none_of(windows.begin(), windows.end(), [](QWindow *window) { return window->isVisible(); }))
                MacWindow::hideApplication();
        }, Qt::QueuedConnection);
    }
#endif
    return QObject::eventFilter(watched, event);
}

void TaskbarHint::activate()
{
    if (!m_window)
        return;
    m_window->requestActivate();
#ifdef Q_OS_MACOS
    MacWindow::activate(m_window);
#endif
#ifdef CARAT_HAVE_XCB
    if (!x11Connection())
        return;
    // A connection of its own, so that waiting for the event below takes none from Qt.
    xcb_connection_t *connection = xcb_connect(nullptr, nullptr);
    if (xcb_connection_has_error(connection)) {
        xcb_disconnect(connection);
        return;
    }
    const xcb_window_t root = x11RootWindow(connection);

    // The X server's time now: from the event of a property change on a window of our own.
    const xcb_window_t clock = xcb_generate_id(connection);
    const uint32_t mask = XCB_EVENT_MASK_PROPERTY_CHANGE;
    xcb_create_window(connection, XCB_COPY_FROM_PARENT, clock, root, -1, -1, 1, 1, 0,
                      XCB_WINDOW_CLASS_INPUT_ONLY, XCB_COPY_FROM_PARENT, XCB_CW_EVENT_MASK, &mask);
    xcb_change_property(connection, XCB_PROP_MODE_APPEND, clock, XCB_ATOM_WM_NAME, XCB_ATOM_STRING, 8, 0, nullptr);
    xcb_flush(connection);
    xcb_timestamp_t time = XCB_CURRENT_TIME;
    while (xcb_generic_event_t *event = xcb_wait_for_event(connection)) {
        const bool found = (event->response_type & ~0x80) == XCB_PROPERTY_NOTIFY;
        if (found)
            time = reinterpret_cast<xcb_property_notify_event_t *>(event)->time;
        free(event);
        if (found)
            break;
    }

    xcb_client_message_event_t message = {};
    message.response_type = XCB_CLIENT_MESSAGE;
    message.format = 32;
    message.window = xcb_window_t(m_window->winId());
    message.type = internAtom(connection, "_NET_ACTIVE_WINDOW");
    message.data.data32[0] = 2; // from a pager or taskbar
    message.data.data32[1] = time;
    xcb_send_event(connection, 0, root,
                   XCB_EVENT_MASK_SUBSTRUCTURE_REDIRECT | XCB_EVENT_MASK_SUBSTRUCTURE_NOTIFY,
                   reinterpret_cast<const char *>(&message));
    xcb_destroy_window(connection, clock);
    xcb_flush(connection);
    xcb_disconnect(connection);
#endif
}

void TaskbarHint::apply()
{
#ifdef Q_OS_MACOS
    // Shown for a moment only, the icon would stay among the recent ones of the Dock.
    if (m_complete)
        MacWindow::setDockIcon(!m_skipTaskbar);
#endif
#ifdef CARAT_HAVE_XCB
    xcb_connection_t *connection = x11Connection();
    if (!connection || !m_window)
        return;

    const auto window = xcb_window_t(m_window->winId());
    const xcb_atom_t netWmState = internAtom(connection, "_NET_WM_STATE");
    const xcb_atom_t skipTaskbar = internAtom(connection, "_NET_WM_STATE_SKIP_TASKBAR");
    const xcb_atom_t skipPager = internAtom(connection, "_NET_WM_STATE_SKIP_PAGER");
    if (netWmState == XCB_ATOM_NONE || skipTaskbar == XCB_ATOM_NONE || skipPager == XCB_ATOM_NONE)
        return;

    if (m_window->isVisible() && m_window->isExposed())
        requestState(connection, window, netWmState, skipTaskbar, skipPager, m_skipTaskbar);
    else
        setStateOnUnmappedWindow(connection, window, netWmState, { skipTaskbar, skipPager }, m_skipTaskbar);
    xcb_flush(connection);
#endif
}
