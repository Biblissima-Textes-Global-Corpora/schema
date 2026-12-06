#!/usr/bin/env python3
"""Adapt every fixture and render it to HTML (out/html/<corpus>/*.html) with the shared XSL + separate CSS.

Usage: python3 scripts/render.py
"""
import shutil, sys
from pathlib import Path
from saxonche import PySaxonProcessor
sys.path.insert(0, str(Path(__file__).resolve().parent))
import adapt

ROOT = Path(__file__).resolve().parent.parent
THEMES = {"Fabliaux": "verse", "BFM": "verse", "IberBiblissima-Textes": "manuscript", "EditionLiSeintConfessor": "manuscript"}

def main():
    out = ROOT / "out/html"
    if out.exists():
        shutil.rmtree(out)
    shutil.copytree(ROOT / "css", out / "css")
    index = []
    with PySaxonProcessor(license=False) as proc:
        xp = proc.new_xslt30_processor()
        html = xp.compile_stylesheet(stylesheet_file=str(ROOT / "xsl/common/biblissima-to-html.xsl"))
        for d in sorted((ROOT / "tests/fixtures").iterdir()):
            for f in sorted(d.glob("*.xml")):
                tei = adapt.adapt(d.name, f, ROOT / "out/adapted" / d.name / f.name, proc)
                theme = THEMES.get(d.name, "prose")
                dest = out / d.name / (f.stem + ".html")
                dest.parent.mkdir(parents=True, exist_ok=True)
                html.set_parameter("css", proc.make_string_value("../css/biblissima.css,../css/themes/%s.css" % theme))
                html.set_parameter("theme", proc.make_string_value(theme))
                html.transform_to_file(source_file=str(tei), output_file=str(dest))
                index.append((d.name, dest.relative_to(out)))
    (out / "index.html").write_text(
        '<!DOCTYPE html><meta charset="utf-8"><title>Rendered fixtures</title><link rel="stylesheet" href="css/biblissima.css">'
        '<body class="tei theme-prose"><article class="document"><h1 class="doc-title">Rendered fixtures</h1><ul>'
        + "".join('<li>%s — <a href="%s">%s</a></li>' % (c, p, p.name) for c, p in index) + "</ul></article></body>")
    print("rendered %d files into %s" % (len(index), out))

if __name__ == "__main__":
    main()
