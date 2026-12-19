#ifndef APPTHEME_H
#define APPTHEME_H

#include <QtQml/qqmlregistration.h>
#include <QObject>

// Colors of the application's own UI (tab bar, settings, About), not of the terminal screen.
// With useSystemTheme the palette comes from the desktop (GTK or KDE theme),
// otherwise it is Qt's built-in Fusion palette, the same on every system.
class AppTheme : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    Q_PROPERTY(bool useSystemTheme READ useSystemTheme WRITE setUseSystemTheme NOTIFY useSystemThemeChanged)

public:
    explicit AppTheme(QObject *parent = nullptr);

    bool useSystemTheme() const;
    void setUseSystemTheme(bool useSystemTheme);

signals:
    void useSystemThemeChanged();

private:
    void apply();

    bool m_useSystemTheme = true;
};

#endif // APPTHEME_H
