"""Reading view: every sample (already adapted to the profile) must validate, and every note must get a side note."""
import re, sys
from pathlib import Path
import pytest
from lxml import etree
from saxonche import PySaxonProcessor

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / "scripts"))
import validate

SAMPLES = sorted((ROOT / "reader/samples").glob("*.xml"))
BASE = ROOT / "out/biblissima"
TEI = "{http://www.tei-c.org/ns/1.0}"
ANNOTATED = ("note",)   # everything else is drawn inline with Leiden conventions; only notes go to the margin

@pytest.fixture(scope="module")
def render():
    with PySaxonProcessor(license=False) as proc:
        exe = proc.new_xslt30_processor().compile_stylesheet(stylesheet_file=str(ROOT / "reader/xsl/reader.xsl"))
        cache = {}
        def go(f):
            if f not in cache:
                cache[f] = etree.fromstring(exe.transform_to_string(source_file=str(f)).encode("utf-8"), etree.HTMLParser(encoding="utf-8"))
            return cache[f]
        yield go

@pytest.mark.skipif(not BASE.with_suffix(".rng").exists(), reason="run `make schema` first")
@pytest.mark.parametrize("f", SAMPLES, ids=lambda p: p.stem)
def test_sample_is_valid(f):
    probs = [m for _, m in validate.validate(BASE, [f])[str(f)] if not validate.is_warning(m)]
    assert not probs, probs[:5]

@pytest.mark.parametrize("f", SAMPLES, ids=lambda p: p.stem)
def test_every_note_has_a_side_note(f, render):
    page = render(f)
    src = etree.parse(str(f))
    expected = sum(len(src.xpath("//t:text//t:%s[not(ancestor::t:note)]" % k, namespaces={"t": TEI[1:-1]})) for k in ANNOTATED)
    anchors = page.xpath("//div[contains(@class,'tx-text')]//*[@data-kind][contains(@class,'bt-ref')]")
    entries = page.xpath("//section[@class='bt-entries']/aside[@class='bt-entry']")
    assert len(entries) == expected
    assert len(anchors) == len(entries)
    assert {a.get("id") for a in anchors} == {e.get("data-ref") for e in entries}
    assert all(e.get("id") == "e-" + e.get("data-ref")[2:] for e in entries)
    for a in anchors:
        assert a.get("href", "#" + a.get("data-entry", "")) == "#" + a.get("id").replace("r-", "e-", 1)

@pytest.mark.parametrize("f", SAMPLES, ids=lambda p: p.stem)
def test_no_text_is_lost(f, render):
    """Everything outside the notes is still readable in the view (milestone numbers and markers aside)."""
    src = etree.parse(str(f))
    words = lambda s: re.findall(r"\w+", s.replace("\u0323", ""))   # the dot below an unclear letter is drawn by the view
    want = words(" ".join(t for t in src.xpath("//t:text//text()[not(ancestor::t:note)]", namespaces={"t": TEI[1:-1]})))
    got = words(" ".join(render(f).xpath("//div[contains(@class,'tx-text')]//text()[not(ancestor::*[contains(@class,'tx-pb') or contains(@class,'tx-ms') or contains(@class,'tx-nref') or contains(@class,'tx-l__n')])]")))
    # gaps and line numbers are drawn by the view, so compare as multisets of the source words
    from collections import Counter
    missing = Counter(want) - Counter(got)
    assert sum(missing.values()) == 0, list(missing.items())[:10]


def test_reader_xsl_gives_the_text_only(render):
    """reader.xsl: the text and the entries of the notes, no metadata, counts or outline (those are in reader-panels.xsl)."""
    page = render(SAMPLES[0])
    assert page.xpath("//div[contains(@class,'tx-text')]") and page.xpath("//div[contains(@class,'tx-rail')]")
    assert not page.xpath("//*[contains(@class,'tx-meta') or contains(@class,'tx-feat') or contains(@class,'tx-toc')]")


def test_panels_stylesheet_adds_them():
    with PySaxonProcessor(license=False) as proc:
        exe = proc.new_xslt30_processor().compile_stylesheet(stylesheet_file=str(ROOT / "reader/xsl/reader-panels.xsl"))
        page = etree.fromstring(exe.transform_to_string(source_file=str(SAMPLES[0])).encode("utf-8"), etree.HTMLParser(encoding="utf-8"))
    assert page.xpath("//*[contains(@class,'tx-meta')]") and page.xpath("//*[contains(@class,'tx-feat')]")
