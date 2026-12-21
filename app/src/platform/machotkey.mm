#include "machotkey.h"

#import <AppKit/AppKit.h>
#include <Carbon/Carbon.h>

namespace {

constexpr OSType kSignature = 'crat';
constexpr int kKeycodeCount = 128;

// Keys that are the same in every layout.
int fixedKeycode(int key)
{
    static const int functionKeys[] = {
        kVK_F1, kVK_F2, kVK_F3, kVK_F4, kVK_F5, kVK_F6, kVK_F7, kVK_F8, kVK_F9, kVK_F10,
        kVK_F11, kVK_F12, kVK_F13, kVK_F14, kVK_F15, kVK_F16, kVK_F17, kVK_F18, kVK_F19, kVK_F20,
    };
    if (key >= Qt::Key_F1 && key <= Qt::Key_F20)
        return functionKeys[key - Qt::Key_F1];

    switch (key) {
    case Qt::Key_Space: return kVK_Space;
    case Qt::Key_Escape: return kVK_Escape;
    case Qt::Key_Tab: return kVK_Tab;
    case Qt::Key_Return: return kVK_Return;
    case Qt::Key_Enter: return kVK_ANSI_KeypadEnter;
    case Qt::Key_Backspace: return kVK_Delete;
    case Qt::Key_Delete: return kVK_ForwardDelete;
    case Qt::Key_Home: return kVK_Home;
    case Qt::Key_End: return kVK_End;
    case Qt::Key_PageUp: return kVK_PageUp;
    case Qt::Key_PageDown: return kVK_PageDown;
    case Qt::Key_Left: return kVK_LeftArrow;
    case Qt::Key_Right: return kVK_RightArrow;
    case Qt::Key_Up: return kVK_UpArrow;
    case Qt::Key_Down: return kVK_DownArrow;
    default: return -1;
    }
}

std::vector<int> keycodesForQtKey(int key)
{
    if (key == Qt::Key_QuoteLeft)
        return { kVK_ANSI_Grave, kVK_ISO_Section };
    const int fixed = fixedKeycode(key);
    if (fixed >= 0)
        return { fixed };
    // Characters: Qt's codes of them are their upper case ones.
    for (int keycode = 0; keycode < kKeycodeCount; ++keycode) {
        const int character = MacHotkey::asciiForKeycode(keycode);
        if (character && QChar(character).toUpper().unicode() == key)
            return { keycode };
    }
    return {};
}

// Ctrl is Control and Meta is Command: see AA_MacDontSwapCtrlAndMeta in main.cpp.
UInt32 carbonModifiers(Qt::KeyboardModifiers modifiers)
{
    UInt32 result = 0;
    if (modifiers & Qt::ShiftModifier)
        result |= shiftKey;
    if (modifiers & Qt::ControlModifier)
        result |= controlKey;
    if (modifiers & Qt::AltModifier)
        result |= optionKey;
    if (modifiers & Qt::MetaModifier)
        result |= cmdKey;
    return result;
}

OSStatus hotkeyPressed(EventHandlerCallRef, EventRef, void *self)
{
    // Queued: the window is not shown and hidden from inside the system's handler.
    QMetaObject::invokeMethod(static_cast<MacHotkey *>(self), &MacHotkey::activated, Qt::QueuedConnection);
    return noErr;
}

} // namespace

MacHotkey::MacHotkey(QObject *parent)
    : QObject(parent)
{
    const EventTypeSpec pressed = { kEventClassKeyboard, kEventHotKeyPressed };
    EventHandlerRef handler = nullptr;
    InstallEventHandler(GetApplicationEventTarget(), hotkeyPressed, 1, &pressed, this, &handler);
    m_handler = handler;
}

MacHotkey::~MacHotkey()
{
    ungrab();
    if (m_handler)
        RemoveEventHandler(static_cast<EventHandlerRef>(m_handler));
}

MacHotkey::Result MacHotkey::grab(QKeyCombination combination)
{
    ungrab();
    const std::vector<int> keycodes = keycodesForQtKey(combination.key());
    if (keycodes.empty())
        return UnknownKey;

    const UInt32 modifiers = carbonModifiers(combination.keyboardModifiers());
    for (int keycode : keycodes) {
        const EventHotKeyID id = { kSignature, UInt32(keycode) };
        EventHotKeyRef hotkey = nullptr;
        if (RegisterEventHotKey(UInt32(keycode), modifiers, id, GetApplicationEventTarget(), 0, &hotkey) == noErr)
            m_hotkeys.push_back(hotkey);
    }
    return m_hotkeys.empty() ? Refused : Registered;
}

void MacHotkey::ungrab()
{
    for (void *hotkey : m_hotkeys)
        UnregisterEventHotKey(static_cast<EventHotKeyRef>(hotkey));
    m_hotkeys.clear();
}

int MacHotkey::pressedKeycode()
{
    NSEvent *event = [NSApp currentEvent];
    return event && event.type == NSEventTypeKeyDown ? int(event.keyCode) : -1;
}

bool MacHotkey::isGraveKey(int keycode)
{
    return keycode == kVK_ANSI_Grave || keycode == kVK_ISO_Section;
}

int MacHotkey::asciiForKeycode(int keycode)
{
    if (keycode < 0 || keycode >= kKeycodeCount)
        return 0;
    // With a Cyrillic layout, the Latin one used along with it.
    TISInputSourceRef source = TISCopyCurrentASCIICapableKeyboardLayoutInputSource();
    if (!source)
        return 0;

    int character = 0;
    const auto data = static_cast<CFDataRef>(TISGetInputSourceProperty(source, kTISPropertyUnicodeKeyLayoutData));
    if (data) {
        const auto *layout = reinterpret_cast<const UCKeyboardLayout *>(CFDataGetBytePtr(data));
        UInt32 deadKeys = 0;
        UniChar text[4] = {};
        UniCharCount length = 0;
        const OSStatus status = UCKeyTranslate(layout, UInt16(keycode), kUCKeyActionDown, 0, LMGetKbdType(),
                                               kUCKeyTranslateNoDeadKeysMask, &deadKeys, 4, &length, text);
        if (status == noErr && length == 1 && text[0] > 0x20 && text[0] < 0x7f)
            character = text[0];
    }
    CFRelease(source);
    return character;
}
