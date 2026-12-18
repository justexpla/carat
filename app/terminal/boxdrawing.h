#pragma once

#include <QColor>
#include <QRect>

class QPainter;

// Box drawing (U+2500-257F), block elements (U+2580-259F) and the Powerline triangles
// (U+E0B0-E0B3), drawn with lines and rectangles instead of a font: they join up across cells,
// whatever the font has (many retro fonts have none, or leave gaps between cells).
namespace BoxDrawing {

bool handles(char32_t codepoint);

// cell: the cell(s) of the character, in whole pixels; light: the width of a light line.
void draw(QPainter *painter, char32_t codepoint, const QRect &cell, const QColor &color, int light);

} // namespace BoxDrawing
