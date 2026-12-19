#!/usr/bin/env python3
"""Writes BibleDailyWidget/votd.json: the verse-of-the-day texts the widget shows, keyed "book:chapter:verse".
The list must match VerseOfDay.references in BibleDaily/Domain/Domain.swift."""
import json, re, sqlite3
src = open("BibleDaily/Domain/Domain.swift", encoding="utf-8").read()
block = src[src.index("static let references: [String] = [") + len("static let references: [String] = ["):]
block = block[:block.index("]")]
refs = re.findall(r'"([^"]+)"', block)
books = re.findall(r'Book\(number: (\d+), code: "\w+", name: "([^"]+)"', open("BibleDaily/Data/Books.swift", encoding="utf-8").read())
by_name = {name: int(n) for n, name in books}
by_name["Psalm"] = by_name["Psalms"]
db = sqlite3.connect("BibleDaily/Resources/bible.sqlite")
out = {}
for r in refs:
    m = re.match(r"(.+) (\d+):(\d+)$", r)
    b, c, v = by_name[m.group(1)], int(m.group(2)), int(m.group(3))
    (text,) = db.execute("SELECT text FROM verses WHERE translation='WEB' AND book=? AND chapter=? AND verse=?", (b, c, v)).fetchone()
    out[f"{b}:{c}:{v}"] = text
json.dump(out, open("BibleDailyWidget/votd.json", "w", encoding="utf-8"), ensure_ascii=False, indent=0, sort_keys=True)
print(len(refs), "references,", len(out), "verses")
