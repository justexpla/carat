#ifndef TRAYICON_H
#define TRAYICON_H

#include <QtQml/qqmlregistration.h>
#include <QObject>

class QAction;
class QMenu;
class QSystemTrayIcon;

// Icon in the system tray, like Guake's: left click shows or hides the terminal,
// right click opens a menu (on macOS any click does). The actions themselves are done in QML through the signals.
class TrayIcon : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    Q_PROPERTY(bool visible READ visible WRITE setVisible NOTIFY visibleChanged)
    Q_PROPERTY(bool available READ available CONSTANT)

public:
    explicit TrayIcon(QObject *parent = nullptr);
    ~TrayIcon() override;

    bool visible() const;
    void setVisible(bool visible);
    bool available() const;

signals:
    void visibleChanged();
    void toggleRequested();
    void settingsRequested();
    void aboutRequested();
    void quitRequested();

protected:
    bool eventFilter(QObject *watched, QEvent *event) override;

private:
    void retranslate();
    QAction *m_toggleAction = nullptr;
    QAction *m_settingsAction = nullptr;
    QAction *m_aboutAction = nullptr;
    QAction *m_quitAction = nullptr;
    QSystemTrayIcon *m_icon = nullptr;
    QMenu *m_menu = nullptr;
};

#endif // TRAYICON_H
