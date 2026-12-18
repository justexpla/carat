#include "colorschemes.h"

#include <QDir>
#include <QFile>
#include <QSet>
#include <QStandardPaths>
#include <QTextStream>

namespace {

const QString kSuffix = QStringLiteral(".colorscheme");

QStringList searchDirs()
{
    return { QStandardPaths::writableLocation(QStandardPaths::GenericConfigLocation)
                     + QStringLiteral("/carat/color-schemes"),
             QStringLiteral(":/color-schemes") };
}

// The xterm colors, for sections a file leaves out.
const QColor kDefaultPalette[16] = {
    { 0, 0, 0 }, { 205, 0, 0 }, { 0, 205, 0 }, { 205, 205, 0 },
    { 0, 0, 238 }, { 205, 0, 205 }, { 0, 205, 205 }, { 229, 229, 229 },
    { 127, 127, 127 }, { 255, 0, 0 }, { 0, 255, 0 }, { 255, 255, 0 },
    { 92, 92, 255 }, { 255, 0, 255 }, { 0, 255, 255 }, { 255, 255, 255 },
};

} // namespace

QStringList ColorScheme::available()
{
    QSet<QString> names;
    for (const QString &dir : searchDirs()) {
        const QStringList files = QDir(dir).entryList({ QLatin1Char('*') + kSuffix }, QDir::Files);
        for (const QString &file : files)
            names.insert(file.chopped(kSuffix.size()));
    }
    QStringList list(names.begin(), names.end());
    list.sort(Qt::CaseInsensitive);
    return list;
}

ColorScheme ColorScheme::load(const QString &name)
{
    ColorScheme scheme;
    for (int i = 0; i < 16; ++i)
        scheme.palette[i] = kDefaultPalette[i];

    QFile file;
    for (const QString &dir : searchDirs()) {
        file.setFileName(dir + QLatin1Char('/') + name + kSuffix);
        if (file.exists())
            break;
    }
    if (!file.open(QIODevice::ReadOnly | QIODevice::Text))
        return scheme;

    bool foregroundIntenseSet = false;
    QString section;
    QTextStream in(&file);
    while (!in.atEnd()) {
        const QString line = in.readLine().trimmed();
        if (line.startsWith(QLatin1Char('[')) && line.endsWith(QLatin1Char(']'))) {
            section = line.mid(1, line.size() - 2);
            continue;
        }
        if (!line.startsWith(QLatin1String("Color=")))
            continue;
        const QStringList parts = line.mid(6).split(QLatin1Char(','));
        if (parts.size() < 3)
            continue;
        const QColor color(parts[0].trimmed().toInt(), parts[1].trimmed().toInt(), parts[2].trimmed().toInt());

        if (section == QLatin1String("Foreground")) {
            scheme.foreground = color;
        } else if (section == QLatin1String("Background")) {
            scheme.background = color;
        } else if (section == QLatin1String("ForegroundIntense")) {
            scheme.foregroundIntense = color;
            foregroundIntenseSet = true;
        } else if (section.startsWith(QLatin1String("Color"))) {
            const bool intense = section.endsWith(QLatin1String("Intense"));
            bool ok = false;
            const int index = section.mid(5, 1).toInt(&ok);
            if (ok && index >= 0 && index < 8)
                scheme.palette[index + (intense ? 8 : 0)] = color;
        }
    }
    if (!foregroundIntenseSet)
        scheme.foregroundIntense = scheme.foreground;
    scheme.valid = true;
    return scheme;
}
