#!/usr/bin/env python3
"""Run a corpus through its adapter, then check RNG + Schematron + HookTest equivalence.

Usage: python3 scripts/check_corpus.py <corpus> [--dir DATA_DIR] [--n 20 | --all] [--seed 1] [-v]
<corpus> is the adapter name (xsl/adapters/<corpus>-to-biblissima.xsl, else common/normalize.xsl).
The data directory defaults to corpora/<corpus>/data or ../<corpus>/data. Failures are grouped by
message (numbers and quoted values blurred) so that each kind of problem is read once.
"""
import argparse, random, re, sys, tempfile
from collections import Counter, defaultdict
from pathlib import Path
sys.path.insert(0, str(Path(__file__).resolve().parent))
import adapt, validate, hooktest_equiv
from saxonche import PySaxonProcessor

ROOT = Path(__file__).resolve().parent.parent
SKIP = re.compile(r"(^__|catalog|metadata|^collection)", re.I)

def data_dir(corpus):
    for base in (ROOT / "corpora" / corpus, ROOT.parent / corpus):
        if (base / "data").is_dir():
            return base / "data"
    sys.exit("no data directory for %s (use --dir)" % corpus)

def pick(directory, n, seed):
    files = sorted(p for p in Path(directory).rglob("*.xml") if not SKIP.search(p.name))
    if n and len(files) > n:
        random.Random(seed).shuffle(files)
        files = sorted(files[:n])
    return files

def blur(m):
    m = re.sub(r"'[^']*'|\"[^\"]*\"", "'…'", m)
    return re.sub(r"\d+", "N", m)[:220]

def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("corpus"); ap.add_argument("--dir"); ap.add_argument("--n", type=int, default=20)
    ap.add_argument("--all", action="store_true"); ap.add_argument("--seed", type=int, default=1)
    ap.add_argument("--no-hooktest", action="store_true"); ap.add_argument("-v", action="store_true")
    a = ap.parse_args()
    files = pick(a.dir or data_dir(a.corpus), None if a.all else a.n, a.seed)
    out = Path(tempfile.mkdtemp(prefix="check-"))
    kinds, examples, bad = Counter(), defaultdict(list), 0
    done = []
    with PySaxonProcessor(license=False) as proc:
        for f in files:
            dest = out / f.name
            try:
                adapt.adapt(a.corpus, f, dest, proc=proc)
            except Exception as e:
                kinds["adapter: " + blur(str(e))] += 1; examples["adapter: " + blur(str(e))].append(f.name); bad += 1
                continue
            done.append((f, dest))
    probs = validate.validate(ROOT / "out/biblissima", [d for _, d in done]) if done else {}
    use_ht = hooktest_equiv.available() and not a.no_hooktest
    for f, d in done:
        msgs = [(k, m) for k, m in probs.get(str(d), []) if not validate.is_warning(m)]
        if use_ht:
            msgs += [("hooktest", m) for m in hooktest_equiv.compare(f, d)]
        bad += bool(msgs)
        for k, m in msgs:
            key = "[%s] %s" % (k, blur(m)); kinds[key] += 1
            if len(examples[key]) < 3: examples[key].append(f.name)
    print("%s: %d files, %d failing%s" % (a.corpus, len(files), bad, "" if use_ht else " (hooktest skipped: dapytains not found)"))
    for k, c in kinds.most_common():
        print("%5d  %s" % (c, k)); 
        if a.v: print("        e.g. " + ", ".join(examples[k]))
    print("adapted files in", out)
    return 1 if bad else 0

if __name__ == "__main__":
    sys.exit(main())
