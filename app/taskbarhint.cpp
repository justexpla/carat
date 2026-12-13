#include "taskbarhint.h"

#include <QEvent>
#include <QGuiApplication>

#if defined(Q_OS_LINUX) && QT_CONFIG(xcb)
#define CARAT_HAVE_XCB 1
#include <xcb/xcb.h>
#include <algorithm>
#include <cstdlib>
#include <cstring>
#include <vector>
#endif

namespace {

#ifdef CARAT_HAVE_XCB
xcb_connection_t *x11Connection()
{
    auto *x11 = qGuiApp ? qGuiApp->nativeInterface<QNativeInterface::QX11Application>() : nullptr;
    return x11 ? x11->connection() : nullptr;
}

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

    const xcb_window_t root = xcb_setup_roots_iterator(xcb_get_setup(connection)).data->root;
    xcb_send_event(connection, 0, root,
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
    if (m_window)
        m_window->removeEventFilter(this);
    m_window = window;
    if (m_window)
        m_window->installEventFilter(this);
    emit windowChanged();
    apply();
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

bool TaskbarHint::eventFilter(QObject *watched, QEvent *event)
{
    // QWindow gets the Show event before it is mapped: the state is in place before the window
    // manager sees the window, so no taskbar button flashes.
    if (watched == m_window && event->type() == QEvent::Show)
        apply();
    return QObject::eventFilter(watched, event);
}

void TaskbarHint::apply()
{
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
