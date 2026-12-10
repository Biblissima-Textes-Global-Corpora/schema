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
NO_LICENCE = set()  # the repository states no licence: the profile rule fires and nothing is invented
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
    """Adapters may turn apparatus readings into notes and drop layout markers, never running text."""
    src = etree.parse(str(f)); _drop_excluded(src); _drop_excluded_seg(src); dst = etree.parse(str(adapted[f]))
    a = _text(src, ["rdg", "rdgGrp", "witDetail"])
    for n in dst.xpath("//t:note[(@type='person' or @type='place' or @type='apparatus') and @target] | //t:note[@type='apparatus']", namespaces={"t": TEI[1:-1]}):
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


# ---------------------------------------------------------------- HookTest equivalence
import hooktest_equiv

@pytest.mark.skipif(not hooktest_equiv.available(), reason="dapytains not found (set HOOKTEST_ENV to a virtualenv that has it)")
@pytest.mark.parametrize("f", FIXTURES, ids=_id)
def test_hooktest_equivalent(f, adapted):
    """Same citable units (ref, citeType, level) before and after the adapter."""
    assert hooktest_equiv.compare(f, adapted[f]) == []

# ---------------------------------------------------------------- duets: one reading, tag kept
DUETS = [("sic", "corr", "corr"), ("orig", "reg", "reg"), ("orig", "norm", "reg"), ("abbr", "expan", "expan")]

def _adapt_snippet(tmp_path, inner):
    src = (ROOT / "tests/fixtures/BFM").glob("*.xml").__next__()
    t = etree.parse(str(src))
    p = next(e for e in next(t.iter(TEI + "body")).iter() if e.tag in (TEI + "p", TEI + "l", TEI + "ab"))
    for c in list(p): p.remove(c)
    p.text = None
    x = etree.fromstring('<x xmlns="http://www.tei-c.org/ns/1.0">%s</x>' % inner)
    p.text = x.text
    for c in x: p.append(c)
    a, b = tmp_path / "in.xml", tmp_path / "out.xml"
    t.write(str(a), encoding="utf-8")
    adapt.adapt("BFM", a, b)
    return etree.parse(str(b))

@pytest.mark.parametrize("first,second,kept", DUETS)
def test_duet_has_one_reading(tmp_path, first, second, kept):
    out = _adapt_snippet(tmp_path, "<choice><%s>A</%s><%s>B</%s></choice>" % (first, first, second, second))
    assert not list(out.iter(TEI + "choice")), "no choice with two readings"
    assert [e.text for e in out.iter(TEI + kept)] == ["B"]
    for gone in {first, second} - {kept}:
        assert not list(out.iter(TEI + gone))

def test_every_choice_is_a_single_reading(adapted):
    for f, a in adapted.items():
        for c in etree.parse(str(a)).iter(TEI + "choice"):
            names = {etree.QName(k).localname for k in c}
            for first, second, _ in DUETS:
                assert not {first, second} <= names, (f, names)


# ---------------------------------------------------------------- content-model repairs (common/repair.xsl)
def _valid(tmp_path):
    probs = validate.validate(BASE, [tmp_path / "out.xml"])[str(tmp_path / "out.xml")]
    return [m for _, m in probs if not validate.is_warning(m)]

def test_note_in_quote_moves_after_it(tmp_path):
    out = _adapt_snippet(tmp_path, '<quote>a<note>n</note></quote>')
    q = next(out.iter(TEI + "quote"))
    assert not list(q.iter(TEI + "note"))
    assert q.getnext() is not None and q.getnext().tag == TEI + "note"
    assert not [m for m in _valid(tmp_path) if "licence" not in m]

def test_blocks_split_a_paragraph_without_losing_text(tmp_path):
    out = _adapt_snippet(tmp_path, 'avant <lg><l>un</l></lg> après')
    body = next(out.iter(TEI + "body"))
    assert re.sub(r"\s+", "", "".join(body.itertext())).__contains__("avantunaprès")
    assert not [m for m in _valid(tmp_path) if "licence" not in m]

def test_cref_pattern_becomes_citestructure(tmp_path):
    out = etree.parse(str(ROOT / "out/adapted/digiliblt" / "stoa0365.stoa002.digilibLT-lat1.xml"))
    cs = list(out.iter(TEI + "citeStructure"))
    assert cs and all(c.get("match") and c.get("use") for c in cs)
    assert not list(out.iter(TEI + "cRefPattern"))


def test_variants_become_apparatus_notes():
    """Wauchier's app/lem/rdg -> the lemma in seg type=lemma, one note type=apparatus 'lemma] reading sigla', sigla declared."""
    ns = {"t": TEI[1:-1]}
    src = next((ROOT / "tests/fixtures/EditionLiSeintConfessor").glob("*.xml"))
    tree = etree.parse(str(adapt.adapt("EditionLiSeintConfessor", src, ROOT / "out/_apparatus.xml")))
    assert not tree.xpath("//t:app | //t:lem | //t:rdg", namespaces=ns)
    notes = tree.xpath("//t:note[@type='apparatus']", namespaces=ns)
    assert notes
    for n in notes:
        text = " ".join("".join(n.itertext()).split())
        assert "]" in text, text
        if n.get("target"):
            assert tree.xpath("count(//t:seg[@type='lemma'][@xml:id=$i])", i=n.get("target")[1:], namespaces=ns) == 1
    ids = set(tree.xpath("//@xml:id"))
    assert all(n.get("target")[1:] in ids for n in notes if n.get("target")), "a note points to a lemma that is not there"
    decl = " ".join(tree.xpath("string(//t:editorialDecl)", namespaces=ns).split())
    assert decl.startswith("Variants:") and "C3 =" in decl


@pytest.mark.skipif(not (ROOT.parent / "EditionLiSeintConfessor/data/jns915.jns1743.ciham-fro1.xml").exists(), reason="Wauchier data not cloned next to this repository")
def test_editor_proposals_of_wauchier():
    """corr type=del (the editor removes text) -> surplus, so a plain-text export no longer reads it; corr type=add -> supplied (omitted)."""
    ns = {"t": TEI[1:-1]}
    src = ROOT.parent / "EditionLiSeintConfessor/data/jns915.jns1743.ciham-fro1.xml"
    tree = etree.parse(str(adapt.adapt("EditionLiSeintConfessor", src, ROOT / "out/_corr.xml")))
    assert not tree.xpath("//t:corr[@type]", namespaces=ns)
    assert any("".join(s.itertext()) == "en" for s in tree.xpath("//t:surplus", namespaces=ns))
    assert tree.xpath("//t:supplied[@reason='omitted']", namespaces=ns)
    tree2 = etree.parse(str(adapt.adapt("EditionLiSeintConfessor", src, ROOT / "out/_corr2.xml", **{"corr-del": "del"})))
    assert tree2.xpath("//t:del[.='en']", namespaces=ns) and not tree2.xpath("//t:surplus", namespaces=ns)


PTA_APP = ROOT / "corpora/pta_data/data/pta0001/pta001/pta0001.pta001.pta-grcBibex.xml"

@pytest.mark.skipif(not PTA_APP.exists(), reason="pta_data not cloned under corpora/")
def test_pta_apparatus_usages(tmp_path):
    """PTA critical apparatus: rdgGrp, no lem, empty lem, om./add./tr., sigla as abbr, witness markers, witDetail, notes on variants."""
    ns = {"t": TEI[1:-1]}
    tree = etree.parse(str(adapt.adapt("pta_data", PTA_APP, tmp_path / "pta.xml")))
    assert not tree.xpath("//t:app | //t:rdg | //t:lem | //t:rdgGrp | //t:witDetail", namespaces=ns)
    notes = ["".join(n.itertext()) for n in tree.xpath("//t:note[@type='apparatus']", namespaces=ns)]
    assert len(notes) > 400
    assert any(n.startswith("add.] ") for n in notes)                       # empty lemma
    assert any("] om. " in n for n in notes)                                  # empty reading
    assert any("] tr. " in n for n in notes)                                  # transposition
    assert any(n.endswith("starts (1)") for n in notes)                       # witStart marker
    assert any("lacuna starts" in n for n in notes)
    assert any("(Pa: Blattausfall.)" in n for n in notes)                     # witDetail
    ids = set(tree.xpath("//@xml:id"))
    assert all(t[1:] in ids for t in tree.xpath("//t:note[@type='apparatus']/@target", namespaces=ns))
    lem = tree.xpath("//t:encodingDesc/t:editorialDecl/t:p", namespaces=ns)[0]
    assert "Pa = Parisinus gr. 759" in "".join(lem.itertext())                # the siglum is not repeated


def test_first_language_is_the_one_of_the_text(tmp_path):
    """A Greek edition with a German commentary, or declared 'eng grc' in the header, is Greek: the first language is the one of the edition div."""
    ns = {"t": TEI[1:-1]}
    src = tmp_path / "in.xml"
    src.write_text(f'''<TEI xmlns="http://www.tei-c.org/ns/1.0"><teiHeader><fileDesc><titleStmt><title>t</title></titleStmt><publicationStmt><p>x</p></publicationStmt><sourceDesc><p>x</p></sourceDesc></fileDesc>
      <profileDesc><langUsage><language ident="eng">English</language><language ident="grc">Greek</language></langUsage></profileDesc></teiHeader>
      <text><body><div type="commentary" xml:lang="deu"><p>Einleitung</p></div><div type="edition" xml:lang="grc" n="urn:x"><p>λόγος</p></div></body></text></TEI>''', encoding="utf-8")
    tree = etree.parse(str(adapt.adapt("pta_data", src, tmp_path / "out.xml")))
    langs = tree.xpath("//t:profileDesc/t:langUsage/t:language/@ident", namespaces=ns)
    assert langs[0] == "grc" and set(langs) == {"grc", "en", "de"}


def test_pta_preface_is_dropped(tmp_path):
    ns = {"t": TEI[1:-1]}
    src = tmp_path / "in.xml"
    src.write_text('''<TEI xmlns="http://www.tei-c.org/ns/1.0"><teiHeader><fileDesc><titleStmt><title>t</title></titleStmt><publicationStmt><p>x</p></publicationStmt><sourceDesc><p>x</p></sourceDesc></fileDesc></teiHeader>
      <text><body><div type="praefatio" xml:lang="deu"><p>Einleitung</p></div><div type="edition" xml:lang="grc" n="urn:x"><p>λόγος</p></div></body></text></TEI>''', encoding="utf-8")
    tree = etree.parse(str(adapt.adapt("pta_data", src, tmp_path / "out.xml")))
    assert not tree.xpath("//t:div[@type='praefatio']", namespaces=ns) and "Einleitung" not in "".join(tree.xpath("//t:text//text()", namespaces=ns))
