"""Verify a reading note's quotes and numbers against PDF text extracts.

usage: python3 -I verify_note.py NOTE.md RAW.txt LAYOUT.txt

Quotes: lines in section (a) of the form  - PDF p.N ...: "quote"  (one or more quotes per line).
  Each quote is split on '...' / '…' and each fragment (>= 12 normalized chars) must occur in
  PDF page N (normalized: lowercase, alphanumerics only), checked in raw and layout text.
  If not on page N, pages N-1..N+1 are tried and reported as PAGE-OFF.
Numbers: rows of the section (b) markdown table. Columns expected:
  Value | Units | Year | Printed page | PDF page | Stated/derived
  Rows whose last column starts with 'stated' are checked: every numeric token in the Value
  cell must occur in the PDF page's text (raw or layout; with or without thousands commas).
Prints a report; exit code 0 always.
"""
import re
import sys
import unicodedata


def pages(path):
    txt = open(path, encoding="utf-8", errors="replace").read()
    if txt.startswith("# source:"):
        txt = txt.split("\n", 1)[1]
    return txt.split("\f")


def norm(s):
    s = unicodedata.normalize("NFKC", s)
    s = s.lower()
    return re.sub(r"[^0-9a-z]", "", s)


def numnorm(s):
    s = unicodedata.normalize("NFKC", s)
    return re.sub(r"\s+", " ", s)


def section(md, letter):
    m = re.search(r"^## \(" + letter + r"\).*?$(.*?)(?=^## \(|\Z)", md, re.S | re.M)
    return m.group(1) if m else ""


def main(note, raw, lay):
    md = open(note, encoding="utf-8").read()
    R, L = pages(raw), pages(lay)
    nR, nL = [norm(p) for p in R], [norm(p) for p in L]
    sR, sL = [numnorm(p) for p in R], [numnorm(p) for p in L]
    npg = max(len(R), len(L))

    def on_page(frag, i):
        return (i < len(nR) and frag in nR[i]) or (i < len(nL) and frag in nL[i])

    qa = section(md, "a")
    nq = bad = off = 0
    for line in qa.splitlines():
        m = re.search(r"PDF p\.?\s*(\d+)", line)
        if not m:
            continue
        pg = int(m.group(1)) - 1
        for q in re.findall(r"[\"“]([^\"”]{8,})[\"”]", line):
            nq += 1
            frags = [norm(f) for f in re.split(r"\.\.\.|…|\[[^\]]*\]", q)]
            frags = [f for f in frags if len(f) >= 12]
            miss = [f for f in frags if not on_page(f, pg)]
            if not miss:
                continue
            near = [f for f in miss if any(on_page(f, j) for j in (pg - 1, pg + 1) if 0 <= j < npg)]
            if len(near) == len(miss):
                off += 1
                print(f"PAGE-OFF quote (cited PDF p{pg+1}, found on adjacent page): {q[:90]}")
            else:
                bad += 1
                print(f"QUOTE NOT FOUND on PDF p{pg+1}: {q[:120]}")
    print(f"quotes checked: {nq}; not found: {bad}; page-off: {off}")

    tb = section(md, "b")
    nr = nbad = 0
    for line in tb.splitlines():
        if not line.startswith("|") or re.match(r"^\|\s*-", line) or "Value" in line[:12]:
            continue
        cells = [c.strip() for c in line.strip().strip("|").split("|")]
        if len(cells) < 6:
            print(f"ROW FORMAT (needs 6 cols): {line[:100]}")
            continue
        if not cells[-1].lower().startswith("stated"):
            continue
        pm = re.findall(r"\d+", cells[4])
        if not pm:
            print(f"NO PDF PAGE: {line[:100]}")
            continue
        pgs = [int(x) - 1 for x in pm]
        nr += 1
        toks = re.findall(r"\d[\d,]*(?:\.\d+)?", cells[0])
        missing = []
        for t in toks:
            forms = {t, t.replace(",", "")}
            ok = False
            for i in pgs:
                for src in (sR, sL):
                    if i < len(src) and any(re.search(r"(?<![\d.])" + re.escape(f) + r"(?![\d])", src[i]) for f in forms):
                        ok = True
            if not ok:
                missing.append(t)
        if missing:
            nbad += 1
            print(f"NUMBER NOT ON PDF p{','.join(str(i+1) for i in pgs)}: {missing} | {cells[0][:100]}")
    print(f"stated number rows checked: {nr}; rows with missing tokens: {nbad}")


if __name__ == "__main__":
    main(*sys.argv[1:4])
