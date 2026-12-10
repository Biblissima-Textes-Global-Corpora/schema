# Biblissima TEI profile

One restrictive TEI schema for ancient and medieval texts. It says what you can, and cannot, put in a file.

**Everything comes from one file: [`odd/biblissima.odd`](odd/biblissima.odd).** It holds the documentation (French and English),
the schema (elements, content models, attributes, Schematron rules) and the examples. From it we build:

- the schema: `out/biblissima.rng` and `out/biblissima.sch`;
- the documentation website (French and English) in `_site/`, with a browsable "what is allowed where" tree and a helper that
  generates a starter XSL stylesheet for your own corpus.

## Build

```
make venv    # once (Python environment; Java is only needed to run jing in the tests)
make         # schema + website
make test
make serve   # preview on http://127.0.0.1:8080
```

Everything the build needs (TEI Stylesheets, TEI P5 source, Schematron XSLT, jing) is in `vendor/`.

## Changing the schema

- Each encoding choice is a `<div type="choice">` with a French and an English text, examples and a `<specGrp>` holding its exact specification.
- The `<schemaSpec>` at the end of the ODD switches choices on. **To disable a choice, or postpone it, comment its `<specGrpRef>` line**
  (e.g. `<!-- FOR LATER: <specGrpRef target="#spec.editorial.app"/> -->`). The critical apparatus is switched off that way.
- Schematron messages are written "français / English". Documentation texts exist in both languages (`xml:lang`); the tests check that none is missing.

## Adapters

`xsl/common/normalize.xsl` turns a TEI file into the profile (header, closed lists, undeclared attributes removed, rules applied);
`xsl/adapters/` has one stylesheet per corpus that adds what is specific to it. The website has a page that generates a starter adapter from a sample of your XML.
Modules in `xsl/modules/` can be imported by an adapter: `lists-to-notes.xsl` turns header `listPerson` / `listPlace` (and `persName ref="#id"` mentions) into a note next to the first mention of each person or place.

The normaliser works in two passes: `common/normalize.xsl` (header, closed lists, attribute filtering, duets) then `common/repair.xsl` (content models: notes and line breaks that a place refuses move after their host, blocks inside `p` split it, loose text in a `div` goes in an `ab`, blocks after a `div` move into it). Duets keep one reading and its tag: `sic`+`corr` → `corr`, `orig`+`reg`/`norm` → `reg`, `abbr`+`expan` → `expan`. Citation schemes are kept equivalent for HookTest: every `refsDecl/citeStructure` is preserved, `cRefPattern` is converted to `citeStructure`, `xml:base` roots are dropped, and `@match`/`@use` follow any value the adapter normalises.

Check a corpus end to end (adapter, RNG, Schematron, HookTest equivalence; needs [HookTest v2](https://github.com/cllg-project/hooktest) in `../hooktest2/env` or `$HOOKTEST_ENV`):

```
.venv/bin/python scripts/check_corpus.py <corpus> --n 30     # sample;  --all for every file
.venv/bin/python scripts/hooktest_equiv.py before.xml after.xml
```
`xsl/common/allowed-elements.xsl` is generated from the ODD. HTML rendering: `xsl/common/biblissima-to-html.xsl` with the separate stylesheets in `css/`.

## Reading view (proof of concept)

`reader/` shows texts adapted to the profile with the poc-front design (`tokens.css`, `base.css`): one XSL
(`reader/xsl/reader.xsl`: the text and the entries of its notes, nothing else; `reader/xsl/reader-panels.xsl` adds the metadata, counts and outline of the demo pages), one stylesheet (`reader/assets/reader.css`) and a small script. 18 samples chosen from
the repositories (Greek and Latin drama, verse and prose, medieval French and Iberian texts, manuscript
transcriptions, fragments) are listed in `reader/samples.json`; their adapted TEI is in `reader/samples/`.
Corrections, regularisations, abbreviations, supplied text, gaps, additions, deletions, stage directions and editorial
notes are marked in the text and explained in a margin column; a legend jumps from one occurrence to the next (‹ ›).

    make reader          # builds reader/site (open reader/site/index.html, or `make serve-reader`)
    make reader ADAPT=--adapt   # run the adapters again from corpora/ first

The profile keeps one reading per duet, so the margin says "corrected" or "expanded" but cannot show the original.

## Layout

```
odd/biblissima.odd        the single source
scripts/                  build.py (ODD -> schema), make_site.py (ODD -> website), validate.py, adapt.py, render.py
xsl/  css/                adapters, normaliser, HTML rendering and its CSS
docs-site/                CSS and JavaScript of the website
tests/                    ODD, schema rules, adapters on test files (tests/fixtures)
vendor/                   third-party tools (see vendor/README.md)
```
