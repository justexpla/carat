#ifndef GLOBALSHORTCUT_H
#define GLOBALSHORTCUT_H

#include <QAbstractNativeEventFilter>
#include <QObject>
#include <QString>
#include <QTimer>

// A system-wide hotkey: it fires even when none of the application's windows has focus.
// Only X11 is supported for now; elsewhere `registered` stays false and `errorString` says why.
class GlobalShortcut : public QObject, public QAbstractNativeEventFilter
{
    Q_OBJECT
    // Key sequence in QKeySequence::PortableText form, e.g. "F10" or "Ctrl+`". Empty disables it.
    Q_PROPERTY(QString sequence READ sequence WRITE setSequence NOTIFY sequenceChanged)
    Q_PROPERTY(bool enabled READ enabled WRITE setEnabled NOTIFY enabledChanged)
    Q_PROPERTY(bool registered READ registered NOTIFY statusChanged)
    Q_PROPERTY(QString errorString READ errorString NOTIFY statusChanged)

public:
    explicit GlobalShortcut(QObject *parent = nullptr);
    ~GlobalShortcut() override;

    QString sequence() const;
    void setSequence(const QString &sequence);
    bool enabled() const;
    void setEnabled(bool enabled);
    bool registered() const;
    QString errorString() const;

    // Turns a QML key event into a sequence string; empty while only modifiers are pressed.
    // The same keys give the same string whatever the keyboard layout: see the .cpp.
    Q_INVOKABLE QString sequenceFromKeyEvent(int key, int modifiers, quint32 scanCode) const;
    // Keys that are needed for typing: a hotkey made of them would take them from the shell.
    Q_INVOKABLE bool isTypingKey(int key, int modifiers) const;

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

    quint8 m_keycode = 0;
    quint16 m_modifiers = 0;
    // To tell auto-repeat from real presses: see nativeEventFilter().
    bool m_keyDown = false;
    quint32 m_lastReleaseTime = 0;
    // Waits for a key that is still held down before grabbing it: see updateGrab().
    QTimer m_grabTimer;
};

#endif // GLOBALSHORTCUT_H
