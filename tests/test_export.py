"""Plain-text and Elasticsearch exports (xsl/export): notes are never part of the text."""
import json
import re
from pathlib import Path

import pytest
import saxonche

ROOT = Path(__file__).resolve().parent.parent
SAMPLES = ROOT / "reader" / "samples"
NAMES = ["pinche-wauchier", "iber-verse", "digiliblt-poem", "sophocles-electra", "pta-supplied"]


@pytest.fixture(scope="module")
def proc():
    return saxonche.PySaxonProcessor(license=False)


def run(proc, xsl, sample, **params):
    ex = proc.new_xslt30_processor().compile_stylesheet(stylesheet_file=str(ROOT / "xsl" / "export" / xsl))
    for k, v in params.items():
        ex.set_parameter(k, proc.make_string_value(v))
    return ex.transform_to_string(source_file=str(SAMPLES / f"{sample}.xml"))


def note_texts(sample):
    from lxml import etree
    t = etree.parse(str(SAMPLES / f"{sample}.xml"))
    ns = {"t": "http://www.tei-c.org/ns/1.0"}
    out = []
    for n in t.xpath("//t:text//t:note", namespaces=ns):
        s = " ".join("".join(n.itertext()).split())
        if len(s) > 25:
            out.append(s)
    return out


@pytest.mark.parametrize("sample", NAMES)
def test_notes_are_not_in_the_text(proc, sample):
    for sigla in ("no", "yes"):
        text = " ".join(run(proc, "tei-to-text.xsl", sample, sigla=sigla).split())
        for n in note_texts(sample):
            assert n not in text, n[:60]


def test_note_content_of_the_example_is_really_absent(proc):
    text = run(proc, "tei-to-text.xsl", "pinche-wauchier")
    assert "Saint Brice de Tours" not in text and "Hongrie" not in text
    assert "Quant seinz Brices" in " ".join(text.split())        # the name the note is about stays


def test_one_reading_and_words_joined_across_line_breaks(proc):
    text = run(proc, "tei-to-text.xsl", "pinche-wauchier")
    assert "vie de mon signeur seint Brice" in " ".join(text.split())   # expan and reg kept, lb inside words
    assert "<" not in text


def test_sigla_are_optional(proc):
    plain = run(proc, "tei-to-text.xsl", "digiliblt-poem")
    marked = run(proc, "tei-to-text.xsl", "digiliblt-poem", sigla="yes")
    assert "[" not in plain and "[" in marked
    assert re.search(r"\[\.\d+\]|\[---\]", marked)


def test_elastic_document(proc):
    doc = json.loads(run(proc, "tei-to-elastic.xsl", "iber-verse", id="x:1", ref="1", meta='{"author": "A"}'))
    assert doc["id"] == "x:1" and doc["author"] == "A" and doc["verse"] is True
    assert doc["words"] > 100 and "Ay de mi triste cuytado" in doc["text"]


def test_no_break_spaces_are_plain_spaces(proc):
    text = run(proc, "tei-to-text.xsl", "pinche-wauchier")
    assert " " not in text and "  " not in text
