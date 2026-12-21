#ifndef TASKBARHINT_H
#define TASKBARHINT_H

#include <QtQml/qqmlregistration.h>
#include <QObject>
#include <QPointer>
#include <QQmlParserStatus>
#include <QRect>
#include <QWindow>

// Keeps a window out of the taskbar (and the pager) with the EWMH state _NET_WM_STATE_SKIP_TASKBAR,
// the way Guake does it. Unlike Qt::Tool this keeps the window a normal one, which the window
// manager still lets go fullscreen. On macOS it is carat's icon in the Dock instead. X11 and macOS
// only; elsewhere it does nothing.
// Also brings the window to the front with the keyboard focus when asked from outside (activate()).
class TaskbarHint : public QObject, public QQmlParserStatus
{
    Q_OBJECT
    Q_INTERFACES(QQmlParserStatus)
    QML_ELEMENT
    Q_PROPERTY(QWindow *window READ window WRITE setWindow NOTIFY windowChanged)
    Q_PROPERTY(bool skipTaskbar READ skipTaskbar WRITE setSkipTaskbar NOTIFY skipTaskbarChanged)
    // The part of the window's screen without the menu bar and the Dock of macOS.
    Q_PROPERTY(QRect availableArea READ availableArea NOTIFY availableAreaChanged)

public:
    explicit TaskbarHint(QObject *parent = nullptr);

    QWindow *window() const;
    void setWindow(QWindow *window);
    bool skipTaskbar() const;
    void setSkipTaskbar(bool skipTaskbar);
    QRect availableArea() const;

    void classBegin() override { }
    void componentComplete() override;

    bool eventFilter(QObject *watched, QEvent *event) override;

    // Gives the window the focus even when the request comes from outside the window: from
    // `carat --toggle` or the hotkey of the Wayland portal. The window manager only lets a window
    // take the focus with the time of the user's last action, which carat does not have then; it is
    // asked like a taskbar asks (that is what a click on a taskbar button does), with the time now.
    Q_INVOKABLE void activate();

signals:
    void windowChanged();
    void skipTaskbarChanged();
    void availableAreaChanged();

private:
    void apply();
    void watchScreen();

    QPointer<QWindow> m_window;
    QMetaObject::Connection m_screenConnection;
    bool m_skipTaskbar = false;
    // All properties are set: until then m_skipTaskbar may not be what the settings say.
    bool m_complete = false;
    // Shown, and not yet asked again once on screen (see eventFilter()).
    bool m_askWhenExposed = false;
};

#endif // TASKBARHINT_H
