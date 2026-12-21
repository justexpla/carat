#ifndef MACHOTKEY_H
#define MACHOTKEY_H

#include <QKeyCombination>
#include <QObject>

#include <vector>

// The system-wide hotkey on macOS, through RegisterEventHotKey: unlike watching the keyboard, it
// needs no permission from the user. Used by GlobalShortcut.
class MacHotkey : public QObject
{
    Q_OBJECT

public:
    explicit MacHotkey(QObject *parent = nullptr);
    ~MacHotkey() override;

    enum Result { Registered, UnknownKey, Refused };
    Result grab(QKeyCombination combination);
    void ungrab();

    // The key of the event being handled now, or -1: Qt does not pass its code on to QML.
    static int pressedKeycode();
    // The key under Esc: "`" on ANSI keyboards, "§" on ISO (European) ones, where "`" is next to
    // the left Shift. Both count as "`", whatever the layout.
    static bool isGraveKey(int keycode);
    // The ASCII character a key types without modifiers in the user's Latin layout, or 0.
    static int asciiForKeycode(int keycode);

signals:
    void activated();

private:
    void *m_handler = nullptr;
    // Several for "`": see isGraveKey().
    std::vector<void *> m_hotkeys;
};

#endif // MACHOTKEY_H
