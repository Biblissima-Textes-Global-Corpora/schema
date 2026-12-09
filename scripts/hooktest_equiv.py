#!/usr/bin/env python3
"""HookTest equivalence: do two TEI files give the same citable units under dapytains?

Usage:
  python3 scripts/hooktest_equiv.py before.xml after.xml     # compare (exit 1 if different)
  python3 scripts/hooktest_equiv.py --dump file.xml          # print the reference list as JSON

dapytains (the library behind HookTest v2) is looked for in the current interpreter, then in the
virtualenv given by $HOOKTEST_ENV (default: ../hooktest2/env next to this repository). Without it
`available()` is False and callers skip the check.
What is compared, per citeStructure tree: the ordered (ref, citeType, level) list. A file that parses before
but not after is a difference; one that did not parse or had no citeStructure before is not.
"""
import json, os, subprocess, sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
ENV = Path(os.environ.get("HOOKTEST_ENV", ROOT.parent / "hooktest2" / "env"))

def _python():
    try:
        import dapytains  # noqa: F401
        return sys.executable
    except ImportError:
        py = ENV / "bin" / "python"
        return str(py) if py.exists() else None

def available():
    return _python() is not None

def _flatten(units, out):
    for u in units:
        out.append([u.ref, u.citeType, u.level])
        _flatten(u.children, out)

def dump(path):
    """Reference lists of a file, as plain data (runs in a process that has dapytains)."""
    from dapytains.tei.document import Document
    doc = Document(str(path))
    res = {}
    for name in doc.citeStructure:
        refs = []
        _flatten(doc.get_reffs(name), refs)
        res[name] = refs
    return res

def dump_file(path):
    """Same, through a subprocess so that dapytains need not be importable here."""
    py = _python()
    if py is None:
        raise RuntimeError("dapytains not found (set HOOKTEST_ENV)")
    r = subprocess.run([py, str(Path(__file__).resolve()), "--dump", str(path)], capture_output=True, text=True)
    if r.returncode:
        return {"error": (r.stderr.strip().splitlines() or ["failed"])[-1]}
    return json.loads(r.stdout)

def compare(before, after):
    """List of differences between two dumps (empty = equivalent)."""
    a, b = dump_file(before), dump_file(after)
    # what HookTest cannot read (or finds empty) in the source is a source defect, not something the adapter loses
    if "error" in b:
        return [] if "error" in a else ["hooktest: after=%s" % b["error"]]
    if "error" in a:   # HookTest could not read the source (undeclared prefix...): all that is asked is that the result is readable
        return []
    broken = [t for t, refs in b.items() if not refs and a.get(t)]
    if broken or (a and not b):
        return ["hooktest: citable units lost in trees %s" % (broken or sorted(a))]
    if not a:   # no citeStructure before (cRefPattern only): the new one must work
        return [] if any(b.values()) else ["hooktest: after has no citable units"]
    if not any(a.values()):   # the source trees select nothing: a defect of the source
        return []
    diffs = []
    for t in sorted(set(a) | set(b)):
        if t not in a or t not in b:
            diffs.append("tree %r only in %s" % (t, "after" if t in b else "before")); continue
        if a[t] and a[t] != b[t]:
            sa, sb = {tuple(x) for x in a[t]}, {tuple(x) for x in b[t]}
            diffs.append("tree %r: %d refs before, %d after; missing %s; new %s" % (
                t, len(a[t]), len(b[t]), sorted(sa - sb)[:3], sorted(sb - sa)[:3]))
    return diffs

if __name__ == "__main__":
    if sys.argv[1] == "--dump":
        print(json.dumps(dump(sys.argv[2])))
    else:
        d = compare(sys.argv[1], sys.argv[2])
        print("\n".join(d) or "equivalent")
        sys.exit(1 if d else 0)
