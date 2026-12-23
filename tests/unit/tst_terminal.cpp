#include "suites.h"

#include "terminalitem.h"

#include <QClipboard>
#include <QGuiApplication>
#include <QQuickWindow>
#include <QRegularExpression>
#include <QtTest>

// The terminal with a small program in it instead of a shell.
class TerminalTests : public QObject
{
    Q_OBJECT

    std::unique_ptr<QQuickWindow> m_window;
    TerminalItem *m_terminal = nullptr;
    QString m_text;

    void run(const QString &script)
    {
        m_terminal->setProperty("shellProgram", "/bin/sh");
        m_terminal->setProperty("shellArguments", QStringList({ "-c", script }));
        m_terminal->startShellProgram();
    }

    // All the text of the terminal, the history too, without the colors.
    QString text()
    {
        const QString path = QDir::homePath() + "/contents.vt";
        if (m_terminal->saveContents(path)) { // false: nothing new
            QFile file(path);
            if (file.open(QIODevice::ReadOnly))
                m_text = QString::fromUtf8(file.readAll());
            static const QRegularExpression escapes("\\x1b(\\[[0-9;:?]*[a-zA-Z]|\\][^\\x07\\x1b]*(\\x07|\\x1b\\\\)|[()].)");
            m_text.remove(escapes);
        }
        return m_text;
    }

    // Programs that show what they are sent: ^[ for Esc.
    void runCat(const QString &before = QString())
    {
        run("stty -echo -icanon; " + before + " echo ready; exec cat -v");
        QTRY_VERIFY(text().contains("ready"));
    }

private slots:
    void init()
    {
        m_text.clear();
        m_window = std::make_unique<QQuickWindow>();
        m_window->resize(800, 480);
        m_terminal = new TerminalItem(m_window->contentItem());
        m_terminal->setFont(QFont("monospace", 10));
        m_terminal->setSize(m_window->size());
        m_terminal->setFocus(true);
        m_window->show();
        m_window->requestActivate();
        QVERIFY(QTest::qWaitForWindowActive(m_window.get()));
        QVERIFY(m_terminal->hasActiveFocus());
    }

    void cleanup()
    {
        m_window.reset();
    }

    void showsOutput()
    {
        run("printf 'plain \\033[1;31mred\\033[0m Привет\\n'; sleep 30");
        QTRY_VERIFY(text().contains("plain red Привет"));
    }

    void tellsWhenTheProgramEnds()
    {
        QSignalSpy finished(m_terminal, &TerminalItem::finished);
        run("exit 0");
        QTRY_COMPARE(finished.count(), 1);
    }

    void typing()
    {
        runCat();
        for (char c : QByteArray("echo Hi"))
            QTest::keyClick(m_window.get(), c);
        QTRY_VERIFY(text().contains("echo Hi"));
    }

    void keys_data()
    {
        QTest::addColumn<int>("key");
        QTest::addColumn<Qt::KeyboardModifiers>("modifiers");
        QTest::addColumn<QString>("sent");
        QTest::newRow("up") << int(Qt::Key_Up) << Qt::KeyboardModifiers() << "^[[A";
        QTest::newRow("ctrl+right") << int(Qt::Key_Right) << Qt::KeyboardModifiers(Qt::ControlModifier) << "^[[1;5C";
        QTest::newRow("delete") << int(Qt::Key_Delete) << Qt::KeyboardModifiers() << "^[[3~";
        QTest::newRow("backspace") << int(Qt::Key_Backspace) << Qt::KeyboardModifiers() << "^?";
        QTest::newRow("escape") << int(Qt::Key_Escape) << Qt::KeyboardModifiers() << "^[";
        QTest::newRow("F5") << int(Qt::Key_F5) << Qt::KeyboardModifiers() << "^[[15~";
    }

    void keys()
    {
        QFETCH(int, key);
        QFETCH(Qt::KeyboardModifiers, modifiers);
        QFETCH(QString, sent);
        runCat();
        QTest::keyClick(m_window.get(), Qt::Key(key), modifiers);
        QTRY_VERIFY2(text().contains(sent), qPrintable(text()));
    }

    void controlCInterrupts()
    {
        QSignalSpy finished(m_terminal, &TerminalItem::finished);
        run("echo ready; sleep 30");
        QTRY_VERIFY(text().contains("ready"));
        QTest::keyClick(m_window.get(), Qt::Key_C, Qt::ControlModifier);
        QTRY_COMPARE(finished.count(), 1);
    }

    void pasteOfSeveralLinesAsksFirst()
    {
        QSignalSpy unsafe(m_terminal, &TerminalItem::unsafePaste);
        runCat();
        m_terminal->paste("one\ntwo");
        QCOMPARE(unsafe.count(), 1);
        QCOMPARE(unsafe.first().first().toString(), "one\ntwo");
        QTest::qWait(200);
        QVERIFY(!text().contains("one"));
        m_terminal->pasteConfirmed("one\ntwo");
        QTRY_VERIFY(text().contains("two"));
    }

    void pasteIntoAProgramThatExpectsIt()
    {
        QSignalSpy unsafe(m_terminal, &TerminalItem::unsafePaste);
        runCat("printf '\\033[?2004h';");
        m_terminal->paste("one\ntwo");
        QTRY_VERIFY(text().contains("^[[201~"));
        QVERIFY(text().contains("^[[200~one"));
        QCOMPARE(unsafe.count(), 0);
    }

    void size()
    {
        run("while :; do stty size; sleep 0.1; done");
        const QSize before = m_terminal->terminalSize();
        QTRY_VERIFY(text().contains(QString("%1 %2").arg(before.height()).arg(before.width())));
        m_terminal->setSize(QSizeF(400, 240));
        QTRY_VERIFY(m_terminal->terminalSize().width() < before.width());
        const QSize after = m_terminal->terminalSize();
        QTRY_VERIFY(text().contains(QString("%1 %2").arg(after.height()).arg(after.width())));
    }

    void history()
    {
        run("seq 1 300; echo end; sleep 30");
        QTRY_VERIFY(text().contains("end"));
        QVERIFY(text().contains("\n1\r\n") || text().startsWith("1\r\n"));
        QTRY_VERIFY(m_terminal->scrollbarMaximum() > 200);
        QTRY_COMPARE(m_terminal->scrollbarCurrentValue(), m_terminal->scrollbarMaximum());
        m_terminal->scrollLines(-10);
        QTRY_COMPARE(m_terminal->scrollbarCurrentValue(), m_terminal->scrollbarMaximum() - 10);
        m_terminal->scrollTo(0);
        QTRY_COMPARE(m_terminal->scrollbarCurrentValue(), 0);
    }

    void find_data()
    {
        QTest::addColumn<QString>("needle");
        QTest::addColumn<int>("flags");
        QTest::addColumn<int>("total");
        const int advanced = TerminalItem::FindAdvanced;
        QTest::newRow("plain") << "apple" << 0 << 3;
        QTest::newRow("nothing") << "pear" << 0 << 0;
        QTest::newRow("advanced") << "apple" << advanced << 3;
        QTest::newRow("match case") << "Apple" << (advanced | TerminalItem::FindMatchCase) << 1;
        QTest::newRow("whole words") << "apple" << (advanced | TerminalItem::FindWholeWords) << 2;
        QTest::newRow("regex") << "^p\\w+e" << (advanced | TerminalItem::FindRegex) << 1;
        QTest::newRow("broken regex") << "(" << (advanced | TerminalItem::FindRegex) << 0;
        QTest::newRow("Cyrillic") << "яблоко" << advanced << 1;
    }

    void find()
    {
        QFETCH(QString, needle);
        QFETCH(int, flags);
        QFETCH(int, total);
        run("printf 'Apple\\napple\\npineapple\\nЯблоко\\nend\\n'; sleep 30");
        QTRY_VERIFY(text().contains("end"));
        QSignalSpy found(m_terminal, &TerminalItem::findFinished);
        m_terminal->find(needle, 0, flags);
        QTRY_VERIFY(!found.isEmpty());
        QCOMPARE(found.last().at(0).toBool(), total > 0);
        QCOMPARE(found.last().at(2).toInt(), total);
    }

    void titleBellProgress()
    {
        QSignalSpy bell(m_terminal, &TerminalItem::bell);
        run("printf '\\033]0;My title\\007\\007\\033]9;4;1;42\\007'; sleep 30");
        QTRY_COMPARE(m_terminal->title(), "My title");
        QTRY_COMPARE(bell.count(), 1);
        QTRY_COMPARE(m_terminal->progressState(), 1);
        QCOMPARE(m_terminal->progressValue(), 42);
    }

    void selectsAndCopies()
    {
        run("echo first second; sleep 30");
        QTRY_VERIFY(text().contains("second"));
        // A double click selects the word.
        for (int i = 0; i < 2; i++) {
            m_terminal->mousePress(12, 6, Qt::LeftButton, Qt::NoModifier);
            m_terminal->mouseRelease(12, 6, Qt::LeftButton, Qt::NoModifier);
        }
        m_terminal->copyClipboard();
        QTRY_COMPARE(QGuiApplication::clipboard()->text(), "first");
    }

    void restoresTheTextOfTheLastSession()
    {
        const QString path = QDir::homePath() + "/last.vt";
        QFile file(path);
        QVERIFY(file.open(QIODevice::WriteOnly));
        file.write("from the last time\r\n");
        file.close();
        m_terminal->setProperty("restoreContentsFrom", path);
        run("echo now; sleep 30");
        QTRY_VERIFY(text().contains("now"));
        QVERIFY(text().indexOf("from the last time") < text().indexOf("now"));
        QVERIFY(text().contains("from the last time"));
    }
};

int runTerminalTests(int argc, char *argv[])
{
    TerminalTests tests;
    return QTest::qExec(&tests, argc, argv);
}

#include "tst_terminal.moc"
