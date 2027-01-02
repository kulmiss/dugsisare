"""Draws the subject icons that Material Icons does not have, as a small icon font.

Run from app/ (needs: pip install fonttools shapely):
    python3 tool/subject_icons_font.py

Same rules as Material Icons: a 24 by 24 box, lines 2 wide, y grows down.
"""
from fontTools.fontBuilder import FontBuilder
from fontTools.pens.ttGlyphPen import TTGlyphPen
from shapely import LineString, Point, box, unary_union
from shapely.geometry.polygon import orient

UNIT = 40  # font units for one step of the 24 box
OUT = "assets/fonts/SubjectIcons.ttf"


def line(*points, cap="flat", join="mitre"):
    return LineString(points).buffer(1, cap_style=cap, join_style=join, quad_segs=12)


def curve(start, *beziers):
    """A line through cubic curves: each is (control, control, end)."""
    points, a = [start], start
    for b, c, d in beziers:
        for i in range(1, 25):
            t = i / 24
            points.append(tuple(
                (1 - t) ** 3 * a[k] + 3 * (1 - t) ** 2 * t * b[k] + 3 * (1 - t) * t * t * c[k] + t ** 3 * d[k]
                for k in (0, 1)
            ))
        a = d
    return line(*points, join="round")


def latin():
    """Aa"""
    capital = line((2.2, 20), (7.5, 5), (12.8, 20), join="bevel").intersection(box(0, 0, 24, 19))
    bar = line((4.2, 14.4), (10.8, 14.4))
    bowl = Point(17.6, 14.9).buffer(4.1, quad_segs=24) - Point(17.6, 14.9).buffer(2.1, quad_segs=24)
    return unary_union([capital, bar, bowl, line((20.7, 10.8), (20.7, 19))])


def ain():
    """The Arabic letter ain"""
    head = curve(
        (15.8, 4.9),
        ((13.6, 3.0), (8.9, 3.9), (8.9, 7.3)),
        ((8.9, 10.2), (12.0, 11.2), (17.2, 9.9)),
    )
    bowl = curve(
        (13.6, 10.6),
        ((9.0, 11.3), (5.6, 13.4), (5.6, 16.2)),
        ((5.6, 20.9), (13.5, 21.6), (18.6, 18.6)),
    )
    return unary_union([head, bowl])


GLYPHS = {0xE001: ("latin", latin), 0xE002: ("ain", ain)}


def glyph(shape):
    pen = TTGlyphPen(None)
    for part in getattr(shape.simplify(0.01), "geoms", None) or [shape.simplify(0.01)]:
        part = orient(part, 1)
        for ring in (part.exterior, *part.interiors):
            points = [(round(x * UNIT), round((24 - y) * UNIT)) for x, y in ring.coords[:-1]]
            pen.moveTo(points[0])
            for p in points[1:]:
                pen.lineTo(p)
            pen.closePath()
    return pen.glyph()


def main():
    size = 24 * UNIT
    names = [".notdef", *(name for name, _ in GLYPHS.values())]
    glyphs = {".notdef": TTGlyphPen(None).glyph(), **{n: glyph(draw()) for n, draw in GLYPHS.values()}}
    font = FontBuilder(size)
    font.setupGlyphOrder(names)
    font.setupCharacterMap({code: name for code, (name, _) in GLYPHS.items()})
    font.setupGlyf(glyphs)
    font.setupHorizontalMetrics({n: (size, getattr(glyphs[n], "xMin", 0)) for n in names})
    font.setupHorizontalHeader(ascent=size, descent=0)
    font.setupOS2(sTypoAscender=size, sTypoDescender=0, sTypoLineGap=0, usWinAscent=size, usWinDescent=0)
    font.setupNameTable({"familyName": "SubjectIcons", "styleName": "Regular"})
    font.setupPost()
    font.font["head"].created = font.font["head"].modified = 0
    font.font.recalcTimestamp = False
    font.save(OUT)


main()
