#ifndef MACWINDOW_H
#define MACWINDOW_H

#include <functional>

class QWindow;

// What a drop-down window needs on macOS beyond Qt. Used by TaskbarHint.
namespace MacWindow {

// Whether carat has an icon in the Dock. Only without one does macOS let its window show over
// another application that is fullscreen.
void setDockIcon(bool visible);

// The window shows on every desktop (Space) and over fullscreen applications.
void showOnAllSpaces(QWindow *window);

// macOS does not resize the window by its edges. Qt lets it, even without a frame; carat has an edge
// of its own to drag (see TerminalWindow.qml), and puts any other size back.
void disableSystemResize(QWindow *window);

// Brings carat back after hideApplication(), before its window is shown.
void unhideApplication();

// Gives the window the keyboard focus, whichever application has it.
void activate(QWindow *window);

// Hides carat, once it has no windows left: hiding a window alone would leave carat the active
// application, and the one used before would not get the focus back.
void hideApplication();

// Calls handler when carat, already running, is opened again: from Finder, Spotlight or the Dock.
// macOS starts no second one, as Linux does.
void onReopen(std::function<void()> handler);

// Whether Option is held in the key event being handled.
bool optionPressed();

// macOS slows down applications without a window in sight, and with carat the programs in it, which
// wait for it to read their output. The Mac may still go to sleep.
void preventAppNap();

} // namespace MacWindow

#endif // MACWINDOW_H
