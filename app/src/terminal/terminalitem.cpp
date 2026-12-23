#include "terminalitem.h"

#include "boxdrawing.h"
#include "notifications.h"
#include "ptyprocess.h"
#ifdef Q_OS_MACOS
#include "macwindow.h"
#endif

#include <QClipboard>
#include <QDir>
#include <QFile>
#include <QSaveFile>
#include <QProcess>
#include <QDesktopServices>
#include <QImage>
#include <QPainterPath>
#include <QQuickWindow>
#include <QRegularExpression>
#include <QUrl>
#include <QDateTime>
#include <QFileInfo>
#include <QFontMetricsF>
#include <QGuiApplication>
#include <QInputMethodEvent>
#include <QKeyEvent>
#include <QKeySequence>
#include <QPainter>
#include <QStyleHints>

#include <chrono>
#include <mutex>
#include <cstring>

namespace {

struct KeycodeEntry {
    quint32 keycode;
    GhosttyKey key;
};

const KeycodeEntry kX11Keycodes[] = {
#include "x11keycodes.inc"
};

// The physical key from the X11 keycode; for other platforms, a guess from the Qt key.
GhosttyKey physicalKey(const QKeyEvent *event)
{
    static const QHash<quint32, GhosttyKey> byKeycode = [] {
        QHash<quint32, GhosttyKey> map;
        for (const KeycodeEntry &entry : kX11Keycodes)
            map.insert(entry.keycode, entry.key);
        return map;
    }();
    if (QGuiApplication::platformName() == QLatin1String("xcb")) {
        const auto it = byKeycode.constFind(event->nativeScanCode());
        if (it != byKeycode.constEnd())
            return it.value();
    }

    const int key = event->key();
    if (key >= Qt::Key_A && key <= Qt::Key_Z)
        return static_cast<GhosttyKey>(GHOSTTY_KEY_A + (key - Qt::Key_A));
    if (key >= Qt::Key_0 && key <= Qt::Key_9)
        return static_cast<GhosttyKey>(GHOSTTY_KEY_DIGIT_0 + (key - Qt::Key_0));
    if (key >= Qt::Key_F1 && key <= Qt::Key_F25)
        return static_cast<GhosttyKey>(GHOSTTY_KEY_F1 + (key - Qt::Key_F1));
    switch (key) {
    case Qt::Key_Escape: return GHOSTTY_KEY_ESCAPE;
    case Qt::Key_Tab:
    case Qt::Key_Backtab: return GHOSTTY_KEY_TAB;
    case Qt::Key_Backspace: return GHOSTTY_KEY_BACKSPACE;
    case Qt::Key_Return: return GHOSTTY_KEY_ENTER;
    case Qt::Key_Enter: return GHOSTTY_KEY_NUMPAD_ENTER;
    case Qt::Key_Insert: return GHOSTTY_KEY_INSERT;
    case Qt::Key_Delete: return GHOSTTY_KEY_DELETE;
    case Qt::Key_Home: return GHOSTTY_KEY_HOME;
    case Qt::Key_End: return GHOSTTY_KEY_END;
    case Qt::Key_Left: return GHOSTTY_KEY_ARROW_LEFT;
    case Qt::Key_Right: return GHOSTTY_KEY_ARROW_RIGHT;
    case Qt::Key_Up: return GHOSTTY_KEY_ARROW_UP;
    case Qt::Key_Down: return GHOSTTY_KEY_ARROW_DOWN;
    case Qt::Key_PageUp: return GHOSTTY_KEY_PAGE_UP;
    case Qt::Key_PageDown: return GHOSTTY_KEY_PAGE_DOWN;
    case Qt::Key_Space: return GHOSTTY_KEY_SPACE;
    case Qt::Key_Minus: return GHOSTTY_KEY_MINUS;
    case Qt::Key_Equal: return GHOSTTY_KEY_EQUAL;
    case Qt::Key_BracketLeft: return GHOSTTY_KEY_BRACKET_LEFT;
    case Qt::Key_BracketRight: return GHOSTTY_KEY_BRACKET_RIGHT;
    case Qt::Key_Backslash: return GHOSTTY_KEY_BACKSLASH;
    case Qt::Key_Semicolon: return GHOSTTY_KEY_SEMICOLON;
    case Qt::Key_Apostrophe: return GHOSTTY_KEY_QUOTE;
    case Qt::Key_Comma: return GHOSTTY_KEY_COMMA;
    case Qt::Key_Period: return GHOSTTY_KEY_PERIOD;
    case Qt::Key_Slash: return GHOSTTY_KEY_SLASH;
    case Qt::Key_QuoteLeft: return GHOSTTY_KEY_BACKQUOTE;
    case Qt::Key_Shift: return GHOSTTY_KEY_SHIFT_LEFT;
    case Qt::Key_Control: return GHOSTTY_KEY_CONTROL_LEFT;
    case Qt::Key_Alt: return GHOSTTY_KEY_ALT_LEFT;
    case Qt::Key_Meta: return GHOSTTY_KEY_META_LEFT;
    case Qt::Key_CapsLock: return GHOSTTY_KEY_CAPS_LOCK;
    case Qt::Key_NumLock: return GHOSTTY_KEY_NUM_LOCK;
    case Qt::Key_Menu: return GHOSTTY_KEY_CONTEXT_MENU;
    default: return GHOSTTY_KEY_UNIDENTIFIED;
    }
}

// What the key types on a US layout without Shift: the "unshifted codepoint" of the Kitty protocol
// for keys whose own character Qt only gives shifted.
char32_t usLayoutCharacter(GhosttyKey key)
{
    if (key >= GHOSTTY_KEY_A && key <= GHOSTTY_KEY_Z)
        return U'a' + (key - GHOSTTY_KEY_A);
    if (key >= GHOSTTY_KEY_DIGIT_0 && key <= GHOSTTY_KEY_DIGIT_9)
        return U'0' + (key - GHOSTTY_KEY_DIGIT_0);
    switch (key) {
    case GHOSTTY_KEY_BACKQUOTE: return U'`';
    case GHOSTTY_KEY_MINUS: return U'-';
    case GHOSTTY_KEY_EQUAL: return U'=';
    case GHOSTTY_KEY_BRACKET_LEFT: return U'[';
    case GHOSTTY_KEY_BRACKET_RIGHT: return U']';
    case GHOSTTY_KEY_BACKSLASH: return U'\\';
    case GHOSTTY_KEY_SEMICOLON: return U';';
    case GHOSTTY_KEY_QUOTE: return U'\'';
    case GHOSTTY_KEY_COMMA: return U',';
    case GHOSTTY_KEY_PERIOD: return U'.';
    case GHOSTTY_KEY_SLASH: return U'/';
    case GHOSTTY_KEY_SPACE: return U' ';
    default: return 0;
    }
}

GhosttyMods ghosttyMods(Qt::KeyboardModifiers modifiers)
{
    GhosttyMods mods = 0;
    if (modifiers & Qt::ShiftModifier)
        mods |= GHOSTTY_MODS_SHIFT;
    if (modifiers & Qt::ControlModifier)
        mods |= GHOSTTY_MODS_CTRL;
    if (modifiers & Qt::AltModifier)
        mods |= GHOSTTY_MODS_ALT;
    if (modifiers & Qt::MetaModifier)
        mods |= GHOSTTY_MODS_SUPER;
    return mods;
}

GhosttyMouseButton ghosttyButton(int qtButton)
{
    switch (qtButton) {
    case Qt::LeftButton: return GHOSTTY_MOUSE_BUTTON_LEFT;
    case Qt::RightButton: return GHOSTTY_MOUSE_BUTTON_RIGHT;
    case Qt::MiddleButton: return GHOSTTY_MOUSE_BUTTON_MIDDLE;
    case Qt::BackButton: return GHOSTTY_MOUSE_BUTTON_EIGHT;
    case Qt::ForwardButton: return GHOSTTY_MOUSE_BUTTON_NINE;
    default: return GHOSTTY_MOUSE_BUTTON_UNKNOWN;
    }
}

QColor toQColor(GhosttyColorRgb c)
{
    return QColor(c.r, c.g, c.b);
}

GhosttyColorRgb toRgb(const QColor &c)
{
    return GhosttyColorRgb { static_cast<uint8_t>(c.red()), static_cast<uint8_t>(c.green()),
                             static_cast<uint8_t>(c.blue()) };
}

uint64_t monotonicNs()
{
    return static_cast<uint64_t>(std::chrono::duration_cast<std::chrono::nanoseconds>(
            std::chrono::steady_clock::now().time_since_epoch()).count());
}

// PNG images of the Kitty graphics protocol, decoded by Qt to RGBA for libghostty.
bool decodePng(void *, const GhosttyAllocator *allocator, const uint8_t *data, size_t length, GhosttySysImage *out)
{
    QImage image;
    if (!image.loadFromData(data, static_cast<int>(length), "PNG"))
        return false;
    image = image.convertToFormat(QImage::Format_RGBA8888);
    const size_t rowBytes = static_cast<size_t>(image.width()) * 4;
    const size_t total = rowBytes * static_cast<size_t>(image.height());
    uint8_t *pixels = ghostty_alloc(allocator, total);
    if (!pixels)
        return false;
    for (int y = 0; y < image.height(); ++y)
        std::memcpy(pixels + rowBytes * static_cast<size_t>(y), image.constScanLine(y), rowBytes);
    out->width = static_cast<uint32_t>(image.width());
    out->height = static_cast<uint32_t>(image.height());
    out->data = pixels;
    out->data_len = total;
    return true;
}

// Pixels of a Kitty image in the formats libghostty keeps them in (PNG is already decoded).
QImage toQImage(GhosttyKittyImageFormat format, uint32_t width, uint32_t height, const GhosttyString &pixels)
{
    const int w = static_cast<int>(width);
    const int h = static_cast<int>(height);
    switch (format) {
    case GHOSTTY_KITTY_IMAGE_FORMAT_RGBA:
    case GHOSTTY_KITTY_IMAGE_FORMAT_PNG:
        if (pixels.len >= size_t(w) * h * 4)
            return QImage(pixels.ptr, w, h, w * 4, QImage::Format_RGBA8888).copy();
        break;
    case GHOSTTY_KITTY_IMAGE_FORMAT_RGB:
        if (pixels.len >= size_t(w) * h * 3)
            return QImage(pixels.ptr, w, h, w * 3, QImage::Format_RGB888).copy();
        break;
    case GHOSTTY_KITTY_IMAGE_FORMAT_GRAY:
        if (pixels.len >= size_t(w) * h)
            return QImage(pixels.ptr, w, h, w, QImage::Format_Grayscale8).copy();
        break;
    case GHOSTTY_KITTY_IMAGE_FORMAT_GRAY_ALPHA:
        if (pixels.len >= size_t(w) * h * 2) {
            QImage image(w, h, QImage::Format_RGBA8888);
            for (int y = 0; y < h; ++y) {
                const uint8_t *in = pixels.ptr + size_t(y) * w * 2;
                uint8_t *line = image.scanLine(y);
                for (int x = 0; x < w; ++x) {
                    line[x * 4] = line[x * 4 + 1] = line[x * 4 + 2] = in[x * 2];
                    line[x * 4 + 3] = in[x * 2 + 1];
                }
            }
            return image;
        }
        break;
    default:
        break;
    }
    return {};
}

Qt::CursorShape toCursorShape(GhosttyMouseShape shape, bool usesMouse)
{
    switch (shape) {
    case GHOSTTY_MOUSE_SHAPE_POINTER: return Qt::PointingHandCursor;
    case GHOSTTY_MOUSE_SHAPE_TEXT:
    case GHOSTTY_MOUSE_SHAPE_VERTICAL_TEXT: return Qt::IBeamCursor;
    case GHOSTTY_MOUSE_SHAPE_HELP: return Qt::WhatsThisCursor;
    case GHOSTTY_MOUSE_SHAPE_PROGRESS: return Qt::BusyCursor;
    case GHOSTTY_MOUSE_SHAPE_WAIT: return Qt::WaitCursor;
    case GHOSTTY_MOUSE_SHAPE_CELL:
    case GHOSTTY_MOUSE_SHAPE_CROSSHAIR: return Qt::CrossCursor;
    case GHOSTTY_MOUSE_SHAPE_MOVE:
    case GHOSTTY_MOUSE_SHAPE_ALL_SCROLL: return Qt::SizeAllCursor;
    case GHOSTTY_MOUSE_SHAPE_NO_DROP:
    case GHOSTTY_MOUSE_SHAPE_NOT_ALLOWED: return Qt::ForbiddenCursor;
    case GHOSTTY_MOUSE_SHAPE_GRAB: return Qt::OpenHandCursor;
    case GHOSTTY_MOUSE_SHAPE_GRABBING: return Qt::ClosedHandCursor;
    case GHOSTTY_MOUSE_SHAPE_COL_RESIZE:
    case GHOSTTY_MOUSE_SHAPE_E_RESIZE:
    case GHOSTTY_MOUSE_SHAPE_W_RESIZE:
    case GHOSTTY_MOUSE_SHAPE_EW_RESIZE: return Qt::SizeHorCursor;
    case GHOSTTY_MOUSE_SHAPE_ROW_RESIZE:
    case GHOSTTY_MOUSE_SHAPE_N_RESIZE:
    case GHOSTTY_MOUSE_SHAPE_S_RESIZE:
    case GHOSTTY_MOUSE_SHAPE_NS_RESIZE: return Qt::SizeVerCursor;
    case GHOSTTY_MOUSE_SHAPE_NE_RESIZE:
    case GHOSTTY_MOUSE_SHAPE_SW_RESIZE:
    case GHOSTTY_MOUSE_SHAPE_NESW_RESIZE: return Qt::SizeBDiagCursor;
    case GHOSTTY_MOUSE_SHAPE_NW_RESIZE:
    case GHOSTTY_MOUSE_SHAPE_SE_RESIZE:
    case GHOSTTY_MOUSE_SHAPE_NWSE_RESIZE: return Qt::SizeFDiagCursor;
    default: return usesMouse ? Qt::ArrowCursor : Qt::IBeamCursor;
    }
}

// Held for links: a click opens the one under the pointer. On macOS a click with Control is a right one.
#ifdef Q_OS_MACOS
constexpr Qt::KeyboardModifier kLinkModifier = Qt::MetaModifier; // Command
constexpr Qt::Key kLinkKey = Qt::Key_Meta;
#else
constexpr Qt::KeyboardModifier kLinkModifier = Qt::ControlModifier;
constexpr Qt::Key kLinkKey = Qt::Key_Control;
#endif

#ifdef Q_OS_MACOS
// The keys that move through any text on a Mac, as the keys shells know for the same (Ghostty and
// others do so too); null for the rest.
const char *macEditingKey(const QKeyEvent *event)
{
    const Qt::KeyboardModifiers mods = event->modifiers() & ~Qt::KeypadModifier; // arrows have it
    if (mods == Qt::AltModifier) { // Option
        switch (event->key()) {
        case Qt::Key_Left: return "\033b"; // a word back
        case Qt::Key_Right: return "\033f"; // a word forward
        default: return nullptr;
        }
    }
    if (mods == Qt::MetaModifier) { // Command
        switch (event->key()) {
        case Qt::Key_Left: return "\x01"; // Ctrl+A: start of the line
        case Qt::Key_Right: return "\x05"; // Ctrl+E: end of the line
        case Qt::Key_Backspace: return "\x15"; // Ctrl+U: delete the line
        default: return nullptr;
        }
    }
    return nullptr;
}
#endif

const QByteArray kVersionString = QByteArrayLiteral("carat " APP_VERSION);

// Widest Latin text, as Konsole measured it: the cell is as wide as an average of these.
const char kRepresentativeChars[] =
        "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefgjijklmnopqrstuvwxyz0123456789./+@";

} // namespace

TerminalItem::TerminalItem(QQuickItem *parent)
    : QQuickPaintedItem(parent)
    , m_pty(std::make_unique<PtyProcess>())
{
    setFlag(ItemAcceptsInputMethod, true);
    setFlag(ItemIsFocusScope, false);
    setAcceptedMouseButtons(Qt::NoButton); // the mouse comes from the MouseArea above (CRT distortion).
    setOpaquePainting(true);

    ghostty_terminal_new(nullptr, &m_terminal, static_cast<uint16_t>(m_columns), static_cast<uint16_t>(m_rows));
    ghostty_terminal_set(m_terminal, GHOSTTY_TERMINAL_OPT_USERDATA, this);
    ghostty_terminal_set(m_terminal, GHOSTTY_TERMINAL_OPT_WRITE_PTY, reinterpret_cast<const void *>(&TerminalItem::onWritePty));
    ghostty_terminal_set(m_terminal, GHOSTTY_TERMINAL_OPT_TITLE_CHANGED, reinterpret_cast<const void *>(&TerminalItem::onTitleChanged));
    ghostty_terminal_set(m_terminal, GHOSTTY_TERMINAL_OPT_RENDER_HOLD, reinterpret_cast<const void *>(&TerminalItem::onRenderHold));
    ghostty_terminal_set(m_terminal, GHOSTTY_TERMINAL_OPT_CLIPBOARD_WRITE, reinterpret_cast<const void *>(&TerminalItem::onClipboardWrite));
    ghostty_terminal_set(m_terminal, GHOSTTY_TERMINAL_OPT_DESKTOP_NOTIFICATION, reinterpret_cast<const void *>(&TerminalItem::onDesktopNotification));
    ghostty_terminal_set(m_terminal, GHOSTTY_TERMINAL_OPT_COLOR_SCHEME, reinterpret_cast<const void *>(&TerminalItem::onColorSchemeQuery));
    ghostty_terminal_set(m_terminal, GHOSTTY_TERMINAL_OPT_SIZE, reinterpret_cast<const void *>(&TerminalItem::onSizeQuery));
    ghostty_terminal_set(m_terminal, GHOSTTY_TERMINAL_OPT_XTVERSION, reinterpret_cast<const void *>(&TerminalItem::onXtversion));
    ghostty_terminal_set(m_terminal, GHOSTTY_TERMINAL_OPT_PROGRESS_REPORT, reinterpret_cast<const void *>(&TerminalItem::onProgressReport));
    ghostty_terminal_set(m_terminal, GHOSTTY_TERMINAL_OPT_BELL, reinterpret_cast<const void *>(&TerminalItem::onBell));

    // Images (Kitty graphics protocol): sent in the escape codes, or through a temporary file or
    // shared memory (programs running here could read those anyway). Plain files stay off: a
    // program on another machine (ssh) must not make carat read files of this one.
    static std::once_flag pngDecoder;
    std::call_once(pngDecoder, [] { ghostty_sys_set(GHOSTTY_SYS_OPT_DECODE_PNG, reinterpret_cast<const void *>(&decodePng)); });
    uint64_t imageStorage = 256ull * 1024 * 1024;
    ghostty_terminal_set(m_terminal, GHOSTTY_TERMINAL_OPT_KITTY_IMAGE_STORAGE_LIMIT, &imageStorage);
    const QByteArray tempDir = QDir::tempPath().toUtf8();
    GhosttyString tempDirString { reinterpret_cast<const uint8_t *>(tempDir.constData()), static_cast<size_t>(tempDir.size()) };
    ghostty_terminal_set(m_terminal, GHOSTTY_TERMINAL_OPT_KITTY_IMAGE_MEDIUM_TEMP_FILE, &tempDirString);
    bool sharedMemory = true;
    ghostty_terminal_set(m_terminal, GHOSTTY_TERMINAL_OPT_KITTY_IMAGE_MEDIUM_SHARED_MEM, &sharedMemory);

    const QByteArray terminfo("xterm-256color");
    GhosttyString terminfoName { reinterpret_cast<const uint8_t *>(terminfo.constData()), static_cast<size_t>(terminfo.size()) };
    ghostty_terminal_set(m_terminal, GHOSTTY_TERMINAL_OPT_TERMINFO_NAME, &terminfoName);
    applyHistorySize();

    ghostty_render_state_new(nullptr, &m_renderState);
    ghostty_render_state_row_iterator_new(nullptr, &m_rowIterator);
    ghostty_render_state_row_cells_new(nullptr, &m_rowCells);
    ghostty_render_state_image_iterator_new(nullptr, &m_imageIterator);
    ghostty_key_encoder_new(nullptr, &m_keyEncoder);
    ghostty_key_event_new(nullptr, &m_keyEvent);
    ghostty_mouse_encoder_new(nullptr, &m_mouseEncoder);
    ghostty_mouse_event_new(nullptr, &m_mouseEvent);
    bool trackLastCell = true;
    ghostty_mouse_encoder_set(m_mouseEncoder, GHOSTTY_MOUSE_ENCODER_OPT_TRACK_LAST_CELL, &trackLastCell);
    ghostty_selection_gesture_new(nullptr, &m_gesture);
    ghostty_selection_gesture_event_new(nullptr, &m_gesturePress, GHOSTTY_SELECTION_GESTURE_EVENT_TYPE_PRESS);
    ghostty_selection_gesture_event_new(nullptr, &m_gestureDrag, GHOSTTY_SELECTION_GESTURE_EVENT_TYPE_DRAG);
    ghostty_selection_gesture_event_new(nullptr, &m_gestureRelease, GHOSTTY_SELECTION_GESTURE_EVENT_TYPE_RELEASE);
    ghostty_selection_gesture_event_new(nullptr, &m_gestureTick, GHOSTTY_SELECTION_GESTURE_EVENT_TYPE_AUTOSCROLL_TICK);

    m_frameTimer.setSingleShot(true);
    m_frameTimer.setTimerType(Qt::PreciseTimer);
    connect(&m_frameTimer, &QTimer::timeout, this, &TerminalItem::refresh);
    m_lastRefresh.start();
    m_lastResize.start();
    m_clock.start();

    m_blinkTimer.setInterval(QGuiApplication::styleHints()->cursorFlashTime() > 0
                             ? QGuiApplication::styleHints()->cursorFlashTime() / 2 : 500);
    connect(&m_blinkTimer, &QTimer::timeout, this, [this] {
        m_cursorBlinkOn = !m_cursorBlinkOn;
        update();
    });

    // A program that died in the middle leaves its progress behind: it goes after a while
    // without news, as in other terminals.
    m_progressTimeout.setSingleShot(true);
    m_progressTimeout.setInterval(15000);
    connect(&m_progressTimeout, &QTimer::timeout, this, [this] { setProgress(0, -1); });

    // History is compressed a few seconds after the output stops, a step at a time.
    m_compressTimer.setSingleShot(true);
    connect(&m_compressTimer, &QTimer::timeout, this, &TerminalItem::compressStep);

    m_advancedRescanTimer.setSingleShot(true);
    connect(&m_advancedRescanTimer, &QTimer::timeout, this, &TerminalItem::advancedRescan);

    m_autoscrollTimer.setInterval(50);
    connect(&m_autoscrollTimer, &QTimer::timeout, this, &TerminalItem::autoscrollTick);

    connect(m_pty.get(), &PtyProcess::finished, this, &TerminalItem::finished);

    setColorScheme(QStringLiteral("cool-retro-term"));
    updateFontMetrics();
}

TerminalItem::~TerminalItem()
{
    m_pty.reset(); // stops the reader thread before the terminal goes away

    ghostty_search_free(m_search);
    ghostty_selection_gesture_event_free(m_gestureTick);
    ghostty_selection_gesture_event_free(m_gestureRelease);
    ghostty_selection_gesture_event_free(m_gestureDrag);
    ghostty_selection_gesture_event_free(m_gesturePress);
    ghostty_selection_gesture_free(m_gesture, m_terminal);
    ghostty_mouse_event_free(m_mouseEvent);
    ghostty_mouse_encoder_free(m_mouseEncoder);
    ghostty_key_event_free(m_keyEvent);
    ghostty_key_encoder_free(m_keyEncoder);
    ghostty_render_state_image_iterator_free(m_imageIterator);
    ghostty_render_state_row_cells_free(m_rowCells);
    ghostty_render_state_row_iterator_free(m_rowIterator);
    ghostty_render_state_free(m_renderState);
    ghostty_terminal_free(m_terminal);
}

// PROGRAM ////////////////////////////////////////////////////////////////////////////////////////

void TerminalItem::startShellProgram()
{
    if (m_pty->isRunning())
        return;
    // The text of the tab from the last session, above the new shell.
    if (!m_restoreContentsFrom.isEmpty()) {
        QFile file(m_restoreContentsFrom);
        if (file.open(QIODevice::ReadOnly)) {
            const QByteArray saved = file.readAll();
            if (!saved.isEmpty()) {
                const QByteArray separator = "\x1b[0m\r\n\x1b[2m\xe2\x94\x80\xe2\x94\x80 "
                        + QDateTime::currentDateTime().toString(QStringLiteral("dd.MM.yyyy HH:mm")).toUtf8()
                        + " \xe2\x94\x80\xe2\x94\x80\x1b[0m\r\n";
                std::lock_guard<std::mutex> lock(m_mutex);
                ghostty_terminal_vt_write(m_terminal, reinterpret_cast<const uint8_t *>(saved.constData()), static_cast<size_t>(saved.size()));
                ghostty_terminal_vt_write(m_terminal, reinterpret_cast<const uint8_t *>(separator.constData()), static_cast<size_t>(separator.size()));
            }
        }
        refresh();
    }

    PtyProcess::Options options;
    options.program = m_shellProgram.isEmpty() ? qEnvironmentVariable("SHELL") : m_shellProgram;
    options.arguments = m_shellArguments;
    options.workingDirectory = m_initialWorkingDirectory;
    options.columns = m_columns;
    options.rows = m_rows;
    options.cellWidth = m_cellWidth;
    options.cellHeight = m_cellHeight;
    m_pty->start(options, [this](const char *data, size_t length) { onOutput(data, length); });
}

QString TerminalItem::currentDir() const
{
    QString dir = m_pty->foregroundWorkingDirectory();
    if (dir.isEmpty()) {
        std::lock_guard<std::mutex> lock(m_mutex);
        GhosttyString pwd {};
        if (ghostty_terminal_get(m_terminal, GHOSTTY_TERMINAL_DATA_PWD, &pwd) == GHOSTTY_SUCCESS && pwd.len > 0) {
            const QUrl url(QString::fromUtf8(reinterpret_cast<const char *>(pwd.ptr), static_cast<qsizetype>(pwd.len)));
            dir = url.isLocalFile() ? url.toLocalFile() : url.toString();
        }
    }
    return dir;
}

void TerminalItem::onOutput(const char *data, size_t length)
{
    {
        std::lock_guard<std::mutex> lock(m_mutex);
        ghostty_terminal_vt_write(m_terminal, reinterpret_cast<const uint8_t *>(data), length);
    }
    m_outputSinceRefresh = true;
    m_contentsChanged = true;
    if (!m_outputQueued.exchange(true))
        QMetaObject::invokeMethod(this, &TerminalItem::scheduleRefresh, Qt::QueuedConnection);
}

void TerminalItem::onWritePty(GhosttyTerminal, void *self, const uint8_t *data, size_t length)
{
    static_cast<TerminalItem *>(self)->m_pty->write(reinterpret_cast<const char *>(data), length);
}

void TerminalItem::onTitleChanged(GhosttyTerminal terminal, void *self)
{
    auto item = static_cast<TerminalItem *>(self);
    GhosttyString title {};
    ghostty_terminal_get(terminal, GHOSTTY_TERMINAL_DATA_TITLE, &title);
    item->m_pendingTitle = QString::fromUtf8(reinterpret_cast<const char *>(title.ptr), static_cast<qsizetype>(title.len));
    item->m_titlePending = true;
}

void TerminalItem::onRenderHold(GhosttyTerminal, void *self, bool held)
{
    auto item = static_cast<TerminalItem *>(self);
    if (held && !item->m_renderHeld)
        item->m_renderHeldSince.start();
    item->m_renderHeld = held;
}

void TerminalItem::onClipboardWrite(GhosttyTerminal, void *self, const GhosttyClipboardWrite *write)
{
    // OSC 52 and the like: programs may set the clipboard (tmux, vim over ssh); reading it is refused.
    auto item = static_cast<TerminalItem *>(self);
    QString text;
    for (size_t i = 0; i < write->contents_len; ++i) {
        const GhosttyClipboardContent &content = write->contents[i];
        const QByteArray mime(reinterpret_cast<const char *>(content.mime.ptr), static_cast<qsizetype>(content.mime.len));
        if (mime.isEmpty() || mime.startsWith("text/plain")) {
            text = QString::fromUtf8(reinterpret_cast<const char *>(content.data.ptr), static_cast<qsizetype>(content.data.len));
            break;
        }
    }
    item->m_pendingClipboard = text;
    item->m_pendingClipboardMode = write->location == GHOSTTY_CLIPBOARD_LOCATION_STANDARD
            ? QClipboard::Clipboard : QClipboard::Selection;
    item->m_clipboardPending = true;

    GhosttyClipboardWriteReply reply = GHOSTTY_INIT_SIZED(GhosttyClipboardWriteReply);
    reply.result = GHOSTTY_CLIPBOARD_WRITE_RESULT_SUCCESS;
    write->reply(write, &reply);
}

void TerminalItem::onDesktopNotification(GhosttyTerminal, void *self, const GhosttyTerminalDesktopNotification *notification)
{
    auto item = static_cast<TerminalItem *>(self);
    const QString title = QString::fromUtf8(reinterpret_cast<const char *>(notification->title.ptr), static_cast<qsizetype>(notification->title.len));
    const QString body = QString::fromUtf8(reinterpret_cast<const char *>(notification->body.ptr), static_cast<qsizetype>(notification->body.len));
    QMetaObject::invokeMethod(item, [item, title, body] { item->showNotification(title, body); }, Qt::QueuedConnection);
}

bool TerminalItem::onColorSchemeQuery(GhosttyTerminal, void *self, GhosttyColorScheme *scheme)
{
    *scheme = static_cast<TerminalItem *>(self)->m_darkAppearance ? GHOSTTY_COLOR_SCHEME_DARK : GHOSTTY_COLOR_SCHEME_LIGHT;
    return true;
}

bool TerminalItem::onSizeQuery(GhosttyTerminal terminal, void *self, GhosttySizeReportSize *size)
{
    auto item = static_cast<TerminalItem *>(self);
    ghostty_terminal_get(terminal, GHOSTTY_TERMINAL_DATA_COLS, &size->columns);
    ghostty_terminal_get(terminal, GHOSTTY_TERMINAL_DATA_ROWS, &size->rows);
    size->cell_width = static_cast<uint32_t>(item->m_cellWidth);
    size->cell_height = static_cast<uint32_t>(item->m_cellHeight);
    return true;
}

GhosttyString TerminalItem::onXtversion(GhosttyTerminal, void *)
{
    return GhosttyString { reinterpret_cast<const uint8_t *>(kVersionString.constData()), static_cast<size_t>(kVersionString.size()) };
}

QByteArray TerminalItem::formattedContents()
{
    // The main screen, also when a program has the alternate one (vim, htop): a copy of the
    // terminal is taken out of it.
    GhosttyTerminal source = m_terminal;
    GhosttyTerminal copy = nullptr;
    GhosttyTerminalScreen screen = GHOSTTY_TERMINAL_SCREEN_PRIMARY;
    ghostty_terminal_get(m_terminal, GHOSTTY_TERMINAL_DATA_ACTIVE_SCREEN, &screen);
    if (screen == GHOSTTY_TERMINAL_SCREEN_ALTERNATE) {
        uint8_t *snapshot = nullptr;
        size_t length = 0;
        if (ghostty_snapshot_encode_alloc(m_terminal, nullptr, &snapshot, &length) != GHOSTTY_SUCCESS)
            return {};
        GhosttySnapshotDecoder decoder = nullptr;
        if (ghostty_snapshot_decoder_new_buf(nullptr, &decoder, snapshot, length) == GHOSTTY_SUCCESS) {
            ghostty_snapshot_decoder_decode(decoder, &copy);
            ghostty_snapshot_decoder_free(decoder);
        }
        ghostty_free(nullptr, snapshot, length);
        if (!copy)
            return {};
        static const char leave[] = "\x1b[?1049l\x1b[?1047l\x1b[?47l";
        ghostty_terminal_vt_write(copy, reinterpret_cast<const uint8_t *>(leave), sizeof(leave) - 1);
        source = copy;
    }

    QByteArray text;
    GhosttyFormatter formatter = nullptr;
    if (ghostty_formatter_terminal_new(nullptr, &formatter, source) == GHOSTTY_SUCCESS) {
        // Text and styles only (no modes, palette or cursor): the new shell starts afresh.
        // Unwrapped, so that the lines wrap again at the width of the next session.
        GhosttyFormatterFormat format = GHOSTTY_FORMATTER_FORMAT_VT;
        bool trim = true;
        bool unwrap = true;
        GhosttyFormatterExtras extras = GHOSTTY_FORMATTER_EXTRAS_NONE;
        ghostty_formatter_set(formatter, GHOSTTY_FORMATTER_OPT_EMIT, &format);
        ghostty_formatter_set(formatter, GHOSTTY_FORMATTER_OPT_TRIM, &trim);
        ghostty_formatter_set(formatter, GHOSTTY_FORMATTER_OPT_UNWRAP, &unwrap);
        ghostty_formatter_set(formatter, GHOSTTY_FORMATTER_OPT_EXTRAS, &extras);
        uint8_t *data = nullptr;
        size_t length = 0;
        if (ghostty_formatter_format_alloc(formatter, nullptr, &data, &length) == GHOSTTY_SUCCESS) {
            text = QByteArray(reinterpret_cast<const char *>(data), static_cast<qsizetype>(length));
            ghostty_free(nullptr, data, length);
        }
        ghostty_formatter_free(formatter);
    }
    if (copy)
        ghostty_terminal_free(copy);
    // Lines end with a bare LF in the formatted text: the next line starts at the left again.
    text.replace("\r\n", "\n");
    text.replace("\n", "\r\n");
    return text;
}

bool TerminalItem::saveContents(const QString &path)
{
    if (!m_pty->isRunning() || !m_contentsChanged.exchange(false))
        return false;
    QByteArray text;
    {
        std::lock_guard<std::mutex> lock(m_mutex);
        text = formattedContents();
    }
    // The history can hold anything typed or shown: only the user may read it.
    const QFileInfo info(path);
    QDir().mkpath(info.absolutePath());
    QFile::setPermissions(info.absolutePath(), QFileDevice::ReadOwner | QFileDevice::WriteOwner | QFileDevice::ExeOwner);
    QSaveFile file(path);
    if (!file.open(QIODevice::WriteOnly)) {
        m_contentsChanged = true;
        return false;
    }
    file.setPermissions(QFileDevice::ReadOwner | QFileDevice::WriteOwner);
    file.write(text);
    if (!file.commit()) {
        m_contentsChanged = true;
        return false;
    }
    return true;
}

void TerminalItem::compressStep()
{
    if (!m_compressHistory)
        return;
    GhosttyTerminalCompressionResult result = GHOSTTY_TERMINAL_COMPRESSION_RESULT_COMPLETE;
    {
        std::lock_guard<std::mutex> lock(m_mutex);
        uint64_t activity = 0;
        ghostty_terminal_compression_activity(m_terminal, &activity);
        if (activity == m_compressionActivity)
            return; // nothing new since the last complete pass
        if (ghostty_terminal_compress(m_terminal, GHOSTTY_TERMINAL_COMPRESSION_MODE_INCREMENTAL, &result) != GHOSTTY_SUCCESS)
            return;
        if (result != GHOSTTY_TERMINAL_COMPRESSION_RESULT_PENDING)
            m_compressionActivity = activity;
    }
    // Small steps, so that the output and the keys never wait long for the terminal.
    if (result == GHOSTTY_TERMINAL_COMPRESSION_RESULT_PENDING)
        m_compressTimer.start(10);
}

void TerminalItem::setDrawBoxCharacters(bool on)
{
    if (on == m_drawBoxCharacters)
        return;
    m_drawBoxCharacters = on;
    update();
    emit drawBoxCharactersChanged();
}

void TerminalItem::onBell(GhosttyTerminal, void *self)
{
    auto item = static_cast<TerminalItem *>(self);
    QMetaObject::invokeMethod(item, &TerminalItem::bell, Qt::QueuedConnection);
}

void TerminalItem::onProgressReport(GhosttyTerminal, void *self, const GhosttyTerminalProgressReport *report)
{
    auto item = static_cast<TerminalItem *>(self);
    const int state = static_cast<int>(report->state);
    const int value = report->progress;
    QMetaObject::invokeMethod(item, [item, state, value] { item->setProgress(state, value); }, Qt::QueuedConnection);
}

void TerminalItem::setProgress(int state, int value)
{
    if (state < 0 || state > 4)
        state = 0;
    if (state == 0)
        m_progressTimeout.stop();
    else
        m_progressTimeout.start();
    // A state without a number keeps the last one (e.g. "paused" or "error" at 40%).
    if (value < 0 && (state == GHOSTTY_TERMINAL_PROGRESS_STATE_ERROR || state == GHOSTTY_TERMINAL_PROGRESS_STATE_PAUSE))
        value = m_progressValue;
    if (state == 0)
        value = -1;
    if (state == m_progressState && value == m_progressValue)
        return;
    m_progressState = state;
    m_progressValue = value;
    emit progressChanged();
}

void TerminalItem::showNotification(const QString &title, const QString &body)
{
    if (!m_notificationsEnabled)
        return;
    // Only for a terminal out of sight: the one in front shows what happened itself.
    const QQuickWindow *win = window();
    if (hasActiveFocus() && win && win->isVisible() && win->isActive())
        return;
#if defined(Q_OS_LINUX) || defined(Q_OS_MACOS)
    const QString summary = !title.isEmpty() ? title : (!m_title.isEmpty() ? m_title : QStringLiteral("carat"));
    Notifications::instance().show(this, summary, body);
#else
    Q_UNUSED(title);
    Q_UNUSED(body);
#endif
}

void TerminalItem::setDarkAppearance(bool dark)
{
    if (dark == m_darkAppearance)
        return;
    m_darkAppearance = dark;
    // Programs that asked (mode 2031) hear about the change right away.
    bool report = false;
    {
        std::lock_guard<std::mutex> lock(m_mutex);
        GhosttyTerminalModeConfig mode { GHOSTTY_MODE_REPORT_COLOR_SCHEME, false };
        ghostty_terminal_get(m_terminal, GHOSTTY_TERMINAL_DATA_MODE, &mode);
        report = mode.value;
    }
    if (report) {
        uint8_t buffer[16];
        size_t written = 0;
        if (ghostty_color_scheme_report_encode(dark ? GHOSTTY_COLOR_SCHEME_DARK : GHOSTTY_COLOR_SCHEME_LIGHT,
                                               buffer, sizeof(buffer), &written) == GHOSTTY_SUCCESS)
            m_pty->write(reinterpret_cast<const char *>(buffer), written);
    }
    emit darkAppearanceChanged();
}

void TerminalItem::writeToPty(const QByteArray &data)
{
    if (!data.isEmpty())
        m_pty->write(data.constData(), static_cast<size_t>(data.size()));
}

// FRAMES /////////////////////////////////////////////////////////////////////////////////////////

void TerminalItem::scheduleRefresh()
{
    m_outputQueued = false;
    if (m_frameTimer.isActive())
        return;
    // At most one frame per screen refresh; the output keeps being read meanwhile.
    const qint64 frame = 1000 / 60;
    const qint64 elapsed = m_lastRefresh.elapsed();
    if (elapsed >= frame)
        refresh();
    else
        m_frameTimer.start(static_cast<int>(frame - elapsed));
}

void TerminalItem::refresh()
{
    m_frameTimer.stop();

    // Synchronized output (mode 2026): the program draws a frame in pieces and asks to wait.
    if (m_renderHeld && m_renderHeldSince.elapsed() < 1000) {
        m_frameTimer.start(20);
        return;
    }
    m_lastRefresh.restart();

    GhosttyTerminalScrollbar scrollbar {};
    bool usesMouse = false;
    GhosttyMouseShape mouseShape = GHOSTTY_MOUSE_SHAPE_DEFAULT;
    bool imagesChanged = false;
    int64_t nextAnimationFrame = -1;
    bool titleChanged = false;
    QString clipboardText;
    int clipboardMode = -1;
    {
        std::lock_guard<std::mutex> lock(m_mutex);
        GhosttyKittyGraphics graphics = nullptr;
        ghostty_terminal_get(m_terminal, GHOSTTY_TERMINAL_DATA_KITTY_GRAPHICS, &graphics);
        if (graphics) {
            const uint64_t now = static_cast<uint64_t>(m_clock.elapsed());
            uint64_t next = 0;
            if (ghostty_kitty_graphics_animation_tick(graphics, now, &next) == GHOSTTY_SUCCESS)
                nextAnimationFrame = qMax<int64_t>(8, static_cast<int64_t>(next) - static_cast<int64_t>(now));
        }
        ghostty_render_state_begin_update(m_renderState, m_terminal);
        // The images are read here, with the terminal locked: their pixels live in it.
        ghostty_render_state_end_update(m_renderState);
        imagesChanged = updateImages(graphics);
        ghostty_terminal_get(m_terminal, GHOSTTY_TERMINAL_DATA_SCROLLBAR, &scrollbar);
        ghostty_terminal_get(m_terminal, GHOSTTY_TERMINAL_DATA_MOUSE_TRACKING, &usesMouse);
        ghostty_terminal_get(m_terminal, GHOSTTY_TERMINAL_DATA_MOUSE_SHAPE, &mouseShape);
        GhosttyTerminalScreen screen = GHOSTTY_TERMINAL_SCREEN_PRIMARY;
        ghostty_terminal_get(m_terminal, GHOSTTY_TERMINAL_DATA_ACTIVE_SCREEN, &screen);
        m_altScreen = screen == GHOSTTY_TERMINAL_SCREEN_ALTERNATE;
        if (m_titlePending) {
            m_titlePending = false;
            titleChanged = m_title != m_pendingTitle;
            m_title = m_pendingTitle;
        }
        if (m_clipboardPending) {
            m_clipboardPending = false;
            clipboardText = m_pendingClipboard;
            clipboardMode = m_pendingClipboardMode;
        }
        if (m_search && updateFindHighlights())
            update();
        if (m_advancedActive) {
            std::vector<Highlight> highlights;
            if (advancedHighlights(&highlights)) {
                m_highlights = std::move(highlights);
                update();
            }
        }
    }
    if (nextAnimationFrame >= 0 && !m_frameTimer.isActive())
        m_frameTimer.start(static_cast<int>(nextAnimationFrame));

    GhosttyRenderStateDirty dirty = GHOSTTY_RENDER_STATE_DIRTY_FALSE;
    ghostty_render_state_get(m_renderState, GHOSTTY_RENDER_STATE_DATA_DIRTY, &dirty);
    if (dirty != GHOSTTY_RENDER_STATE_DIRTY_FALSE || imagesChanged) {
        update();
        emit imagePainted();
    }

    if (titleChanged)
        emit this->titleChanged();
    if (m_outputSinceRefresh.exchange(false)) {
        if (m_lastResize.elapsed() > 1000)
            emit outputActivity();
        if (m_compressHistory)
            m_compressTimer.start(5000);
        // New text: the open find bar counts the matches again.
        if (m_advancedActive && !m_advancedRescanTimer.isActive())
            m_advancedRescanTimer.start(400);
    }
    if (clipboardMode >= 0)
        QGuiApplication::clipboard()->setText(clipboardText, static_cast<QClipboard::Mode>(clipboardMode));

    const int maximum = static_cast<int>(scrollbar.total > scrollbar.len ? scrollbar.total - scrollbar.len : 0);
    const int value = static_cast<int>(scrollbar.offset);
    if (maximum != m_scrollMaximum || value != m_scrollValue) {
        m_scrollMaximum = maximum;
        m_scrollValue = value;
        emit scrollbarChanged();
    }
    if (usesMouse != m_usesMouse) {
        m_usesMouse = usesMouse;
        emit terminalUsesMouseChanged();
    }
    m_mouseShape = mouseShape;
    updateCursorShape();
}

bool TerminalItem::updateImages(GhosttyKittyGraphics graphics)
{
    uint64_t generation = 0;
    ghostty_render_state_get(m_renderState, GHOSTTY_RENDER_STATE_DATA_IMAGE_PLACEMENTS_GENERATION, &generation);
    if (ghostty_render_state_get(m_renderState, GHOSTTY_RENDER_STATE_DATA_IMAGE_ITERATOR, &m_imageIterator) != GHOSTTY_SUCCESS)
        return false;

    std::vector<ImagePlacement> placements;
    QSet<uint32_t> used;
    bool pixelsChanged = false;
    while (ghostty_render_state_image_iterator_next(m_imageIterator)) {
        GhosttyImageProtocol protocol = GHOSTTY_IMAGE_PROTOCOL_KITTY;
        ghostty_render_state_image_get(m_imageIterator, GHOSTTY_RENDER_STATE_IMAGE_DATA_PROTOCOL, &protocol);
        if (protocol != GHOSTTY_IMAGE_PROTOCOL_KITTY || !graphics)
            continue;
        uint32_t imageId = 0, offsetX = 0, offsetY = 0, width = 0, height = 0;
        uint32_t sourceX = 0, sourceY = 0, sourceWidth = 0, sourceHeight = 0;
        uint64_t imageGeneration = 0;
        int32_t column = 0, row = 0, z = 0;
        GhosttyImageLayer layer = GHOSTTY_IMAGE_LAYER_ABOVE_TEXT;
        const GhosttyRenderStateImageData keys[] = {
            GHOSTTY_RENDER_STATE_IMAGE_DATA_IMAGE_ID, GHOSTTY_RENDER_STATE_IMAGE_DATA_IMAGE_GENERATION,
            GHOSTTY_RENDER_STATE_IMAGE_DATA_LAYER, GHOSTTY_RENDER_STATE_IMAGE_DATA_Z,
            GHOSTTY_RENDER_STATE_IMAGE_DATA_VIEWPORT_COL, GHOSTTY_RENDER_STATE_IMAGE_DATA_VIEWPORT_ROW,
            GHOSTTY_RENDER_STATE_IMAGE_DATA_CELL_OFFSET_X, GHOSTTY_RENDER_STATE_IMAGE_DATA_CELL_OFFSET_Y,
            GHOSTTY_RENDER_STATE_IMAGE_DATA_PIXEL_WIDTH, GHOSTTY_RENDER_STATE_IMAGE_DATA_PIXEL_HEIGHT,
            GHOSTTY_RENDER_STATE_IMAGE_DATA_SOURCE_X, GHOSTTY_RENDER_STATE_IMAGE_DATA_SOURCE_Y,
            GHOSTTY_RENDER_STATE_IMAGE_DATA_SOURCE_WIDTH, GHOSTTY_RENDER_STATE_IMAGE_DATA_SOURCE_HEIGHT,
        };
        void *values[] = { &imageId, &imageGeneration, &layer, &z, &column, &row, &offsetX, &offsetY,
                           &width, &height, &sourceX, &sourceY, &sourceWidth, &sourceHeight };
        if (ghostty_render_state_image_get_multi(m_imageIterator, sizeof(keys) / sizeof(keys[0]), keys, values, nullptr) != GHOSTTY_SUCCESS)
            continue;

        // Pixels are copied once per image and frame of an animation (its generation).
        auto cached = m_imageCache.find(imageId);
        if (cached == m_imageCache.end() || cached->generation != imageGeneration) {
            GhosttyKittyGraphicsImage image = ghostty_kitty_graphics_image(graphics, imageId);
            if (!image)
                continue;
            uint32_t imageWidth = 0, imageHeight = 0;
            GhosttyKittyImageFormat format = GHOSTTY_KITTY_IMAGE_FORMAT_RGBA;
            GhosttyString pixels {};
            const GhosttyKittyGraphicsImageData imageKeys[] = {
                GHOSTTY_KITTY_GRAPHICS_IMAGE_DATA_WIDTH, GHOSTTY_KITTY_GRAPHICS_IMAGE_DATA_HEIGHT,
                GHOSTTY_KITTY_GRAPHICS_IMAGE_DATA_FORMAT, GHOSTTY_KITTY_GRAPHICS_IMAGE_DATA_PIXELS,
            };
            void *imageValues[] = { &imageWidth, &imageHeight, &format, &pixels };
            if (ghostty_kitty_graphics_image_get_multi(image, 4, imageKeys, imageValues, nullptr) != GHOSTTY_SUCCESS)
                continue;
            CachedImage entry { imageGeneration, toQImage(format, imageWidth, imageHeight, pixels) };
            if (entry.image.isNull())
                continue;
            cached = m_imageCache.insert(imageId, entry);
            pixelsChanged = true;
        }
        used.insert(imageId);

        ImagePlacement placement;
        placement.image = cached->image;
        placement.layer = layer;
        placement.z = z;
        placement.source = QRect(static_cast<int>(sourceX), static_cast<int>(sourceY),
                                 static_cast<int>(sourceWidth), static_cast<int>(sourceHeight));
        placement.target = QRectF(kMargin + column * m_cellWidth + static_cast<int>(offsetX),
                                  kMargin + row * m_cellHeight + static_cast<int>(offsetY), width, height);
        placements.push_back(placement);
    }
    std::stable_sort(placements.begin(), placements.end(),
                     [](const ImagePlacement &a, const ImagePlacement &b) { return a.z < b.z; });

    for (auto it = m_imageCache.begin(); it != m_imageCache.end();) {
        if (used.contains(it.key()))
            ++it;
        else
            it = m_imageCache.erase(it);
    }

    const bool changed = pixelsChanged || generation != m_placementsGeneration || placements.size() != m_placements.size();
    m_placementsGeneration = generation;
    m_placements = std::move(placements);
    return changed;
}

void TerminalItem::updateCursorShape()
{
    const Qt::CursorShape shape = !m_hoverLinkUrl.isEmpty() ? Qt::PointingHandCursor
                                                            : toCursorShape(m_mouseShape, m_usesMouse);
    if (shape != m_cursorShape) {
        m_cursorShape = shape;
        emit cursorShapeChanged();
    }
}

// APPEARANCE /////////////////////////////////////////////////////////////////////////////////////

void TerminalItem::setFont(const QFont &font)
{
    if (font == m_font)
        return;
    m_font = font;
    updateFontMetrics();
    emit fontChanged();
}

void TerminalItem::setLineSpacing(int spacing)
{
    if (spacing == m_lineSpacing)
        return;
    m_lineSpacing = spacing;
    updateFontMetrics();
    emit fontChanged();
}

void TerminalItem::setAntialiasText(bool on)
{
    if (on == m_antialias)
        return;
    m_antialias = on;
    updateFontMetrics();
    emit fontChanged();
}

void TerminalItem::setEnableBold(bool on)
{
    if (on == m_enableBold)
        return;
    m_enableBold = on;
    updateFontMetrics();
    emit fontChanged();
}

void TerminalItem::setEnableItalic(bool on)
{
    if (on == m_enableItalic)
        return;
    m_enableItalic = on;
    updateFontMetrics();
    emit fontChanged();
}

void TerminalItem::setBlinkingCursor(bool on)
{
    if (on == m_blinkingCursor)
        return;
    m_blinkingCursor = on;
    restartCursorBlink();
    emit blinkingCursorChanged();
}

void TerminalItem::setColorScheme(const QString &name)
{
    if (name == m_colorSchemeName && m_scheme.valid)
        return;
    m_colorSchemeName = name;
    m_scheme = ColorScheme::load(name);
    applyColorScheme();
    emit colorSchemeChanged();
}

void TerminalItem::setHistorySize(int lines)
{
    if (lines == m_historySize)
        return;
    m_historySize = lines;
    {
        std::lock_guard<std::mutex> lock(m_mutex);
        applyHistorySize();
    }
    emit historySizeChanged();
}

void TerminalItem::applyHistorySize()
{
    // The byte limit of libghostty is tiny by default: only the line limit counts here.
    size_t bytes = m_historySize > 0 ? SIZE_MAX : 0;
    ghostty_terminal_set(m_terminal, GHOSTTY_TERMINAL_OPT_SCROLLBACK_MAX_BYTES, &bytes);
    // libghostty drops history in whole pages, so it keeps up to a page less than its limit. A
    // page holds about 45000 cells: the limit gets a page more (measured: never fewer lines than
    // the setting, at most ~400 more).
    const int page = qMax(256, 60000 / qMax(1, m_columns));
    size_t lines = m_historySize > 0 ? static_cast<size_t>(m_historySize + page) : SIZE_MAX;
    ghostty_terminal_set(m_terminal, GHOSTTY_TERMINAL_OPT_SCROLLBACK_MAX_LINES, &lines);
}

void TerminalItem::applyColorScheme()
{
    {
        std::lock_guard<std::mutex> lock(m_mutex);
        GhosttyColorRgb palette[256];
        ghostty_terminal_get(m_terminal, GHOSTTY_TERMINAL_DATA_COLOR_PALETTE_DEFAULT, &palette);
        for (int i = 0; i < 16; ++i)
            palette[i] = toRgb(m_scheme.palette[i]);
        ghostty_terminal_set(m_terminal, GHOSTTY_TERMINAL_OPT_COLOR_PALETTE, &palette);
        const GhosttyColorRgb foreground = toRgb(m_scheme.foreground);
        const GhosttyColorRgb background = toRgb(m_scheme.background);
        ghostty_terminal_set(m_terminal, GHOSTTY_TERMINAL_OPT_COLOR_FOREGROUND, &foreground);
        ghostty_terminal_set(m_terminal, GHOSTTY_TERMINAL_OPT_COLOR_BACKGROUND, &background);
    }
    setFillColor(m_scheme.background);
    refresh();
    update();
}

void TerminalItem::updateFontMetrics()
{
    QFont base = m_font;
    base.setKerning(false);
    base.setHintingPreference(QFont::PreferFullHinting);
    base.setStyleStrategy(m_antialias ? QFont::PreferAntialias : QFont::NoAntialias);
    base.setStyleName(QString());

    const QFontMetricsF metrics(base);
    const QString representative = QString::fromLatin1(kRepresentativeChars);
    const qreal advance = metrics.horizontalAdvance(representative) / representative.size();
    m_cellWidth = qMax(1, qRound(advance));
    m_cellHeight = qMax(1, qCeil(metrics.height()) + m_lineSpacing);
    m_ascent = qCeil(metrics.ascent());

    // Text runs are drawn as one string each: the spacing makes every glyph exactly one cell wide.
    for (int i = 0; i < 4; ++i) {
        QFont font = base;
        font.setBold((i & 1) && m_enableBold);
        font.setItalic((i & 2) && m_enableItalic);
        const QFontMetricsF variant(font);
        const qreal variantAdvance = variant.horizontalAdvance(representative) / representative.size();
        font.setLetterSpacing(QFont::AbsoluteSpacing, m_cellWidth - variantAdvance);
        m_fonts[i] = font;
    }
    m_inFont.clear();

    updateGridSize();
    update();
}

void TerminalItem::geometryChange(const QRectF &newGeometry, const QRectF &oldGeometry)
{
    QQuickPaintedItem::geometryChange(newGeometry, oldGeometry);
    if (newGeometry.size() != oldGeometry.size())
        updateGridSize();
}

void TerminalItem::updateGridSize()
{
    const int columns = qMax(1, static_cast<int>(width() - 2 * kMargin) / m_cellWidth);
    const int rows = qMax(1, static_cast<int>(height() - 2 * kMargin + 1) / m_cellHeight);
    {
        std::lock_guard<std::mutex> lock(m_mutex);
        ghostty_terminal_resize(m_terminal, static_cast<uint16_t>(columns), static_cast<uint16_t>(rows),
                                static_cast<uint32_t>(m_cellWidth), static_cast<uint32_t>(m_cellHeight));
        if (columns != m_columns) {
            m_columns = columns; // the history limit depends on it
            applyHistorySize();
        }
    }
    m_pty->resize(columns, rows, m_cellWidth, m_cellHeight);
    if (columns != m_lastColumns || rows != m_rows)
        m_lastResize.restart();
    if (columns != m_lastColumns || rows != m_rows) {
        m_lastColumns = columns;
        m_rows = rows;
        emit terminalSizeChanged();
    }
    refresh();
}

// DRAWING ////////////////////////////////////////////////////////////////////////////////////////

void TerminalItem::paint(QPainter *painter)
{
    GhosttyRenderStateColors colors = GHOSTTY_INIT_SIZED(GhosttyRenderStateColors);
    ghostty_render_state_get(m_renderState, GHOSTTY_RENDER_STATE_DATA_COLORS, &colors);
    GhosttyRenderStateCursor cursor = GHOSTTY_INIT_SIZED(GhosttyRenderStateCursor);
    ghostty_render_state_get(m_renderState, GHOSTTY_RENDER_STATE_DATA_CURSOR, &cursor);

    const QColor defaultBackground = toQColor(colors.background);
    const QColor defaultForeground = toQColor(colors.foreground);
    painter->setRenderHint(QPainter::TextAntialiasing, m_antialias);
    painter->setRenderHint(QPainter::SmoothPixmapTransform, m_antialias);
    painter->fillRect(QRectF(0, 0, width(), height()), defaultBackground);

    if (ghostty_render_state_get(m_renderState, GHOSTTY_RENDER_STATE_DATA_ROW_ITERATOR, &m_rowIterator) != GHOSTTY_SUCCESS)
        return;

    struct Cell {
        QString text;
        QColor foreground;
        QColor background;
        QColor underlineColor;
        bool hasBackground = false;
        int font = 0;
        int span = 1; // 2 for a wide character, 0 for the tail of one
        GhosttyStyleFlags flags = 0;
    };
    std::vector<std::vector<Cell>> rows;
    rows.reserve(static_cast<size_t>(m_rows));
    QString cursorText;
    int cursorFont = 0;

    auto resolve = [&colors](const GhosttyStyleColor &color, bool bright, QColor fallback) {
        switch (color.tag) {
        case GHOSTTY_STYLE_COLOR_PALETTE: {
            int index = color.value.palette;
            if (bright && index < 8)
                index += 8;
            return toQColor(colors.palette[index]);
        }
        case GHOSTTY_STYLE_COLOR_RGB:
            return toQColor(color.value.rgb);
        default:
            return fallback;
        }
    };

    // The cells of every row, with their colors worked out.
    uint32_t codepoints[16];
    while (ghostty_render_state_row_iterator_next(m_rowIterator) && static_cast<int>(rows.size()) < m_rows) {
        const int row = static_cast<int>(rows.size());
        rows.emplace_back();
        std::vector<Cell> &cells = rows.back();
        cells.reserve(static_cast<size_t>(m_columns));

        GhosttyRenderStateRowSelection selection = GHOSTTY_INIT_SIZED(GhosttyRenderStateRowSelection);
        const bool hasSelection = ghostty_render_state_row_get(m_rowIterator, GHOSTTY_RENDER_STATE_ROW_DATA_SELECTION,
                                                               &selection) == GHOSTTY_SUCCESS;
        if (ghostty_render_state_row_get(m_rowIterator, GHOSTTY_RENDER_STATE_ROW_DATA_CELLS, &m_rowCells) != GHOSTTY_SUCCESS)
            continue;

        int column = 0;
        while (ghostty_render_state_row_cells_next(m_rowCells)) {
            Cell cell;
            GhosttyCell raw = 0;
            GhosttyStyle style {};
            uint32_t graphemeLength = 0;
            const GhosttyRenderStateRowCellsData keys[] = { GHOSTTY_RENDER_STATE_ROW_CELLS_DATA_RAW,
                                                           GHOSTTY_RENDER_STATE_ROW_CELLS_DATA_STYLE,
                                                           GHOSTTY_RENDER_STATE_ROW_CELLS_DATA_GRAPHEMES_LEN };
            void *values[] = { &raw, &style, &graphemeLength };
            ghostty_render_state_row_cells_get_multi(m_rowCells, 3, keys, values, nullptr);

            GhosttyCellWide wide = GHOSTTY_CELL_WIDE_NARROW;
            ghostty_cell_get(raw, GHOSTTY_CELL_DATA_WIDE, &wide);
            if (wide == GHOSTTY_CELL_WIDE_WIDE)
                cell.span = 2;
            else if (wide == GHOSTTY_CELL_WIDE_SPACER_TAIL || wide == GHOSTTY_CELL_WIDE_SPACER_HEAD)
                cell.span = 0;

            if (graphemeLength > 0 && cell.span > 0) {
                GhosttyCodepointBuffer buffer {};
                buffer.ptr = codepoints;
                buffer.cap = 16;
                ghostty_render_state_row_cells_get(m_rowCells, GHOSTTY_RENDER_STATE_ROW_CELLS_DATA_GRAPHEMES_BUF, &buffer);
                const size_t count = qMin(buffer.len, buffer.cap);
                cell.text = QString::fromUcs4(reinterpret_cast<const char32_t *>(codepoints), static_cast<qsizetype>(count));
            }

            cell.flags = style.flags;
            const bool bold = style.flags & GHOSTTY_STYLE_FLAG_BOLD;
            const bool italic = style.flags & GHOSTTY_STYLE_FLAG_ITALIC;
            cell.font = (bold ? 1 : 0) | (italic ? 2 : 0);
            cell.foreground = resolve(style.fg_color, bold,
                                      bold ? m_scheme.foregroundIntense : defaultForeground);
            GhosttyColorRgb background {};
            if (ghostty_render_state_row_cells_get(m_rowCells, GHOSTTY_RENDER_STATE_ROW_CELLS_DATA_BG_COLOR,
                                                   &background) == GHOSTTY_SUCCESS) {
                cell.background = toQColor(background);
                cell.hasBackground = true;
            } else {
                cell.background = defaultBackground;
            }
            if (style.flags & GHOSTTY_STYLE_FLAG_INVERSE) {
                std::swap(cell.foreground, cell.background);
                cell.hasBackground = true;
            }
            if (style.flags & GHOSTTY_STYLE_FLAG_FAINT) {
                QColor faint = cell.foreground;
                faint.setAlphaF(0.5);
                cell.foreground = faint;
            }
            if (hasSelection && column >= selection.start_x && column <= selection.end_x) {
                std::swap(cell.foreground, cell.background);
                cell.foreground.setAlpha(255);
                cell.hasBackground = true;
            }
            cell.underlineColor = resolve(style.underline_color, false, cell.foreground);

            if (cursor.viewport_has_value && cursor.viewport_y == row && cursor.viewport_x == column) {
                cursorText = cell.text;
                cursorFont = cell.font;
            }
            cells.push_back(std::move(cell));
            ++column;
        }
    }

    auto drawImages = [&](GhosttyImageLayer layer) {
        for (const ImagePlacement &placement : m_placements) {
            if (placement.layer == layer)
                painter->drawImage(placement.target, placement.image, placement.source);
        }
    };

    drawImages(GHOSTTY_IMAGE_LAYER_BELOW_BACKGROUND);

    // Backgrounds, in runs of one color; then the matches of the find bar.
    for (int row = 0; row < static_cast<int>(rows.size()); ++row) {
        const std::vector<Cell> &cells = rows[row];
        const qreal top = kMargin + row * m_cellHeight;
        for (int i = 0; i < static_cast<int>(cells.size());) {
            if (!cells[i].hasBackground) {
                ++i;
                continue;
            }
            int j = i + 1;
            while (j < static_cast<int>(cells.size()) && cells[j].hasBackground && cells[j].background == cells[i].background)
                ++j;
            painter->fillRect(QRectF(kMargin + i * m_cellWidth, top, (j - i) * m_cellWidth, m_cellHeight), cells[i].background);
            i = j;
        }
    }
    for (const Highlight &highlight : m_highlights) {
        QColor color = defaultForeground;
        color.setAlphaF(0.35);
        painter->fillRect(QRectF(kMargin + highlight.first * m_cellWidth, kMargin + highlight.row * m_cellHeight,
                                 (highlight.last - highlight.first + 1) * m_cellWidth, m_cellHeight), color);
    }

    drawImages(GHOSTTY_IMAGE_LAYER_BELOW_TEXT);

    for (int row = 0; row < static_cast<int>(rows.size()); ++row) {
        const std::vector<Cell> &cells = rows[row];
        const qreal top = kMargin + row * m_cellHeight;
        const qreal baseline = top + m_lineSpacing + m_ascent;

        // Text: runs of one style are drawn in one go. Wide characters and the ones the font does
        // not have (drawn by a fallback font, with its own width) are drawn alone, in their cells.
        QString run;
        int runStart = -1;
        int runFont = 0;
        QColor runColor;
        auto flushRun = [&] {
            if (runStart >= 0 && !run.trimmed().isEmpty()) {
                painter->setFont(m_fonts[runFont]);
                painter->setPen(runColor);
                painter->drawText(QPointF(kMargin + runStart * m_cellWidth, baseline), run);
            }
            run.clear();
            runStart = -1;
        };
        for (int i = 0; i < static_cast<int>(cells.size()); ++i) {
            const Cell &cell = cells[i];
            if (cell.span == 0 || (cell.flags & GHOSTTY_STYLE_FLAG_INVISIBLE))
                continue;
            if (cell.text.isEmpty()) {
                if (runStart >= 0)
                    run += QLatin1Char(' ');
                continue;
            }
            const char32_t first = cell.text.at(0).isHighSurrogate() && cell.text.size() > 1
                    ? QChar::surrogateToUcs4(cell.text.at(0), cell.text.at(1)) : cell.text.at(0).unicode();
            if (m_drawBoxCharacters && BoxDrawing::handles(first)) {
                flushRun();
                BoxDrawing::draw(painter, first, QRect(kMargin + i * m_cellWidth, static_cast<int>(top),
                                                       cell.span * m_cellWidth, m_cellHeight),
                                 cell.foreground, qMax(1, qRound(m_cellHeight / 16.0)));
                continue;
            }
            auto known = m_inFont.constFind(first);
            if (known == m_inFont.constEnd())
                known = m_inFont.insert(first, QFontMetrics(m_fonts[0]).inFontUcs4(first));
            const bool alone = cell.span != 1 || !known.value() || cell.text.size() > 1;
            if (alone) {
                flushRun();
                painter->setFont(m_fonts[cell.font]);
                painter->setPen(cell.foreground);
                const QFontMetricsF metrics(m_fonts[cell.font]);
                const qreal glyphWidth = metrics.horizontalAdvance(cell.text);
                const qreal x = kMargin + i * m_cellWidth + (cell.span * m_cellWidth - glyphWidth) / 2;
                painter->drawText(QPointF(x, baseline), cell.text);
                continue;
            }
            if (runStart >= 0 && (cell.font != runFont || cell.foreground != runColor))
                flushRun();
            if (runStart < 0) {
                runStart = i;
                runFont = cell.font;
                runColor = cell.foreground;
            }
            run += cell.text;
        }
        flushRun();

        // Lines: underline (in its style and color), strikethrough, overline.
        const qreal thickness = qMax<qreal>(1, qRound(m_cellHeight / 16.0));
        const qreal underlineY = qMin(baseline + 1, top + m_cellHeight - 2 * thickness);
        for (int i = 0; i < static_cast<int>(cells.size()); ++i) {
            const Cell &cell = cells[i];
            int underline = (cell.flags & GHOSTTY_STYLE_UNDERLINE_MASK) >> GHOSTTY_STYLE_UNDERLINE_SHIFT;
            const bool link = m_hoverLink.row == row && i >= m_hoverLink.first && i <= m_hoverLink.last;
            if (link && underline == GHOSTTY_SGR_UNDERLINE_NONE)
                underline = GHOSTTY_SGR_UNDERLINE_SINGLE;
            const bool strike = cell.flags & GHOSTTY_STYLE_FLAG_STRIKETHROUGH;
            const bool overline = cell.flags & GHOSTTY_STYLE_FLAG_OVERLINE;
            if (!underline && !strike && !overline)
                continue;
            const qreal x = kMargin + i * m_cellWidth;
            const qreal w = m_cellWidth;
            const QColor color = link ? cell.foreground : cell.underlineColor;
            switch (underline) {
            case GHOSTTY_SGR_UNDERLINE_NONE:
                break;
            case GHOSTTY_SGR_UNDERLINE_DOUBLE:
                painter->fillRect(QRectF(x, underlineY - thickness, w, thickness), color);
                painter->fillRect(QRectF(x, underlineY + thickness, w, thickness), color);
                break;
            case GHOSTTY_SGR_UNDERLINE_CURLY: {
                // One wave per cell, so that neighbouring cells join up.
                QPainterPath wave;
                const qreal amplitude = qMax<qreal>(1, thickness);
                wave.moveTo(x, underlineY);
                wave.cubicTo(x + w / 4, underlineY - 2 * amplitude, x + w / 4, underlineY - 2 * amplitude, x + w / 2, underlineY);
                wave.cubicTo(x + 3 * w / 4, underlineY + 2 * amplitude, x + 3 * w / 4, underlineY + 2 * amplitude, x + w, underlineY);
                painter->setPen(QPen(color, thickness));
                painter->setRenderHint(QPainter::Antialiasing, true);
                painter->drawPath(wave);
                painter->setRenderHint(QPainter::Antialiasing, false);
                break;
            }
            case GHOSTTY_SGR_UNDERLINE_DOTTED:
                for (qreal dot = x; dot < x + w; dot += 2 * thickness)
                    painter->fillRect(QRectF(dot, underlineY, thickness, thickness), color);
                break;
            case GHOSTTY_SGR_UNDERLINE_DASHED: {
                const qreal dash = qMax<qreal>(2, w / 3);
                painter->fillRect(QRectF(x, underlineY, dash, thickness), color);
                painter->fillRect(QRectF(x + w - dash, underlineY, dash, thickness), color);
                break;
            }
            default:
                painter->fillRect(QRectF(x, underlineY, w, thickness), color);
                break;
            }
            if (strike)
                painter->fillRect(QRectF(x, baseline - m_ascent / 3.0, w, thickness), cell.foreground);
            if (overline)
                painter->fillRect(QRectF(x, top, w, thickness), cell.foreground);
        }
    }

    drawImages(GHOSTTY_IMAGE_LAYER_ABOVE_TEXT);

    // The cursor.
    const bool blinkHidden = m_blinkingCursor && hasActiveFocus() && !m_cursorBlinkOn;
    if (cursor.visible && cursor.viewport_has_value && !blinkHidden) {
        const QColor color = colors.cursor_has_value ? toQColor(colors.cursor) : defaultForeground;
        const qreal x = kMargin + cursor.viewport_x * m_cellWidth;
        const qreal y = kMargin + cursor.viewport_y * m_cellHeight;
        const qreal w = m_cellWidth;
        if (!hasActiveFocus()) {
            painter->setPen(QPen(color, 1));
            painter->setBrush(Qt::NoBrush);
            painter->drawRect(QRectF(x + 0.5, y + 0.5, w - 1, m_cellHeight - 1));
        } else if (cursor.visual_style == GHOSTTY_CURSOR_STYLE_BAR) {
            painter->fillRect(QRectF(x, y, qMax<qreal>(1, m_cellWidth / 8.0), m_cellHeight), color);
        } else if (cursor.visual_style == GHOSTTY_CURSOR_STYLE_UNDERLINE) {
            const qreal h = qMax<qreal>(1, m_cellHeight / 10.0);
            painter->fillRect(QRectF(x, y + m_cellHeight - h, w, h), color);
        } else if (cursor.visual_style == GHOSTTY_CURSOR_STYLE_BLOCK_HOLLOW) {
            painter->setPen(QPen(color, 1));
            painter->setBrush(Qt::NoBrush);
            painter->drawRect(QRectF(x + 0.5, y + 0.5, w - 1, m_cellHeight - 1));
        } else {
            painter->fillRect(QRectF(x, y, w, m_cellHeight), color);
            if (!cursorText.isEmpty()) {
                painter->setFont(m_fonts[cursorFont]);
                painter->setPen(defaultBackground);
                painter->drawText(QPointF(x, y + m_lineSpacing + m_ascent), cursorText);
            }
        }
    }

    ghostty_render_state_clean(m_renderState);
}

// KEYBOARD ///////////////////////////////////////////////////////////////////////////////////////

bool TerminalItem::scrollByKey(const QKeySequence &pressed)
{
    for (int i = 0; i < m_scrollKeys.size(); ++i) {
        if (m_scrollKeys[i].isEmpty()
                || QKeySequence::fromString(m_scrollKeys[i], QKeySequence::PortableText) != pressed)
            continue;
        switch (i) {
        case 0: scrollLines(-qMax(1, m_rows - 1)); break;
        case 1: scrollLines(qMax(1, m_rows - 1)); break;
        case 2: scrollTo(0); break;
        case 3: scrollToBottom(); break;
        default: return false;
        }
        return true;
    }
    return false;
}

void TerminalItem::keyPressEvent(QKeyEvent *event)
{
    if (event->key() == kLinkKey)
        updateHoverLink(m_lastMousePos.x(), m_lastMousePos.y(), true);
    const Qt::KeyboardModifiers mods = event->modifiers() & ~Qt::KeypadModifier;

    // History hotkeys (Shift+PgUp... by default, as in Konsole); programs on the alternate
    // screen get the keys.
    if (!m_altScreen && scrollByKey(QKeySequence(QKeyCombination(mods, Qt::Key(event->key()))))) {
        event->accept();
        return;
    }

    if (sendKey(event, event->isAutoRepeat() ? GHOSTTY_KEY_ACTION_REPEAT : GHOSTTY_KEY_ACTION_PRESS)) {
        scrollToBottom();
        restartCursorBlink();
    }
    event->accept();
}

void TerminalItem::keyReleaseEvent(QKeyEvent *event)
{
    if (event->key() == kLinkKey)
        updateHoverLink(m_lastMousePos.x(), m_lastMousePos.y(), false);
    if (!event->isAutoRepeat())
        sendKey(event, GHOSTTY_KEY_ACTION_RELEASE);
    event->accept();
}

bool TerminalItem::sendKey(QKeyEvent *event, GhosttyKeyAction action)
{
#ifdef Q_OS_MACOS
    if (const char *sequence = macEditingKey(event)) {
        if (action == GHOSTTY_KEY_ACTION_RELEASE)
            return false;
        m_pty->write(sequence, std::strlen(sequence));
        return true;
    }
#endif
    GhosttyKey key = physicalKey(event);
    GhosttyMods mods = ghosttyMods(event->modifiers());

    // The text the key types, before Ctrl turns it into a control character.
    QString text = event->text();
    const bool control = text.size() == 1 && (text.at(0).unicode() < 0x20 || text.at(0).unicode() == 0x7f);
    bool optionTyped = false; // e.g. "∫" for Option+B
#ifdef Q_OS_MACOS
    optionTyped = m_optionAsAlt && (event->modifiers() & Qt::AltModifier);
#endif
    if (text.isEmpty() || control || optionTyped) {
        text.clear();
        const int qtKey = event->key();
        if (qtKey >= 0x20 && qtKey < 0x10000 && QChar(qtKey).isPrint()) {
            const QChar c(qtKey);
            text = (event->modifiers() & Qt::ShiftModifier) ? QString(c) : QString(c.toLower());
        }
    }

    // Keypad: with text, Num Lock is on; without, the key is a navigation key.
    if (event->modifiers() & Qt::KeypadModifier) {
        if (!text.isEmpty())
            mods |= GHOSTTY_MODS_NUM_LOCK;
        else if (key >= GHOSTTY_KEY_NUMPAD_0 && key <= GHOSTTY_KEY_NUMPAD_DECIMAL) {
            switch (event->key()) {
            case Qt::Key_Home: key = GHOSTTY_KEY_NUMPAD_HOME; break;
            case Qt::Key_End: key = GHOSTTY_KEY_NUMPAD_END; break;
            case Qt::Key_Up: key = GHOSTTY_KEY_NUMPAD_UP; break;
            case Qt::Key_Down: key = GHOSTTY_KEY_NUMPAD_DOWN; break;
            case Qt::Key_Left: key = GHOSTTY_KEY_NUMPAD_LEFT; break;
            case Qt::Key_Right: key = GHOSTTY_KEY_NUMPAD_RIGHT; break;
            case Qt::Key_PageUp: key = GHOSTTY_KEY_NUMPAD_PAGE_UP; break;
            case Qt::Key_PageDown: key = GHOSTTY_KEY_NUMPAD_PAGE_DOWN; break;
            case Qt::Key_Insert: key = GHOSTTY_KEY_NUMPAD_INSERT; break;
            case Qt::Key_Delete: key = GHOSTTY_KEY_NUMPAD_DELETE; break;
            case Qt::Key_Clear: key = GHOSTTY_KEY_NUMPAD_BEGIN; break;
            default: break;
            }
        }
    }

    char32_t unshifted = 0;
    if (!text.isEmpty() && !(event->modifiers() & Qt::ShiftModifier))
        unshifted = text.toLower().toUcs4().value(0);
    else if (QChar(event->key()).isLetter() && event->key() < 0x10000)
        unshifted = QChar(event->key()).toLower().unicode();
    else
        unshifted = usLayoutCharacter(key);

    const QByteArray utf8 = text.toUtf8();
    {
        std::lock_guard<std::mutex> lock(m_mutex);
        ghostty_key_encoder_set_from_terminal(m_keyEncoder, m_terminal);
    }
#ifdef Q_OS_MACOS
    const GhosttyOptionAsAlt optionAsAlt = m_optionAsAlt ? GHOSTTY_OPTION_AS_ALT_TRUE : GHOSTTY_OPTION_AS_ALT_FALSE;
    ghostty_key_encoder_set(m_keyEncoder, GHOSTTY_KEY_ENCODER_OPT_MACOS_OPTION_AS_ALT, &optionAsAlt);
#endif
    ghostty_key_event_set_action(m_keyEvent, action);
    ghostty_key_event_set_key(m_keyEvent, key);
    ghostty_key_event_set_mods(m_keyEvent, mods);
    ghostty_key_event_set_consumed_mods(m_keyEvent,
            (!utf8.isEmpty() && (mods & GHOSTTY_MODS_SHIFT)) ? GHOSTTY_MODS_SHIFT : 0);
    ghostty_key_event_set_composing(m_keyEvent, false);
    ghostty_key_event_set_utf8(m_keyEvent, GhosttyString { reinterpret_cast<const uint8_t *>(utf8.constData()),
                                                           static_cast<size_t>(utf8.size()) });
    ghostty_key_event_set_unshifted_codepoint(m_keyEvent, unshifted);

    uint8_t buffer[128];
    size_t written = 0;
    if (ghostty_key_encoder_encode(m_keyEncoder, m_keyEvent, buffer, sizeof(buffer), &written) != GHOSTTY_SUCCESS)
        written = 0;
    // The event borrows the text: drop it before the bytes go away.
    ghostty_key_event_set_utf8(m_keyEvent, GhosttyString { nullptr, 0 });
    if (written == 0)
        return false;
    m_pty->write(reinterpret_cast<const char *>(buffer), written);
    return true;
}

void TerminalItem::inputMethodEvent(QInputMethodEvent *event)
{
    if (!event->commitString().isEmpty()) {
        writeToPty(event->commitString().toUtf8());
        scrollToBottom();
    }
    event->accept();
}

QVariant TerminalItem::inputMethodQuery(Qt::InputMethodQuery query) const
{
    switch (query) {
    case Qt::ImEnabled:
#ifdef Q_OS_MACOS
        // The input method would keep the dead keys, such as Option+E, to itself.
        if (m_optionAsAlt && MacWindow::optionPressed())
            return false;
#endif
        return true;
    case Qt::ImHints:
        return static_cast<int>(Qt::ImhNoPredictiveText | Qt::ImhNoAutoUppercase);
    case Qt::ImCursorRectangle: {
        GhosttyRenderStateCursor cursor = GHOSTTY_INIT_SIZED(GhosttyRenderStateCursor);
        ghostty_render_state_get(m_renderState, GHOSTTY_RENDER_STATE_DATA_CURSOR, &cursor);
        return QRectF(kMargin + cursor.viewport_x * m_cellWidth, kMargin + cursor.viewport_y * m_cellHeight,
                      m_cellWidth, m_cellHeight);
    }
    default:
        return QQuickPaintedItem::inputMethodQuery(query);
    }
}

void TerminalItem::focusInEvent(QFocusEvent *event)
{
    QQuickPaintedItem::focusInEvent(event);
    bool report = false;
    {
        std::lock_guard<std::mutex> lock(m_mutex);
        GhosttyTerminalModeConfig mode { GHOSTTY_MODE_FOCUS_EVENT, false };
        ghostty_terminal_get(m_terminal, GHOSTTY_TERMINAL_DATA_MODE, &mode);
        report = mode.value;
    }
    if (report) {
        uint8_t buffer[8];
        size_t written = 0;
        if (ghostty_focus_encode(GHOSTTY_FOCUS_GAINED, buffer, sizeof(buffer), &written) == GHOSTTY_SUCCESS)
            m_pty->write(reinterpret_cast<const char *>(buffer), written);
    }
    restartCursorBlink();
    update();
}

void TerminalItem::focusOutEvent(QFocusEvent *event)
{
    QQuickPaintedItem::focusOutEvent(event);
    bool report = false;
    {
        std::lock_guard<std::mutex> lock(m_mutex);
        GhosttyTerminalModeConfig mode { GHOSTTY_MODE_FOCUS_EVENT, false };
        ghostty_terminal_get(m_terminal, GHOSTTY_TERMINAL_DATA_MODE, &mode);
        report = mode.value;
    }
    if (report) {
        uint8_t buffer[8];
        size_t written = 0;
        if (ghostty_focus_encode(GHOSTTY_FOCUS_LOST, buffer, sizeof(buffer), &written) == GHOSTTY_SUCCESS)
            m_pty->write(reinterpret_cast<const char *>(buffer), written);
    }
    restartCursorBlink();
    update();
}

void TerminalItem::restartCursorBlink()
{
    m_cursorBlinkOn = true;
    if (m_blinkingCursor && hasActiveFocus())
        m_blinkTimer.start();
    else
        m_blinkTimer.stop();
    update();
}

// SCROLLING //////////////////////////////////////////////////////////////////////////////////////

void TerminalItem::scrollTo(int line)
{
    {
        std::lock_guard<std::mutex> lock(m_mutex);
        GhosttyTerminalScrollViewport behavior {};
        behavior.tag = GHOSTTY_TERMINAL_SCROLL_VIEWPORT_ROW;
        behavior.value.row = static_cast<size_t>(qMax(0, line));
        ghostty_terminal_scroll_viewport(m_terminal, behavior);
    }
    refresh();
}

void TerminalItem::scrollToBottom()
{
    {
        std::lock_guard<std::mutex> lock(m_mutex);
        bool atBottom = true;
        ghostty_terminal_get(m_terminal, GHOSTTY_TERMINAL_DATA_VIEWPORT_ACTIVE, &atBottom);
        if (atBottom)
            return;
        GhosttyTerminalScrollViewport behavior {};
        behavior.tag = GHOSTTY_TERMINAL_SCROLL_VIEWPORT_BOTTOM;
        ghostty_terminal_scroll_viewport(m_terminal, behavior);
    }
    refresh();
}

void TerminalItem::scrollLines(int lines)
{
    if (lines == 0)
        return;
    bool arrows = false;
    bool cursorKeysApplication = false;
    {
        std::lock_guard<std::mutex> lock(m_mutex);
        GhosttyTerminalScreen screen = GHOSTTY_TERMINAL_SCREEN_PRIMARY;
        ghostty_terminal_get(m_terminal, GHOSTTY_TERMINAL_DATA_ACTIVE_SCREEN, &screen);
        GhosttyTerminalModeConfig alternateScroll { GHOSTTY_MODE_MOUSE_ALTERNATE_SCROLL, false };
        ghostty_terminal_get(m_terminal, GHOSTTY_TERMINAL_DATA_MODE, &alternateScroll);
        GhosttyTerminalModeConfig cursorKeys { GHOSTTY_MODE_CURSOR_KEYS, false };
        ghostty_terminal_get(m_terminal, GHOSTTY_TERMINAL_DATA_MODE, &cursorKeys);
        arrows = screen == GHOSTTY_TERMINAL_SCREEN_ALTERNATE && alternateScroll.value;
        cursorKeysApplication = cursorKeys.value;
        if (!arrows) {
            GhosttyTerminalScrollViewport behavior {};
            behavior.tag = GHOSTTY_TERMINAL_SCROLL_VIEWPORT_DELTA;
            behavior.value.delta = lines;
            ghostty_terminal_scroll_viewport(m_terminal, behavior);
        }
    }
    if (arrows) {
        // less, man, vim without the mouse: the wheel moves the text with arrow keys.
        const QByteArray key = cursorKeysApplication ? (lines < 0 ? "\033OA" : "\033OB")
                                                     : (lines < 0 ? "\033[A" : "\033[B");
        writeToPty(key.repeated(qAbs(lines)));
        return;
    }
    refresh();
}

// MOUSE //////////////////////////////////////////////////////////////////////////////////////////

QPoint TerminalItem::cellAt(qreal x, qreal y) const
{
    const int column = qBound(0, static_cast<int>((x - kMargin) / m_cellWidth), m_columns - 1);
    const int row = qBound(0, static_cast<int>((y - kMargin) / m_cellHeight), m_rows - 1);
    return QPoint(column, row);
}

bool TerminalItem::gridRefAt(const QPoint &cell, GhosttyGridRef *ref) const
{
    GhosttyPoint point {};
    point.tag = GHOSTTY_POINT_TAG_VIEWPORT;
    point.value.coordinate.x = static_cast<uint16_t>(cell.x());
    point.value.coordinate.y = static_cast<uint32_t>(cell.y());
    *ref = GhosttyGridRef {};
    return ghostty_terminal_grid_ref(m_terminal, point, ref) == GHOSTTY_SUCCESS;
}

void TerminalItem::sendMouse(GhosttyMouseAction action, int qtButton, qreal x, qreal y, int modifiers)
{
    syncMouseEncoder();
    ghostty_mouse_event_set_action(m_mouseEvent, action);
    const GhosttyMouseButton button = ghosttyButton(qtButton);
    if (button == GHOSTTY_MOUSE_BUTTON_UNKNOWN)
        ghostty_mouse_event_clear_button(m_mouseEvent);
    else
        ghostty_mouse_event_set_button(m_mouseEvent, button);
    ghostty_mouse_event_set_mods(m_mouseEvent, ghosttyMods(static_cast<Qt::KeyboardModifiers>(modifiers)));
    ghostty_mouse_event_set_position(m_mouseEvent, GhosttyMousePosition { static_cast<float>(x), static_cast<float>(y) });
    encodeMouse();
}

void TerminalItem::syncMouseEncoder()
{
    {
        std::lock_guard<std::mutex> lock(m_mutex);
        ghostty_mouse_encoder_set_from_terminal(m_mouseEncoder, m_terminal);
    }
    GhosttyMouseEncoderSize size = GHOSTTY_INIT_SIZED(GhosttyMouseEncoderSize);
    size.screen_width = static_cast<uint32_t>(width());
    size.screen_height = static_cast<uint32_t>(height());
    size.cell_width = static_cast<uint32_t>(m_cellWidth);
    size.cell_height = static_cast<uint32_t>(m_cellHeight);
    size.padding_left = kMargin;
    size.padding_top = kMargin;
    ghostty_mouse_encoder_set(m_mouseEncoder, GHOSTTY_MOUSE_ENCODER_OPT_SIZE, &size);
    bool pressed = m_mouseButtons != 0;
    ghostty_mouse_encoder_set(m_mouseEncoder, GHOSTTY_MOUSE_ENCODER_OPT_ANY_BUTTON_PRESSED, &pressed);
}

void TerminalItem::encodeMouse()
{
    uint8_t buffer[64];
    size_t written = 0;
    if (ghostty_mouse_encoder_encode(m_mouseEncoder, m_mouseEvent, buffer, sizeof(buffer), &written) == GHOSTTY_SUCCESS && written > 0)
        m_pty->write(reinterpret_cast<const char *>(buffer), written);
}

void TerminalItem::mousePress(qreal x, qreal y, int button, int modifiers)
{
    m_mouseButtons |= button;
    m_lastMousePos = QPointF(x, y);

    // Ctrl+click opens a link, whatever the program does with the mouse.
    if (button == Qt::LeftButton && (modifiers & kLinkModifier)) {
        updateHoverLink(x, y, true);
        if (!m_hoverLinkUrl.isEmpty()) {
            const QUrl url = QUrl::fromUserInput(m_hoverLinkUrl);
            if (url.isValid())
                openUrl(url);
            m_mouseButtons &= ~button;
            m_mouseToProgram = false;
            return;
        }
    }

    // Programs that handle the mouse get it, unless Shift is held (then carat selects text).
    m_mouseToProgram = m_usesMouse && !(modifiers & Qt::ShiftModifier);
    if (m_mouseToProgram) {
        sendMouse(GHOSTTY_MOUSE_ACTION_PRESS, button, x, y, modifiers);
        return;
    }

    if (button == Qt::MiddleButton) {
        const QClipboard *clipboard = QGuiApplication::clipboard();
        paste(clipboard->supportsSelection() ? clipboard->text(QClipboard::Selection) : clipboard->text());
        return;
    }
    if (button != Qt::LeftButton)
        return;

    m_selecting = true;
    {
        std::lock_guard<std::mutex> lock(m_mutex);
        GhosttyGridRef ref;
        if (!gridRefAt(cellAt(x, y), &ref))
            return;
        const GhosttySurfacePosition position { x, y };
        const uint64_t time = monotonicNs();
        const uint64_t interval = static_cast<uint64_t>(QGuiApplication::styleHints()->mouseDoubleClickInterval()) * 1000000ull;
        const double distance = QGuiApplication::styleHints()->mouseDoubleClickDistance();
        ghostty_selection_gesture_event_set(m_gesturePress, GHOSTTY_SELECTION_GESTURE_EVENT_OPT_REF, &ref);
        ghostty_selection_gesture_event_set(m_gesturePress, GHOSTTY_SELECTION_GESTURE_EVENT_OPT_POSITION, &position);
        ghostty_selection_gesture_event_set(m_gesturePress, GHOSTTY_SELECTION_GESTURE_EVENT_OPT_TIME_NS, &time);
        ghostty_selection_gesture_event_set(m_gesturePress, GHOSTTY_SELECTION_GESTURE_EVENT_OPT_REPEAT_INTERVAL_NS, &interval);
        ghostty_selection_gesture_event_set(m_gesturePress, GHOSTTY_SELECTION_GESTURE_EVENT_OPT_REPEAT_DISTANCE, &distance);
        GhosttySelection selection {};
        if (ghostty_selection_gesture_event(m_gesture, m_terminal, m_gesturePress, &selection) == GHOSTTY_SUCCESS)
            ghostty_terminal_set(m_terminal, GHOSTTY_TERMINAL_OPT_SELECTION, &selection); // double/triple click
        else
            ghostty_terminal_set(m_terminal, GHOSTTY_TERMINAL_OPT_SELECTION, nullptr);
    }
    refresh();
}

void TerminalItem::mouseMove(qreal x, qreal y, int buttons, int modifiers)
{
    m_lastMousePos = QPointF(x, y);
    updateHoverLink(x, y, modifiers & kLinkModifier);
    if (m_mouseToProgram || (m_mouseButtons == 0 && m_usesMouse)) {
        int button = Qt::NoButton;
        for (int b : { Qt::LeftButton, Qt::MiddleButton, Qt::RightButton }) {
            if (buttons & b) {
                button = b;
                break;
            }
        }
        sendMouse(GHOSTTY_MOUSE_ACTION_MOTION, button, x, y, modifiers);
        return;
    }
    if (m_selecting && (buttons & Qt::LeftButton))
        selectionGestureDrag(x, y);
}

void TerminalItem::selectionGestureDrag(qreal x, qreal y)
{
    GhosttySelectionGestureAutoscroll autoscroll = GHOSTTY_SELECTION_GESTURE_AUTOSCROLL_NONE;
    {
        std::lock_guard<std::mutex> lock(m_mutex);
        GhosttyGridRef ref;
        if (!gridRefAt(cellAt(x, y), &ref))
            return;
        const GhosttySurfacePosition position { x, y };
        GhosttySelectionGestureGeometry geometry {};
        geometry.columns = static_cast<uint32_t>(m_columns);
        geometry.cell_width = static_cast<uint32_t>(m_cellWidth);
        geometry.padding_left = kMargin;
        geometry.screen_height = static_cast<uint32_t>(height());
        ghostty_selection_gesture_event_set(m_gestureDrag, GHOSTTY_SELECTION_GESTURE_EVENT_OPT_REF, &ref);
        ghostty_selection_gesture_event_set(m_gestureDrag, GHOSTTY_SELECTION_GESTURE_EVENT_OPT_POSITION, &position);
        ghostty_selection_gesture_event_set(m_gestureDrag, GHOSTTY_SELECTION_GESTURE_EVENT_OPT_GEOMETRY, &geometry);
        GhosttySelection selection {};
        if (ghostty_selection_gesture_event(m_gesture, m_terminal, m_gestureDrag, &selection) == GHOSTTY_SUCCESS)
            ghostty_terminal_set(m_terminal, GHOSTTY_TERMINAL_OPT_SELECTION, &selection);
        ghostty_selection_gesture_get(m_gesture, m_terminal, GHOSTTY_SELECTION_GESTURE_DATA_AUTOSCROLL, &autoscroll);
    }
    // Dragging above or below the text scrolls the history.
    if (autoscroll != GHOSTTY_SELECTION_GESTURE_AUTOSCROLL_NONE) {
        if (!m_autoscrollTimer.isActive())
            m_autoscrollTimer.start();
    } else {
        m_autoscrollTimer.stop();
    }
    refresh();
}

void TerminalItem::autoscrollTick()
{
    if (!m_selecting) {
        m_autoscrollTimer.stop();
        return;
    }
    {
        std::lock_guard<std::mutex> lock(m_mutex);
        const QPoint cell = cellAt(m_lastMousePos.x(), m_lastMousePos.y());
        GhosttyPointCoordinate viewport { static_cast<uint16_t>(cell.x()), static_cast<uint32_t>(cell.y()) };
        const GhosttySurfacePosition position { m_lastMousePos.x(), m_lastMousePos.y() };
        GhosttySelectionGestureGeometry geometry {};
        geometry.columns = static_cast<uint32_t>(m_columns);
        geometry.cell_width = static_cast<uint32_t>(m_cellWidth);
        geometry.padding_left = kMargin;
        geometry.screen_height = static_cast<uint32_t>(height());
        ghostty_selection_gesture_event_set(m_gestureTick, GHOSTTY_SELECTION_GESTURE_EVENT_OPT_VIEWPORT, &viewport);
        ghostty_selection_gesture_event_set(m_gestureTick, GHOSTTY_SELECTION_GESTURE_EVENT_OPT_POSITION, &position);
        ghostty_selection_gesture_event_set(m_gestureTick, GHOSTTY_SELECTION_GESTURE_EVENT_OPT_GEOMETRY, &geometry);
        GhosttySelection selection {};
        const GhosttyResult result = ghostty_selection_gesture_event(m_gesture, m_terminal, m_gestureTick, &selection);
        if (result == GHOSTTY_SUCCESS)
            ghostty_terminal_set(m_terminal, GHOSTTY_TERMINAL_OPT_SELECTION, &selection);
        else
            m_autoscrollTimer.stop();
    }
    refresh();
}

void TerminalItem::mouseRelease(qreal x, qreal y, int button, int modifiers)
{
    m_mouseButtons &= ~button;
    if (m_mouseToProgram) {
        sendMouse(GHOSTTY_MOUSE_ACTION_RELEASE, button, x, y, modifiers);
        if (m_mouseButtons == 0)
            m_mouseToProgram = false;
        return;
    }
    if (button != Qt::LeftButton || !m_selecting)
        return;
    m_selecting = false;
    m_autoscrollTimer.stop();
    {
        std::lock_guard<std::mutex> lock(m_mutex);
        GhosttyGridRef ref;
        if (gridRefAt(cellAt(x, y), &ref))
            ghostty_selection_gesture_event_set(m_gestureRelease, GHOSTTY_SELECTION_GESTURE_EVENT_OPT_REF, &ref);
        else
            ghostty_selection_gesture_event_set(m_gestureRelease, GHOSTTY_SELECTION_GESTURE_EVENT_OPT_REF, nullptr);
        ghostty_selection_gesture_event(m_gesture, m_terminal, m_gestureRelease, nullptr);
    }
    // X11: what is selected can be pasted with the middle button.
    if (QGuiApplication::clipboard()->supportsSelection())
        copySelectionTo(QClipboard::Selection);
}

void TerminalItem::mouseWheel(qreal x, qreal y, int steps, int modifiers)
{
    syncMouseEncoder();
    ghostty_mouse_event_set_action(m_mouseEvent, GHOSTTY_MOUSE_ACTION_PRESS);
    ghostty_mouse_event_set_button(m_mouseEvent, steps > 0 ? GHOSTTY_MOUSE_BUTTON_FOUR : GHOSTTY_MOUSE_BUTTON_FIVE);
    ghostty_mouse_event_set_mods(m_mouseEvent, ghosttyMods(static_cast<Qt::KeyboardModifiers>(modifiers)));
    ghostty_mouse_event_set_position(m_mouseEvent, GhosttyMousePosition { static_cast<float>(x), static_cast<float>(y) });
    for (int i = 0; i < qAbs(steps); ++i)
        encodeMouse();
}

void TerminalItem::openUrl(const QUrl &url)
{
#if defined(Q_OS_LINUX)
    // xdg-open, apart: the browser must not write its messages to where carat was started from.
    QProcess process;
    process.setProgram(QStringLiteral("xdg-open"));
    process.setArguments({ url.toString(QUrl::FullyEncoded) });
    process.setStandardOutputFile(QProcess::nullDevice());
    process.setStandardErrorFile(QProcess::nullDevice());
    if (process.startDetached())
        return;
#endif
    QDesktopServices::openUrl(url);
}

void TerminalItem::updateHoverLink(qreal x, qreal y, bool ctrl)
{
    LinkSpan span;
    QString url;
    if (ctrl && x >= 0 && y >= 0 && x < width() && y < height()) {
        const QPoint cell = cellAt(x, y);
        std::lock_guard<std::mutex> lock(m_mutex);
        // The text of the row, the column of every character in it, and the OSC 8 links.
        QString text;
        std::vector<int> columnOf;
        std::vector<QByteArray> uris(static_cast<size_t>(m_columns));
        for (int column = 0; column < m_columns; ++column) {
            GhosttyGridRef ref;
            if (!gridRefAt(QPoint(column, cell.y()), &ref))
                break;
            uint32_t codepoints[16];
            size_t count = 0;
            if (ghostty_grid_ref_graphemes(&ref, codepoints, 16, &count) == GHOSTTY_SUCCESS && count > 0) {
                const QString grapheme = QString::fromUcs4(reinterpret_cast<const char32_t *>(codepoints),
                                                           static_cast<qsizetype>(qMin<size_t>(count, 16)));
                for (int i = 0; i < grapheme.size(); ++i)
                    columnOf.push_back(column);
                text += grapheme;
            } else {
                GhosttyCell raw = 0;
                GhosttyCellWide wide = GHOSTTY_CELL_WIDE_NARROW;
                if (ghostty_grid_ref_cell(&ref, &raw) == GHOSTTY_SUCCESS)
                    ghostty_cell_get(raw, GHOSTTY_CELL_DATA_WIDE, &wide);
                if (wide != GHOSTTY_CELL_WIDE_SPACER_TAIL) {
                    columnOf.push_back(column);
                    text += QLatin1Char(' ');
                }
            }
            char buffer[2048];
            size_t written = 0;
            if (ghostty_grid_ref_hyperlink_uri(&ref, reinterpret_cast<uint8_t *>(buffer), sizeof(buffer), &written) == GHOSTTY_SUCCESS && written > 0)
                uris[static_cast<size_t>(column)] = QByteArray(buffer, static_cast<qsizetype>(written));
        }

        const int column = cell.x();
        if (column < static_cast<int>(uris.size()) && !uris[static_cast<size_t>(column)].isEmpty()) {
            // A link the program made (OSC 8): every neighbouring cell with the same address.
            const QByteArray &uri = uris[static_cast<size_t>(column)];
            int first = column, last = column;
            while (first > 0 && uris[static_cast<size_t>(first - 1)] == uri)
                --first;
            while (last + 1 < static_cast<int>(uris.size()) && uris[static_cast<size_t>(last + 1)] == uri)
                ++last;
            span = { cell.y(), first, last };
            url = QString::fromUtf8(uri);
        } else {
            // An address in the text.
            static const QRegularExpression pattern(QStringLiteral(
                    R"((?:https?|ftp|file)://[^\s<>"'`]+|www\.[^\s<>"'`]+)"));
            auto matches = pattern.globalMatch(text);
            while (matches.hasNext()) {
                const QRegularExpressionMatch match = matches.next();
                QString found = match.captured();
                // Punctuation after an address belongs to the sentence; a closing bracket only
                // if the address has no opening one.
                while (!found.isEmpty()) {
                    const QChar c = found.back();
                    const bool unmatched = (c == QLatin1Char(')') && found.count(QLatin1Char('(')) < found.count(QLatin1Char(')')))
                            || (c == QLatin1Char(']') && found.count(QLatin1Char('[')) < found.count(QLatin1Char(']')));
                    if (QStringLiteral(".,;:!?").contains(c) || unmatched)
                        found.chop(1);
                    else
                        break;
                }
                const int start = static_cast<int>(match.capturedStart());
                const int end = start + static_cast<int>(found.size()) - 1;
                if (found.isEmpty() || end >= static_cast<int>(columnOf.size()))
                    continue;
                if (column >= columnOf[static_cast<size_t>(start)] && column <= columnOf[static_cast<size_t>(end)]) {
                    span = { cell.y(), columnOf[static_cast<size_t>(start)], columnOf[static_cast<size_t>(end)] };
                    url = found;
                    break;
                }
            }
        }
    }
    if (span.row != m_hoverLink.row || span.first != m_hoverLink.first || span.last != m_hoverLink.last || url != m_hoverLinkUrl) {
        m_hoverLink = span;
        m_hoverLinkUrl = url;
        updateCursorShape();
        update();
    }
}

// CLIPBOARD //////////////////////////////////////////////////////////////////////////////////////

QString TerminalItem::selectedText()
{
    GhosttySelection selection {};
    if (ghostty_terminal_get(m_terminal, GHOSTTY_TERMINAL_DATA_SELECTION, &selection) != GHOSTTY_SUCCESS)
        return {};
    GhosttyFormatter formatter = nullptr;
    if (ghostty_formatter_terminal_new(nullptr, &formatter, m_terminal) != GHOSTTY_SUCCESS)
        return {};
    GhosttyFormatterFormat format = GHOSTTY_FORMATTER_FORMAT_PLAIN;
    bool trim = true;
    bool unwrap = true;
    ghostty_formatter_set(formatter, GHOSTTY_FORMATTER_OPT_EMIT, &format);
    ghostty_formatter_set(formatter, GHOSTTY_FORMATTER_OPT_TRIM, &trim);
    ghostty_formatter_set(formatter, GHOSTTY_FORMATTER_OPT_UNWRAP, &unwrap);
    ghostty_formatter_set(formatter, GHOSTTY_FORMATTER_OPT_SELECTION, &selection);
    uint8_t *data = nullptr;
    size_t length = 0;
    QString text;
    if (ghostty_formatter_format_alloc(formatter, nullptr, &data, &length) == GHOSTTY_SUCCESS) {
        text = QString::fromUtf8(reinterpret_cast<const char *>(data), static_cast<qsizetype>(length));
        ghostty_free(nullptr, data, length);
    }
    ghostty_formatter_free(formatter);
    return text;
}

void TerminalItem::copySelectionTo(int mode)
{
    QString text;
    {
        std::lock_guard<std::mutex> lock(m_mutex);
        text = selectedText();
    }
    if (!text.isEmpty())
        QGuiApplication::clipboard()->setText(text, static_cast<QClipboard::Mode>(mode));
}

void TerminalItem::copyClipboard()
{
    copySelectionTo(QClipboard::Clipboard);
}

void TerminalItem::pasteClipboard()
{
    paste(QGuiApplication::clipboard()->text(QClipboard::Clipboard));
}

void TerminalItem::paste(const QString &text)
{
    if (!pasteText(text, !m_confirmUnsafePaste))
        emit unsafePaste(text);
}

void TerminalItem::pasteConfirmed(const QString &text)
{
    pasteText(text, true);
}

bool TerminalItem::pasteText(const QString &text, bool allowUnsafe)
{
    if (text.isEmpty())
        return true;
    QByteArray utf8 = text.toUtf8();
    static const char kMime[] = "text/plain;charset=utf-8";
    const GhosttyString mime { reinterpret_cast<const uint8_t *>(kMime), sizeof(kMime) - 1 };

    GhosttyPaste paste = GHOSTTY_INIT_SIZED(GhosttyPaste);
    paste.location = GHOSTTY_CLIPBOARD_LOCATION_STANDARD;
    paste.source = GHOSTTY_PASTE_SOURCE_TEXT;
    paste.mimes = &mime;
    paste.mimes_len = 1;
    paste.reader.userdata = &utf8;
    paste.reader.read = [](void *userdata, GhosttyString, GhosttyWriter writer) {
        const QByteArray *data = static_cast<const QByteArray *>(userdata);
        return writer.write(writer.userdata, reinterpret_cast<const uint8_t *>(data->constData()),
                            static_cast<size_t>(data->size()));
    };
    // Unsafe: line breaks (Enter) or the end of a bracketed paste, unless the program has
    // bracketed paste on (then the shell shows the text first).
    paste.allow_unsafe = allowUnsafe;
    GhosttyResult result;
    {
        std::lock_guard<std::mutex> lock(m_mutex);
        result = ghostty_terminal_paste(m_terminal, &paste, nullptr);
    }
    if (result == GHOSTTY_REJECTED)
        return false;
    scrollToBottom();
    return true;
}

// FIND BAR ///////////////////////////////////////////////////////////////////////////////////////

void TerminalItem::find(const QString &text, int direction, int flags)
{
    if (text.isEmpty()) {
        clearFind();
        return;
    }
    if (flags & FindAdvanced) {
        if (m_search) {
            std::lock_guard<std::mutex> lock(m_mutex);
            ghostty_search_free(m_search);
            m_search = nullptr;
            m_needle.clear();
        }
        advancedFind(text, direction, flags);
        return;
    }
    m_advancedActive = false;
    m_advancedKey.clear();
    m_advancedMatches.clear();
    const QByteArray needle = text.toUtf8();
    size_t total = 0;
    size_t index = 0;
    bool selected = false;
    {
        std::lock_guard<std::mutex> lock(m_mutex);
        if (!m_search && ghostty_search_new(nullptr, &m_search, m_terminal) != GHOSTTY_SUCCESS)
            return;
        const bool changed = needle != m_needle;
        if (changed) {
            m_needle = needle;
            const GhosttyString value { reinterpret_cast<const uint8_t *>(m_needle.constData()), static_cast<size_t>(m_needle.size()) };
            ghostty_search_set(m_search, GHOSTTY_SEARCH_OPT_NEEDLE, &value);
        }
        ghostty_search_run(m_search);

        size_t current = 0;
        const bool hasCurrent = ghostty_search_get(m_search, GHOSTTY_SEARCH_DATA_SELECTED_INDEX, &current) == GHOSTTY_SUCCESS;
        // Matches go from the newest (the bottom) to the oldest: "next" is up.
        if (direction > 0)
            ghostty_search_select_prev(m_search);
        else if (direction < 0 || changed || !hasCurrent)
            ghostty_search_select_next(m_search);

        ghostty_search_get(m_search, GHOSTTY_SEARCH_DATA_TOTAL_MATCHES, &total);
        GhosttySelection match {};
        if (ghostty_search_get(m_search, GHOSTTY_SEARCH_DATA_SELECTED_INDEX, &index) == GHOSTTY_SUCCESS
                && ghostty_search_get(m_search, GHOSTTY_SEARCH_DATA_SELECTED_MATCH, &match) == GHOSTTY_SUCCESS) {
            ghostty_terminal_set(m_terminal, GHOSTTY_TERMINAL_OPT_SELECTION, &match);
            selected = true;
        } else {
            ghostty_terminal_set(m_terminal, GHOSTTY_TERMINAL_OPT_SELECTION, nullptr);
        }
    }
    refresh();
    emit findFinished(selected && total > 0, static_cast<int>(index + 1), static_cast<int>(total));
}

void TerminalItem::clearFind()
{
    {
        std::lock_guard<std::mutex> lock(m_mutex);
        if (!m_search && !m_advancedActive)
            return;
        m_advancedActive = false;
        m_advancedKey.clear();
        m_advancedMatches.clear();
        m_advancedCurrent = -1;
        m_advancedRescanTimer.stop();
        ghostty_search_free(m_search);
        m_search = nullptr;
        m_needle.clear();
        m_highlights.clear();
        ghostty_terminal_set(m_terminal, GHOSTTY_TERMINAL_OPT_SELECTION, nullptr);
    }
    refresh();
    update();
}

QString TerminalItem::rowText(GhosttyPointTag tag, uint32_t y, std::vector<int> *columnOf)
{
    QString text;
    columnOf->clear();
    for (int column = 0; column < m_columns; ++column) {
        GhosttyPoint point {};
        point.tag = tag;
        point.value.coordinate.x = static_cast<uint16_t>(column);
        point.value.coordinate.y = y;
        GhosttyGridRef ref {};
        if (ghostty_terminal_grid_ref(m_terminal, point, &ref) != GHOSTTY_SUCCESS)
            break;
        uint32_t codepoints[16];
        size_t count = 0;
        if (ghostty_grid_ref_graphemes(&ref, codepoints, 16, &count) == GHOSTTY_SUCCESS && count > 0) {
            const QString grapheme = QString::fromUcs4(reinterpret_cast<const char32_t *>(codepoints),
                                                       static_cast<qsizetype>(qMin<size_t>(count, 16)));
            for (int i = 0; i < grapheme.size(); ++i)
                columnOf->push_back(column);
            text += grapheme;
            continue;
        }
        GhosttyCell raw = 0;
        GhosttyCellWide wide = GHOSTTY_CELL_WIDE_NARROW;
        if (ghostty_grid_ref_cell(&ref, &raw) == GHOSTTY_SUCCESS)
            ghostty_cell_get(raw, GHOSTTY_CELL_DATA_WIDE, &wide);
        if (wide != GHOSTTY_CELL_WIDE_SPACER_TAIL && wide != GHOSTTY_CELL_WIDE_SPACER_HEAD) {
            columnOf->push_back(column);
            text += QLatin1Char(' ');
        }
    }
    return text;
}

void TerminalItem::advancedFind(const QString &text, int direction, int flags)
{
    const QString key = QString::number(flags) + QLatin1Char(':') + text;
    if (key != m_advancedKey || !m_advancedActive) {
        QString pattern = (flags & FindRegex) ? text : QRegularExpression::escape(text);
        if (flags & FindWholeWords)
            pattern = QStringLiteral("\\b(?:") + pattern + QStringLiteral(")\\b");
        QRegularExpression::PatternOptions options = QRegularExpression::UseUnicodePropertiesOption;
        if (!(flags & FindMatchCase))
            options |= QRegularExpression::CaseInsensitiveOption;
        m_advancedPattern = QRegularExpression(pattern, options);
        m_advancedKey = key;
        m_advancedActive = true;
        m_advancedCurrent = -1;
        if (!m_advancedPattern.isValid()) {
            m_advancedMatches.clear();
            {
                std::lock_guard<std::mutex> lock(m_mutex);
                ghostty_terminal_set(m_terminal, GHOSTTY_TERMINAL_OPT_SELECTION, nullptr);
            }
            m_highlights.clear();
            update();
            emit findFinished(false, 0, 0);
            return;
        }
        advancedRescan(); // finds them and keeps the newest as the current one
        direction = 0;
    }

    const int total = static_cast<int>(m_advancedMatches.size());
    if (total > 0) {
        // The newest (lowest) match first; up goes back in time, round the list.
        if (m_advancedCurrent < 0)
            m_advancedCurrent = total - 1;
        else if (direction < 0)
            m_advancedCurrent = (m_advancedCurrent - 1 + total) % total;
        else if (direction > 0)
            m_advancedCurrent = (m_advancedCurrent + 1) % total;
        selectAdvancedMatch();
    }
    refresh();
    emit findFinished(total > 0, total > 0 ? total - m_advancedCurrent : 0, total);
}

void TerminalItem::advancedRescan()
{
    if (!m_advancedActive || !m_advancedPattern.isValid())
        return;
    const bool hadCurrent = m_advancedCurrent >= 0 && m_advancedCurrent < static_cast<int>(m_advancedMatches.size());
    // The current match is kept by its distance from the bottom, which new lines do not change
    // as long as the history is not full.
    int fromBottom = hadCurrent ? static_cast<int>(m_advancedMatches.size()) - m_advancedCurrent : 0;

    QString text;
    {
        std::lock_guard<std::mutex> lock(m_mutex);
        // The whole history as plain text, one line per row (not unwrapped): the line number is
        // the row on the screen.
        GhosttyFormatter formatter = nullptr;
        if (ghostty_formatter_terminal_new(nullptr, &formatter, m_terminal) == GHOSTTY_SUCCESS) {
            bool trim = false;
            bool unwrap = false;
            ghostty_formatter_set(formatter, GHOSTTY_FORMATTER_OPT_TRIM, &trim);
            ghostty_formatter_set(formatter, GHOSTTY_FORMATTER_OPT_UNWRAP, &unwrap);
            uint8_t *data = nullptr;
            size_t length = 0;
            if (ghostty_formatter_format_alloc(formatter, nullptr, &data, &length) == GHOSTTY_SUCCESS) {
                text = QString::fromUtf8(reinterpret_cast<const char *>(data), static_cast<qsizetype>(length));
                ghostty_free(nullptr, data, length);
            }
            ghostty_formatter_free(formatter);
        }
    }

    std::vector<AdvancedMatch> matches;
    int y = 0;
    for (QStringView line : QStringView(text).split(QLatin1Char('\n'))) {
        auto it = m_advancedPattern.globalMatchView(line);
        while (it.hasNext()) {
            const QRegularExpressionMatch match = it.next();
            if (match.capturedLength() > 0)
                matches.push_back({ y, static_cast<int>(match.capturedStart()), static_cast<int>(match.capturedLength()) });
        }
        ++y;
    }
    m_advancedMatches = std::move(matches);
    const int total = static_cast<int>(m_advancedMatches.size());
    if (hadCurrent && total > 0) {
        m_advancedCurrent = qBound(0, total - fromBottom, total - 1);
        emit findFinished(true, total - m_advancedCurrent, total);
    } else {
        m_advancedCurrent = -1;
        if (hadCurrent)
            emit findFinished(false, 0, 0);
    }
    refresh();
}

void TerminalItem::selectAdvancedMatch()
{
    if (m_advancedCurrent < 0 || m_advancedCurrent >= static_cast<int>(m_advancedMatches.size()))
        return;
    const AdvancedMatch match = m_advancedMatches[static_cast<size_t>(m_advancedCurrent)];
    // Which match of its row it is: the row is matched again with the columns of its characters.
    int nth = 0;
    for (int i = m_advancedCurrent - 1; i >= 0 && m_advancedMatches[static_cast<size_t>(i)].y == match.y; --i)
        ++nth;
    {
        std::lock_guard<std::mutex> lock(m_mutex);
        std::vector<int> columnOf;
        const QString row = rowText(GHOSTTY_POINT_TAG_SCREEN, static_cast<uint32_t>(match.y), &columnOf);
        auto it = m_advancedPattern.globalMatch(row);
        int first = -1, last = -1;
        for (int i = 0; it.hasNext(); ) {
            const QRegularExpressionMatch found = it.next();
            if (found.capturedLength() == 0)
                continue;
            if (i++ == nth) {
                const int start = static_cast<int>(found.capturedStart());
                const int end = start + static_cast<int>(found.capturedLength()) - 1;
                if (end < static_cast<int>(columnOf.size())) {
                    first = columnOf[static_cast<size_t>(start)];
                    last = columnOf[static_cast<size_t>(end)];
                }
                break;
            }
        }
        if (first < 0)
            return;
        GhosttyPoint start {}, end {};
        start.tag = end.tag = GHOSTTY_POINT_TAG_SCREEN;
        start.value.coordinate = { static_cast<uint16_t>(first), static_cast<uint32_t>(match.y) };
        end.value.coordinate = { static_cast<uint16_t>(last), static_cast<uint32_t>(match.y) };
        GhosttySelection selection {};
        if (ghostty_terminal_grid_ref(m_terminal, start, &selection.start) == GHOSTTY_SUCCESS
                && ghostty_terminal_grid_ref(m_terminal, end, &selection.end) == GHOSTTY_SUCCESS)
            ghostty_terminal_set(m_terminal, GHOSTTY_TERMINAL_OPT_SELECTION, &selection);

        // Into view, in the middle of the screen if it was out of it.
        GhosttyTerminalScrollbar scrollbar {};
        ghostty_terminal_get(m_terminal, GHOSTTY_TERMINAL_DATA_SCROLLBAR, &scrollbar);
        if (match.y < static_cast<int>(scrollbar.offset) || match.y >= static_cast<int>(scrollbar.offset + scrollbar.len)) {
            GhosttyTerminalScrollViewport behavior {};
            behavior.tag = GHOSTTY_TERMINAL_SCROLL_VIEWPORT_ROW;
            behavior.value.row = static_cast<size_t>(qMax(0, match.y - static_cast<int>(scrollbar.len) / 2));
            ghostty_terminal_scroll_viewport(m_terminal, behavior);
        }
    }
}

bool TerminalItem::advancedHighlights(std::vector<Highlight> *out)
{
    if (!m_advancedPattern.isValid())
        return !m_highlights.empty();
    std::vector<int> columnOf;
    for (int row = 0; row < m_rows; ++row) {
        const QString text = rowText(GHOSTTY_POINT_TAG_VIEWPORT, static_cast<uint32_t>(row), &columnOf);
        auto it = m_advancedPattern.globalMatch(text);
        while (it.hasNext()) {
            const QRegularExpressionMatch match = it.next();
            if (match.capturedLength() == 0)
                continue;
            const int start = static_cast<int>(match.capturedStart());
            const int end = start + static_cast<int>(match.capturedLength()) - 1;
            if (end < static_cast<int>(columnOf.size()))
                out->push_back({ row, columnOf[static_cast<size_t>(start)], columnOf[static_cast<size_t>(end)] });
        }
    }
    return out->size() != m_highlights.size()
            || !std::equal(out->begin(), out->end(), m_highlights.begin(), [](const Highlight &a, const Highlight &b) {
                   return a.row == b.row && a.first == b.first && a.last == b.last;
               });
}

bool TerminalItem::updateFindHighlights()
{
    std::vector<Highlight> highlights;
    ghostty_search_feed(m_search);
    GhosttySelection matches[256];
    GhosttySelectionBuffer buffer {};
    buffer.ptr = matches;
    buffer.cap = 256;
    if (ghostty_search_get(m_search, GHOSTTY_SEARCH_DATA_VIEWPORT_MATCHES, &buffer) == GHOSTTY_SUCCESS) {
        const size_t count = qMin(buffer.len, buffer.cap);
        for (size_t i = 0; i < count; ++i) {
            GhosttyPointCoordinate start {}, end {};
            if (ghostty_terminal_point_from_grid_ref(m_terminal, &matches[i].start, GHOSTTY_POINT_TAG_VIEWPORT, &start) != GHOSTTY_SUCCESS
                    || ghostty_terminal_point_from_grid_ref(m_terminal, &matches[i].end, GHOSTTY_POINT_TAG_VIEWPORT, &end) != GHOSTTY_SUCCESS)
                continue;
            for (uint32_t row = start.y; row <= end.y && row < static_cast<uint32_t>(m_rows); ++row) {
                const int first = row == start.y ? start.x : 0;
                const int last = row == end.y ? end.x : m_columns - 1;
                highlights.push_back({ static_cast<int>(row), first, last });
            }
        }
    }
    if (highlights.size() != m_highlights.size()
            || !std::equal(highlights.begin(), highlights.end(), m_highlights.begin(), [](const Highlight &a, const Highlight &b) {
                   return a.row == b.row && a.first == b.first && a.last == b.last;
               })) {
        m_highlights = std::move(highlights);
        return true;
    }
    return false;
}
