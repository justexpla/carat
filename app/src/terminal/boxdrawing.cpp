#include "boxdrawing.h"

#include <QPainter>
#include <QPainterPath>

namespace {

// The lines of U+2500-257F towards up, right, down and left: 0 none, 1 light, 2 heavy, 3 double.
// Empty entries are drawn otherwise (dashes, arcs, diagonals).
const char *const kLines[128] = {
    "0101", "0202", "1010", "2020", nullptr, nullptr, nullptr, nullptr, // 2500
    nullptr, nullptr, nullptr, nullptr, "0110", "0210", "0120", "0220", // 2508
    "0011", "0012", "0021", "0022", "1100", "1200", "2100", "2200",     // 2510
    "1001", "1002", "2001", "2002", "1110", "1210", "2110", "1120",     // 2518
    "2120", "2210", "1220", "2220", "1011", "1012", "2011", "1021",     // 2520
    "2021", "2012", "1022", "2022", "0111", "0112", "0211", "0212",     // 2528
    "0121", "0122", "0221", "0222", "1101", "1102", "1201", "1202",     // 2530
    "2101", "2102", "2201", "2202", "1111", "1112", "1211", "1212",     // 2538
    "2111", "1121", "2121", "2112", "2211", "1122", "1221", "2212",     // 2540
    "1222", "2122", "2221", "2222", nullptr, nullptr, nullptr, nullptr, // 2548
    "0303", "3030", "0310", "0130", "0330", "0013", "0031", "0033",     // 2550
    "1300", "3100", "3300", "1003", "3001", "3003", "1310", "3130",     // 2558
    "3330", "1013", "3031", "3033", "0313", "0131", "0333", "1303",     // 2560
    "3101", "3303", "1313", "3131", "3333", nullptr, nullptr, nullptr,  // 2568
    nullptr, nullptr, nullptr, nullptr, "0001", "1000", "0100", "0010", // 2570
    "0002", "2000", "0200", "0020", "0201", "1020", "0102", "2010",     // 2578
};

enum { Up, Right, Down, Left };

struct Geometry {
    int left, top, right, bottom; // the cell: right and bottom exclusive
    int cx, cy;                   // the center line
    int light;
};

int thickness(int weight, int light)
{
    return weight == 2 ? 2 * light : light;
}

void lines(QPainter *p, const Geometry &g, const int arms[4], const QColor &color)
{
    const int t = g.light;
    const int d = t; // half the distance between the lines of a double line
    auto box = [&](int x1, int y1, int x2, int y2) { // inclusive-exclusive, any order
        p->fillRect(QRect(QPoint(qMin(x1, x2), qMin(y1, y2)), QPoint(qMax(x1, x2) - 1, qMax(y1, y2) - 1)), color);
    };
    // A line of thickness w along x (horizontal) centered on y, and along y centered on x.
    auto hline = [&](int x1, int x2, int y, int w) { box(x1, y - w / 2, x2, y - w / 2 + w); };
    auto vline = [&](int y1, int y2, int x, int w) { box(x - w / 2, y1, x - w / 2 + w, y2); };

    const int U = arms[Up], R = arms[Right], D = arms[Down], L = arms[Left];
    const int widest = qMax(qMax(thickness(U, t), thickness(D, t)), qMax(thickness(L, t), thickness(R, t)));

    // Where a double line of an arm stops at the center, facing the perpendicular arm `facing`
    // (on its side) with `other` on the far side: inside a double one, at a single one, or out
    // to the corner. Returned as an offset from the center, towards the far side being positive.
    auto doubleStop = [&](int facing, int other) {
        if (facing == 3)
            return -d;
        if (facing == 1 || facing == 2)
            return t / 2 + 1;
        if (other == 3)
            return d + t;
        if (other == 1 || other == 2)
            return t / 2 + 1;
        return d + t;
    };
    // Where a single line stops at the center, given the two perpendicular arms.
    auto singleStop = [&](int a, int b) {
        if (a == 3 || b == 3)
            return (a == 3 && b == 3) ? -d + t : d + t; // at the near line of a straight double, or across a corner
        return (widest + 1) / 2;
    };

    // Horizontal arms.
    if (R == 3) {
        hline(g.cx - doubleStop(U, D), g.right, g.cy - d, t);
        hline(g.cx - doubleStop(D, U), g.right, g.cy + d, t);
    } else if (R) {
        hline(g.cx - singleStop(U, D), g.right, g.cy, thickness(R, t));
    }
    if (L == 3) {
        hline(g.left, g.cx + doubleStop(U, D), g.cy - d, t);
        hline(g.left, g.cx + doubleStop(D, U), g.cy + d, t);
    } else if (L) {
        hline(g.left, g.cx + singleStop(U, D), g.cy, thickness(L, t));
    }
    // Vertical arms.
    if (D == 3) {
        vline(g.cy - doubleStop(L, R), g.bottom, g.cx - d, t);
        vline(g.cy - doubleStop(R, L), g.bottom, g.cx + d, t);
    } else if (D) {
        vline(g.cy - singleStop(L, R), g.bottom, g.cx, thickness(D, t));
    }
    if (U == 3) {
        vline(g.top, g.cy + doubleStop(L, R), g.cx - d, t);
        vline(g.top, g.cy + doubleStop(R, L), g.cx + d, t);
    } else if (U) {
        vline(g.top, g.cy + singleStop(L, R), g.cx, thickness(U, t));
    }
}

void dashes(QPainter *p, const Geometry &g, bool vertical, int count, int weight, const QColor &color)
{
    const int w = thickness(weight, g.light);
    const int length = vertical ? g.bottom - g.top : g.right - g.left;
    for (int i = 0; i < count; ++i) {
        const int start = length * i / count;
        const int end = length * (i + 1) / count;
        const int gap = qMax(1, (end - start) / 3);
        if (vertical)
            p->fillRect(QRect(g.cx - w / 2, g.top + start, w, end - start - gap), color);
        else
            p->fillRect(QRect(g.left + start, g.cy - w / 2, end - start - gap, w), color);
    }
}

void arc(QPainter *p, const Geometry &g, char32_t c, const QColor &color)
{
    // From the middle of one edge round to the middle of another.
    const qreal x = g.cx + (g.light % 2 ? 0.5 : 0.0);
    const qreal y = g.cy + (g.light % 2 ? 0.5 : 0.0);
    const qreal r = qMin(g.right - g.left, g.bottom - g.top) / 2.0;
    QPainterPath path;
    switch (c) {
    case 0x256D: // down and right
        path.moveTo(x, g.bottom); path.lineTo(x, y + r); path.quadTo(x, y, x + r, y); path.lineTo(g.right, y);
        break;
    case 0x256E: // down and left
        path.moveTo(x, g.bottom); path.lineTo(x, y + r); path.quadTo(x, y, x - r, y); path.lineTo(g.left, y);
        break;
    case 0x256F: // up and left
        path.moveTo(x, g.top); path.lineTo(x, y - r); path.quadTo(x, y, x - r, y); path.lineTo(g.left, y);
        break;
    default: // 0x2570, up and right
        path.moveTo(x, g.top); path.lineTo(x, y - r); path.quadTo(x, y, x + r, y); path.lineTo(g.right, y);
        break;
    }
    p->save();
    p->setRenderHint(QPainter::Antialiasing, true);
    p->setPen(QPen(color, g.light, Qt::SolidLine, Qt::FlatCap));
    p->setBrush(Qt::NoBrush);
    p->drawPath(path);
    p->restore();
}

void diagonals(QPainter *p, const Geometry &g, char32_t c, const QColor &color)
{
    p->save();
    p->setRenderHint(QPainter::Antialiasing, true);
    p->setPen(QPen(color, g.light));
    if (c == 0x2571 || c == 0x2573)
        p->drawLine(QPointF(g.right, g.top), QPointF(g.left, g.bottom));
    if (c == 0x2572 || c == 0x2573)
        p->drawLine(QPointF(g.left, g.top), QPointF(g.right, g.bottom));
    p->restore();
}

void block(QPainter *p, const QRect &cell, char32_t c, const QColor &color)
{
    const int w = cell.width();
    const int h = cell.height();
    auto part = [&](int x1, int y1, int x2, int y2, int of) { // in 1/of of the cell
        p->fillRect(QRect(QPoint(cell.left() + w * x1 / of, cell.top() + h * y1 / of),
                          QPoint(cell.left() + w * x2 / of - 1, cell.top() + h * y2 / of - 1)), color);
    };
    if (c == 0x2580) { p->fillRect(QRect(cell.left(), cell.top(), w, h / 2), color); return; }
    if (c >= 0x2581 && c <= 0x2588) { // lower eighths, up to the full block
        const int eighths = static_cast<int>(c - 0x2580);
        p->fillRect(QRect(cell.left(), cell.top() + h - h * eighths / 8, w, h * eighths / 8), color);
        return;
    }
    if (c >= 0x2589 && c <= 0x258F) { // left eighths
        const int eighths = static_cast<int>(0x2590 - c);
        p->fillRect(QRect(cell.left(), cell.top(), w * eighths / 8, h), color);
        return;
    }
    if (c == 0x2590) { p->fillRect(QRect(cell.left() + w / 2, cell.top(), w - w / 2, h), color); return; }
    if (c >= 0x2591 && c <= 0x2593) { // shades
        QColor shade = color;
        shade.setAlphaF(color.alphaF() * (c - 0x2590) / 4.0);
        p->fillRect(cell, shade);
        return;
    }
    if (c == 0x2594) { p->fillRect(QRect(cell.left(), cell.top(), w, qMax(1, h / 8)), color); return; }
    if (c == 0x2595) { p->fillRect(QRect(cell.right() + 1 - qMax(1, w / 8), cell.top(), qMax(1, w / 8), h), color); return; }
    // Quadrants: upper left, upper right, lower left, lower right.
    static const char kQuadrants[10][5] = { "0010", "0001", "1000", "1011", "1001", "1110", "1101", "0100", "0110", "0111" };
    const char *q = kQuadrants[c - 0x2596];
    if (q[0] == '1') part(0, 0, 1, 1, 2);
    if (q[1] == '1') part(1, 0, 2, 1, 2);
    if (q[2] == '1') part(0, 1, 1, 2, 2);
    if (q[3] == '1') part(1, 1, 2, 2, 2);
}

void powerline(QPainter *p, const QRect &cell, char32_t c, const QColor &color, int light)
{
    const QRectF r(cell);
    QPainterPath path;
    p->save();
    p->setRenderHint(QPainter::Antialiasing, true);
    switch (c) {
    case 0xE0B0: // solid, pointing right
        path.moveTo(r.topLeft()); path.lineTo(r.right() + 1, r.center().y()); path.lineTo(r.bottomLeft() + QPointF(0, 1)); path.closeSubpath();
        p->fillPath(path, color);
        break;
    case 0xE0B2: // solid, pointing left
        path.moveTo(r.topRight() + QPointF(1, 0)); path.lineTo(r.left(), r.center().y()); path.lineTo(r.bottomRight() + QPointF(1, 1)); path.closeSubpath();
        p->fillPath(path, color);
        break;
    case 0xE0B1: // thin, pointing right
        p->setPen(QPen(color, light));
        p->drawPolyline(QPolygonF({ r.topLeft(), QPointF(r.right(), r.center().y()), r.bottomLeft() }));
        break;
    default: // 0xE0B3, thin, pointing left
        p->setPen(QPen(color, light));
        p->drawPolyline(QPolygonF({ r.topRight(), QPointF(r.left(), r.center().y()), r.bottomRight() }));
        break;
    }
    p->restore();
}

} // namespace

namespace BoxDrawing {

bool handles(char32_t c)
{
    return (c >= 0x2500 && c <= 0x259F) || (c >= 0xE0B0 && c <= 0xE0B3);
}

void draw(QPainter *painter, char32_t c, const QRect &cell, const QColor &color, int light)
{
    if (c >= 0xE0B0) {
        powerline(painter, cell, c, color, light);
        return;
    }
    if (c >= 0x2580) {
        block(painter, cell, c, color);
        return;
    }
    Geometry g { cell.left(), cell.top(), cell.left() + cell.width(), cell.top() + cell.height(),
                 cell.left() + cell.width() / 2, cell.top() + cell.height() / 2, qMax(1, light) };
    if (const char *arms = kLines[c - 0x2500]) {
        const int weights[4] = { arms[0] - '0', arms[1] - '0', arms[2] - '0', arms[3] - '0' };
        lines(painter, g, weights, color);
        return;
    }
    switch (c) {
    case 0x2504: dashes(painter, g, false, 3, 1, color); break;
    case 0x2505: dashes(painter, g, false, 3, 2, color); break;
    case 0x2506: dashes(painter, g, true, 3, 1, color); break;
    case 0x2507: dashes(painter, g, true, 3, 2, color); break;
    case 0x2508: dashes(painter, g, false, 4, 1, color); break;
    case 0x2509: dashes(painter, g, false, 4, 2, color); break;
    case 0x250A: dashes(painter, g, true, 4, 1, color); break;
    case 0x250B: dashes(painter, g, true, 4, 2, color); break;
    case 0x254C: dashes(painter, g, false, 2, 1, color); break;
    case 0x254D: dashes(painter, g, false, 2, 2, color); break;
    case 0x254E: dashes(painter, g, true, 2, 1, color); break;
    case 0x254F: dashes(painter, g, true, 2, 2, color); break;
    case 0x256D: case 0x256E: case 0x256F: case 0x2570: arc(painter, g, c, color); break;
    default: diagonals(painter, g, c, color); break; // 2571-2573
    }
}

} // namespace BoxDrawing
