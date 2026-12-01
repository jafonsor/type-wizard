#!/usr/bin/env python3
"""PROTOTYPE: embeds a sample of the game's word list into template.html -> index.html."""
import json, pathlib, random

here = pathlib.Path(__file__).resolve().parent
words = (here.parents[3] / "frontend/words/words.txt").read_text().split()
long_words = """adventure beautiful breakfast butterfly chemistry classroom community dangerous
different education establish everybody excellent fantastic following furniture geography
important invisible knowledge landscape lightning mountains newspaper operation orchestra
passenger pineapple president professor raspberry searching signature something telephone
therefore treatment umbrella1 underline vegetable wonderful yesterday accomplish adjustment
appreciate atmosphere background basketball boundaries calculator collection commitment
confidence connection discipline electronic everything experience friendship generation
helicopter impression incredible instrument journalist lighthouse management microscope
motorcycle particular photograph playground population protection restaurant strawberry
successful technology television themselves throughout tournament understand watermelon""".split()

random.seed(10)
by_len = {n: [w for w in words if len(w) == n] for n in range(3, 9)}
by_len = {n: random.sample(ws, min(400, len(ws))) for n, ws in by_len.items()}
for n in (9, 10):
    by_len[n] = [w for w in long_words if len(w) == n and w.isalpha()]

for source, out in (("template.html", "index.html"), ("template-bar.html", "bar.html")):
    html = (here / source).read_text().replace("__WORDS__", json.dumps(by_len, separators=(",", ":")))
    (here / out).write_text(html)
print({n: len(ws) for n, ws in by_len.items()})
