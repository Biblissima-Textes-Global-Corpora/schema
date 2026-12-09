#!/usr/bin/env python3
"""Documentation website (static, French + English) built from odd/biblissima.odd and the compiled schema.

  python3 scripts/make_site.py        (after scripts/build.py)        ->  _site/

Nothing is written twice: prose, examples and rules come from the ODD; "what is allowed where" comes from the compiled RelaxNG.
"""
import html, json, re, shutil, sys
from pathlib import Path
from lxml import etree

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "_site"
TEI = "http://www.tei-c.org/ns/1.0"
NS = {"t": TEI, "s": "http://purl.oclc.org/dsdl/schematron", "eg": "http://www.tei-c.org/ns/Examples"}
XML = "{http://www.w3.org/XML/1998/namespace}"
T = "{%s}" % TEI
e = html.escape
LANGS = ("fr", "en")

UI = {
    "en": {"brand": "Biblissima TEI profile", "tag": "What you can, and cannot, put in a file", "search": "Search…",
           "guide": "Guide", "choices": "Encoding choices", "tools": "Tools", "overview": "Overview", "model": "The model", "allowed": "What is allowed where",
           "genres": "Genres", "adapt": "Adapt your corpus", "build": "Maintaining the ODD", "schema": "Schema files", "prev": "Previous", "next": "Next",
           "st": {"on": "allowed", "off": "not allowed", "later": "for later", "planned": "planned"}, "elements": "Elements", "attributes": "Attributes", "rules": "Rules checked by the schema",
           "good": "valid", "bad": "invalid", "required": "required", "free": "free text", "tei_default": "as in TEI", "use": "Choices to use", "cite": "Citation", "advice": "Advice",
           "classes": "Classes", "class": "Class", "members": "Members", "desc": "Description", "removed": "TEI classes removed", "content": "Content", "element": "Element",
           "text": "text", "empty": "empty", "files": "Downloads", "other_lang": "Français", "open_in": "in", "root": "Root"},
    "fr": {"brand": "Profil TEI Biblissima", "tag": "Ce qu'on peut, et ne peut pas, mettre dans un fichier", "search": "Chercher…",
           "guide": "Guide", "choices": "Choix d'encodage", "tools": "Outils", "overview": "Vue d'ensemble", "model": "Le modèle", "allowed": "Ce qui est permis, et où",
           "genres": "Genres", "adapt": "Adapter votre corpus", "build": "Maintenir l'ODD", "schema": "Fichiers du schéma", "prev": "Précédent", "next": "Suivant",
           "st": {"on": "permis", "off": "non permis", "later": "pour plus tard", "planned": "prévu"}, "elements": "Éléments", "attributes": "Attributs", "rules": "Règles vérifiées par le schéma",
           "good": "valide", "bad": "invalide", "required": "obligatoire", "free": "texte libre", "tei_default": "comme en TEI", "use": "Choix à employer", "cite": "Citation", "advice": "Conseils",
           "classes": "Classes", "class": "Classe", "members": "Membres", "desc": "Description", "removed": "Classes TEI supprimées", "content": "Contenu", "element": "Élément",
           "text": "texte", "empty": "vide", "files": "Téléchargements", "other_lang": "English", "open_in": "dans", "root": "Racine"},
}
GROUPS = ["header", "structure", "layout", "editorial", "inline", "notes"]


# --------------------------------------------------------------------------- reading the ODD
def lang_of(el):
    return el.get(XML + "lang")


def inner(el):
    """text of an ODD element as HTML: <gi>/<att> become <code>."""
    out = [e(el.text or "")]
    for c in el:
        if not isinstance(c.tag, str):
            out.append(e(c.tail or ""))
            continue
        name = etree.QName(c).localname
        txt = e("".join(c.itertext()))
        out.append("<code>%s</code>" % (("@" + txt) if name == "att" else txt) if name in ("gi", "att") else txt)
        out.append(e(c.tail or ""))
    return "".join(out)


def plain(el):
    return " ".join("".join(el.itertext()).split())


class Odd:
    def __init__(self, path):
        self.tree = etree.parse(str(path))
        r = self.tree.getroot()
        self.root = r
        self.body = r.find(".//t:body", NS)
        self.schema = r.find(".//t:schemaSpec", NS)
        self.status = self._status()
        self.choices = []
        for d in r.xpath("//t:div[@type='choice']", namespaces=NS):
            self.choices.append(Choice(self, d))
        self.by_id = {c.id: c for c in self.choices}

    def _status(self):
        st = {}
        for n in self.schema:
            if isinstance(n.tag, str) and etree.QName(n).localname == "specGrpRef":
                st[n.get("target")[len("#spec."):]] = "on"
            elif not isinstance(n.tag, str):  # a comment: switched off
                m = re.search(r"(FOR LATER|PLANNED|OFF)\s*:\s*<specGrpRef target=\"#spec\.([\w.]+)\"", n.text or "")
                if m:
                    st[m.group(2)] = {"FOR LATER": "later", "PLANNED": "planned", "OFF": "off"}[m.group(1)]
        return st

    def langs(self, el, tag):
        return {lang_of(x): x for x in el.findall("t:" + tag, NS) if lang_of(x)}

    def div(self, xmlid):
        r = self.root.xpath("//t:div[@xml:id=$i]", i=xmlid, namespaces=NS)
        return r[0] if r else None


class Choice:
    def __init__(self, odd, d):
        self.id = d.get(XML + "id")
        self.group = self.id.split(".")[0]
        self.div = d
        self.status = odd.status.get(self.id, "off")
        self.head = {lang_of(h): plain(h) for h in d.findall("t:head", NS)}
        self.paras = {l: [p for p in d.findall("t:p", NS) if lang_of(p) == l] for l in LANGS}
        self.examples = [(x.get("valid"), x) for x in d.findall("t:p/eg:egXML", NS)]
        g = d.find("t:specGrp", NS)
        self.spec = g
        self.elements = [x.get("key") for x in g.findall("t:elementRef", NS)] + [x.get("ident") for x in g.findall("t:elementSpec", NS) if x.get("ident") not in [y.get("key") for y in g.findall("t:elementRef", NS)]]
        self.specs = {x.get("ident"): x for x in g.findall("t:elementSpec", NS)}

    def attributes(self):
        """(element, attribute, required, values) declared by this choice (global attributes excluded)."""
        out = []
        for el, sp in self.specs.items():
            for a in sp.findall("t:attList/t:attDef", NS):
                if a.get("mode") == "delete":
                    continue
                vals = [v.get("ident") for v in a.findall("t:valList/t:valItem", NS)]
                dt = a.find("t:datatype/t:dataRef", NS)
                out.append((el, a.get("ident"), a.get("usage") == "req", vals, (dt.get("key") or dt.get("name")) if dt is not None else None))
        return out

    def rules(self, lang):
        out = []
        for a in self.spec.iterfind(".//s:assert", NS):
            m = (a.text or "").strip()
            fr, _, en = m.partition(" / ")
            out.append(fr if lang == "fr" else (en or fr))
        return out


def eg_html(x):
    s = etree.tostring(x, encoding="unicode", with_tail=False)
    s = re.sub(r"^<[^>]+>", "", s)
    s = re.sub(r"</[^>]+>$", "", s)
    s = re.sub(r'\sxmlns(:\w+)?="[^"]+"', "", s)
    return e(s.strip())


# --------------------------------------------------------------------------- pages
def content_text(cx, u):
    """plain summary of an ODD <content>"""
    if cx.find("t:empty", NS) is not None:
        return u["empty"]
    def refs(n):
        out = []
        for c in n:
            nm = etree.QName(c).localname if isinstance(c.tag, str) else ""
            if nm == "textNode":
                out.append(u["text"])
            elif nm in ("elementRef", "classRef"):
                out.append(c.get("key"))
        return out
    alt = cx.find("t:alternate", NS)
    if alt is not None:
        return " · ".join(refs(alt))
    seq = cx.find("t:sequence", NS)
    parts = []
    for c in seq:
        nm = etree.QName(c).localname
        q = {("0", "1"): "?", ("0", "unbounded"): "*", ("1", "unbounded"): "+"}.get((c.get("minOccurs", "1"), c.get("maxOccurs", "1")), "")
        if nm == "alternate":
            parts.append("(" + " | ".join(refs(c)) + ")" + q)
        else:
            parts.append(c.get("key") + q)
    return " , ".join(parts)


def build_pages(odd, lang, info):
    u = UI[lang]
    P = []

    def dv(lst):
        return {lang_of(x): x for x in lst}

    # ---- overview
    intro = odd.div("intro")
    h = {lang_of(x): x for x in intro.findall("t:head", NS)}[lang]
    body = ["<h1>%s</h1>" % inner(h)]
    for p in intro.findall("t:p", NS):
        if lang_of(p) == lang:
            body.append("<p class='lead'>%s</p>" % inner(p) if p.get("rend") == "lead" else ("<h2>%s</h2>" % inner(p) if p.get("rend") == "principles-head" else "<p>%s</p>" % inner(p)))
    for lst in intro.findall("t:list", NS):
        if lang_of(lst) == lang:
            body.append("<ul>%s</ul>" % "".join("<li>%s</li>" % inner(i) for i in lst.findall("t:item", NS)))
    later = [c for c in odd.choices if c.status in ("later", "planned")]
    if later:
        body.append("<div class='callout'><b>%s</b> %s</div>" % (u["st"]["later"].capitalize() + " :" if lang == "fr" else u["st"]["later"].capitalize() + ":",
                                                                  ", ".join("<a href='%s.html#%s'>%s</a>" % (c.group, c.id, e(c.head[lang])) for c in later)))
    body.append("<h2>%s</h2><div class='cards'>%s</div>" % ("Par où commencer" if lang == "fr" else "Where to start", "".join(
        "<a href='%s.html'><b>%s</b><span>%s</span></a>" % (slug, e(t), e(d)) for slug, t, d in [
            ("allowed", u["allowed"], "Explorer l'arbre des éléments, leurs attributs et leurs enfants." if lang == "fr" else "Browse the tree of elements, their attributes and children."),
            ("header", group_title(odd, "header", lang)[0], group_title(odd, "header", lang)[1]),
            ("editorial", group_title(odd, "editorial", lang)[0], group_title(odd, "editorial", lang)[1]),
            ("adapt", u["adapt"], "Générer une feuille XSL de départ pour votre corpus." if lang == "fr" else "Generate a starter XSL stylesheet for your corpus."),
        ])))
    P.append(("index", "guide", u["overview"], "".join(body)))

    # ---- model
    md = odd.div("model")
    mh = dv(md.findall("t:head", NS))[lang]
    mp = [p for p in md.findall("t:p", NS) if lang_of(p) == lang]
    grp = md.find("t:specGrp", NS)
    removed = [c.get("ident") for c in grp.findall("t:classSpec", NS) if c.get("mode") == "delete"]
    ours = [c for c in grp.findall("t:classSpec", NS) if c.get("mode") == "add" and c.get("type") == "model"]
    members = {}
    for ch in odd.choices:
        for el, sp in ch.specs.items():
            for m in sp.findall("t:classes/t:memberOf", NS):
                if m.get("mode") == "add" and m.get("key", "").startswith("bib."):
                    members.setdefault(m.get("key"), []).append(el)
    rows = "".join("<tr><td><code>%s</code></td><td>%s</td><td>%s</td></tr>" % (c.get("ident"), e(plain({lang_of(d): d for d in c.findall("t:desc", NS)}[lang])),
                                                                              " ".join("<code>%s</code>" % m for m in sorted(members.get(c.get("ident"), [])))) for c in ours)
    crow = []
    for ch in odd.choices:
        for el, sp in sorted(ch.specs.items()):
            cx = sp.find("t:content", NS)
            if cx is not None:
                crow.append("<tr><td><code>%s</code></td><td>%s</td></tr>" % (el, e(content_text(cx, u))))
    P.append(("model", "guide", u["model"], "<h1>%s</h1>%s<h2>%s</h2><p>%s</p><h2>%s</h2><table><tr><th>%s</th><th>%s</th><th>%s</th></tr>%s</table><h2>%s</h2><table><tr><th>%s</th><th>%s</th></tr>%s</table>" % (
        inner(mh), "".join("<p>%s</p>" % inner(p) for p in mp), u["removed"], " ".join("<code>%s</code>" % c for c in removed),
        u["classes"], u["class"], u["desc"], u["members"], rows, u["content"], u["element"], u["content"], "".join(crow))))

    # ---- groups
    for g in GROUPS:
        items = [c for c in odd.choices if c.group == g]
        gt, gd = group_title(odd, g, lang)
        html_ = ["<h1>%s</h1><p class='lead'>%s</p>" % (e(gt), e(gd))]
        for c in items:
            html_.append(choice_html(c, lang, u))
        P.append((g, "choices", gt, "".join(html_)))

    # ---- allowed (JS)
    P.append(("allowed", "tools", u["allowed"], "<h1>%s</h1>%s<div id='browser' data-lang='%s' data-root='TEI'></div><noscript>JavaScript is required.</noscript>"
              "<script src='../assets/schema-data.js'></script><script src='../assets/allowed.js'></script>" % (
                  e(u["allowed"]), "<p class='lead'>%s</p>" % ("Chaque élément du schéma : ce qu'il peut contenir, où il peut apparaître, ses attributs et leurs valeurs. Cliquez pour descendre dans l'arbre." if lang == "fr"
                                                                else "Every element of the schema: what it may contain, where it may appear, its attributes and their values. Click to walk down the tree."), lang)))

    # ---- genres
    gd = odd.div("genres")
    gh = ["<h1>%s</h1>" % u["genres"]] + ["<p class='lead'>%s</p>" % inner(p) for p in gd.findall("t:p", NS) if lang_of(p) == lang]
    for g in gd.findall("t:div", NS):
        gid = g.get(XML + "id")
        head = dv(g.findall("t:head", NS))[lang]
        ps = [p for p in g.findall("t:p", NS) if lang_of(p) == lang]
        gh.append("<section class='choice on' id='%s'><header><h3>%s</h3></header>" % (gid, inner(head)))
        gh.append("<p class='summary'>%s</p>" % inner(ps[0]))
        uses = [r.get("target")[1:] for r in g.findall("t:list/t:item/t:ref", NS)]
        gh.append("<dl class='meta'><dt>%s</dt><dd>%s</dd>" % (u["use"], " ".join("<a href='%s.html#%s'>%s</a>" % (odd.by_id[i].group, i, e(odd.by_id[i].head[lang])) for i in uses if i in odd.by_id)))
        for p in ps[1:]:
            gh.append("<dt>%s</dt><dd>%s</dd>" % (u["cite"] if p.get("rend") == "cite" else u["advice"], inner(p)))
        gh.append("</dl>")
        x = g.find("t:p/eg:egXML", NS)
        if x is not None:
            gh.append("<pre class='good'><code>%s</code></pre>" % eg_html(x))
        gh.append("</section>")
    P.append(("genres", "guide", u["genres"], "".join(gh)))

    # ---- adapt
    P.append(("adapt", "tools", u["adapt"], adapt_page(lang, u)))

    # ---- build
    P.append(("build", "tools", u["build"], build_page(lang, u)))

    # ---- schema files
    files = [("biblissima.rng", "RELAX NG", "Validation de la structure." if lang == "fr" else "Structural validation."),
             ("biblissima.sch", "Schematron", "Règles de contexte, langues, licence." if lang == "fr" else "Context rules, languages, licence."),
             ("biblissima.odd", "ODD", "La source : documentation et schéma." if lang == "fr" else "The source: documentation and schema."),
             ("odd-reference.html", "ODD", "Référence générée par les feuilles TEI." if lang == "fr" else "Reference generated by the TEI Stylesheets.")]
    P.append(("schema", "tools", u["schema"], "<h1>%s</h1><table>%s</table><h2>%s</h2><pre><code>java -jar jing.jar biblissima.rng %s</code></pre>" % (
        u["schema"], "".join("<tr><td><a href='../schema/%s'>%s</a></td><td>%s</td><td>%s</td></tr>" % (f, f, n, d) for f, n, d in files),
        "Valider un fichier" if lang == "fr" else "Validate a file", "mon-fichier.xml" if lang == "fr" else "my-file.xml")))
    return P


def group_title(odd, g, lang):
    d = odd.div("group." + g)
    hs = {lang_of(x): plain(x) for x in d.findall("t:head", NS)}
    ps = {lang_of(x): plain(x) for x in d.findall("t:p", NS)}
    return hs[lang], ps[lang]


def choice_html(c, lang, u):
    st = c.status
    out = ["<section class='choice %s' id='%s'><header><h3>%s</h3><span class='badge %s'>%s</span></header>" % (st, c.id, e(c.head[lang]), st, u["st"][st])]
    for i, p in enumerate(c.paras[lang]):
        out.append("<p%s>%s</p>" % (" class='summary'" if i == 0 else "", inner(p)))
    meta = []
    shown = c.elements
    if shown:
        meta.append("<dt>%s</dt><dd>%s</dd>" % (u["elements"], " ".join("<code>%s</code>" % x for x in shown)))
    atts = c.attributes()
    if atts:
        rows = []
        for el, a, req, vals, dt in atts:
            rows.append("<code>%s/@%s</code>%s %s" % (el, a, " <em>(%s)</em>" % u["required"] if req else "",
                                                       (": " + " | ".join("<code>%s</code>" % v for v in vals)) if vals else ("<span class='muted'>— %s</span>" % (dt or u["tei_default"]))))
        meta.append("<dt>%s</dt><dd>%s</dd>" % (u["attributes"], "<br>".join(rows)))
    rules = c.rules(lang)
    if rules:
        meta.append("<dt>%s</dt><dd>%s</dd>" % (u["rules"], "<br>".join(e(r) for r in rules)))
    if meta:
        out.append("<dl class='meta'>%s</dl>" % "".join(meta))
    for valid, x in c.examples:
        out.append("<pre class='%s' data-label='%s'><code>%s</code></pre>" % ("good" if valid == "true" else "bad", u["good"] if valid == "true" else u["bad"], eg_html(x)))
    out.append("</section>")
    return "".join(out)


def adapt_page(lang, u):
    fr = lang == "fr"
    intro = ("<p class='lead'>Collez ou chargez un échantillon de vos fichiers XML : l'outil liste ce que le schéma n'accepte pas (éléments et attributs), vous choisissez quoi en faire, et il génère une feuille XSL de départ pour votre corpus.</p>"
             "<p>Tout se passe dans votre navigateur : vos fichiers ne sont envoyés nulle part.</p>" if fr else
             "<p class='lead'>Paste or load a sample of your XML files: the tool lists what the schema does not accept (elements and attributes), you choose what to do with each, and it generates a starter XSL stylesheet for your corpus.</p>"
             "<p>Everything runs in your browser: your files are not sent anywhere.</p>")
    how = ("<h2>Utiliser la feuille générée</h2><p>La feuille importe <code>normalize.xsl</code> (le normaliseur commun du dépôt), qui s'occupe déjà de ce que le schéma impose partout : en-tête, listes fermées, suppression des attributs non déclarés. Votre feuille ne contient que ce qui est propre à votre corpus.</p>"
           "<pre><code>java -jar saxon.jar -xsl:mon-corpus-to-biblissima.xsl -s:source.xml -o:adapte.xml</code></pre>" if fr else
           "<h2>Using the generated stylesheet</h2><p>The stylesheet imports <code>normalize.xsl</code> (the repository's common normaliser), which already handles what the schema requires everywhere: the header, closed lists, removal of undeclared attributes. Your stylesheet only holds what is specific to your corpus.</p>"
           "<pre><code>java -jar saxon.jar -xsl:my-corpus-to-biblissima.xsl -s:source.xml -o:adapted.xml</code></pre>")
    labels = json.dumps({"files": "Fichiers XML" if fr else "XML files", "paste": "…ou collez du XML" if fr else "…or paste XML", "run": "Analyser" if fr else "Analyse",
                         "elements": "Éléments non permis" if fr else "Elements not allowed", "attributes": "Attributs non permis" if fr else "Attributes not allowed",
                         "ok": "Tout est déjà permis." if fr else "Everything is already allowed.", "unwrap": "garder le contenu (retirer la balise)" if fr else "keep the content (drop the tag)",
                         "drop": "supprimer avec son contenu" if fr else "delete with its content", "rename": "renommer en" if fr else "rename to", "keep": "supprimer l'attribut" if fr else "drop the attribute",
                         "count": "occurrences" if fr else "occurrences", "xsl": "Feuille XSL générée" if fr else "Generated XSL", "download": "Télécharger" if fr else "Download",
                         "path": "Chemin de normalize.xsl" if fr else "Path to normalize.xsl", "standalone": "Feuille autonome (sans normalize.xsl)" if fr else "Standalone stylesheet (without normalize.xsl)",
                         "lists": "Listes de personnes, lieux et organisations de l'en-tête → notes à côté des noms (module lists-to-notes.xsl)" if fr else "Header lists of people, places and organisations → notes next to the names (module lists-to-notes.xsl)",
                         "parse": "XML mal formé :" if fr else "Malformed XML:", "in": "dans" if fr else "in", "only": "Tout est permis, il ne reste rien à adapter." if fr else "Everything is allowed: nothing to adapt."}, ensure_ascii=False)
    return ("<h1>%s</h1>%s<div id='adapter' data-lang='%s' data-labels='%s'></div>%s<script src='../assets/schema-data.js'></script><script src='../assets/adapt.js'></script>" %
            (e(u["adapt"]), intro, lang, e(labels, quote=True), how))


def build_page(lang, u):
    fr = lang == "fr"
    return ("<h1>%s</h1>" % u["build"] + (
        "<p class='lead'>Une seule source : <code>odd/biblissima.odd</code>. Le schéma, la documentation et ce site en sont tous dérivés.</p>"
        "<h2>Construire</h2><pre><code>make venv   # une fois\nmake        # schéma (out/biblissima.rng, .sch) + site (_site/)\nmake test</code></pre>"
        "<h2>Activer ou désactiver un choix</h2><p>Dans le <code>schemaSpec</code> à la fin de l'ODD, un choix est actif quand sa ligne <code>&lt;specGrpRef target=\"#spec.…\"/&gt;</code> est présente. Pour le désactiver ou le remettre à plus tard, mettez la ligne en commentaire en la faisant précéder de « FOR LATER: » ; la documentation du site en tient compte.</p>"
        "<h2>Ajouter ou modifier un choix</h2><p>Chaque choix est une <code>&lt;div type=\"choice\"&gt;</code> avec son titre et ses paragraphes en français et en anglais (<code>xml:lang</code>), ses exemples (<code>egXML valid=\"true|false\"</code>) et son <code>specGrp</code> : éléments, modèles de contenu, attributs et règles Schematron.</p>"
        "<h2>Schematron</h2><p>Les messages des règles s'écrivent « français / English ».</p>" if fr else
        "<p class='lead'>One source: <code>odd/biblissima.odd</code>. The schema, the documentation and this site are all derived from it.</p>"
        "<h2>Build</h2><pre><code>make venv   # once\nmake        # schema (out/biblissima.rng, .sch) + site (_site/)\nmake test</code></pre>"
        "<h2>Switching a choice on or off</h2><p>In the <code>schemaSpec</code> at the end of the ODD, a choice is on when its <code>&lt;specGrpRef target=\"#spec.…\"/&gt;</code> line is present. To switch it off, or postpone it, comment the line out, preceded by \"FOR LATER:\"; the website reflects it.</p>"
        "<h2>Adding or changing a choice</h2><p>Each choice is a <code>&lt;div type=\"choice\"&gt;</code> with its title and paragraphs in French and English (<code>xml:lang</code>), its examples (<code>egXML valid=\"true|false\"</code>) and its <code>specGrp</code>: elements, content models, attributes and Schematron rules.</p>"
        "<h2>Schematron</h2><p>Rule messages are written \"français / English\".</p>"))


NAV = [("guide", ["index", "model", "genres"]), ("choices", GROUPS), ("tools", ["allowed", "adapt", "build", "schema"])]


def render(odd, lang, info):
    u = UI[lang]
    P = build_pages(odd, lang, info)
    titles = {p[0]: p[2] for p in P}
    order = [s for _, slugs in NAV for s in slugs if s in titles]
    d = OUT / lang
    d.mkdir(parents=True, exist_ok=True)
    search = [{"t": p[2], "u": p[0] + ".html", "x": re.sub(r"<[^>]+>", " ", p[3])[:800]} for p in P]
    (d / "search.json").write_text(json.dumps(search, ensure_ascii=False), encoding="utf-8")
    other = "en" if lang == "fr" else "fr"
    for slug, _, title, body in P:
        nav = []
        for sec, slugs in NAV:
            nav.append("<h4>%s</h4>" % u[sec])
            for x in slugs:
                if x in titles:
                    nav.append("<a href='%s.html'%s>%s</a>" % (x, " class='on'" if x == slug else "", e(titles[x])))
        i = order.index(slug)
        pager = "<div class='pager'>%s%s</div>" % ("<a href='%s.html'>← %s</a>" % (order[i - 1], e(titles[order[i - 1]])) if i else "<span></span>",
                                                  "<a href='%s.html'>%s →</a>" % (order[i + 1], e(titles[order[i + 1]])) if i + 1 < len(order) else "<span></span>")
        page = ("<!DOCTYPE html><html lang='%s'><head><meta charset='utf-8'><meta name='viewport' content='width=device-width,initial-scale=1'><title>%s · %s</title>"
                "<link rel='stylesheet' href='../assets/doc.css'></head><body><div class='layout'><nav class='side'><a class='brand' href='index.html'>%s</a><div class='tag'>%s</div>"
                "<input id='q' type='search' placeholder='%s' autocomplete='off'><div id='hits'></div>%s"
                "<div class='lang'><a href='../%s/%s.html'>%s</a></div></nav><main>%s%s</main></div>"
                "<script src='../assets/search.js'></script></body></html>") % (
            lang, e(title), u["brand"], u["brand"], u["tag"], e(u["search"]), "".join(nav), other, slug, u["other_lang"], body, pager)
        (d / (slug + ".html")).write_text(page, encoding="utf-8")


def schema_data(odd, info):
    """window.SCHEMA for the in-browser tools: for each element its descriptions, owner choice, children and attributes."""
    owner, desc = {}, {}
    for ch in odd.choices:
        for el, sp in ch.specs.items():
            owner[el] = ch.id
            desc[el] = {lang_of(d): " ".join("".join(d.itertext()).split()) for d in sp.findall("t:desc", NS)}
    parents = {}
    for el, d in info.items():
        for c in d["children"]:
            parents.setdefault(c, []).append(el)
    els = {}
    for el, d in info.items():
        els[el] = {"d": desc.get(el, {}), "c": owner.get(el), "ch": d["children"], "p": sorted(parents.get(el, [])),
                   "a": {a: {"r": v["required"], "v": v["values"], "t": v["datatype"]} for a, v in sorted(d["attributes"].items())}}
    chs = {c.id: {"t": c.head, "g": c.group, "s": c.status} for c in odd.choices}
    return "window.SCHEMA = %s;\n" % json.dumps({"elements": els, "choices": chs}, ensure_ascii=False, sort_keys=True)


def main():
    odd = Odd(ROOT / "odd/biblissima.odd")
    info = json.loads((ROOT / "out/schema-info.json").read_text(encoding="utf-8"))
    if OUT.exists():
        shutil.rmtree(OUT)
    (OUT / "assets").mkdir(parents=True)
    for f in (ROOT / "docs-site").iterdir():
        shutil.copy(f, OUT / "assets" / f.name)
    (OUT / "assets/schema-data.js").write_text(schema_data(odd, info), encoding="utf-8")
    (OUT / ".nojekyll").write_text("")
    (OUT / "schema").mkdir()
    for f in ("biblissima.rng", "biblissima.sch"):
        shutil.copy(ROOT / "out" / f, OUT / "schema" / f)
    shutil.copy(ROOT / "odd/biblissima.odd", OUT / "schema/biblissima.odd")
    if (ROOT / "out/biblissima.html").exists():
        shutil.copy(ROOT / "out/biblissima.html", OUT / "schema/odd-reference.html")
    for lang in LANGS:
        render(odd, lang, info)
    (OUT / "index.html").write_text("<!DOCTYPE html><meta charset='utf-8'><title>Profil TEI Biblissima</title><meta http-equiv='refresh' content='0; url=fr/index.html'>"
                                    "<p><a href='fr/index.html'>Français</a> · <a href='en/index.html'>English</a></p>", encoding="utf-8")
    print("_site: %d files" % sum(1 for p in OUT.rglob("*") if p.is_file()))


if __name__ == "__main__":
    main()
