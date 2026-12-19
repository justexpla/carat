#ifndef TASKBARHINT_H
#define TASKBARHINT_H

#include <QtQml/qqmlregistration.h>
#include <QObject>
#include <QPointer>
#include <QWindow>

// Keeps a window out of the taskbar (and the pager) with the EWMH state _NET_WM_STATE_SKIP_TASKBAR,
// the way Guake does it. Unlike Qt::Tool this keeps the window a normal one, which the window
// manager still lets go fullscreen. X11 only; elsewhere it does nothing.
// Also brings the window to the front with the keyboard focus when asked from outside (activate()).
class TaskbarHint : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    Q_PROPERTY(QWindow *window READ window WRITE setWindow NOTIFY windowChanged)
    Q_PROPERTY(bool skipTaskbar READ skipTaskbar WRITE setSkipTaskbar NOTIFY skipTaskbarChanged)

public:
    explicit TaskbarHint(QObject *parent = nullptr);

    QWindow *window() const;
    void setWindow(QWindow *window);
    bool skipTaskbar() const;
    void setSkipTaskbar(bool skipTaskbar);

    bool eventFilter(QObject *watched, QEvent *event) override;

    // Gives the window the focus even when the request comes from outside the window: from
    // `carat --toggle` or the hotkey of the Wayland portal. The window manager only lets a window
    // take the focus with the time of the user's last action, which carat does not have then; it is
    // asked like a taskbar asks (that is what a click on a taskbar button does), with the time now.
    Q_INVOKABLE void activate();

signals:
    void windowChanged();
    void skipTaskbarChanged();

private:
    void apply();

    QPointer<QWindow> m_window;
    bool m_skipTaskbar = false;
    // Shown, and not yet asked again once on screen (see eventFilter()).
    bool m_askWhenExposed = false;
};

#endif // TASKBARHINT_H
