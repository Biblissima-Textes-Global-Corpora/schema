"""Adapters: every fixture, once adapted, must validate against the default profile; raw ones must not."""
import re, sys
from pathlib import Path
import pytest
from lxml import etree

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / "scripts"))
import adapt, validate
import schema_info

TEI = "{http://www.tei-c.org/ns/1.0}"
FIXTURES = sorted((ROOT / "tests/fixtures").glob("*/*.xml"))
# Corpora whose repository states no licence: nothing is invented, so the licence rule must be the ONLY failure.
NO_LICENCE = {"CC-Patrologia-Latin", "sources-chretiennes"}
BASE = ROOT / "out/biblissima"

pytestmark = pytest.mark.skipif(not BASE.with_suffix(".rng").exists(), reason="run `make rng` first")

def _id(p): return p.parent.name + "/" + p.name

@pytest.fixture(scope="module")
def adapted():
    out = {}
    for f in FIXTURES:
        out[f] = adapt.adapt(f.parent.name, f, ROOT / "out/adapted" / f.parent.name / f.name)
    return out

@pytest.fixture(scope="module")
def problems(adapted):
    res = {}
    for f, a in adapted.items():
        probs = validate.validate(BASE, [a])[str(a)]
        res[f] = [m for _, m in probs if not validate.is_warning(m)]
    return res

@pytest.mark.parametrize("f", FIXTURES, ids=_id)
def test_adapted_is_valid(f, problems):
    probs = problems[f]
    if f.parent.name in NO_LICENCE:
        assert all("licence" in m for m in probs), probs
        assert probs, "expected the missing-licence rule to fire"
    else:
        assert not probs, probs[:5]

@pytest.mark.parametrize("f", FIXTURES, ids=_id)
def test_raw_is_rejected(f):
    """The profile is restrictive: untouched corpus files are not valid (negative test)."""
    probs = validate.validate(BASE, [f])[str(f)]
    assert [m for _, m in probs if not validate.is_warning(m)]

def _text(tree, drop):
    for tag in drop:
        for e in tree.iter(TEI + tag):
            e.getparent().remove(e) if e.tail is None else _remove_keep_tail(e)
    body = next(tree.iter(TEI + "body"))
    return re.sub(r"\s+", "", "".join(body.itertext()))

def _drop_excluded(tree):
    """Context rules drop the forbidden reading of a choice on purpose (e.g. sic next to corr)."""
    rules = [dict(zip(("parent", "when", "forbid"), t)) for t in schema_info.exclusions(ROOT / "out/biblissima.sch") if t[0] == "choice"]
    for ch in list(tree.iter(TEI + "choice")):
        names = {etree.QName(c).localname for c in ch if isinstance(c.tag, str)}
        for r in rules:
            if r["when"] in names:
                for c in [c for c in ch if etree.QName(c).localname == r["forbid"]]:
                    _remove_keep_tail(c) if c.tail else ch.remove(c)

def _drop_excluded_seg(tree):
    """Same for Fabliaux's seg type="choice" (base-text/edition subtypes stand for orig|sic / reg|corr)."""
    rules = [dict(zip(("parent", "when", "forbid"), t)) for t in schema_info.exclusions(ROOT / "out/biblissima.sch") if t[0] == "choice"]
    for ch in list(tree.iter(TEI + "seg")):
        if ch.get("type") != "choice":
            continue
        subs = {c.get("type"): c for c in ch if isinstance(c.tag, str)}
        base, edit = subs.get("base-text"), subs.get("edition")
        if base is not None and edit is not None and any(r["forbid"] == base.get("subtype") and r["when"] == edit.get("subtype") for r in rules):
            _remove_keep_tail(base) if base.tail else ch.remove(base)

def _remove_keep_tail(e):
    p, t = e.getparent(), e.tail
    prev = e.getprevious()
    if prev is not None: prev.tail = (prev.tail or "") + t
    else: p.text = (p.text or "") + t
    p.remove(e)

@pytest.mark.parametrize("f", FIXTURES, ids=_id)
def test_no_text_lost(f, adapted):
    """Adapters may drop apparatus readings and layout markers, never running text."""
    src = etree.parse(str(f)); _drop_excluded(src); _drop_excluded_seg(src); dst = etree.parse(str(adapted[f]))
    a = _text(src, ["rdg", "rdgGrp", "witDetail"])
    for n in dst.xpath("//t:note[(@type='person' or @type='place') and @target]", namespaces={"t": TEI[1:-1]}):
        n.getparent().remove(n) if n.tail is None else _remove_keep_tail(n)   # notes generated from header lists add text on purpose
    b = _text(dst, [])
    assert b == a, "text changed: %d vs %d chars" % (len(a), len(b))


def test_lists_become_notes_next_to_names():
    """Wauchier's header listPerson/listPlace -> a note at the first mention of each entry, no local #pointers left."""
    import re
    src = next((ROOT / "tests/fixtures/EditionLiSeintConfessor").glob("*.xml"))
    dest = adapt.adapt("EditionLiSeintConfessor", src, ROOT / "out/_lists.xml")
    tree = etree.parse(str(dest))
    notes = tree.xpath("//t:note[@type='person' or @type='place']", namespaces={"t": TEI[1:-1]})
    assert notes
    for n in notes:
        target = n.get("target")[1:]
        assert tree.xpath("count(//t:name[@xml:id=$i])", i=target, namespaces={"t": TEI[1:-1]}) == 1
    assert not tree.xpath("//t:name[starts-with(@ref,'#')]", namespaces={"t": TEI[1:-1]})
    assert not tree.xpath("//t:listPerson|//t:listPlace", namespaces={"t": TEI[1:-1]})
    assert not re.search(r"\(0\d", " ".join(notes[0].itertext()))
