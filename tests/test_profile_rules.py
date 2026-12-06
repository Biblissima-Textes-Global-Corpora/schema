"""Targeted checks on the compiled schema: each restriction the choices promise really holds."""
import sys, tempfile
from pathlib import Path
import pytest

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / "scripts"))
import validate

BASE = ROOT / "out/biblissima"
pytestmark = pytest.mark.skipif(not BASE.with_suffix(".rng").exists(), reason="run `make rng` first")

HEADER = """<teiHeader><fileDesc><titleStmt><title>T</title><author>A</author>
<respStmt><resp key="encoding">enc</resp><name type="person">P</name></respStmt></titleStmt>
<publicationStmt><publisher>X</publisher><availability><licence target="https://creativecommons.org/licenses/by/4.0/">CC BY</licence></availability></publicationStmt>
<sourceDesc><bibl><title>T</title></bibl></sourceDesc></fileDesc>
<encodingDesc><refsDecl><citeStructure unit="chapter" match="/TEI/text/body/div/div" use="@n"/></refsDecl></encodingDesc>
<profileDesc><langUsage><language ident="la">la</language></langUsage></profileDesc>
<revisionDesc><change when="2026-01-01" who="#me">x</change></revisionDesc></teiHeader>"""

def whole(body_xml, header=HEADER):
    return '<TEI xmlns="http://www.tei-c.org/ns/1.0">%s<text><body>%s</body></text></TEI>' % (header, body_xml)

def doc(body, header=HEADER):
    return ('<TEI xmlns="http://www.tei-c.org/ns/1.0">%s<text><body><div type="edition" xml:lang="la">'
            '<div type="textpart" subtype="chapter" n="1">%s</div></div></body></text></TEI>' % (header, body))

def problems(xml):
    with tempfile.NamedTemporaryFile("w", suffix=".xml", delete=False) as fh:
        fh.write(xml)
    return [m for _, m in validate.validate(BASE, [fh.name])[fh.name] if not validate.is_warning(m)]

@pytest.mark.parametrize("body", [
    '<div type="anything-i-like" subtype="whatever" n="1"><p>x</p></div>',          # div/@type and @subtype are free text
    '<div type="edition"><p>x</p></div><div type="translation"><p>y</p></div>',      # no "exactly one edition div" rule
    '<p>x</p>',                                                                      # TEI allows paragraph-level content directly in body
    '<head>T</head><p>x</p><div type="a"><p>y</p></div><div type="b"><p>z</p></div>', # content, then divs
    '<div type="a"><div type="b"><p>x</p></div><div type="c"><p>y</p></div></div>',  # nested divs
])
def test_free_structure(body):
    assert problems(whole(body)) == []

@pytest.mark.parametrize("body", [
    '<div type="a"><p>x</p></div><p>y</p>',                    # content after a div (also refused by TEI)
    '<p>x</p><div type="a"><p>y</p></div><p>z</p>',
    '<div type="a"><div type="b"><p>x</p></div><p>y</p></div>',
    '',                                                        # empty body
])
def test_content_never_follows_a_division(body):
    assert problems(whole(body))

def test_div_still_needs_a_type():
    assert problems(whole('<div><p>x</p></div>'))

def test_baseline_is_valid():
    assert problems(doc("<p>Gallia est omnis <hi rend=\"italic\">divisa</hi>.</p>")) == []

@pytest.mark.parametrize("snippet,why", [
    ('<p><app><lem>a</lem><rdg>b</rdg></app></p>', "apparatus is deferred"),
    ('<p><seg type="ex">x</seg></p>', "seg type not in the closed list"),
    ('<p><seg>x</seg></p>', "seg without type"),
    ('<p><hi rend="ital">x</hi></p>', "rend alias"),
    ('<p><foreign xml:lang="greek">x</foreign></p>', "invalid language code"),
    ('<p><gap reason="blah"/></p>', "gap reason closed"),
    ('<p><choice><reg>b</reg></choice></p>', "choice with a single reading"),
    ('<p><choice><sic>a</sic><corr>b</corr></choice></p>', "sic next to corr"),
    ('<p><choice><abbr>a</abbr><expan>b</expan></choice></p>', "abbr next to expan"),
    ('<p><choice><orig>a</orig><reg>b</reg></choice></p>', "orig next to reg"),
    ('<p><sic>a</sic></p>', "sic alone"),
    ('<p><lb type="paragraph"/>x</p>', "lb as paragraph separator"),
    ('<p><milestone unit="para" n="1"/></p>', "milestone unit alias"),
    ('<p><w>x</w></p>', "tokens are off"),
    ('<p><persName>x</persName></p>', "persName no longer exists"),
    ('<p><placeName>x</placeName></p>', "placeName no longer exists"),
    ('<p><orgName>x</orgName></p>', "orgName no longer exists"),
    ('<p><name>x</name></p>', "name needs a type"),
    ('<p><name type="city">x</name></p>', "name type is closed"),
    ('<p><g ref="#x"/></p>', "g is not allowed"),
    ('<p><caesura/></p>', "caesura is not allowed"),
    ('<p><origDate when="1200"/></p>', "origDate is not allowed"),
    ('<p><note type="margial">x</note></p>', "note type typo"),
    ('<p><name type="person">x</name><note type="person">x</note></p>', "person note needs @target"),
    ('<listPerson/>', "no listPerson in the text"),
    ('<p><note type="editorial">a<note type="editorial">b</note></note></p>', "note inside note"),
    ('<p><hi rend="italic"><note type="editorial">a</note></hi></p>', "note inside a phrase"),
    ('<p><name type="person" ref="https://x.org/1"><note type="editorial">a</note>M</name></p>', "note inside a name"),
    ('<p rend="italic">x</p>', "rend only exists on hi"),
    ('<p style="color:red">x</p>', "no style attribute"),
    ('<p><hi rend="italic" rendition="#r">x</hi></p>', "no rendition attribute"),
    ('<div type="chapter"><p>a</p><choice><reg>a</reg><corr>b</corr></choice></div>', "choice directly in a div"),
])
def test_rejected(snippet, why):
    assert problems(doc(snippet)), why

@pytest.mark.parametrize("snippet", [
    '<p><choice><reg>v</reg><corr>c</corr></choice> <choice><orig>u</orig><abbr>d</abbr></choice></p>',
    '<p><corr>a</corr> <expan>b</expan> <supplied reason="lost">c</supplied> <gap reason="lost"/></p>',
    '<p><name type="person" xml:id="p1" ref="https://viaf.org/viaf/1">M</name><note type="person" target="#p1">Bishop.</note></p>',
    '<lg type="couplet"><l n="1">a</l><l n="2">b</l></lg>',
    '<p><name type="place" ref="https://pleiades.stoa.org/places/1">Roma</name> <name type="org">Ordo</name></p>',
])
def test_accepted(snippet):
    assert problems(doc(snippet)) == []

def test_xml_base_forbidden():
    assert problems(doc("<p>x</p>").replace('<div type="edition"', '<div xml:base="http://x/" type="edition"'))

def test_cts_urn_forbidden():
    assert problems(doc("<p>x</p>").replace('type="edition" xml:lang="la"', 'type="edition" n="urn:cts:latinLit:x.y" xml:lang="la"'))

def test_header_rules():
    assert problems(doc("<p>x</p>", HEADER.replace("<respStmt><resp key=\"encoding\">enc</resp><name type=\"person\">P</name></respStmt>", "")))
    assert problems(doc("<p>x</p>", HEADER.replace("<sourceDesc><bibl><title>T</title></bibl></sourceDesc>", "<sourceDesc><p>free text</p></sourceDesc>")))
    assert problems(doc("<p>x</p>", HEADER.replace("<refsDecl>", "<refsDecl n='x'>").replace('<citeStructure unit="chapter" match="/TEI/text/body/div/div" use="@n"/>', "<cRefPattern matchPattern='a' replacementPattern='b'/>")))
