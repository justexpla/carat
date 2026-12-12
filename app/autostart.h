#ifndef AUTOSTART_H
#define AUTOSTART_H

#include <QObject>
#include <QString>

// Start on login through the XDG autostart folder (~/.config/autostart), which GNOME, Cinnamon,
// KDE, XFCE and others read. The file itself is the setting, so `enabled` always shows the truth.
// carat is started there with --hidden: it waits in the background for the hotkey.
class Autostart : public QObject
{
    Q_OBJECT
    Q_PROPERTY(bool enabled READ enabled WRITE setEnabled NOTIFY enabledChanged)
    Q_PROPERTY(bool supported READ supported CONSTANT)
    Q_PROPERTY(QString errorString READ errorString NOTIFY errorStringChanged)

public:
    explicit Autostart(QObject *parent = nullptr);

    bool enabled() const;
    void setEnabled(bool enabled);
    bool supported() const;
    QString errorString() const;

signals:
    void enabledChanged();
    void errorStringChanged();

private:
    QString filePath() const;
    QString desktopEntry() const;
    bool writeEntry();
    void setErrorString(const QString &errorString);

    QString m_errorString;
};

#endif // AUTOSTART_H
