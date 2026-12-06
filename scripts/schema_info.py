"""Read the compiled RelaxNG: which element may contain which, and which attributes each element carries.

Everything that is derived (the 'what is allowed where' pages, the adapters' allow-lists) comes from here,
so it can never disagree with the schema.
"""
import re
from lxml import etree

R = "{http://relaxng.org/ns/structure/1.0}"


def is_att(name):
    return name.startswith(("att.", "bib.att.")) or name.endswith(".attributes") or ".attribute." in name
OPTIONAL = {R + "optional", R + "zeroOrMore"}


def analyze(rng):
    defs = {d.get("name"): d for d in etree.parse(str(rng)).iter(R + "define")}
    elements = {n: d.find(R + "element") for n, d in defs.items() if d.find(R + "element") is not None and len(d) == 1}

    def children(node, seen):
        out = set()
        for r in node.iter(R + "ref"):
            n = r.get("name")
            if is_att(n) or n in seen or n not in defs:
                continue
            d = defs[n]
            el = d.find(R + "element")
            if el is not None and len(d) == 1:
                out.add(el.get("name"))
            else:
                out |= children(d, seen | {n})
        return out

    def attributes(node, seen, optional=False):
        out = {}
        for x in node:
            if x.tag == R + "attribute" and x.get("name"):
                vals = [v.text for v in x.iter(R + "value")]
                dt = [d.get("type") for d in x.iter(R + "data")] + [r.get("name") for r in x.iter(R + "ref")]
                out[x.get("name")] = {"required": not optional, "values": vals or None, "datatype": (dt[0] if dt else None)}
            elif x.tag == R + "ref" and x.get("name") in defs and is_att(x.get("name")) and x.get("name") not in seen:
                out.update(attributes(defs[x.get("name")], seen | {x.get("name")}, optional))
            elif x.tag in OPTIONAL:
                out.update(attributes(x, seen, True))
            elif len(x) and x.tag not in (R + "element",):
                out.update(attributes(x, seen, optional))
        return out

    info = {}
    for name, el in elements.items():
        kids = set()
        for ch in el:
            kids |= children(ch if ch.tag != R + "ref" else _wrap(ch), {name})
        info[el.get("name")] = {"children": sorted(kids), "attributes": attributes(el, set())}
    return info


def _wrap(ref):
    w = etree.Element(R + "x")
    w.append(etree.fromstring(etree.tostring(ref)))
    return w


def exclusions(sch):
    """('choice', 'corr', 'sic') for every Schematron rule of the form context tei:P[tei:W] / not(tei:F)."""
    txt = open(sch, encoding="utf-8").read()
    out = []
    for m in re.finditer(r'rule context="tei:(\w+)\[tei:(\w+)\]"\s*>\s*<(?:sch:)?assert test="not\(tei:(\w+)\)"', txt):
        out.append(m.groups())
    return out
