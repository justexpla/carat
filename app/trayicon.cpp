#include "trayicon.h"

#include <QGuiApplication>
#include <QMenu>
#include <QSystemTrayIcon>

TrayIcon::TrayIcon(QObject *parent)
    : QObject(parent)
{
    // A QMenu cannot have a non-widget parent: it is deleted in the destructor.
    m_menu = new QMenu();
    connect(m_menu->addAction(tr("Show / Hide")), &QAction::triggered, this, &TrayIcon::toggleRequested);
    m_menu->addSeparator();
    connect(m_menu->addAction(tr("Settings")), &QAction::triggered, this, &TrayIcon::settingsRequested);
    connect(m_menu->addAction(tr("About")), &QAction::triggered, this, &TrayIcon::aboutRequested);
    m_menu->addSeparator();
    connect(m_menu->addAction(tr("Quit")), &QAction::triggered, this, &TrayIcon::quitRequested);

    m_icon = new QSystemTrayIcon(QGuiApplication::windowIcon(), this);
    m_icon->setToolTip(QStringLiteral("carat"));
    m_icon->setContextMenu(m_menu);
    connect(m_icon, &QSystemTrayIcon::activated, this, [this](QSystemTrayIcon::ActivationReason reason) {
        if (reason == QSystemTrayIcon::Trigger)
            emit toggleRequested();
    });
}

TrayIcon::~TrayIcon()
{
    delete m_menu;
}

bool TrayIcon::visible() const
{
    return m_icon->isVisible();
}

void TrayIcon::setVisible(bool visible)
{
    if (m_icon->isVisible() == visible)
        return;
    m_icon->setVisible(visible);
    emit visibleChanged();
}

bool TrayIcon::available() const
{
    return QSystemTrayIcon::isSystemTrayAvailable();
}
