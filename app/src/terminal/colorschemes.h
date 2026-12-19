#pragma once

#include <QColor>
#include <QString>
#include <QStringList>

// The 16 terminal colors and the default ones, from a .colorscheme file (the format of Konsole).
// carat's own files are built in (app/resources/color-schemes); the user's own go to
// ~/.config/carat/color-schemes and win over built-in ones with the same name.
struct ColorScheme
{
    QColor foreground { 255, 255, 255 };
    QColor background { 0, 0, 0 };
    QColor foregroundIntense { 255, 255, 255 };
    QColor palette[16];
    bool valid = false;

    static QStringList available();
    static ColorScheme load(const QString &name);
};
