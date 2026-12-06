(function () {
  var q = document.getElementById("q"), h = document.getElementById("hits"), idx = null;
  function go() {
    var v = q.value.toLowerCase().trim(); h.innerHTML = "";
    if (!v || !idx) return;
    idx.filter(function (p) { return (p.t + " " + p.x).toLowerCase().indexOf(v) >= 0; }).slice(0, 8).forEach(function (p) {
      var a = document.createElement("a"); a.href = p.u; a.textContent = p.t; h.appendChild(a);
    });
  }
  q.addEventListener("input", function () {
    if (!idx) fetch("search.json").then(function (r) { return r.json(); }).then(function (j) { idx = j; go(); }); else go();
  });
})();
