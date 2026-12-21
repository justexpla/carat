#ifndef GLOBALSHORTCUT_H
#define GLOBALSHORTCUT_H

#include <QtQml/qqmlregistration.h>
#include <QAbstractNativeEventFilter>
#include <QObject>
#include <QString>
#include <QTimer>

class MacHotkey;
class PortalShortcut;

// A system-wide hotkey: it fires even when none of the application's windows has focus.
// On X11 and macOS carat grabs the key itself. On Wayland applications cannot: the desktop binds it through
// its portal (see PortalShortcut), and where it has none, `carat --toggle` can be bound to a key
// in the desktop's own keyboard settings.
class GlobalShortcut : public QObject, public QAbstractNativeEventFilter
{
    Q_OBJECT
    QML_ELEMENT
    // Key sequence in QKeySequence::PortableText form, e.g. "F10" or "Ctrl+`". Empty disables it.
    Q_PROPERTY(QString sequence READ sequence WRITE setSequence NOTIFY sequenceChanged)
    Q_PROPERTY(bool enabled READ enabled WRITE setEnabled NOTIFY enabledChanged)
    Q_PROPERTY(bool registered READ registered NOTIFY statusChanged)
    Q_PROPERTY(QString errorString READ errorString NOTIFY statusChanged)
    // "x11" and "macos" (carat grabs the key), "portal" (the desktop binds it) or "none".
    Q_PROPERTY(QString backend READ backend CONSTANT)
    // With the portal: the key the desktop bound, as it describes it; empty until bound.
    Q_PROPERTY(QString portalTrigger READ portalTrigger NOTIFY statusChanged)
    // With the portal: the desktop can show its own settings for the hotkey (see configure()).
    Q_PROPERTY(bool canConfigure READ canConfigure CONSTANT)

public:
    explicit GlobalShortcut(QObject *parent = nullptr);
    ~GlobalShortcut() override;

    QString sequence() const;
    void setSequence(const QString &sequence);
    bool enabled() const;
    void setEnabled(bool enabled);
    bool registered() const;
    QString errorString() const;
    QString backend() const;
    QString portalTrigger() const;
    bool canConfigure() const;
    Q_INVOKABLE void configure();

    // A Wayland session, whether carat itself runs on Wayland or through XWayland.
    static bool isWaylandSession();

    // Turns a QML key event into a sequence string; empty while only modifiers are pressed.
    // The same keys give the same string whatever the keyboard layout: see the .cpp.
    Q_INVOKABLE QString sequenceFromKeyEvent(int key, int modifiers, quint32 scanCode) const;
    // Keys that are needed for typing: a hotkey made of them would take them from the shell.
    Q_INVOKABLE bool isTypingKey(int key, int modifiers) const;

    // A hotkey the way the settings show it: on macOS with the symbols of its menus.
    Q_INVOKABLE QString displayText(const QString &sequence) const;

    bool nativeEventFilter(const QByteArray &eventType, void *message, qintptr *result) override;

signals:
    void activated();
    void sequenceChanged();
    void enabledChanged();
    void statusChanged();

private:
    void updateGrab();
    void ungrab();
    void setStatus(bool registered, const QString &errorString);

    QString m_sequence;
    bool m_enabled = true;
    bool m_registered = false;
    QString m_errorString;
    QString m_backend;
    PortalShortcut *m_portal = nullptr;
    MacHotkey *m_macHotkey = nullptr;

    quint8 m_keycode = 0;
    quint16 m_modifiers = 0;
    // To tell auto-repeat from real presses: see nativeEventFilter().
    bool m_keyDown = false;
    quint32 m_lastReleaseTime = 0;
    // Waits for a key that is still held down before grabbing it: see updateGrab().
    QTimer m_grabTimer;
};

#endif // GLOBALSHORTCUT_H
