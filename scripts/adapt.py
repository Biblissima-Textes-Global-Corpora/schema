#!/usr/bin/env python3
"""Run a corpus adapter (xsl/adapters/<corpus>-to-biblissima.xsl, else common/normalize.xsl) with Saxon.

Usage: python3 scripts/adapt.py <corpus> in.xml out.xml
"""
import sys
from pathlib import Path
from saxonche import PySaxonProcessor

ROOT = Path(__file__).resolve().parent.parent

def stylesheet_for(corpus):
    a = ROOT / "xsl/adapters" / ("%s-to-biblissima.xsl" % corpus)
    return a if a.exists() else ROOT / "xsl/common/normalize.xsl"

def adapt(corpus, src, dest, proc=None, **params):
    own = proc is None
    proc = proc or PySaxonProcessor(license=False)
    try:
        xp = proc.new_xslt30_processor()
        ex = xp.compile_stylesheet(stylesheet_file=str(stylesheet_for(corpus)))
        for k, v in params.items():
            ex.set_parameter(k, proc.make_string_value(str(v)))
        Path(dest).parent.mkdir(parents=True, exist_ok=True)
        ex.transform_to_file(source_file=str(src), output_file=str(dest))
    finally:
        if own:
            proc.__exit__(None, None, None)
    return Path(dest)

if __name__ == "__main__":
    adapt(sys.argv[1], sys.argv[2], sys.argv[3])
