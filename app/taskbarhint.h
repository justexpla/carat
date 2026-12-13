#ifndef TASKBARHINT_H
#define TASKBARHINT_H

#include <QObject>
#include <QPointer>
#include <QWindow>

// Keeps a window out of the taskbar (and the pager) with the EWMH state _NET_WM_STATE_SKIP_TASKBAR,
// the way Guake does it. Unlike Qt::Tool this keeps the window a normal one, which the window
// manager still lets go fullscreen. X11 only; elsewhere it does nothing.
class TaskbarHint : public QObject
{
    Q_OBJECT
    Q_PROPERTY(QWindow *window READ window WRITE setWindow NOTIFY windowChanged)
    Q_PROPERTY(bool skipTaskbar READ skipTaskbar WRITE setSkipTaskbar NOTIFY skipTaskbarChanged)

public:
    explicit TaskbarHint(QObject *parent = nullptr);

    QWindow *window() const;
    void setWindow(QWindow *window);
    bool skipTaskbar() const;
    void setSkipTaskbar(bool skipTaskbar);

    bool eventFilter(QObject *watched, QEvent *event) override;

signals:
    void windowChanged();
    void skipTaskbarChanged();

private:
    void apply();

    QPointer<QWindow> m_window;
    bool m_skipTaskbar = false;
};

#endif // TASKBARHINT_H
