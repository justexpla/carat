#pragma once

#include <QObject>
#include <QString>
#include <QStringList>

#include <atomic>
#include <functional>
#include <mutex>
#include <thread>

#include <sys/types.h>

// A program (the shell) running in a pseudo terminal. Its output is read on a thread of its own and
// handed to a callback there, so that reading never waits for the screen to be drawn.
class PtyProcess : public QObject
{
    Q_OBJECT

public:
    struct Options {
        QString program;
        QStringList arguments;
        QString workingDirectory;
        int columns = 80;
        int rows = 24;
        int cellWidth = 0;
        int cellHeight = 0;
    };

    // Called on the reader thread with every chunk the program writes.
    using OutputHandler = std::function<void(const char *data, size_t length)>;

    explicit PtyProcess(QObject *parent = nullptr);
    ~PtyProcess() override;

    // Starts the program; a program that cannot be found falls back to $SHELL, then /bin/sh.
    bool start(const Options &options, OutputHandler handler);
    bool isRunning() const { return m_masterFd >= 0; }

    // Thread-safe: may be called from the reader thread too (replies to queries).
    void write(const char *data, size_t length);
    void resize(int columns, int rows, int cellWidth, int cellHeight);

    // Working folder of the program in the foreground (usually the shell); empty if unknown.
    QString foregroundWorkingDirectory() const;

signals:
    // The program has ended (on the GUI thread).
    void finished(int exitCode);

private:
    void readLoop();
    void stop();

    int m_masterFd = -1;
    int m_wakeFds[2] = { -1, -1 };
    std::atomic<pid_t> m_pid { -1 };
    std::thread m_reader;
    std::mutex m_writeMutex;
    OutputHandler m_handler;
};
