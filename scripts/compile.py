#!/usr/bin/env python3
"""ODD -> compiled ODD -> RNG (+ Schematron, + HTML docs) with TEI Stylesheets run by Saxon (saxonche).

Usage: python3 scripts/compile.py odd/biblissima-default.odd [--html]
Outputs in out/<name>.{compiled.odd,rng,sch,html}
"""
import argparse, sys
from pathlib import Path
from saxonche import PySaxonProcessor
sys.path.insert(0, str(Path(__file__).resolve().parent))

import os
ROOT = Path(__file__).resolve().parent.parent
STY = Path(os.environ.get("TEI_STYLESHEETS") or ROOT / "vendor/Stylesheets")
P5SUBSET = Path(os.environ.get("P5SUBSET") or ROOT / "vendor/p5subset.xml")

def run(proc, xsl, src, out, **params):
    xp = proc.new_xslt30_processor()
    try:
        ex = xp.compile_stylesheet(stylesheet_file=str(xsl))
    except Exception as e:
        raise SystemExit("cannot compile %s: %s" % (xsl.name, e))
    for k, v in params.items():
        ex.set_parameter(k, proc.make_string_value(str(v)))
    try:
        ex.transform_to_file(source_file=str(src), output_file=str(out))
    except Exception as e:  # saxonche raises PySaxonApiError
        raise SystemExit("XSLT error in %s: %s" % (xsl.name, e))

def _strip_abstract(sch):
    """Drop TEI's abstract-pattern instances (is-a=...): their abstract definitions are not emitted."""
    from lxml import etree
    t = etree.parse(str(sch))
    ns = {"s": "http://purl.oclc.org/dsdl/schematron"}
    for p in t.xpath("//s:pattern[@is-a] | //s:pattern[@abstract='true']", namespaces=ns):
        p.getparent().remove(p)
    t.write(str(sch), xml_declaration=True, encoding="utf-8")

def compile_odd(odd, html=False):
    odd = Path(odd)
    name = odd.stem
    out = ROOT / "out"
    out.mkdir(exist_ok=True)
    with PySaxonProcessor(license=False) as proc:
        comp = out / (name + ".compiled.odd")
        run(proc, STY / "odds/odd2odd.xsl", odd, comp, defaultSource=P5SUBSET, selectedSchema="biblissima", useVersion="current")
        run(proc, STY / "odds/odd2relax.xsl", comp, out / (name + ".rng"), parameterize="false")
        sch = out / (name + ".sch")
        run(proc, STY / "odds/extract-isosch.xsl", comp, sch)
        _strip_abstract(sch)
        if html:
            run(proc, STY / "odds/odd2html.xsl", odd, out / (name + ".html"), defaultSource=P5SUBSET)
    return out / (name + ".rng"), out / (name + ".sch")

if __name__ == "__main__":
    ap = argparse.ArgumentParser(); ap.add_argument("odd", nargs="+"); ap.add_argument("--html", action="store_true")
    a = ap.parse_args()
    for o in a.odd:
        rng, sch = compile_odd(o, a.html)
        print(rng, rng.stat().st_size, "bytes;", sch, sch.stat().st_size, "bytes")
