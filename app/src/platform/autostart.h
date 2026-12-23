#ifndef AUTOSTART_H
#define AUTOSTART_H

#include <QtQml/qqmlregistration.h>
#include <QObject>
#include <QString>

// Start on login: on Linux through the XDG autostart folder (~/.config/autostart), which GNOME,
// Cinnamon, KDE, XFCE and others read, on macOS through a launch agent (~/Library/LaunchAgents). The file itself is the setting, so `enabled` always shows the truth.
// carat is started there with --hidden: it waits in the background for the hotkey.
class Autostart : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    Q_PROPERTY(bool enabled READ enabled WRITE setEnabled NOTIFY enabledChanged)
    Q_PROPERTY(bool supported READ supported CONSTANT)
    Q_PROPERTY(QString errorString READ errorString NOTIFY errorStringChanged)

public:
    explicit Autostart(QObject *parent = nullptr);

    // The program to start: the AppImage file when running from one, otherwise the executable.
    // Read once: main() then removes the AppImage variables, which shells started by carat must
    // not inherit (programs started from them would take carat's AppImage for their own).
    static QString programPath();
    static void forgetAppImageEnvironment();

    // Running from an AppImage, nothing puts carat in the applications menu: it adds itself there
    // (~/.local/share/applications/carat.desktop and its icon), the way many AppImages do. Like the
    // autostart entry, an entry of a program that still exists is left alone, and one without
    // carat's mark (edited by hand, or from a package) is never touched.
    static void addToApplicationsMenu();

    bool enabled() const;
    void setEnabled(bool enabled);
    bool supported() const;
    QString errorString() const;

signals:
    void enabledChanged();
    void errorStringChanged();

private:
    QString filePath() const;
    QString startEntry() const;
    bool writeEntry();
    void setErrorString(const QString &errorString);

    QString m_errorString;
};

#endif // AUTOSTART_H
