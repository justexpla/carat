#ifndef TRAYICON_H
#define TRAYICON_H

#include <QtQml/qqmlregistration.h>
#include <QObject>

class QMenu;
class QSystemTrayIcon;

// Icon in the system tray, like Guake's: left click shows or hides the terminal,
// right click opens a menu. The actions themselves are done in QML through the signals.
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

private:
    QSystemTrayIcon *m_icon = nullptr;
    QMenu *m_menu = nullptr;
};

#endif // TRAYICON_H
