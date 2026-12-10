#!/usr/bin/env python3
"""Build the reading site: reader/site/index.html and one page per sample.

   python3 reader/build.py            # adapt (if needed), transform, write reader/site
   python3 reader/build.py --adapt    # re-run the adapters first
   python3 -m http.server -d reader/site 8000
"""
import html, json, shutil, sys
from pathlib import Path
from lxml import etree
from saxonche import PySaxonProcessor

HERE = Path(__file__).resolve().parent
ROOT = HERE.parent
sys.path.insert(0, str(ROOT / "scripts"))
import adapt

TEI = "{http://www.tei-c.org/ns/1.0}"
LANGS = {"grc": ("Greek", "greek"), "lat": ("Latin", "latin"), "fro": ("Old French", "oldfr"), "spa": ("Spanish", "other")}
GENRES = {"drama": "Drama", "poem": "Poetry", "prose": "Prose", "manuscript": "Manuscript", "fragments": "Fragments"}
CHIPS = [("note", "notes"), ("speaker", "speakers"), ("corr", "corrections"), ("expan", "abbreviations"), ("supplied", "supplied"),
         ("gap", "gaps"), ("add", "additions"), ("del", "deletions"), ("stage", "stage directions"), ("reg", "regularised")]

HEAD = """<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="UTF-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>{title} — Biblissima Textes · reading samples</title>
<link rel="preconnect" href="https://fonts.googleapis.com">
<link href="https://fonts.googleapis.com/css2?family=IBM+Plex+Sans:wght@400;500;600&family=Source+Serif+4:wght@600&family=EB+Garamond:ital,wght@0,400;0,500;0,600;1,400&family=GFS+Didot&family=Noto+Naskh+Arabic&family=Noto+Serif+Hebrew&display=swap" rel="stylesheet">
<link rel="stylesheet" href="assets/tokens.css">
<link rel="stylesheet" href="assets/base.css">
<link rel="stylesheet" href="assets/reader.css">
</head>
<body>
<header class="bt-header">
  <a class="bt-skip" href="#main">Skip to content</a>
  <div class="bt-container tx-container bt-header__in">
    <a class="bt-logo" href="index.html" aria-label="Biblissima Textes"><img class="bt-logo__img" src="assets/img/biblissima-sans-baseline-sombre.png" alt="" width="162" height="30"><span class="bt-logo__sub">Textes</span></a>
    <nav class="bt-nav" aria-label="Main"><a href="index.html"{cur}>Reading samples</a></nav>
    <button type="button" class="bt-themebtn tx-themebtn" aria-label="Toggle dark mode" title="Light / dark">&#9680;</button>
  </div>
</header>
"""
FOOT = """<footer class="bt-footer"><div class="bt-container tx-container bt-footer__in">
<span>Proof of concept · built from texts adapted to the Biblissima profile (schema + XSL in this repository)</span>
<span>Design: poc-front (tokens.css, base.css)</span></div></footer>
<script src="assets/reader.js"></script>
</body></html>
"""

LEGEND = """<section><details open><summary>Conventions</summary><dl class="tx-legend" style="margin-block-start:8px">
<dt><span class="tx-a tx-a--supplied" data-reason="lost">abc</span></dt><dd>lost text, supplied by the editor</dd>
<dt><span class="tx-a tx-a--supplied" data-reason="omitted">abc</span></dt><dd>omitted by the source, supplied</dd>
<dt><span class="tx-a tx-a--surplus">abc</span></dt><dd>surplus in the source</dd>
<dt><span class="tx-a tx-a--del">abc</span></dt><dd>deleted in the source</dd>
<dt><span class="tx-a tx-a--add" data-place="above">abc</span></dt><dd>added above the line</dd>
<dt><span class="tx-a tx-a--add">abc</span></dt><dd>added by the scribe (same line)</dd>
<dt><span class="tx-a tx-a--unclear">a\u0323b\u0323c\u0323</span></dt><dd>unclear letters</dd>
<dt><span class="tx-a tx-a--gap">[.3]</span> <span class="tx-a tx-a--gap">[---]</span></dt><dd>lost characters: counted, or unknown</dd>
<dt><span class="tx-a tx-a--gap">...</span></dt><dd>illegible characters</dd>
<dt><span class="tx-a tx-a--expan">abc</span></dt><dd>expanded abbreviation</dd>
<dt><span class="tx-a tx-a--corr">abc</span></dt><dd>corrected by the editor</dd>
<dt><span class="tx-a tx-a--reg">abc</span></dt><dd>spelling regularised</dd>
<dt><span class="tx-nref">1</span></dt><dd>note in the margin (editorial, or about a person or place)</dd>
<dt class="tx-legend__app"><span class="tx-nref tx-nref--app">a</span></dt><dd class="tx-legend__app">variant readings of the manuscripts (critical apparatus), with the sigla</dd>
<dt class="tx-legend__app"><span class="tx-lemma">abc</span></dt><dd class="tx-legend__app">the reading of the edition the variants are about</dd>
<dt><span class="tx-pb">p. 12</span></dt><dd>page or column of the source</dd>
</dl></details></section>"""

def meta(path):
    t = tree = etree.parse(str(path))
    ns = {"t": TEI[1:-1]}
    first = lambda xp: next((" ".join(x.itertext()).split() for x in t.xpath(xp, namespaces=ns)), [])
    return {"title": " ".join(first("//t:titleStmt/t:title")), "author": " ".join(first("//t:titleStmt/t:author")),
            "editor": " ".join(first("//t:titleStmt/t:editor")),
            "n": {k: len(t.xpath("//t:text//t:%s" % k, namespaces=ns)) for k in
                  ("note", "corr", "reg", "expan", "abbr", "supplied", "gap", "add", "del", "stage", "sp", "l", "lb")},
            "speakers": len({" ".join(s.itertext()).strip() for s in t.xpath("//t:text//t:speaker", namespaces=ns)})}

def lang_tag(code):
    name, cls = LANGS.get(code, (code, "other"))
    return '<span class="bt-tag bt-lang-%s">%s</span>' % (cls, html.escape(name))

def chips(m):
    out = []
    for k, label in CHIPS:
        n = m["speakers"] if k == "speaker" else m["n"].get("expan", 0) + m["n"].get("abbr", 0) if k == "expan" else m["n"].get(k, 0)
        if n: out.append('<span class="tx-chip tx-chip--%s">%s %s</span>' % (k, format(n, ","), label))
    return "".join(out)

def main():
    samples = json.load(open(HERE / "samples.json"))
    site = HERE / "site"
    shutil.rmtree(site, ignore_errors=True)
    (site / "assets").mkdir(parents=True); (site / "xml").mkdir()
    for f in ("tokens.css", "base.css", "reader.css", "reader.js"):
        shutil.copy(HERE / "assets" / f, site / "assets" / f)
    shutil.copytree(HERE / "assets/img", site / "assets/img")
    redo = "--adapt" in sys.argv
    cards = []
    with PySaxonProcessor(license=False) as proc:
        xslt = proc.new_xslt30_processor()
        exe = xslt.compile_stylesheet(stylesheet_file=str(HERE / "xsl/reader.xsl"))
        for s in samples:
            adapted = HERE / "samples" / (s["id"] + ".xml")
            if redo or not adapted.exists():
                adapt.adapt(s["corpus"], ROOT / s["src"], adapted, proc)
            shutil.copy(adapted, site / "xml" / adapted.name)
            m = meta(adapted)
            exe.set_parameter("genre", proc.make_string_value(s["genre"]))
            body = exe.transform_to_string(source_file=str(adapted))
            page = HEAD.format(title=html.escape(m["title"] or s["id"]), cur="") + """
<main id="main" class="tx-container">
  <div class="bt-titlebar">
    <div>
      <h1 class="tx-title" lang="{lang}">{title}</h1>
      <p class="bt-row bt-muted" style="margin-block-start:6px"><span>{author}</span>{lt}<span class="bt-tag">{genre}</span></p>
      <p class="tx-focus">{focus}</p>
    </div>
    <div class="bt-row"><a class="bt-btn bt-btn--ghost bt-btn--sm" href="xml/{id}.xml">Adapted TEI</a><a class="bt-btn bt-btn--ghost bt-btn--sm" href="index.html">All samples</a></div>
  </div>
  <div class="tx-reader" id="reader">
    <aside class="tx-side" aria-label="Text information"></aside>
    <div class="tx-toolbar" role="toolbar" aria-label="Reading tools">
      <button type="button" class="bt-btn bt-btn--ghost bt-btn--sm" data-act="smaller" aria-label="Smaller text">A−</button>
      <button type="button" class="bt-btn bt-btn--ghost bt-btn--sm" data-act="larger" aria-label="Larger text">A+</button>
      <span class="bt-toolbar__sep" style="width:1px;align-self:stretch;background:var(--bt-border)"></span>
      <button type="button" class="bt-btn bt-btn--ghost bt-btn--sm" data-act="lineno" aria-pressed="false">All line numbers</button>
      <button type="button" class="bt-btn bt-btn--ghost bt-btn--sm" id="tx-app-btn" aria-pressed="false" hidden>Variants in the margin</button>
      <span class="bt-muted bt-small" style="margin-inline-start:auto">Point at or click a marked word to see what was done to it · legend (left): ‹ › jump to the previous or next one.</span>
    </div>
    @@DOC@@
  </div>
</main>
""".format(id=s["id"], lang=s["lang"], title=html.escape(m["title"] or s["id"]),
           author=html.escape(m["author"] or "Anonymous"), lt=lang_tag(s["lang"]),
           genre=GENRES.get(s["genre"], s["genre"]), focus=html.escape(s["focus"]))
            # the XSL gives meta / feat / toc / text / rail; the sidebar takes the first three
            doc = etree.fromstring(body.encode("utf-8"), etree.HTMLParser(encoding="utf-8")).find(".//div[@class='tx-doc']")
            parts = {c.get("class").split()[0]: c for c in doc}
            def ser(e): return etree.tostring(e, encoding="unicode", method="html")
            toc = parts["tx-toc"]
            toc_sec = '' if toc.get("hidden") is not None else '<section><h2>Contents</h2>%s</section>' % ser(toc)
            side = ('<section><h2>Find in the text</h2>%s</section>%s<section><h2>About this edition</h2>%s</section>'
                    % (ser(parts["tx-feat"]), toc_sec, ser(parts["tx-meta"])))
            side = side.replace('</section><section><h2>Contents</h2>', '</section>' + LEGEND + '<section><h2>Contents</h2>', 1) if toc_sec else side.replace('</section><section><h2>About this edition</h2>', '</section>' + LEGEND + '<section><h2>About this edition</h2>', 1)
            page = page.replace('<aside class="tx-side" aria-label="Text information"></aside>', '<aside class="tx-side" aria-label="Text information">%s</aside>' % side)
            inner = '<div class="tx-doc">%s%s</div>' % (ser(parts["tx-text"]), ser(parts["tx-rail"]))
            # tx-doc must not break the grid: its children sit directly in .tx-reader
            page = page.replace("@@DOC@@", inner.replace('<div class="tx-doc">', '<div class="tx-doc" style="display:contents">', 1))
            (site / (s["id"] + ".html")).write_text(page + FOOT, encoding="utf-8")
            cards.append('<a class="tx-card" href="%s.html"><div class="tx-card__tags">%s<span class="bt-tag">%s</span><span class="bt-tag">%s</span></div>'
                         '<h2 lang="%s">%s</h2><div class="tx-card__by">%s</div><div class="tx-card__focus">%s</div><div class="tx-chips">%s</div></a>'
                         % (s["id"], lang_tag(s["lang"]), GENRES.get(s["genre"], s["genre"]), html.escape(s["corpus"]), s["lang"],
                            html.escape(m["title"] or s["id"]), html.escape(m["author"]), html.escape(s["focus"]), chips(m)))
            print("built", s["id"])
    index = HEAD.format(title="Reading samples", cur=' aria-current="page"') + """
<main id="main" class="tx-container">
  <div class="bt-titlebar"><div><h1 class="tx-title">Reading samples</h1>
  <p class="tx-intro">%d texts from the Biblissima Textes repositories, each converted to the Biblissima TEI profile by its adapter and
  displayed by one XSL (<code>reader/xsl/reader.xsl</code>) and one stylesheet (<code>reader/assets/reader.css</code>).
  Corrections, regularisations, abbreviations, supplied letters, gaps, speakers and stage directions are marked in the text and explained in the margin; the legend on the left jumps from one occurrence to the next.</p></div></div>
  <div class="tx-grid" style="margin-block-start:var(--bt-s5)">%s</div>
</main>
""" % (len(cards), "".join(cards))
    (site / "index.html").write_text(index + FOOT, encoding="utf-8")
    print("site:", site)

if __name__ == "__main__":
    main()
