# One source: odd/biblissima.odd.  `make` builds the schema and the website; `make test` checks everything.
PY = .venv/bin/python

.PHONY: all schema site test serve venv clean xsl
all: site

venv:                ## once: python environment (also needs Java for jing, only for validation)
	python3 -m venv .venv && .venv/bin/pip install -q saxonche pyyaml lxml pytest

schema:              ## odd/biblissima.odd -> out/biblissima.rng, .sch (+ allow-lists for the adapters)
	$(PY) scripts/build.py

site: schema         ## the documentation website in _site/ (French + English)
	$(PY) scripts/make_site.py

test: schema
	$(PY) -m pytest -q tests

xsl: schema          ## adapt every test file and render HTML (out/html)
	$(PY) scripts/render.py

serve: site          ## preview the site on http://127.0.0.1:8080
	python3 -m http.server 8080 -d _site

clean:
	rm -rf out _site
