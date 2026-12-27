"""The Guide as a book, for its boards: the text of Core/UI/Screens/Guide.lua, broken into pages.

The game measures its text; here a line's length is estimated, so a page's last lines may differ by one or two.
"""

import math
import os
import re

GUIDE = os.path.join(os.path.dirname(__file__), "..", "Core", "UI", "Screens", "Guide.lua")


def sections():
    """[(title, [point, ...]), ...] as Guide.SECTIONS has them."""
    with open(GUIDE, encoding="utf-8") as f:
        src = f.read()
    src = src[src.index("Guide.SECTIONS = {") : src.index("\nlocal PER_LINE")]
    parts = re.findall(r'"((?:[^"\\]|\\.)*)"|(\.\.)|([{},])', re.sub(r"^\s*--.*$", "", src, flags=re.M))
    out, depth, join = [], 0, False
    for text, dots, mark in parts:
        if dots:
            join = True
        elif mark:
            depth += {"{": 1, "}": -1}.get(mark, 0)
            join = False
        else:
            text = text.replace('\\"', '"')
            if depth == 2:
                out.append((text, []))
            elif join:
                out[-1][1][-1] += text
            else:
                out[-1][1].append(text)
            join = False
    return out


def pages(per_line, line, height):
    """The pages after the contents, each a list of ("h", title) and ("p", text); and {title: page number}."""
    out, at, used = [[]], {}, 0
    tall = lambda text: line * math.ceil(len(text) * 1.03 / (per_line - (3 if text[:2] == "- " else 0))) + 6
    for title, points in sections():
        need = 30 + tall(points[0])
        if used and used + need > height:
            out.append([])
            used = 0
        out[-1].append(("h", title))
        at[title] = len(out) + 1
        used += 30
        for p in points:
            if used + tall(p) > height:
                out.append([])
                used = 0
            out[-1].append(("p", p))
            used += tall(p)
    return out, at


def spread(first, look, button):
    """Two facing pages, page `first` (odd) on the left. look: the sizes and colours; button(label): its HTML."""
    text, at = pages(look["per_line"], look["line"], look["height"])
    total = len(text) + 1

    def contents():
        rows = "".join(
            f'<div style="display: flex; justify-content: space-between; line-height: {look["contents"]}px">'
            f'<a href="#" style="color: {look["link"]}; text-decoration: none">{title}</a>'
            f'<span style="color: {look["dim"]}">{at[title]}</span></div>'
            for title, _ in sections()
        )
        return (
            f'<div style="font-size: {look["title"]}px; line-height: {look["title"] + 4}px; color: {look["heading"]}; '
            f'{look["rule"]}margin-bottom: 8px">What LOLA does</div>{rows}'
        )

    def written(n):
        out = []
        for i, (kind, t) in enumerate(text[n - 2]):
            if kind == "h":
                out.append(
                    f'<div style="font-size: {look["heading_size"]}px; line-height: 18px; color: {look["heading"]}; '
                    f'margin: {0 if i == 0 else 6}px 0 6px">{t}</div>'
                )
            else:
                sub = t[:2] == "- "
                out.append(
                    f'<div style="display: flex; gap: 10px; line-height: {look["line"]}px; margin-bottom: 6px; '
                    f'padding-left: {14 if sub else 0}px; color: {look["text"]}">'
                    f'<span style="width: 4px; height: 4px; flex: none; margin-top: {look["line"] // 2 - 2}px; '
                    f'background: {look["dim"] if sub else look["heading"]}"></span><span>{t[2:] if sub else t}</span></div>'
                )
        return "".join(out)

    def page(n, left):
        number = f'<span style="color: {look["number"]}">{n if left else f"{n} of {total}"}</span>'
        back = button("‹ Previous") + button("Contents") if first > 1 else ""
        turn = button("Next ›") if first + 1 < total else ""
        ends = (back, "") if left else ("", turn)
        return (
            '<div style="flex: 1; min-width: 0; display: flex; flex-direction: column">'
            '<div data-page style="flex: 1; min-height: 0; overflow: hidden">'
            + (contents() if n == 1 else written(n) if n <= total else "")
            + '</div><div style="height: 24px; margin-top: 6px; flex: none; display: grid; '
            'grid-template-columns: 1fr auto 1fr; align-items: center">'
            f'<span style="display: flex; gap: 6px">{ends[0]}</span>{number if n <= total else "<span></span>"}'
            f'<span style="display: flex; justify-content: flex-end">{ends[1]}</span></div></div>'
        )

    return page(first, True) + page(first + 1, False)


def page_of(title, look):
    """The left page of the spread a chapter starts on."""
    n = pages(look["per_line"], look["line"], look["height"])[1][title]
    return n - 1 if n % 2 == 0 else n
