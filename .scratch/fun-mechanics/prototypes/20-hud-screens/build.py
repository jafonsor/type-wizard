#!/usr/bin/env python3
"""PROTOTYPE: embeds the pixel font and a sample of the word list into template.html -> index.html.

The font is Spleen 8x16, taken from the "Space theme" prototype
(licence: ../17-space-theme/spleen-LICENSE).
"""
import json, pathlib, random

here = pathlib.Path(__file__).resolve().parent

line = next(l for l in (here / "../17-space-theme/index.html").read_text().splitlines()
            if l.startswith("const SPLEEN"))
font = json.loads(line.split("=", 1)[1].strip().rstrip(";"))["small"]["g"]

words = (here.parents[3] / "frontend/words/words.txt").read_text().split()
random.seed(20)
by_len = {n: [w for w in words if len(w) == n and w.isalpha()] for n in range(3, 9)}
by_len = {n: random.sample(ws, min(300, len(ws))) for n, ws in by_len.items()}

html = (here / "template.html").read_text()
html = html.replace("__FONT__", json.dumps(font, separators=(",", ":")))
html = html.replace("__WORDS__", json.dumps(by_len, separators=(",", ":")))
(here / "index.html").write_text(html)
print({n: len(ws) for n, ws in by_len.items()})
