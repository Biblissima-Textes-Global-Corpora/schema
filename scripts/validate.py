#!/usr/bin/env python3
"""Validate TEI files against a compiled profile: RelaxNG (jing) + Schematron (Saxon).

Usage: python3 scripts/validate.py out/biblissima-default [--quiet] file.xml ...
Exit code 0 only if every file is valid. Prints one line per problem.
"""
import argparse, os, subprocess, sys, tempfile
from pathlib import Path
from lxml import etree
from saxonche import PySaxonProcessor

OXY = Path.home() / "Oxygen XML Editor 27"
VENDOR = Path(__file__).resolve().parent.parent / "vendor"
JING = Path(os.environ.get("JING_JAR", VENDOR / "jing/jing-20180722VNU.jar"))
SCH_IMPL = Path(os.environ.get("SCHEMATRON_IMPL", VENDOR / "schematron"))
_cache = {}
WARNING = ("Warning", "Avertissement")  # messages are 'Français / English'; a warning does not make a file invalid

def is_warning(m):
    return m.startswith(WARNING)


import contextlib

@contextlib.contextmanager
def _capture_stderr():
    """Saxon writes xsl:message to the process-level stderr, so redirect fd 2 to a temp file."""
    sys.stderr.flush()
    saved = os.dup(2)
    tmp = tempfile.TemporaryFile(mode="w+b")
    os.dup2(tmp.fileno(), 2)
    try:
        yield lambda: (tmp.seek(0), tmp.read().decode("utf-8", "replace"))[1]
    finally:
        os.dup2(saved, 2); os.close(saved)

def sch_validator(proc, sch):
    """Compile .sch into a validating XSLT (abstract expansion, then message output)."""
    if sch in _cache:
        return _cache[sch]
    xp = proc.new_xslt30_processor()
    tmp = Path(tempfile.mkdtemp(prefix="sch-"))
    step1 = tmp / "step1.xsl"
    xp.compile_stylesheet(stylesheet_file=str(SCH_IMPL / "iso-schematron-abstract.xsl")).transform_to_file(source_file=str(sch), output_file=str(step1))
    step2 = tmp / "validator.xsl"
    xp.compile_stylesheet(stylesheet_file=str(SCH_IMPL / "iso-schematron-message.xsl")).transform_to_file(source_file=str(step1), output_file=str(step2))
    _cache[sch] = xp.compile_stylesheet(stylesheet_file=str(step2))
    return _cache[sch]

def validate(base, files):
    base = Path(base)
    rng, sch = base.with_suffix(".rng"), base.with_suffix(".sch")
    problems = {}
    with PySaxonProcessor(license=False) as proc:
        for f in files:
            msgs = []
            r = subprocess.run(["java", "-jar", str(JING), str(rng), str(f)], capture_output=True, text=True)
            msgs += [("rng", l) for l in r.stdout.splitlines() if l.strip()]
            try:
                ex = sch_validator(proc, sch)
                with _capture_stderr() as cap:
                    res = ex.transform_to_string(source_file=str(f))
                text = "\n".join([res or "", cap()])
                msgs += [("sch", l.strip()) for l in text.splitlines() if l.strip() and not l.lstrip().startswith("<?xml")]
            except Exception as e:
                msgs.append(("sch", "schematron error: %s" % e))
            problems[str(f)] = msgs
    return problems

if __name__ == "__main__":
    ap = argparse.ArgumentParser(); ap.add_argument("base"); ap.add_argument("files", nargs="+"); ap.add_argument("--quiet", action="store_true")
    a = ap.parse_args()
    probs = validate(a.base, a.files)
    bad = 0
    for f, ms in probs.items():
        if [m for k, m in ms if not is_warning(m)]: bad += 1
        if not a.quiet or ms:
            print(("FAIL " if ms else "ok   ") + f)
        for kind, m in ms[:20]:
            print("   [%s] %s" % (kind, m[:300]))
    sys.exit(1 if bad else 0)
