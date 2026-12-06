/* "What is allowed where": browse the tree of elements of the schema. Data: window.SCHEMA (generated from the compiled schema). */
(function () {
  var box = document.getElementById("browser"); if (!box) return;
  var lang = box.dataset.lang, S = window.SCHEMA, E = S.elements;
  var L = lang === "fr" ? { search: "Chercher un élément…", contain: "Peut contenir", appear: "Peut apparaître dans", attrs: "Attributs", none: "aucun", req: "obligatoire", free: "texte libre",
    tree: "Arbre", doc: "Documentation du choix", nochild: "(vide ou texte seul)", noattr: "aucun attribut", root: "Racine", choice: "Choix" }
    : { search: "Find an element…", contain: "May contain", appear: "May appear in", attrs: "Attributes", none: "none", req: "required", free: "free text",
    tree: "Tree", doc: "Choice documentation", nochild: "(empty or text only)", noattr: "no attributes", root: "Root", choice: "Choice" };
  function h(tag, attrs, kids) {
    var e = document.createElement(tag);
    Object.keys(attrs || {}).forEach(function (k) { if (k === "text") e.textContent = attrs[k]; else if (k === "class") e.className = attrs[k]; else if (k.slice(0, 2) === "on") e.addEventListener(k.slice(2), attrs[k]); else e.setAttribute(k, attrs[k]); });
    (kids || []).forEach(function (c) { if (c) e.appendChild(typeof c === "string" ? document.createTextNode(c) : c); });
    return e;
  }
  var names = Object.keys(E).sort(), current = null;
  var search = h("input", { type: "search", placeholder: L.search, list: "el-list", class: "tsearch" });
  var dl = h("datalist", { id: "el-list" }, names.map(function (n) { return h("option", { value: n }); }));
  var left = h("div", { class: "tleft" }), right = h("div", { class: "tright" });
  box.appendChild(h("div", { class: "tbar" }, [search, dl]));
  box.appendChild(h("div", { class: "tpanes" }, [left, right]));

  function chip(n) { return h("a", { class: "chip", href: "#" + n, text: n, onclick: function (ev) { ev.preventDefault(); select(n); } }); }
  function attrRow(name, a) {
    var v = a.v && a.v.length ? a.v.map(function (x) { return h("code", { text: x }); }) : [h("span", { class: "muted", text: a.t || L.free })];
    var cell = h("td", {}); v.forEach(function (x, i) { if (i) cell.appendChild(document.createTextNode(" | ")); cell.appendChild(x); });
    return h("tr", {}, [h("td", {}, [h("code", { text: "@" + name })]), h("td", { text: a.r ? L.req : "" }), cell]);
  }
  function details(n) {
    var d = E[n]; right.innerHTML = "";
    var desc = (d.d && (d.d[lang] || d.d.en)) || "";
    right.appendChild(h("h2", { class: "elname" }, [h("code", { text: "<" + n + ">" })]));
    if (desc) right.appendChild(h("p", { class: "summary", text: desc }));
    if (d.c && S.choices[d.c]) { var c = S.choices[d.c]; right.appendChild(h("p", {}, [L.choice + " : ", h("a", { href: c.g + ".html#" + d.c, text: c.t[lang] || c.t.en })])); }
    right.appendChild(h("h3", { text: L.contain }));
    right.appendChild(d.ch.length ? h("div", { class: "chips" }, d.ch.map(chip)) : h("p", { class: "muted", text: L.nochild }));
    right.appendChild(h("h3", { text: L.appear }));
    right.appendChild(d.p.length ? h("div", { class: "chips" }, d.p.map(chip)) : h("p", { class: "muted", text: L.root }));
    right.appendChild(h("h3", { text: L.attrs }));
    var an = Object.keys(d.a);
    right.appendChild(an.length ? h("table", {}, an.map(function (k) { return attrRow(k, d.a[k]); })) : h("p", { class: "muted", text: L.noattr }));
  }
  function node(n, path) {
    var d = E[n], det = h("details", { class: "tnode" }), kids = d.ch, filled = false;
    var sum = h("summary", {}, [h("code", { text: n }), kids.length ? h("span", { class: "muted", text: " " + kids.length }) : null]);
    sum.addEventListener("click", function () { current = n; details(n); mark(sum); });
    det.appendChild(sum);
    if (!kids.length) det.classList.add("leaf");
    det.addEventListener("toggle", function () {
      if (!det.open || filled) return; filled = true;
      kids.forEach(function (k) { det.appendChild(path.indexOf(k) >= 0 && path.length > 6 ? h("div", { class: "tnode leaf" }, [h("code", { text: k + " ↺" })]) : node(k, path.concat(n))); });
    });
    return det;
  }
  var marked = null;
  function mark(s) { if (marked) marked.classList.remove("sel"); marked = s; s.classList.add("sel"); }
  function select(n) {
    if (!E[n]) return; current = n; details(n); location.hash = n; search.value = "";
    var s = left.querySelector("summary"); if (s && s.firstChild.textContent === n) mark(s);
  }
  search.addEventListener("change", function () { if (E[search.value]) select(search.value); });
  var root = node("TEI", []); left.appendChild(root); root.open = true;
  var start = decodeURIComponent((location.hash || "").slice(1));
  if (E[start]) details(start); else details("TEI");
})();
