#!/usr/bin/env python3
"""Adapt each sample of reader/samples.json to the Biblissima profile -> reader/samples/<id>.xml"""
import json, sys
from pathlib import Path
ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / "scripts"))
import adapt
from saxonche import PySaxonProcessor
samples = json.load(open(ROOT / "reader/samples.json"))
only = set(sys.argv[1:])
with PySaxonProcessor(license=False) as proc:
    for s in samples:
        if only and s["id"] not in only: continue
        dest = ROOT / "reader/samples" / (s["id"] + ".xml")
        try:
            adapt.adapt(s["corpus"], ROOT / s["src"], dest, proc)
            print("ok  ", s["id"], dest.stat().st_size // 1000, "KB")
        except Exception as e:
            print("FAIL", s["id"], str(e)[:160])
