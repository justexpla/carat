TEMPLATE = subdirs

CONFIG += ordered

SUBDIRS += qmltermwidget
SUBDIRS += app

desktop.files += carat.desktop
desktop.path += /usr/share/applications

INSTALLS += desktop
