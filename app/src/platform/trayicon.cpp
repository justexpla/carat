#include "trayicon.h"

#include <QAction>
#include <QEvent>
#include <QGuiApplication>
#include <QIcon>
#include <QMenu>
#include <QSystemTrayIcon>

TrayIcon::TrayIcon(QObject *parent)
    : QObject(parent)
{
    // A QMenu cannot have a non-widget parent: it is deleted in the destructor.
    m_menu = new QMenu();
    m_toggleAction = m_menu->addAction(QString());
    connect(m_toggleAction, &QAction::triggered, this, &TrayIcon::toggleRequested);
    m_menu->addSeparator();
    m_settingsAction = m_menu->addAction(QString());
    connect(m_settingsAction, &QAction::triggered, this, &TrayIcon::settingsRequested);
    m_aboutAction = m_menu->addAction(QString());
    connect(m_aboutAction, &QAction::triggered, this, &TrayIcon::aboutRequested);
    m_menu->addSeparator();
    m_quitAction = m_menu->addAction(QString());
    connect(m_quitAction, &QAction::triggered, this, &TrayIcon::quitRequested);
    retranslate();
    // The texts follow the language of the interface (see Translator).
    QCoreApplication::instance()->installEventFilter(this);

#ifdef Q_OS_MACOS
    // One color, which macOS replaces by that of the menu bar.
    QIcon icon;
    for (int size : {18, 36})
        icon.addFile(QStringLiteral(":/icons/carat-menubar-%1.png").arg(size), QSize(size, size));
    icon.setIsMask(true);
#else
    const QIcon icon = QGuiApplication::windowIcon();
#endif
    m_icon = new QSystemTrayIcon(icon, this);
    m_icon->setToolTip(QStringLiteral("carat"));
    m_icon->setContextMenu(m_menu);
#ifndef Q_OS_MACOS // there any click opens the menu, and counts as a left one
    connect(m_icon, &QSystemTrayIcon::activated, this, [this](QSystemTrayIcon::ActivationReason reason) {
        if (reason == QSystemTrayIcon::Trigger)
            emit toggleRequested();
    });
#endif
}

void TrayIcon::retranslate()
{
    m_toggleAction->setText(tr("Show / Hide"));
    m_settingsAction->setText(tr("Settings"));
    m_aboutAction->setText(tr("About"));
    m_quitAction->setText(tr("Quit"));
}

bool TrayIcon::eventFilter(QObject *watched, QEvent *event)
{
    if (watched == QCoreApplication::instance() && event->type() == QEvent::LanguageChange)
        retranslate();
    return QObject::eventFilter(watched, event);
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
