TEMPLATE = subdirs

CONFIG += ordered

SUBDIRS += app

desktop.files += carat.desktop
desktop.path += /usr/share/applications

INSTALLS += desktop
