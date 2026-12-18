#ifndef PORTALSHORTCUT_H
#define PORTALSHORTCUT_H

#include <QDBusArgument>
#include <QDBusMessage>
#include <QDBusObjectPath>
#include <QObject>
#include <QString>
#include <QVariantMap>

#include <functional>

// A global hotkey through the XDG desktop portal (org.freedesktop.portal.GlobalShortcuts), for
// Wayland, where applications cannot watch keys themselves. The desktop asks the user to confirm
// it and keeps it; carat only suggests a key. Available with KDE Plasma 5.27+, GNOME 48+, Hyprland.
// Used by GlobalShortcut.
class PortalShortcut : public QObject
{
    Q_OBJECT

public:
    explicit PortalShortcut(QObject *parent = nullptr);

    // Whether the desktop has the portal (checked once, on creation).
    bool available() const { return m_version > 0; }
    // The portal can open the desktop's own settings of the hotkey (version 2 and later).
    bool canConfigure() const { return m_version >= 2; }
    // How the desktop describes the key it bound, e.g. "Ctrl+F12"; empty until bound.
    QString trigger() const { return m_trigger; }
    QString errorString() const { return m_errorString; }

    // Binds the hotkey, suggesting this key (QKeySequence::PortableText); the desktop may ask.
    void bind(const QString &preferredSequence);
    void configure();

signals:
    void activated();
    void changed();

private slots:
    void onActivated(const QDBusObjectPath &session, const QString &id, qulonglong timestamp,
                     const QVariantMap &options);
    // ShortcutsChanged(o session, a(sa{sv}) shortcuts): QtDBus cannot hand that to a slot directly.
    void onShortcutsChanged(const QDBusMessage &message);

private:
    void request(const QString &method, const QVariantList &arguments, const QVariantMap &options,
                 std::function<void(uint, const QVariantMap &)> done);
    void createSession(std::function<void()> done);
    void readShortcuts(const QVariant &shortcuts);
    void setError(const QString &error);

    uint m_version = 0;
    QString m_session;
    QString m_preferred;
    QString m_trigger;
    QString m_errorString;
    int m_nextToken = 0;
    // Bound once per run: asking again would show the desktop's dialog again.
    bool m_bindRequested = false;
};

#endif // PORTALSHORTCUT_H
