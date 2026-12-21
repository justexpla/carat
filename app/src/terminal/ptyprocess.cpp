#include "ptyprocess.h"

#include <QDir>
#include <QFileInfo>
#include <QMetaObject>
#include <QStandardPaths>

#include <cerrno>
#include <csignal>
#include <cstring>
#include <vector>

#include <fcntl.h>
#include <poll.h>
#if defined(__APPLE__)
#include <libproc.h>
#include <util.h>
#else
#include <pty.h>
#endif
#include <sys/ioctl.h>
#include <sys/wait.h>
#include <termios.h>
#include <unistd.h>

extern char **environ;

namespace {

QString resolveProgram(const QString &program)
{
    if (program.isEmpty())
        return {};
    if (program.contains(QLatin1Char('/'))) {
        QFileInfo info(program);
        return info.isFile() && info.isExecutable() ? info.absoluteFilePath() : QString();
    }
    return QStandardPaths::findExecutable(program);
}

// Variables the shell gets on top of carat's own environment.
std::vector<std::string> buildEnvironment()
{
    static const char *const replaced[] = { "TERM=", "COLORTERM=", "COLUMNS=", "LINES=", "TERM_PROGRAM=",
                                            "TERM_PROGRAM_VERSION=", "WINDOWID=" };
    std::vector<std::string> env;
    for (char **entry = environ; *entry; ++entry) {
        bool skip = false;
        for (const char *prefix : replaced)
            skip = skip || std::strncmp(*entry, prefix, std::strlen(prefix)) == 0;
        if (!skip)
            env.emplace_back(*entry);
    }
    env.emplace_back("TERM=xterm-256color");
    env.emplace_back("COLORTERM=truecolor");
    env.emplace_back("TERM_PROGRAM=carat");
    return env;
}

// A pipe that the programs carat starts do not inherit.
bool openPipe(int fds[2])
{
#if defined(__APPLE__) // pipe2() is there only since macOS 27
    if (pipe(fds) != 0)
        return false;
    fcntl(fds[0], F_SETFD, FD_CLOEXEC);
    fcntl(fds[1], F_SETFD, FD_CLOEXEC);
    return true;
#else
    return pipe2(fds, O_CLOEXEC) == 0;
#endif
}

// The current folder of a running program, empty if it cannot be told.
QString workingDirectoryOf(pid_t pid)
{
#if defined(__APPLE__)
    proc_vnodepathinfo info = {};
    if (proc_pidinfo(pid, PROC_PIDVNODEPATHINFO, 0, &info, sizeof(info)) != int(sizeof(info)))
        return {};
    return QString::fromUtf8(info.pvi_cdir.vip_path);
#else
    return QFileInfo(QStringLiteral("/proc/%1/cwd").arg(pid)).symLinkTarget();
#endif
}

} // namespace

PtyProcess::PtyProcess(QObject *parent)
    : QObject(parent)
{
}

PtyProcess::~PtyProcess()
{
    stop();
}

bool PtyProcess::start(const Options &options, OutputHandler handler)
{
    if (m_masterFd >= 0)
        return false;

    QString program = resolveProgram(options.program);
    QStringList arguments = options.arguments;
    if (program.isEmpty()) {
        // The shell of the settings is gone: the user's login shell, then the last resort.
        program = resolveProgram(qEnvironmentVariable("SHELL"));
        if (program.isEmpty())
            program = QStringLiteral("/bin/sh");
        arguments.clear();
    }

    // Everything the child needs is prepared before fork(): after it, only async-signal-safe calls.
    std::vector<std::string> argStrings;
    argStrings.push_back(program.toStdString());
    for (const QString &argument : arguments)
        argStrings.push_back(argument.toStdString());
    std::vector<char *> argv;
    for (std::string &s : argStrings)
        argv.push_back(s.data());
    argv.push_back(nullptr);

    std::vector<std::string> envStrings = buildEnvironment();
    std::vector<char *> envp;
    for (std::string &s : envStrings)
        envp.push_back(s.data());
    envp.push_back(nullptr);

    const std::string programPath = program.toStdString();
    const std::string workDir = options.workingDirectory.isEmpty()
            ? QDir::homePath().toStdString() : options.workingDirectory.toStdString();

    struct winsize size = {};
    size.ws_col = static_cast<unsigned short>(qMax(1, options.columns));
    size.ws_row = static_cast<unsigned short>(qMax(1, options.rows));
    size.ws_xpixel = static_cast<unsigned short>(options.columns * options.cellWidth);
    size.ws_ypixel = static_cast<unsigned short>(options.rows * options.cellHeight);

    if (!openPipe(m_wakeFds))
        return false;

    int master = -1;
    const pid_t pid = forkpty(&master, nullptr, nullptr, &size);
    if (pid < 0) {
        ::close(m_wakeFds[0]);
        ::close(m_wakeFds[1]);
        m_wakeFds[0] = m_wakeFds[1] = -1;
        return false;
    }

    if (pid == 0) {
        // The child: a new session with the pty as its controlling terminal (done by forkpty).
        struct termios tio;
        if (tcgetattr(STDIN_FILENO, &tio) == 0) {
            tio.c_iflag |= IUTF8;
            tio.c_cc[VERASE] = 0x7f;
            tcsetattr(STDIN_FILENO, TCSANOW, &tio);
        }

        sigset_t all;
        sigemptyset(&all);
        sigprocmask(SIG_SETMASK, &all, nullptr);
        for (int sig = 1; sig < NSIG; ++sig)
            signal(sig, SIG_DFL);

        if (chdir(workDir.c_str()) != 0 && chdir("/") != 0)
            _exit(126);
        execve(programPath.c_str(), argv.data(), envp.data());
        _exit(127);
    }

    fcntl(master, F_SETFD, FD_CLOEXEC);
    m_masterFd = master;
    m_pid = pid;
    m_handler = std::move(handler);
    m_reader = std::thread([this] { readLoop(); });
    return true;
}

void PtyProcess::readLoop()
{
    std::vector<char> buffer(256 * 1024);
    pollfd fds[2] = { { m_masterFd, POLLIN, 0 }, { m_wakeFds[0], POLLIN, 0 } };

    for (;;) {
        if (poll(fds, 2, -1) < 0) {
            if (errno == EINTR)
                continue;
            break;
        }
        if (fds[1].revents)
            return; // stop() asked us to leave: it reaps the child itself.
        if (fds[0].revents & (POLLIN | POLLHUP | POLLERR)) {
            const ssize_t n = ::read(m_masterFd, buffer.data(), buffer.size());
            if (n > 0) {
                m_handler(buffer.data(), static_cast<size_t>(n));
                continue;
            }
            if (n < 0 && (errno == EINTR || errno == EAGAIN))
                continue;
            break; // EIO: every program holding the pty has closed it.
        }
    }

    int status = 0;
    int exitCode = 0;
    const pid_t pid = m_pid;
    if (waitpid(pid, &status, 0) == pid)
        exitCode = WIFEXITED(status) ? WEXITSTATUS(status) : 128 + WTERMSIG(status);
    m_pid = -1;
    QMetaObject::invokeMethod(this, [this, exitCode] { emit finished(exitCode); }, Qt::QueuedConnection);
}

void PtyProcess::stop()
{
    if (m_masterFd < 0)
        return;

    if (m_reader.joinable()) {
        const char wake = 1;
        [[maybe_unused]] ssize_t ignored = ::write(m_wakeFds[1], &wake, 1);
        m_reader.join();
    }

    const pid_t pid = m_pid;
    ::close(m_masterFd);
    m_masterFd = -1;
    ::close(m_wakeFds[0]);
    ::close(m_wakeFds[1]);
    m_wakeFds[0] = m_wakeFds[1] = -1;

    if (pid > 0) {
        // Like closing a terminal window: the session gets SIGHUP. Reaped in the background, so
        // that a program ignoring the signal does not hold up the window.
        kill(-pid, SIGHUP);
        kill(pid, SIGHUP);
        std::thread([pid] { waitpid(pid, nullptr, 0); }).detach();
    }
}

void PtyProcess::write(const char *data, size_t length)
{
    std::lock_guard<std::mutex> lock(m_writeMutex);
    while (length > 0 && m_masterFd >= 0) {
        const ssize_t n = ::write(m_masterFd, data, length);
        if (n < 0) {
            if (errno == EINTR)
                continue;
            if (errno == EAGAIN) {
                pollfd fd = { m_masterFd, POLLOUT, 0 };
                poll(&fd, 1, 100);
                continue;
            }
            return;
        }
        data += n;
        length -= static_cast<size_t>(n);
    }
}

void PtyProcess::resize(int columns, int rows, int cellWidth, int cellHeight)
{
    if (m_masterFd < 0)
        return;
    struct winsize size = {};
    size.ws_col = static_cast<unsigned short>(qMax(1, columns));
    size.ws_row = static_cast<unsigned short>(qMax(1, rows));
    size.ws_xpixel = static_cast<unsigned short>(columns * cellWidth);
    size.ws_ypixel = static_cast<unsigned short>(rows * cellHeight);
    ioctl(m_masterFd, TIOCSWINSZ, &size);
}

QString PtyProcess::foregroundWorkingDirectory() const
{
    if (m_masterFd < 0)
        return {};
    const pid_t shell = m_pid;
    pid_t group = tcgetpgrp(m_masterFd);
    if (group <= 0)
        group = shell;
    QString dir = workingDirectoryOf(group);
    if (dir.isEmpty() && group != shell)
        dir = workingDirectoryOf(shell);
    return dir;
}
