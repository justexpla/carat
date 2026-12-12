#include "globalshortcut.h"

#include <QGuiApplication>
#include <QKeySequence>
#include <QMetaObject>

#if defined(Q_OS_LINUX) && QT_CONFIG(xcb)
#define CARAT_HAVE_XCB 1
#include <xcb/xcb.h>
#include <cstdlib>
#endif

namespace {

#ifdef CARAT_HAVE_XCB
// Modifiers that are part of the hotkey; Caps Lock and Num Lock (Mod2) must not matter.
constexpr quint16 kRelevantModifiers = XCB_MOD_MASK_SHIFT | XCB_MOD_MASK_CONTROL
        | XCB_MOD_MASK_1 | XCB_MOD_MASK_4;
constexpr quint16 kIgnoredModifierCombinations[] = {
    0, XCB_MOD_MASK_LOCK, XCB_MOD_MASK_2, XCB_MOD_MASK_LOCK | XCB_MOD_MASK_2
};

xcb_connection_t *x11Connection()
{
    auto *x11 = qGuiApp ? qGuiApp->nativeInterface<QNativeInterface::QX11Application>() : nullptr;
    return x11 ? x11->connection() : nullptr;
}

xcb_window_t rootWindow(xcb_connection_t *connection)
{
    return xcb_setup_roots_iterator(xcb_get_setup(connection)).data->root;
}

// X11 keysym for a Qt key, or 0 if the key is not supported as a hotkey.
quint32 keysymForQtKey(int key)
{
    if (key >= Qt::Key_F1 && key <= Qt::Key_F35)
        return 0xffbe + (key - Qt::Key_F1); // XK_F1...
    if (key >= Qt::Key_A && key <= Qt::Key_Z)
        return 'a' + (key - Qt::Key_A);
    if (key >= Qt::Key_0 && key <= Qt::Key_9)
        return '0' + (key - Qt::Key_0);

    switch (key) {
    case Qt::Key_Space: return 0x0020;
    case Qt::Key_QuoteLeft: return 0x0060; // grave, the classic Quake console key
    case Qt::Key_Apostrophe: return 0x0027;
    case Qt::Key_Comma: return 0x002c;
    case Qt::Key_Minus: return 0x002d;
    case Qt::Key_Period: return 0x002e;
    case Qt::Key_Slash: return 0x002f;
    case Qt::Key_Semicolon: return 0x003b;
    case Qt::Key_Equal: return 0x003d;
    case Qt::Key_BracketLeft: return 0x005b;
    case Qt::Key_Backslash: return 0x005c;
    case Qt::Key_BracketRight: return 0x005d;
    case Qt::Key_Escape: return 0xff1b;
    case Qt::Key_Tab: return 0xff09;
    case Qt::Key_Return: return 0xff0d;
    case Qt::Key_Enter: return 0xff8d;
    case Qt::Key_Pause: return 0xff13;
    case Qt::Key_ScrollLock: return 0xff14;
    case Qt::Key_Home: return 0xff50;
    case Qt::Key_Left: return 0xff51;
    case Qt::Key_Up: return 0xff52;
    case Qt::Key_Right: return 0xff53;
    case Qt::Key_Down: return 0xff54;
    case Qt::Key_PageUp: return 0xff55;
    case Qt::Key_PageDown: return 0xff56;
    case Qt::Key_End: return 0xff57;
    case Qt::Key_Print: return 0xff61;
    case Qt::Key_Insert: return 0xff63;
    case Qt::Key_Delete: return 0xffff;
    default: return 0;
    }
}

// The keycode does not depend on the active keyboard layout, so the hotkey works in any of them.
quint8 keycodeForKeysym(xcb_connection_t *connection, quint32 keysym)
{
    const xcb_setup_t *setup = xcb_get_setup(connection);
    const int count = setup->max_keycode - setup->min_keycode + 1;
    xcb_get_keyboard_mapping_reply_t *reply = xcb_get_keyboard_mapping_reply(
            connection, xcb_get_keyboard_mapping(connection, setup->min_keycode, count), nullptr);
    if (!reply)
        return 0;

    quint8 keycode = 0;
    const xcb_keysym_t *keysyms = xcb_get_keyboard_mapping_keysyms(reply);
    const int length = xcb_get_keyboard_mapping_keysyms_length(reply);
    const int perKeycode = reply->keysyms_per_keycode;
    for (int i = 0; perKeycode > 0 && i < length; ++i) {
        if (keysyms[i] == keysym) {
            keycode = setup->min_keycode + i / perKeycode;
            break;
        }
    }
    free(reply);
    return keycode;
}

quint16 x11Modifiers(Qt::KeyboardModifiers modifiers)
{
    quint16 result = 0;
    if (modifiers & Qt::ShiftModifier)
        result |= XCB_MOD_MASK_SHIFT;
    if (modifiers & Qt::ControlModifier)
        result |= XCB_MOD_MASK_CONTROL;
    if (modifiers & Qt::AltModifier)
        result |= XCB_MOD_MASK_1;
    if (modifiers & Qt::MetaModifier)
        result |= XCB_MOD_MASK_4;
    return result;
}
#endif

bool isModifierKey(int key)
{
    switch (key) {
    case Qt::Key_Shift:
    case Qt::Key_Control:
    case Qt::Key_Alt:
    case Qt::Key_AltGr:
    case Qt::Key_Meta:
    case Qt::Key_Super_L:
    case Qt::Key_Super_R:
    case Qt::Key_Hyper_L:
    case Qt::Key_Hyper_R:
    case Qt::Key_CapsLock:
    case Qt::Key_NumLock:
    case Qt::Key_unknown:
        return true;
    default:
        return false;
    }
}

} // namespace

GlobalShortcut::GlobalShortcut(QObject *parent)
    : QObject(parent)
{
    QCoreApplication::instance()->installNativeEventFilter(this);
}

GlobalShortcut::~GlobalShortcut()
{
    ungrab();
    if (QCoreApplication::instance())
        QCoreApplication::instance()->removeNativeEventFilter(this);
}

QString GlobalShortcut::sequence() const
{
    return m_sequence;
}

void GlobalShortcut::setSequence(const QString &sequence)
{
    if (m_sequence == sequence)
        return;
    m_sequence = sequence;
    emit sequenceChanged();
    updateGrab();
}

bool GlobalShortcut::enabled() const
{
    return m_enabled;
}

void GlobalShortcut::setEnabled(bool enabled)
{
    if (m_enabled == enabled)
        return;
    m_enabled = enabled;
    emit enabledChanged();
    updateGrab();
}

bool GlobalShortcut::registered() const
{
    return m_registered;
}

QString GlobalShortcut::errorString() const
{
    return m_errorString;
}

QString GlobalShortcut::sequenceFromKeyEvent(int key, int modifiers) const
{
    if (isModifierKey(key))
        return QString();
    const auto relevant = Qt::KeyboardModifiers(modifiers)
            & (Qt::ShiftModifier | Qt::ControlModifier | Qt::AltModifier | Qt::MetaModifier);
    return QKeySequence(QKeyCombination(relevant, Qt::Key(key))).toString(QKeySequence::PortableText);
}

void GlobalShortcut::setStatus(bool registered, const QString &errorString)
{
    if (m_registered == registered && m_errorString == errorString)
        return;
    m_registered = registered;
    m_errorString = errorString;
    emit statusChanged();
}

void GlobalShortcut::ungrab()
{
#ifdef CARAT_HAVE_XCB
    xcb_connection_t *connection = x11Connection();
    if (connection && m_keycode) {
        const xcb_window_t root = rootWindow(connection);
        for (quint16 extra : kIgnoredModifierCombinations)
            xcb_ungrab_key(connection, m_keycode, root, m_modifiers | extra);
        xcb_flush(connection);
    }
#endif
    m_keycode = 0;
    m_modifiers = 0;
    m_keyDown = false;
}

void GlobalShortcut::updateGrab()
{
    ungrab();

    if (!m_enabled || m_sequence.isEmpty()) {
        setStatus(false, QString());
        return;
    }

#ifdef CARAT_HAVE_XCB
    xcb_connection_t *connection = x11Connection();
    if (!connection) {
        setStatus(false, tr("Global hotkeys are supported only on X11 for now."));
        return;
    }

    const QKeySequence keySequence = QKeySequence::fromString(m_sequence, QKeySequence::PortableText);
    if (keySequence.count() != 1) {
        setStatus(false, tr("Invalid hotkey: %1").arg(m_sequence));
        return;
    }
    const QKeyCombination combination = keySequence[0];
    const quint32 keysym = keysymForQtKey(combination.key());
    const quint8 keycode = keysym ? keycodeForKeysym(connection, keysym) : 0;
    if (!keycode) {
        setStatus(false, tr("This key cannot be used as a hotkey: %1").arg(m_sequence));
        return;
    }

    const quint16 modifiers = x11Modifiers(combination.keyboardModifiers());
    const xcb_window_t root = rootWindow(connection);
    bool taken = false;
    for (quint16 extra : kIgnoredModifierCombinations) {
        // owner_events = 0: the press is always reported on the root window, never to a terminal,
        // so the hotkey is not typed into the shell when carat has focus.
        const xcb_void_cookie_t cookie = xcb_grab_key_checked(connection, 0, root, modifiers | extra,
                keycode, XCB_GRAB_MODE_ASYNC, XCB_GRAB_MODE_ASYNC);
        if (xcb_generic_error_t *error = xcb_request_check(connection, cookie)) {
            taken = true;
            free(error);
        }
    }

    m_keycode = keycode;
    m_modifiers = modifiers;
    if (taken) {
        ungrab();
        setStatus(false, tr("%1 is already used by another application.").arg(m_sequence));
        return;
    }
    setStatus(true, QString());
#else
    setStatus(false, tr("Global hotkeys are not supported on this platform yet."));
#endif
}

bool GlobalShortcut::nativeEventFilter(const QByteArray &eventType, void *message, qintptr *result)
{
    Q_UNUSED(result);
#ifdef CARAT_HAVE_XCB
    if (!m_keycode || eventType != "xcb_generic_event_t")
        return false;

    auto *event = static_cast<xcb_generic_event_t *>(message);
    const quint8 type = event->response_type & ~0x80;

    // Holding the key down must toggle the terminal once. X11 repeats a held key either as
    // presses without releases (detectable auto-repeat) or as release + press pairs with the
    // same timestamp; both are skipped, while real presses, however fast, are not.
    if (type == XCB_KEY_RELEASE) {
        auto *release = reinterpret_cast<xcb_key_release_event_t *>(event);
        if (release->detail == m_keycode) {
            m_keyDown = false;
            m_lastReleaseTime = release->time;
        }
        return false;
    }
    if (type != XCB_KEY_PRESS)
        return false;

    auto *press = reinterpret_cast<xcb_key_press_event_t *>(event);
    if (press->detail != m_keycode || (press->state & kRelevantModifiers) != m_modifiers)
        return false;

    const bool autoRepeat = m_keyDown || press->time == m_lastReleaseTime;
    m_keyDown = true;
    if (autoRepeat)
        return false;

    // Queued, and the event is not consumed: Qt first records its timestamp as the time of the
    // last user action, and the window manager then lets carat take the focus.
    QMetaObject::invokeMethod(this, &GlobalShortcut::activated, Qt::QueuedConnection);
#else
    Q_UNUSED(eventType);
    Q_UNUSED(message);
#endif
    return false;
}
