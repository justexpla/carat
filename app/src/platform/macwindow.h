#ifndef MACWINDOW_H
#define MACWINDOW_H

class QWindow;

// What a drop-down window needs on macOS beyond Qt. Used by TaskbarHint.
namespace MacWindow {

// Whether carat has an icon in the Dock. Only without one does macOS let its window show over
// another application that is fullscreen.
void setDockIcon(bool visible);

// The window shows on every desktop (Space) and over fullscreen applications.
void showOnAllSpaces(QWindow *window);

// Brings carat back after hideApplication(), before its window is shown.
void unhideApplication();

// Gives the window the keyboard focus, whichever application has it.
void activate(QWindow *window);

// Hides carat, once it has no windows left: hiding a window alone would leave carat the active
// application, and the one used before would not get the focus back.
void hideApplication();

} // namespace MacWindow

#endif // MACWINDOW_H
