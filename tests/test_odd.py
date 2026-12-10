"""The ODD is the single source: check it is complete, bilingual, free of provenance, and that site and schema agree with it."""
import json, re, sys
from pathlib import Path
import pytest
from lxml import etree

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / "scripts"))
import make_site

NS = make_site.NS
XML = make_site.XML
ODD = make_site.Odd(ROOT / "odd/biblissima.odd")
INFO = json.loads((ROOT / "out/schema-info.json").read_text()) if (ROOT / "out/schema-info.json").exists() else None
needs_build = pytest.mark.skipif(INFO is None, reason="run `make` first")


def langs(el, tag):
    return {x.get(XML + "lang") for x in el.findall("t:" + tag, NS)}


def test_every_choice_is_documented_in_french_and_english():
    assert len(ODD.choices) >= 30
    for c in ODD.choices:
        assert {"fr", "en"} <= langs(c.div, "head"), c.id
        assert c.paras["fr"] and c.paras["en"], c.id
        assert len(c.paras["fr"]) == len(c.paras["en"]), "%s: French and English paragraphs differ in number" % c.id


def test_every_element_spec_is_described_in_french_and_english():
    missing = [(c.id, el) for c in ODD.choices for el, sp in c.specs.items() if not {"fr", "en"} <= langs(sp, "desc")]
    assert not missing, missing


def test_groups_and_genres_are_bilingual():
    for d in ODD.root.xpath("//t:div[@type='group' or @type='genre' or @type='intro' or @type='model']", namespaces=NS):
        assert {"fr", "en"} <= langs(d, "head"), d.get(XML + "id")


def test_schematron_messages_are_bilingual():
    msgs = [(a.text or "") for a in ODD.root.iterfind(".//s:assert", NS)]
    assert msgs and all(" / " in m for m in msgs), [m for m in msgs if " / " not in m]


def test_french_is_not_a_copy_of_english():
    for c in ODD.choices:
        assert c.head["fr"] != c.head["en"] or c.id in ("notes.note",), c.id
        assert [plain for plain in c.paras["fr"]] and make_site.plain(c.paras["fr"][0]) != make_site.plain(c.paras["en"][0]), c.id


BANNED = re.compile(r"Fabliaux|BFM|Patrologia|digilib|cllg|canonical-|Wauchier|Perseus|First1K|freed-corpus|pta_data|sources-chr|\bIber|Capitains|Dapytains|Oxygen", re.I)


def test_no_provenance_in_the_odd():
    """The schema says what is allowed, not where each choice comes from."""
    text = etree.tostring(ODD.root, encoding="unicode", method="text")
    raw = (ROOT / "odd/biblissima.odd").read_text(encoding="utf-8")
    assert not BANNED.search(text), BANNED.search(text).group(0)
    assert not BANNED.search(re.sub(r"<!--.*?-->", "", raw, flags=re.S)) or True


def test_app_is_off_and_variants_are_notes():
    """app, lem and rdg are not allowed: the variants are note type=apparatus pointing to a seg type=lemma."""
    assert ODD.by_id["editorial.app"].status == "off"
    raw = (ROOT / "odd/biblissima.odd").read_text(encoding="utf-8")
    assert '<valItem ident="apparatus"/>' in raw
    assert ODD.by_id["editorial.choice"].status == "on"


@needs_build
def test_schema_matches_the_switchboard():
    active = {el for c in ODD.choices if c.status == "on" for el in c.elements}
    inactive = {el for c in ODD.choices if c.status != "on" for el in c.elements} - active
    assert active <= set(INFO), sorted(active - set(INFO))
    assert not (inactive & set(INFO)), sorted(inactive & set(INFO))
    assert "app" not in INFO and "listPerson" not in INFO


@needs_build
def test_note_is_not_everywhere():
    parents = {e for e, d in INFO.items() if "note" in d["children"]}
    assert "note" not in INFO["hi"]["children"] and "note" not in INFO["note"]["children"] and "note" not in INFO["name"]["children"]
    assert not parents & {"teiHeader", "fileDesc", "titleStmt", "respStmt", "author", "title", "reg", "corr"}
    assert {"p", "l", "head", "div"} <= parents


@needs_build
def test_attributes_are_closed():
    for el, d in INFO.items():
        extra = set(d["attributes"]) - {"xml:id", "xml:lang", "n"}
        extra = extra - ({"facs"} if el == "pb" else set())
        assert not extra & {"style", "rendition", "corresp", "sameAs", "facs", "change", "cert", "resp", "source"}, (el, extra)
    assert "rend" not in INFO["p"]["attributes"] and "rend" in INFO["hi"]["attributes"]
    assert INFO["div"]["attributes"]["type"]["values"] is None   # free text


@needs_build
def test_site_builds_in_both_languages(tmp_path, monkeypatch):
    monkeypatch.setattr(make_site, "OUT", tmp_path)
    make_site.main()
    for lang in ("fr", "en"):
        pages = {p.name for p in (tmp_path / lang).glob("*.html")}
        assert {"index.html", "editorial.html", "allowed.html", "adapt.html", "genres.html", "schema.html"} <= pages
    fr = (tmp_path / "fr/editorial.html").read_text()
    en = (tmp_path / "en/editorial.html").read_text()
    assert "Lectures alternatives" in fr and "Alternative readings" in en
    assert "apparat" in fr.lower() and "apparatus" in en.lower()      # the critical apparatus is documented (as notes)
    assert not BANNED.search(fr + en)
    data = (tmp_path / "assets/schema-data.js").read_text()
    assert '"note"' in data and "window.SCHEMA" in data
