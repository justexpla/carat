#include "apptheme.h"

#include <QApplication>
#include <QPalette>
#include <QStyle>
#include <QStyleFactory>

#include <memory>

AppTheme::AppTheme(QObject *parent)
    : QObject(parent)
{
}

bool AppTheme::useSystemTheme() const
{
    return m_useSystemTheme;
}

void AppTheme::setUseSystemTheme(bool useSystemTheme)
{
    if (m_useSystemTheme == useSystemTheme)
        return;
    m_useSystemTheme = useSystemTheme;
    emit useSystemThemeChanged();
    apply();
}

void AppTheme::apply()
{
    if (m_useSystemTheme) {
        // A palette with no roles set falls back to the one of the platform theme.
        QApplication::setPalette(QPalette());
        return;
    }

    std::unique_ptr<QStyle> fusion(QStyleFactory::create(QStringLiteral("Fusion")));
    if (fusion)
        QApplication::setPalette(fusion->standardPalette());
}
