/* Adapter helper: analyse a sample of XML, list what the schema does not accept, generate a starter XSL. Runs entirely in the browser. */
(function () {
  var box = document.getElementById("adapter"); if (!box) return;
  var L = JSON.parse(box.dataset.labels), S = window.SCHEMA, E = S.elements, lang = box.dataset.lang;
  // Ready-made conversions, preselected when the element is found. "name:person" = <name type="person">.
  var DEFAULTS = { persName: "name:person", placeName: "name:place", geogName: "name:place", orgName: "name:org", ex: "expan", said: "quote" };
  var TYPED = [["name:person", '<name type="person">'], ["name:place", '<name type="place">'], ["name:org", '<name type="org">']];
  var GLOBAL = ["xml:id", "xml:lang", "n"], names = Object.keys(E).sort();
  function h(tag, attrs, kids) {
    var e = document.createElement(tag);
    Object.keys(attrs || {}).forEach(function (k) { if (k === "text") e.textContent = attrs[k]; else if (k === "class") e.className = attrs[k]; else if (k.slice(0, 2) === "on") e.addEventListener(k.slice(2), attrs[k]); else e.setAttribute(k, attrs[k]); });
    (kids || []).forEach(function (c) { if (c) e.appendChild(typeof c === "string" ? document.createTextNode(c) : c); });
    return e;
  }
  var files = h("input", { type: "file", multiple: "", accept: ".xml,.tei,text/xml" });
  var paste = h("textarea", { placeholder: "<TEI xmlns=\"http://www.tei-c.org/ns/1.0\">…" });
  var out = h("div");
  var state = { els: {}, atts: {} };
  box.appendChild(h("div", { class: "row" }, [h("div", {}, [h("label", { text: L.files }), files]), h("div", { style: "flex:1;min-width:260px" }, [h("label", { text: L.paste }), paste])]));
  box.appendChild(h("button", { text: L.run, onclick: run }));
  box.appendChild(out);

  function read(f) { return new Promise(function (res) { var r = new FileReader(); r.onload = function () { res({ name: f.name, text: r.result }); }; r.readAsText(f); }); }
  function run() {
    var jobs = Array.prototype.map.call(files.files, read);
    Promise.all(jobs).then(function (docs) {
      if (paste.value.trim()) docs.push({ name: "(paste)", text: paste.value });
      state = { els: {}, atts: {} }; var errors = [];
      docs.forEach(function (d) {
        var x = new DOMParser().parseFromString(d.text, "application/xml"), pe = x.getElementsByTagName("parsererror");
        if (pe.length) { errors.push(L.parse + " " + d.name); return; }
        var all = x.getElementsByTagName("*");
        for (var i = 0; i < all.length; i++) {
          var el = all[i], n = el.localName, def = E[n];
          if (!def) {
            var s = state.els[n] = state.els[n] || { n: 0, empty: 0 };
            s.n++; if (!el.firstChild) s.empty++;
          } else {
            for (var j = 0; j < el.attributes.length; j++) {
              var a = el.attributes[j]; if (a.name === "xmlns" || a.name.indexOf("xmlns:") === 0) continue;
              if (GLOBAL.indexOf(a.name) >= 0 || def.a[a.name]) continue;
              var k = n + "@" + a.name; state.atts[k] = (state.atts[k] || 0) + 1;
            }
          }
        }
      });
      draw(errors);
    });
  }
  var choice = {};
  function select(opts, val, key) {
    var s = h("select", {}, opts.map(function (o) { var op = h("option", { value: o[0], text: o[1] }); if (o[0] === val) op.selected = true; return op; }));
    s.addEventListener("change", function () { choice[key] = s.value; gen(); });
    return s;
  }
  var pre = h("pre", { class: "xml" }), standalone = h("input", { type: "checkbox" }), lists = h("input", { type: "checkbox" }), path = h("input", { type: "text", value: "normalize.xsl", size: 30 });
  function draw(errors) {
    out.innerHTML = ""; choice = {};
    errors.forEach(function (m) { out.appendChild(h("p", { class: "err", text: m })); });
    var en = Object.keys(state.els).sort(), an = Object.keys(state.atts).sort();
    if (!en.length && !an.length) { out.appendChild(h("p", { class: "callout", text: L.only })); return; }
    if (en.length) {
      out.appendChild(h("h2", { text: L.elements }));
      var t = h("table", {}, [h("tr", {}, [h("th", { text: "" }), h("th", { text: L.count }), h("th", { text: "" })])]);
      en.forEach(function (n) {
        var s = state.els[n], def = s.empty === s.n ? "delete" : "unwrap";
        if (DEFAULTS[n]) def = "rename:" + DEFAULTS[n];
        choice["e:" + n] = def;
        var opts = [["unwrap", L.unwrap], ["delete", L.drop]].concat(TYPED.map(function (t) { return ["rename:" + t[0], L.rename + " " + t[1]]; })).concat(names.map(function (x) { return ["rename:" + x, L.rename + " <" + x + ">"]; }));
        t.appendChild(h("tr", {}, [h("td", {}, [h("code", { text: n })]), h("td", { text: s.n }), h("td", {}, [select(opts, def, "e:" + n)])]));
      });
      out.appendChild(t);
    }
    if (an.length) {
      out.appendChild(h("h2", { text: L.attributes }));
      var t2 = h("table", {});
      an.forEach(function (k) {
        var p = k.split("@"), el = p[0], at = p[1], allowed = GLOBAL.concat(Object.keys(E[el].a));
        choice["a:" + k] = "drop";
        var opts = [["drop", L.keep]].concat(allowed.map(function (x) { return ["rename:" + x, L.rename + " @" + x]; }));
        t2.appendChild(h("tr", {}, [h("td", {}, [h("code", { text: el + "/@" + at })]), h("td", { text: state.atts[k] }), h("td", {}, [select(opts, "drop", "a:" + k)])]));
      });
      out.appendChild(t2);
    }
    out.appendChild(h("h2", { text: L.xsl }));
    out.appendChild(h("div", { class: "row" }, [h("label", {}, [standalone, " " + L.standalone]), h("label", {}, [L.path + " ", path])]));
    out.appendChild(h("div", { class: "row" }, [h("label", {}, [lists, " " + L.lists])]));
    lists.checked = true; lists.onchange = gen; standalone.onchange = gen; path.oninput = gen;
    out.appendChild(pre);
    out.appendChild(h("button", { class: "ghost", text: L.download, onclick: download }));
    gen();
  }
  function gen() {
    var X = [];
    X.push('<?xml version="1.0" encoding="UTF-8"?>');
    X.push('<xsl:stylesheet version="3.0" xmlns:xsl="http://www.w3.org/1999/XSL/Transform" xmlns="http://www.tei-c.org/ns/1.0" xmlns:tei="http://www.tei-c.org/ns/1.0" exclude-result-prefixes="tei">');
    if (standalone.checked) X.push('  <xsl:mode on-no-match="shallow-copy"/>');
    else X.push('  <!-- the common normaliser: header, closed lists, removal of undeclared attributes -->\n  <xsl:import href="' + path.value + '"/>' + (lists.checked ? '\n  <!-- header lists of people, places, organisations become notes next to the names; speaker lists give sp/speaker -->\n  <xsl:import href="' + path.value.replace(/common\/normalize\.xsl$/, "modules/lists-to-notes.xsl").replace(/(^|\/)normalize\.xsl$/, "$1lists-to-notes.xsl") + '"/>' : ""));
    var ek = Object.keys(choice).filter(function (k) { return k.indexOf("e:") === 0; }), ak = Object.keys(choice).filter(function (k) { return k.indexOf("a:") === 0; });
    if (ek.length) X.push("\n  <!-- elements the schema does not know -->");
    ek.forEach(function (k) {
      var n = k.slice(2), c = choice[k];
      if (c === "delete") X.push('  <xsl:template match="*:' + n + '"/>');
      else if (c === "unwrap") X.push('  <xsl:template match="*:' + n + '"><xsl:apply-templates select="node()"/></xsl:template>');
      else {
        var tgt = c.slice(7).split(":");
        if (tgt[1]) X.push('  <xsl:template match="*:' + n + '"><name type="' + tgt[1] + '"><xsl:apply-templates select="@ref | @xml:id | node()"/></name></xsl:template>');
        else X.push('  <xsl:template match="*:' + n + '"><xsl:element name="' + tgt[0] + '" namespace="http://www.tei-c.org/ns/1.0"><xsl:apply-templates select="@*|node()"/></xsl:element></xsl:template>');
      }
    });
    if (ak.length) X.push("\n  <!-- attributes the schema does not allow on these elements -->");
    ak.forEach(function (k) {
      var p = k.slice(2).split("@"), c = choice[k];
      if (c === "drop") X.push('  <xsl:template match="*:' + p[0] + '/@' + p[1] + '"/>');
      else X.push('  <xsl:template match="*:' + p[0] + '/@' + p[1] + '"><xsl:attribute name="' + c.slice(7) + '" select="."/></xsl:template>');
    });
    X.push("\n  <!-- add here what is specific to your corpus: header mapping, value normalisation… -->\n</xsl:stylesheet>");
    pre.textContent = X.join("\n");
  }
  function download() {
    var a = document.createElement("a"); a.href = URL.createObjectURL(new Blob([pre.textContent], { type: "application/xslt+xml" }));
    a.download = "my-corpus-to-biblissima.xsl"; a.click();
  }
})();
