#pragma once

#include <QElapsedTimer>
#include <QFont>
#include <QHash>
#include <QQuickPaintedItem>
#include <QTimer>

#include <atomic>
#include <memory>
#include <mutex>
#include <vector>

#include <ghostty/vt.h>

#include "colorschemes.h"

class PtyProcess;

// The terminal: a shell in a pty, its screen kept by libghostty-vt, drawn with QPainter.
//
// Threads: the pty is read on a thread of its own, which feeds the output to libghostty-vt.
// Everything else (drawing, keys, mouse) runs on the GUI thread. m_mutex guards the libghostty
// terminal and everything bound to it; the screen is copied out of it into a render state at
// most once per frame, so reading the output never waits for drawing.
class TerminalItem : public QQuickPaintedItem
{
    Q_OBJECT

    // Appearance.
    Q_PROPERTY(QFont font READ font WRITE setFont NOTIFY fontChanged)
    Q_PROPERTY(int lineSpacing READ lineSpacing WRITE setLineSpacing NOTIFY fontChanged)
    Q_PROPERTY(bool antialiasText READ antialiasText WRITE setAntialiasText NOTIFY fontChanged)
    Q_PROPERTY(bool enableBold READ enableBold WRITE setEnableBold NOTIFY fontChanged)
    Q_PROPERTY(bool enableItalic READ enableItalic WRITE setEnableItalic NOTIFY fontChanged)
    Q_PROPERTY(bool blinkingCursor READ blinkingCursor WRITE setBlinkingCursor NOTIFY blinkingCursorChanged)
    Q_PROPERTY(QString colorScheme READ colorScheme WRITE setColorScheme NOTIFY colorSchemeChanged)
    Q_PROPERTY(QStringList availableColorSchemes READ availableColorSchemes CONSTANT)
    Q_PROPERTY(int historySize READ historySize WRITE setHistorySize NOTIFY historySizeChanged)

    // The program; set before startShellProgram().
    Q_PROPERTY(QString shellProgram MEMBER m_shellProgram)
    Q_PROPERTY(QStringList shellArguments MEMBER m_shellArguments)
    Q_PROPERTY(QString initialWorkingDirectory MEMBER m_initialWorkingDirectory)
    Q_PROPERTY(QString title READ title NOTIFY titleChanged)

    // State.
    Q_PROPERTY(QSize terminalSize READ terminalSize NOTIFY terminalSizeChanged)
    Q_PROPERTY(int lines READ lines NOTIFY terminalSizeChanged)
    Q_PROPERTY(int scrollbarMinimum READ scrollbarMinimum CONSTANT)
    Q_PROPERTY(int scrollbarMaximum READ scrollbarMaximum NOTIFY scrollbarChanged)
    Q_PROPERTY(int scrollbarCurrentValue READ scrollbarCurrentValue NOTIFY scrollbarChanged)
    Q_PROPERTY(bool terminalUsesMouse READ terminalUsesMouse NOTIFY terminalUsesMouseChanged)

public:
    explicit TerminalItem(QQuickItem *parent = nullptr);
    ~TerminalItem() override;

    QFont font() const { return m_font; }
    void setFont(const QFont &font);
    int lineSpacing() const { return m_lineSpacing; }
    void setLineSpacing(int spacing);
    bool antialiasText() const { return m_antialias; }
    void setAntialiasText(bool on);
    bool enableBold() const { return m_enableBold; }
    void setEnableBold(bool on);
    bool enableItalic() const { return m_enableItalic; }
    void setEnableItalic(bool on);
    bool blinkingCursor() const { return m_blinkingCursor; }
    void setBlinkingCursor(bool on);
    QString colorScheme() const { return m_colorSchemeName; }
    void setColorScheme(const QString &name);
    QStringList availableColorSchemes() const { return ColorScheme::available(); }
    int historySize() const { return m_historySize; }
    void setHistorySize(int lines);

    QString title() const { return m_title; }
    QSize terminalSize() const { return QSize(m_columns, m_rows); }
    int lines() const { return m_rows; }
    int scrollbarMinimum() const { return 0; }
    int scrollbarMaximum() const { return m_scrollMaximum; }
    int scrollbarCurrentValue() const { return m_scrollValue; }
    bool terminalUsesMouse() const { return m_usesMouse; }

    Q_INVOKABLE void startShellProgram();
    // Folder of the program in the foreground (usually the shell); empty if unknown.
    Q_INVOKABLE QString currentDir() const;

    Q_INVOKABLE void copyClipboard();
    Q_INVOKABLE void pasteClipboard();

    // History: to an absolute line (the scrollbar's value) or by lines (negative = up, older).
    // On the alternate screen (less, vim) lines become arrow keys, as other terminals do.
    Q_INVOKABLE void scrollTo(int line);
    Q_INVOKABLE void scrollLines(int lines);

    // Mouse, in item coordinates. Buttons and modifiers are Qt's values.
    Q_INVOKABLE void mousePress(qreal x, qreal y, int button, int modifiers);
    Q_INVOKABLE void mouseMove(qreal x, qreal y, int buttons, int modifiers);
    Q_INVOKABLE void mouseRelease(qreal x, qreal y, int button, int modifiers);
    // Wheel steps for programs that handle the mouse themselves (positive = up).
    Q_INVOKABLE void mouseWheel(qreal x, qreal y, int steps, int modifiers);

    // Find bar. direction: -1 up (older), 1 down, 0 refine the current match.
    Q_INVOKABLE void find(const QString &text, int direction);
    Q_INVOKABLE void clearFind();

signals:
    void fontChanged();
    void blinkingCursorChanged();
    void colorSchemeChanged();
    void historySizeChanged();
    void titleChanged();
    void terminalSizeChanged();
    void scrollbarChanged();
    void terminalUsesMouseChanged();
    // The shell has ended.
    void finished();
    // index: number of the match counted from the bottom (1 = the lowest); total: all matches.
    void findFinished(bool found, int index, int total);
    // A new frame has been drawn (the burn-in effect follows it).
    void imagePainted();

protected:
    void paint(QPainter *painter) override;
    void geometryChange(const QRectF &newGeometry, const QRectF &oldGeometry) override;
    void keyPressEvent(QKeyEvent *event) override;
    void keyReleaseEvent(QKeyEvent *event) override;
    void inputMethodEvent(QInputMethodEvent *event) override;
    QVariant inputMethodQuery(Qt::InputMethodQuery query) const override;
    void focusInEvent(QFocusEvent *event) override;
    void focusOutEvent(QFocusEvent *event) override;

private:
    // libghostty callbacks: they run inside ghostty_terminal_vt_write(), with m_mutex held.
    static void onWritePty(GhosttyTerminal, void *self, const uint8_t *data, size_t length);
    static void onTitleChanged(GhosttyTerminal, void *self);
    static void onRenderHold(GhosttyTerminal, void *self, bool held);
    static void onClipboardWrite(GhosttyTerminal, void *self, const GhosttyClipboardWrite *write);

    void onOutput(const char *data, size_t length); // reader thread
    void scheduleRefresh();
    void refresh();

    void updateFontMetrics();
    void updateGridSize();
    void applyColorScheme();
    void applyHistorySize();

    bool sendKey(QKeyEvent *event, GhosttyKeyAction action);
    void writeToPty(const QByteArray &data);
    void scrollToBottom();
    QPoint cellAt(qreal x, qreal y) const;
    bool gridRefAt(const QPoint &cell, GhosttyGridRef *ref) const; // m_mutex held
    void sendMouse(GhosttyMouseAction action, int qtButton, qreal x, qreal y, int modifiers);
    void syncMouseEncoder();
    void encodeMouse();
    void selectionGestureDrag(qreal x, qreal y);
    void autoscrollTick();
    QString selectedText(); // m_mutex held
    void copySelectionTo(int mode);
    void pasteText(const QString &text);
    bool updateFindHighlights(); // m_mutex held; true if they changed
    void restartCursorBlink();

    // libghostty.
    GhosttyTerminal m_terminal = nullptr;
    GhosttyRenderState m_renderState = nullptr;
    GhosttyRenderStateRowIterator m_rowIterator = nullptr;
    GhosttyRenderStateRowCells m_rowCells = nullptr;
    GhosttyKeyEncoder m_keyEncoder = nullptr;
    GhosttyKeyEvent m_keyEvent = nullptr;
    GhosttyMouseEncoder m_mouseEncoder = nullptr;
    GhosttyMouseEvent m_mouseEvent = nullptr;
    GhosttySelectionGesture m_gesture = nullptr;
    GhosttySelectionGestureEvent m_gesturePress = nullptr;
    GhosttySelectionGestureEvent m_gestureDrag = nullptr;
    GhosttySelectionGestureEvent m_gestureRelease = nullptr;
    GhosttySelectionGestureEvent m_gestureTick = nullptr;
    GhosttySearch m_search = nullptr;
    mutable std::mutex m_mutex;

    std::unique_ptr<PtyProcess> m_pty;
    QString m_shellProgram;
    QStringList m_shellArguments;
    QString m_initialWorkingDirectory;

    // Set by the callbacks (m_mutex held), picked up by refresh().
    bool m_titlePending = false;
    QString m_pendingTitle;
    bool m_clipboardPending = false;
    QString m_pendingClipboard;
    int m_pendingClipboardMode = 0;
    std::atomic<bool> m_renderHeld { false };
    QElapsedTimer m_renderHeldSince;

    std::atomic<bool> m_outputQueued { false };
    QTimer m_frameTimer;
    QElapsedTimer m_lastRefresh;

    // Appearance.
    QFont m_font;
    QFont m_fonts[4]; // regular, bold, italic, bold italic
    QHash<char32_t, bool> m_inFont;
    int m_lineSpacing = 0;
    bool m_antialias = true;
    bool m_enableBold = true;
    bool m_enableItalic = true;
    int m_cellWidth = 8;
    int m_cellHeight = 16;
    int m_ascent = 12;
    static constexpr int kMargin = 1;
    QString m_colorSchemeName;
    ColorScheme m_scheme;
    int m_historySize = 1000;

    // Cursor.
    bool m_blinkingCursor = false;
    bool m_cursorBlinkOn = true;
    QTimer m_blinkTimer;

    // State shown to QML.
    QString m_title;
    int m_columns = 80;
    int m_lastColumns = 80; // as last told to QML
    int m_rows = 24;
    int m_scrollMaximum = 0;
    int m_scrollValue = 0;
    bool m_usesMouse = false;
    bool m_altScreen = false;

    // Mouse.
    bool m_mouseToProgram = false; // the pressed button went to the program, not to selection
    int m_mouseButtons = 0;
    bool m_selecting = false;
    QPointF m_lastMousePos;
    QTimer m_autoscrollTimer;

    // Find bar.
    QByteArray m_needle;
    struct Highlight { int row, first, last; };
    std::vector<Highlight> m_highlights;
};
