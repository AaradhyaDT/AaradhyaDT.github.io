#!/usr/bin/env python3
"""
generate_repo_logos.py — repository logo generator.
Writes one <repo>.svg per logo and a preview sheet.html.
This file is public: do not add the names of private repositories.

Run: python scripts/generate_repo_logos.py <output folder>
"""

import pathlib
import sys
import xml.etree.ElementTree as ET

BG, EDGE, W, G, T, D = "#0f0e0c", "#2e2a25", "#eeeae2", "#d4a85a", "#6dbfaa", "#6b6358"


def p(d, c=W, w=6, fill="none"):
    return f'<path d="{d}" fill="{fill}" stroke="{c}" stroke-width="{w}"/>'


def f(d, c=W):
    return f'<path d="{d}" fill="{c}"/>'


def dot(x, y, r, c=W):
    return f'<circle cx="{x}" cy="{y}" r="{r}" fill="{c}"/>'


def ring(x, y, r, c=W, w=6, fill="none"):
    return f'<circle cx="{x}" cy="{y}" r="{r}" fill="{fill}" stroke="{c}" stroke-width="{w}"/>'


def box(x, y, w, h, rx=5, c=W, sw=6, fill="none"):
    return f'<rect x="{x}" y="{y}" width="{w}" height="{h}" rx="{rx}" fill="{fill}" stroke="{c}" stroke-width="{sw}"/>'


def block(x, y, w, h, rx=3, c=W):
    return f'<rect x="{x}" y="{y}" width="{w}" height="{h}" rx="{rx}" fill="{c}"/>'


# The connector every CAD and engineering bridge shares.
PORT = p("M2 50H15", G, 7) + dot(18, 50, 6.5, G)
FOLDER = p("M16 73V29a6 6 0 0 1 6-6H40L48 32H78a6 6 0 0 1 6 6V73a6 6 0 0 1-6 6H22a6 6 0 0 1-6-6Z")

GROUPS = {
    "CAD and engineering bridges": {
        "autodesk-mcp": ("One connector fanning out to many",
            p("M2 50H40", G, 7) + p("M40 50L62 21M40 50L80 38M40 50L80 62M40 50L62 79", W, 5)
            + dot(40, 50, 9, G) + dot(62, 21, 7.5) + dot(80, 38, 7.5, T) + dot(80, 62, 7.5) + dot(62, 79, 7.5)),
        "autocad-mcp": ("Crosshair on a dimensioned corner",
            PORT + p("M36 24V76H86M30 24H42M86 70V82") + p("M62 24V37M62 53V66M41 45H54M70 45H83", T, 5) + box(54, 37, 16, 16, 1, T, 5)),
        "revit-mcp": ("Stacked floors cut in section",
            PORT + p("M34 32L84 20M40 31V78M78 22V78M40 54H78M32 79H86") + p("M46 74H53V67H60V60H67", T, 5)),
        "3dsmax-mcp": ("Cube under modifier layers",
            PORT + p("M36 52L58 41L80 52V71L58 82L36 71ZM36 52L58 63L80 52M58 63V82", W, 5)
            + p("M36 39L58 28L80 39", T) + p("M36 26L58 15L80 26", T)),
        "maya-mcp": ("Mesh with one vertex pulled up",
            PORT + p("M35 40H57L82 22L78 54L78 80H35ZM35 60H57L78 54M57 40V80", W, 5) + dot(82, 22, 8.5, T)),
        "fusion360-mcp": ("Flat sketch extruded to a solid",
            PORT + p("M59 59L84 71.5L71.5 77.5L59 71.5L46.5 77.5L34 71.5Z", T, 5)
            + f("M34 30L46.5 36V59L34 53ZM59 30L71.5 36V59L59 53Z", D) + f("M46.5 36L59 30V53L46.5 59ZM71.5 36L84 30V53L71.5 59Z", "#a39a8b")
            + f("M59 17.5L84 30L71.5 36L59 30L46.5 36L34 30Z")),
        "sketchup-mcp": ("House block with one face pushed out",
            PORT + p("M33 46L47.5 28L62 46V79H33Z") + block(67, 48, 7, 34, 2, T) + p("M78 65H89M83 59L89 65L83 71", T, 4.5)),
        "rhino-mcp": ("Curve with its control points",
            PORT + p("M34 76L42 26L76 26L84 76", D, 4) + p("M34 76C42 26 76 26 84 76", T, 8)
            + block(28, 70, 12, 12, 2) + block(36, 20, 12, 12, 2) + block(70, 20, 12, 12, 2) + block(78, 70, 12, 12, 2)),
        "etabs-mcp": ("Swaying multi-storey frame",
            PORT + p("M42 80C42 60 48 40 55 20M70 80C70 60 76 40 83 20M43.5 61H71.5M48 41H76M55 20H83") + p("M56 80C56 60 62 40 69 20", W, 5) + p("M34 81H78", T)
            + p("M30 22H42M36 16L42 22L36 28", T, 4.5)),
        "sap2000-mcp": ("Truss bridge",
            PORT + p("M31 62L40.5 36L49.5 62L59 36L68.5 62L77.5 36L87 62M40.5 36H77.5M31 62H87", W, 5)
            + f("M33 67L41 80H25ZM85 67L93 80H77Z", T)),
        "staad-mcp": ("Portal frame under a load arrow",
            PORT + p("M39 78V46H79V78", W, 8) + p("M31 80H47M71 80H87") + p("M59 15V34M50 26L59 35L68 26", T)),
        "epanet-mcp": ("Pipe network with a water drop",
            PORT + f("M59 14C59 14 45 31 45 40a14 14 0 0 0 28 0C73 31 59 14 59 14Z", T)
            + p("M36 74H82M59 58V74") + dot(36, 74, 8) + dot(59, 74, 8) + dot(82, 74, 8)),
        "qgis-mcp": ("Contour lines",
            PORT + p("M32 60C28 44 40 38 46 28S66 14 77 24S90 48 84 62S66 74 56 81S36 76 32 60Z", W, 5)
            + p("M46 60C42 50 52 46 56 38S70 30 74 38S74 54 67 58S50 70 46 60Z", W, 5) + dot(63, 48, 5.5, T)),
    },
    "Other MCP servers": {
        "bambu-studio-mcp": ("Nozzle over printed layers",
            f("M36 14H64V31L55 43H45L36 31Z") + p("M22 82H78M22 69H78", W, 8) + p("M22 56H50", T, 8)),
        "google-classroom-mcp": ("Board with a due-date tick",
            box(14, 20, 72, 48, 6) + p("M34 84L40 69M66 84L60 69") + p("M35 45L46 55L66 33", T, 7) + ring(84, 21, 9, BG, 5, G)),
        "localsend-mcp": ("Two devices swapping a file",
            box(15, 38, 26, 46, 6) + box(59, 16, 26, 46, 6) + p("M28 27C28 20 33 18 48 18M41 11L48 18L41 25", T, 5.5)
            + p("M72 73C72 80 67 82 52 82M59 75L52 82L59 89", G, 5.5)),
        "typora-mcp": ("Page with a # and caret",
            p("M22 14H60L78 32V86H22Z") + p("M39 40L36 70M53 40L50 70M32 49H57M31 61H56", W, 4.5) + p("M66 41V70", T)),
    },
    "Tools and apps": {
        "Claude-Desktop": ("Three stacked windows, one lit",
            box(14, 16, 46, 36, 5, D) + box(26, 30, 46, 36, 5, W, 6, BG) + box(38, 44, 48, 40, 5, T, 6, BG) + p("M38 57H86", T, 5)),
        "windows-pilot": ("Window with a target",
            box(14, 18, 72, 64, 8) + p("M14 34H86", W, 5) + ring(50, 58, 11, T, 5) + p("M50 41V50M50 66V75M33 58H42M58 58H67", T, 5) + dot(50, 58, 3, T)),
        "github-pilot": ("Branch graph as a compass",
            ring(50, 54, 33, W, 5.5) + p("M50 8L61 26H39Z", BG, 7, BG) + f("M50 8L60 25H40Z", G)
            + p("M42 70V42M42 61C42 53 60 58 60 47", W) + dot(42, 40, 6.5) + dot(42, 71, 6.5) + dot(60, 45, 7, T)),
        "Win-Vault": ("Folder with a keyhole",
            FOLDER + dot(50, 51, 8, G) + f("M47 54H53L57 70H43Z", G)),
        "omnivault": ("Three storage tiers",
            block(35, 17, 30, 18, 5, T) + block(25, 41, 50, 18, 5) + block(14, 65, 72, 18, 5, G)
            + dot(57, 26, 3, BG) + dot(67, 50, 3, BG) + dot(78, 74, 3, BG)),
        "md2pdf-desktop": ("# turning into a page",
            p("M27 15L23 45M41 15L37 45M16 24H46M14 36H44", W, 5.5) + p("M52 36H72L86 50V86H52Z", T) + p("M62 62H76M62 73H76", T, 5)
            + p("M28 56V72H40M34 65L41 72L34 79", G, 5)),
        "yt-dlp-live": ("Record dot, waves and down arrow",
            dot(50, 32, 9, G) + p("M34 18A21 21 0 0 0 34 46M66 18A21 21 0 0 1 66 46M22 10A34 34 0 0 0 22 54M78 10A34 34 0 0 1 78 54", W, 5.5)
            + p("M50 52V84M37 72L50 85L63 72", T, 7)),
        "SysOptimizer": ("Three load bars, trimmed",
            "".join(block(x, 18, 16, 22, 4, D) for x in (18, 42, 66)) + block(18, 50, 16, 32, 4, T) + block(42, 50, 16, 32, 4) + block(66, 50, 16, 32, 4)
            + p("M12 45H88", G, 5)),
        "Nexus": ("One prompt splitting, then rejoining",
            p("M18 50C36 50 32 24 50 24S64 50 82 50M18 50H82M18 50C36 50 32 76 50 76S64 50 82 50", W, 5)
            + dot(50, 24, 7) + dot(50, 50, 7) + dot(50, 76, 7) + dot(18, 50, 9, G) + dot(82, 50, 9, T)),
    },
    "AI, academic and templates": {
        "nepali-ocr-ai": ("Devanagari अ in scan brackets",
            p("M14 28V20a6 6 0 0 1 6-6H28M72 14H80a6 6 0 0 1 6 6V28M86 72V80a6 6 0 0 1-6 6H72M28 86H20a6 6 0 0 1-6-6V72", T, 5.5)
            + p("M28 31H74M66 31V73M33 43C38 36 49 37 49 45C49 51 44 53 39 53C48 53 52 57 52 63C52 73 37 75 31 66M48 54H66")),
        "gesture-ai-system": ("Hand with landmark points",
            p("M50 82L32 68L18 50M50 82L37 48L32 22M37 48L49 45L61 48L71 55L50 82M49 45V15M61 48L66 20M71 55L82 34", W, 4.5)
            + dot(50, 82, 7, G) + dot(18, 50, 6, T) + dot(32, 21, 6, T) + dot(49, 15, 6, T) + dot(66, 20, 6, T) + dot(82, 33, 6, T)),
        "stability-ai-system": ("Tilt line inside a safe band",
            p("M50 80L22 32M50 80L78 32", D, 5) + p("M23 26A60 60 0 0 1 77 26", T, 8) + p("M50 80L59 36", W, 8) + dot(50, 80, 9, G)),
        "crypto_arithmetic_solver": ("Letter tile becoming a digit",
            box(14, 14, 42, 42, 7) + p("M26 46L35 24L44 46M29.5 38H40.5", W, 5) + box(45, 45, 42, 42, 7, BG, 6, T) + p("M57 56H74L63 77", BG)),
        "Competitive-Programming": ("Steps climbing inside braces",
            p("M27 16C17 16 21 32 21 40S17 50 12 50C17 50 21 52 21 60S17 84 27 84M73 16C83 16 79 32 79 40S83 50 88 50C83 50 79 52 79 60S83 84 73 84")
            + p("M33 68H44V56H55V44H66V33", T, 7)),
        "latex-beamer-presentation-template": ("Widescreen slide",
            p("M26 20H82a6 6 0 0 1 6 6V60", D, 5) + box(12, 32, 66, 46, 5) + p("M24 46H50", G) + p("M24 58H40M24 67H40", W, 4.5) + p("M50 67L58 58L66 62", T, 5)),
        "latex-engineering-report-template": ("Bound report page",
            box(26, 14, 54, 72, 5) + p("M18 28H34M18 50H34M18 72H34", T, 6) + p("M46 32H68", G, 7) + p("M46 48H68M46 59H68M46 70H60", W, 4.5)),
    },
}


def svg(name, body):
    return (f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 100 100" role="img" aria-label="{name}"><title>{name}</title>'
            f'<rect x="1" y="1" width="98" height="98" rx="21" fill="{BG}" stroke="{EDGE}" stroke-width="2"/>'
            f'<g stroke-linecap="round" stroke-linejoin="round">{body}</g></svg>')


CSS = """body{margin:0;padding:32px;background:#171512;color:#eeeae2;font:15px/1.4 system-ui,sans-serif}
h1{font-size:24px;margin:0 0 4px}h2{font-size:17px;margin:36px 0 14px;color:#d4a85a}p{margin:0;color:#b5ad9f}
.grid{display:grid;grid-template-columns:repeat(auto-fill,minmax(190px,1fr));gap:22px 18px}
figure{margin:0}.big svg{width:128px;height:128px;display:block}.row{display:flex;gap:10px;align-items:flex-end}
.small{display:flex;flex-direction:column;gap:6px}.small span{padding:6px;border-radius:6px;line-height:0}.small svg{width:28px;height:28px}
.light{background:#f6f3ec}.dark{background:#0d1117}figcaption{margin-top:8px;overflow-wrap:anywhere}figcaption b{display:block;font-size:14px}
figcaption i{font-style:normal;font-size:13px;color:#b5ad9f}"""


def main(out):
    out.mkdir(parents=True, exist_ok=True)
    html, n = [], 0
    for group, logos in GROUPS.items():
        html.append(f'<section><h2>{group} ({len(logos)})</h2><div class="grid">')
        for name, (idea, body) in logos.items():
            s = svg(name, body)
            ET.fromstring(s)
            (out / f"{name}.svg").write_text(s + "\n", encoding="utf-8", newline="\n")
            html.append(f'<figure><div class="row"><div class="big">{s}</div><div class="small"><span class="dark">{s}</span>'
                        f'<span class="light">{s}</span></div></div><figcaption><b>{name}</b><i>{idea}</i></figcaption></figure>')
            n += 1
        html.append("</div></section>")
    (out / "sheet.html").write_text(
        f'<!DOCTYPE html><html lang="en"><meta charset="utf-8"><meta name="viewport" content="width=device-width"><title>Repo logos: preview</title>'
        f'<style>{CSS}</style><h1>Repo logos: preview</h1><p>{n} marks, each at 128px and at 28px on dark and light.</p>{"".join(html)}</html>',
        encoding="utf-8")
    print(n, "logos")


if __name__ == "__main__":
    if len(sys.argv) != 2:
        sys.exit("Usage: python scripts/generate_repo_logos.py <output folder>")
    main(pathlib.Path(sys.argv[1]))
