/* Reading view: margin notes, popovers, legend that jumps from one occurrence to the next. No dependency. */
(function () {
  'use strict';
  var root = document.documentElement;
  initTheme();
  var text = document.querySelector('.tx-text');
  var rail = document.querySelector('.tx-rail');
  if (!text || !rail) return;
  /* entries: <aside class="bt-entry" id="e-ID" data-ref="r-ID"> in <section class="bt-entries" data-kind="note|app">;
     anchors:  <a|span class="bt-ref" data-kind="note|app" id="r-ID" href="#e-ID" | data-entry="e-ID"> */
  var asides = [].slice.call(rail.querySelectorAll('.bt-entry'));
  var byId = {};
  asides.forEach(function (a) { byId[a.id] = a; });
  var active = null, pop = null;

  function kindOf(a) { var s = a.closest('.bt-entries'); return s ? s.dataset.kind : 'note'; }
  function anchorOf(a) { return document.getElementById(a.dataset.ref); }
  function entryOf(ref) { var id = ref.dataset.entry || (ref.getAttribute('href') || '').slice(1); return byId[id]; }

  /* ---------------------------------------------------------------- margin layout */
  var raf = 0;
  function hasRail() { return getComputedStyle(rail).display !== 'none'; }
  function showAsides() {
    asides.forEach(function (a) {
      if (kindOf(a) === 'app' && !root.classList.contains('app-on') && a !== active) a.classList.remove('is-shown');
      else a.classList.add('is-shown');
    });
  }
  function layout() {
    cancelAnimationFrame(raf);
    raf = requestAnimationFrame(function () {
      if (!hasRail()) return;
      showAsides();
      var top0 = rail.getBoundingClientRect().top;
      var pairs = asides.filter(function (a) { return a.classList.contains('is-shown'); }).map(function (a) {
        var an = anchorOf(a);
        return { a: a, y: an ? an.getBoundingClientRect().top - top0 : 0 };
      }).sort(function (p, q) { return p.y - q.y; });
      var bottom = 0;
      pairs.forEach(function (p) {
        var y = Math.max(p.y, bottom + 6);
        p.a.style.top = y + 'px';
        bottom = y + p.a.offsetHeight;
      });
      rail.style.minHeight = Math.max(bottom, text.offsetHeight) + 'px';
    });
  }
  window.addEventListener('resize', layout);
  if (document.fonts && document.fonts.ready) document.fonts.ready.then(layout);

  /* ---------------------------------------------------------------- pointing at a word */
  function setActive(a) {
    [].forEach.call(document.querySelectorAll('.is-active'), function (e) { e.classList.remove('is-active'); });
    active = a;
    if (a) { a.classList.add('is-active'); var an = anchorOf(a); if (an) an.classList.add('is-active'); }
  }
  function closePop() { if (pop) { pop.remove(); pop = null; } }
  function open(anchor) {
    var a = entryOf(anchor);
    if (!a) return;
    closePop();
    setActive(a);
    if (hasRail()) { layout(); return; }
    pop = a.cloneNode(true);
    pop.removeAttribute('id'); pop.removeAttribute('data-ref'); pop.classList.add('tx-pop', 'is-shown', 'is-active');
    var r = anchor.getBoundingClientRect(), base = text.getBoundingClientRect();
    pop.style.top = (r.bottom - base.top + 6) + 'px';
    pop.style.left = Math.max(0, Math.min(r.left - base.left, base.width - 320)) + 'px';
    text.appendChild(pop);
  }
  text.addEventListener('click', function (e) {
    var anchor = e.target.closest('.bt-ref');
    if (anchor) { if (anchor.tagName === 'A') e.preventDefault(); open(anchor); }
    else if (!e.target.closest('.tx-pop')) { closePop(); if (active) { setActive(null); layout(); } }
  });
  function hover(el, on) {
    var a = el.closest('.bt-entry'), an = el.closest('.bt-ref');
    if (a) { an = anchorOf(a); } else if (an) { a = entryOf(an); }
    if (!a || !an || a === active) return;
    a.classList.toggle('is-active', on); an.classList.toggle('is-active', on);
  }
  [text, rail].forEach(function (c) {
    c.addEventListener('mouseover', function (e) { if (hasRail()) hover(e.target, true); });
    c.addEventListener('mouseout', function (e) { hover(e.target, false); });
  });
  rail.addEventListener('click', function (e) {
    var a = e.target.closest('.bt-entry'), an = a && anchorOf(a);
    if (an) { an.scrollIntoView({ block: 'center', behavior: 'smooth' }); flash(an); setActive(a); }
  });
  /* the number of an entry leads back to its place in the text, whichever way the entries are laid out */
  function flash(el) {
    [].forEach.call(document.querySelectorAll('.tx-hit'), function (x) { x.classList.remove('tx-hit'); });
    void el.offsetWidth; el.classList.add('tx-hit');
  }
  function fromHash() {
    var id = decodeURIComponent(location.hash.slice(1)), el = id && document.getElementById(id);
    if (!el) return;
    if (el.classList.contains('bt-ref')) { flash(el); var a = entryOf(el); if (a) setActive(a); }
    else if (el.classList.contains('bt-entry')) { el.classList.add('is-shown', 'is-active'); }
  }
  document.addEventListener('click', function (e) {
    var entry = e.target.closest('.bt-entry');
    if (!entry) return;
    var onNumber = !!e.target.closest('.bt-entry__n');
    var onLetter = e.target === entry && !!entry.closest('.bt-entries[data-kind="app"]');   // the letter is drawn by ::before on the entry
    if (!onNumber && !onLetter) return;
    var an = anchorOf(entry);
    if (!an) return;
    e.preventDefault(); e.stopPropagation();
    closePop();
    history.replaceState(null, '', '#' + an.id);
    an.scrollIntoView({ block: 'center', behavior: 'smooth' });
    flash(an);
  }, true);
  window.addEventListener('hashchange', fromHash);
  fromHash();
  document.addEventListener('keydown', function (e) { if (e.key === 'Escape') { closePop(); setActive(null); layout(); } });

  /* ---------------------------------------------------------------- legend: jump to the previous / next occurrence */
  var SELECT = {
    note: '.bt-ref[data-kind="note"]', app: '.bt-ref[data-kind="app"]', corr: '.tx-a--corr', reg: '.tx-a--reg', expan: '.tx-a--expan, .tx-a--abbr', supplied: '.tx-a--supplied',
    gap: '.tx-a--gap', unclear: '.tx-a--unclear', add: '.tx-a--add', del: '.tx-a--del, .tx-a--surplus', stage: '.tx-a--stage',
    speaker: '.tx-sp__who', pb: '.tx-pb'
  };
  var cursor = {};                  // kind -> index of the last occurrence reached
  function offset() { return document.querySelector('.bt-header').offsetHeight + 90; }
  function list(kind) { return [].slice.call(text.querySelectorAll(SELECT[kind])); }
  function go(item, dir) {
    var kind = item.dataset.kind, els = list(kind);
    if (!els.length) return;
    var i;
    if (cursor[kind] === undefined) {
      // first jump: from the word at the top of the screen
      var y = offset(), k = -1;
      els.forEach(function (el, n) { if (el.getBoundingClientRect().top < y - 2) k = n; });
      i = dir > 0 ? k + 1 : k;
      if (i < 0) i = els.length - 1;
    } else i = cursor[kind] + dir;
    i = (i + els.length) % els.length;
    cursor[kind] = i;
    var el = els[i];
    window.scrollTo({ top: window.scrollY + el.getBoundingClientRect().top - window.innerHeight * .35, behavior: 'smooth' });
    [].forEach.call(document.querySelectorAll('.tx-hit'), function (x) { x.classList.remove('tx-hit'); });
    void el.offsetWidth; el.classList.add('tx-hit');
    [].forEach.call(document.querySelectorAll('.tx-feat__item.is-on'), function (x) { x.classList.remove('is-on'); });
    item.classList.add('is-on');
    item.querySelector('.tx-feat__pos').textContent = (i + 1).toLocaleString('en') + ' / ' + els.length.toLocaleString('en');
    if (el.classList.contains('bt-ref')) open(el);
  }
  document.querySelectorAll('.tx-feat__item').forEach(function (item) {
    item.addEventListener('click', function (e) {
      var b = e.target.closest('.tx-feat__go');
      go(item, b ? +b.dataset.go : 1);
    });
  });
  // reading by hand moves the starting point again
  window.addEventListener('wheel', function () { cursor = {}; }, { passive: true });

  /* ---------------------------------------------------------------- toolbar and line switch */
  var zoom = 1;
  try { zoom = +localStorage.getItem('tx-zoom') || 1; } catch (e) {}
  function setZoom(z) { zoom = Math.max(.85, Math.min(1.45, +z.toFixed(2))); root.style.setProperty('--bt-zoom', zoom); try { localStorage.setItem('tx-zoom', zoom); } catch (e) {} layout(); }
  setZoom(zoom);
  var bar = document.querySelector('.tx-toolbar');
  if (bar) bar.addEventListener('click', function (e) {
    var b = e.target.closest('[data-act]'); if (!b) return;
    if (b.dataset.act === 'smaller') setZoom(zoom - .1);
    if (b.dataset.act === 'larger') setZoom(zoom + .1);
    if (b.dataset.act === 'lineno') { var on = root.classList.toggle('all-lineno'); b.setAttribute('aria-pressed', on); }
  });
  /* the variant readings of the manuscripts: shown in the margin by default for a short apparatus, on demand otherwise */
  var appCount = asides.filter(function (a) { return kindOf(a) === 'app'; }).length;
  var appBtn = document.getElementById('tx-app-btn');
  if (appCount) {
    var setApp = function (on) { root.classList.toggle('app-on', on); if (appBtn) appBtn.setAttribute('aria-pressed', on); layout(); };
    if (appBtn) { appBtn.hidden = false; appBtn.addEventListener('click', function () { setApp(!root.classList.contains('app-on')); }); }
    setApp(appCount <= 120);
  } else {
    [].forEach.call(document.querySelectorAll('.tx-legend__app'), function (e) { e.remove(); });
  }
  var lb = document.getElementById('tx-lb');
  if (lb) {
    lb.checked = lb.dataset.lb === '1';
    var sync = function () { root.classList.toggle('show-lb', lb.checked); layout(); };
    lb.addEventListener('change', sync); sync();
  }

  /* ---------------------------------------------------------------- contents: mark the section being read */
  var links = [].slice.call(document.querySelectorAll('.tx-toc a'));
  var targets = links.map(function (l) { return document.getElementById(l.getAttribute('href').slice(1)); });
  if ('IntersectionObserver' in window && targets.length) {
    var io = new IntersectionObserver(function (entries) {
      entries.forEach(function (en) {
        if (!en.isIntersecting) return;
        var i = targets.indexOf(en.target);
        links.forEach(function (l) { l.classList.remove('is-current'); });
        if (i >= 0) { links[i].classList.add('is-current'); links[i].scrollIntoView({ block: 'nearest' }); }
      });
    }, { rootMargin: '-20% 0px -70% 0px' });
    targets.forEach(function (t) { if (t) io.observe(t); });
  }
  layout();

  function initTheme() {
    var b = document.querySelector('.bt-themebtn');
    var saved = null; try { saved = localStorage.getItem('bt-theme'); } catch (e) {}
    if (saved) root.dataset.theme = saved;
    if (b) b.addEventListener('click', function () {
      var dark = root.dataset.theme === 'dark' || (!root.dataset.theme && matchMedia('(prefers-color-scheme: dark)').matches);
      root.dataset.theme = dark ? 'light' : 'dark';
      try { localStorage.setItem('bt-theme', root.dataset.theme); } catch (e) {}
    });
  }
})();
