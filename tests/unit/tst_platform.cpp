#include "suites.h"

#include "autostart.h"
#include "configfiles.h"
#include "globalshortcut.h"
#include "shells.h"

#include <QRegularExpression>
#include <QXmlStreamReader>
#include <QtTest>

class PlatformTests : public QObject
{
    Q_OBJECT

private slots:
    void configFiles()
    {
        ConfigFiles files;
        QCOMPARE(files.configDir(), QDir::homePath() + "/.config/carat");
        QCOMPARE(files.stateDir(), QDir::homePath() + "/.local/state/carat");
        const QString folder = files.configDir() + "/new/folder";
        QVERIFY(files.writeText(folder + "/b.json", "Привет"));
        QVERIFY(files.writeText(folder + "/a.json", "a"));
        QVERIFY(files.writeText(folder + "/c.txt", "c"));
        QCOMPARE(files.readText(folder + "/b.json"), "Привет");
        QCOMPARE(files.listFiles(folder, "*.json"), QStringList({ "a.json", "b.json" }));
        QCOMPARE(files.readText(folder + "/missing"), QString());
        QVERIFY(files.removeFile(folder + "/a.json"));
        QVERIFY(!files.exists(folder + "/a.json"));
    }

    void autostart()
    {
        const QString entry = QDir::homePath() + "/.config/autostart/carat.desktop";
        Autostart autostart;
        QVERIFY(!autostart.enabled());
        autostart.setEnabled(true);
        QVERIFY(autostart.enabled());
        QVERIFY(Autostart().enabled());
        const QString text = ConfigFiles().readText(entry);
        QVERIFY(text.contains("Exec=\"" + Autostart::programPath() + "\" --hidden"));
        autostart.setEnabled(false);
        QVERIFY(!autostart.enabled());
        QVERIFY(!Autostart().enabled());
    }

    void shells()
    {
        Shells shells;
        const QVariantList list = shells.available();
        QVERIFY(!list.isEmpty());
        for (const QVariant &shell : list)
            QVERIFY(QFileInfo(shell.toMap().value("path").toString()).isExecutable());
        QCOMPARE(shells.loginArguments("/bin/bash"), QStringList("-l"));
    }

    void hotkeyNames_data()
    {
        QTest::addColumn<int>("key");
        QTest::addColumn<Qt::KeyboardModifiers>("modifiers");
        QTest::addColumn<QString>("sequence");
        QTest::newRow("F12") << int(Qt::Key_F12) << Qt::KeyboardModifiers() << "F12";
        QTest::newRow("letter") << int(Qt::Key_T) << (Qt::ControlModifier | Qt::ShiftModifier) << "Ctrl+Shift+T";
        QTest::newRow("tab back") << int(Qt::Key_Backtab) << (Qt::ControlModifier | Qt::ShiftModifier) << "Ctrl+Shift+Tab";
        QTest::newRow("modifier alone") << int(Qt::Key_Control) << Qt::KeyboardModifiers(Qt::ControlModifier) << "";
    }

    void hotkeyNames()
    {
        QFETCH(int, key);
        QFETCH(Qt::KeyboardModifiers, modifiers);
        QFETCH(QString, sequence);
        QCOMPARE(GlobalShortcut().sequenceFromKeyEvent(key, modifiers.toInt(), 0), sequence);
    }

    // A hotkey must not take away a key that types.
    void typingKeys()
    {
        GlobalShortcut shortcut;
        QVERIFY(shortcut.isTypingKey(Qt::Key_A, Qt::NoModifier));
        QVERIFY(shortcut.isTypingKey(Qt::Key_A, Qt::ShiftModifier));
        QVERIFY(shortcut.isTypingKey(Qt::Key_Return, Qt::NoModifier));
        QVERIFY(shortcut.isTypingKey(Qt::Key_Up, Qt::NoModifier));
        QVERIFY(!shortcut.isTypingKey(Qt::Key_Up, Qt::ShiftModifier));
        QVERIFY(!shortcut.isTypingKey(Qt::Key_A, Qt::ControlModifier));
        QVERIFY(!shortcut.isTypingKey(Qt::Key_F12, Qt::NoModifier));
    }

    // Every text is translated, with the same %1 and %2 as in English.
    void russianTranslation()
    {
        QFile file(QStringLiteral(I18N_DIR "/carat_ru.ts"));
        QVERIFY(file.open(QIODevice::ReadOnly));
        static const QRegularExpression placeholder("%(\\d|n)");
        auto placeholders = [](const QString &text) {
            QSet<QString> found;
            for (auto it = placeholder.globalMatch(text); it.hasNext();)
                found.insert(it.next().captured());
            return found;
        };
        QXmlStreamReader xml(&file);
        QString source;
        QStringList problems;
        int count = 0;
        while (!xml.atEnd()) {
            xml.readNext();
            if (!xml.isStartElement())
                continue;
            if (xml.name() == QLatin1String("source")) {
                source = xml.readElementText();
            } else if (xml.name() == QLatin1String("translation")) {
                const bool unfinished = xml.attributes().hasAttribute("type");
                const QString text = xml.readElementText(QXmlStreamReader::IncludeChildElements);
                count++;
                if (unfinished || text.trimmed().isEmpty() || placeholders(text) != placeholders(source))
                    problems << source;
            }
        }
        QVERIFY(!xml.hasError());
        QVERIFY(count > 100);
        QCOMPARE(problems, QStringList());
    }
};

int runPlatformTests(int argc, char *argv[])
{
    PlatformTests tests;
    return QTest::qExec(&tests, argc, argv);
}

#include "tst_platform.moc"
