/* Reading view: toggles, margin notes, popovers, contents highlighting.  No dependency. */
(function () {
  'use strict';
  var root = document.documentElement;
  var doc = document.querySelector('.tx-doc');
  if (!doc) { initTheme(); return; }
  var text = doc.querySelector('.tx-text');
  var rail = doc.querySelector('.tx-rail');
  var asides = [].slice.call(rail.querySelectorAll('.tx-aside'));
  var byFor = {};
  asides.forEach(function (a) { byFor[a.dataset.for] = a; });
  var anchors = [].slice.call(text.querySelectorAll('.tx-a[data-aside]'));
  var kindCount = {};
  asides.forEach(function (a) { kindCount[a.dataset.kind] = (kindCount[a.dataset.kind] || 0) + 1; });
  var DENSE = 150;                      // beyond this a kind is shown in the margin only for the word you point at
  var ALWAYS = { note: 1 };
  var DEFAULT_ON = { corr: 1, add: 1, del: 1, stage: 1 };
  var active = null, pop = null;
  var state = load();

  function load() {
    try { return JSON.parse(localStorage.getItem('tx-reader') || '{}'); } catch (e) { return {}; }
  }
  function save() { try { localStorage.setItem('tx-reader', JSON.stringify(state)); } catch (e) {} }

  /* ---------------------------------------------------------------- toggles */
  var boxes = [].slice.call(document.querySelectorAll('.tx-feat input[data-kind]'));
  function enabled() {
    var on = {};
    boxes.forEach(function (b) { if (b.checked) on[b.dataset.kind] = 1; });
    return on;
  }
  function apply() {
    var on = enabled();
    ['corr', 'reg', 'expan', 'supplied', 'gap', 'unclear', 'add', 'del', 'stage'].forEach(function (k) {
      root.classList.toggle('show-' + k, !!on[k]);
    });
    root.classList.toggle('no-stage', boxes.some(function (b) { return b.dataset.kind === 'stage'; }) && !on.stage);
    root.classList.toggle('show-lb', !!on.lb);
    root.classList.toggle('no-pb', boxes.some(function (b) { return b.dataset.kind === 'pb'; }) && !on.pb);
    root.classList.toggle('no-speaker', boxes.some(function (b) { return b.dataset.kind === 'speaker'; }) && !on.speaker);
    asides.forEach(function (a) {
      var k = a.dataset.kind;
      var show = (ALWAYS[k] || on[k]) && (ALWAYS[k] || kindCount[k] <= DENSE || a === active);
      a.classList.toggle('is-shown', !!show || a === active);
    });
    layout();
  }
  var q = new URLSearchParams(location.search).get('show');   // ?show=corr,expan,lb ticks those boxes
  var forced = q ? q.split(',') : null;
  boxes.forEach(function (b) {
    var k = b.dataset.kind;
    if (forced) { b.checked = forced.indexOf(k) >= 0 || forced.indexOf('all') >= 0; b.addEventListener('change', function () { state[k] = b.checked; apply(); }); return; }
    if (state[k] !== undefined) b.checked = state[k];
    else if (DEFAULT_ON[k] && !b.defaultChecked) b.checked = true;
    b.addEventListener('change', function () { state[k] = b.checked; save(); apply(); });
  });

  /* ---------------------------------------------------------------- margin layout */
  var raf = 0;
  function layout() {
    cancelAnimationFrame(raf);
    raf = requestAnimationFrame(function () {
      if (getComputedStyle(rail).display === 'none') return;
      var top0 = rail.getBoundingClientRect().top;
      var shown = asides.filter(function (a) { return a.classList.contains('is-shown'); });
      var pairs = shown.map(function (a) {
        var an = text.querySelector('[data-aside="' + a.dataset.for + '"]');
        return { a: a, y: an && an.offsetParent !== null ? an.getBoundingClientRect().top - top0 : 0 };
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

  /* ---------------------------------------------------------------- pointing */
  function setActive(a, anchor) {
    if (active) { active.classList.remove('is-active'); var old = text.querySelector('.tx-a.is-active'); if (old) old.classList.remove('is-active'); }
    active = a;
    if (a) {
      a.classList.add('is-active');
      (anchor || text.querySelector('[data-aside="' + a.dataset.for + '"]')).classList.add('is-active');
    }
  }
  function hasRail() { return getComputedStyle(rail).display !== 'none'; }
  function closePop() { if (pop) { pop.remove(); pop = null; } }

  function open(anchor) {
    var a = byFor[anchor.dataset.aside];
    if (!a) return;
    closePop();
    setActive(a, anchor);
    if (hasRail()) { apply(); return; }
    pop = a.cloneNode(true);
    pop.removeAttribute('id'); pop.classList.add('tx-pop', 'is-shown', 'is-active');
    var r = anchor.getBoundingClientRect(), base = text.getBoundingClientRect();
    pop.style.top = (r.bottom - base.top + 6) + 'px';
    pop.style.left = Math.max(0, Math.min(r.left - base.left, base.width - 320)) + 'px';
    text.appendChild(pop);
  }
  text.addEventListener('click', function (e) {
    var anchor = e.target.closest('.tx-a[data-aside]');
    if (anchor) { if (anchor.classList.contains('tx-nref')) e.preventDefault(); open(anchor); }
    else if (!e.target.closest('.tx-pop')) { closePop(); if (active) { setActive(null); apply(); } }
  });
  text.addEventListener('mouseover', function (e) {
    var anchor = e.target.closest('.tx-a[data-aside]');
    if (!anchor || !hasRail()) return;
    var a = byFor[anchor.dataset.aside];
    if (a && a.classList.contains('is-shown')) { a.classList.add('is-active'); anchor.classList.add('is-active'); }
  });
  text.addEventListener('mouseout', function (e) {
    var anchor = e.target.closest('.tx-a[data-aside]');
    if (!anchor) return;
    var a = byFor[anchor.dataset.aside];
    if (a && a !== active) { a.classList.remove('is-active'); anchor.classList.remove('is-active'); }
  });
  rail.addEventListener('click', function (e) {
    var a = e.target.closest('.tx-aside');
    if (!a) return;
    var anchor = text.querySelector('[data-aside="' + a.dataset.for + '"]');
    if (anchor) { anchor.scrollIntoView({ block: 'center', behavior: 'smooth' }); setActive(a, anchor); }
  });
  rail.addEventListener('mouseover', function (e) {
    var a = e.target.closest('.tx-aside');
    if (!a) return;
    var an = text.querySelector('[data-aside="' + a.dataset.for + '"]');
    if (an) an.classList.add('is-active');
  });
  rail.addEventListener('mouseout', function (e) {
    var a = e.target.closest('.tx-aside');
    if (!a) return;
    var an = text.querySelector('[data-aside="' + a.dataset.for + '"]');
    if (an && a !== active) an.classList.remove('is-active');
  });
  document.addEventListener('keydown', function (e) { if (e.key === 'Escape') { closePop(); setActive(null); apply(); } });

  /* ---------------------------------------------------------------- toolbar */
  var zoom = state.zoom || 1;
  function setZoom(z) { zoom = Math.max(.85, Math.min(1.45, +z.toFixed(2))); root.style.setProperty('--bt-zoom', zoom); state.zoom = zoom; save(); layout(); }
  setZoom(zoom);
  var bar = document.querySelector('.tx-toolbar');
  if (bar) bar.addEventListener('click', function (e) {
    var b = e.target.closest('[data-act]'); if (!b) return;
    var act = b.dataset.act;
    if (act === 'smaller') setZoom(zoom - .1);
    if (act === 'larger') setZoom(zoom + .1);
    if (act === 'lineno') { var on = root.classList.toggle('all-lineno'); b.setAttribute('aria-pressed', on); }
    if (act === 'all') { boxes.forEach(function (x) { x.checked = true; state[x.dataset.kind] = true; }); save(); apply(); }
    if (act === 'none') { boxes.forEach(function (x) { if (x.dataset.kind !== 'speaker' && x.dataset.kind !== 'pb') { x.checked = false; state[x.dataset.kind] = false; } }); save(); apply(); }
  });

  /* ---------------------------------------------------------------- contents: highlight the section being read */
  var links = [].slice.call(document.querySelectorAll('.tx-toc a'));
  var targets = links.map(function (l) { return document.getElementById(l.getAttribute('href').slice(1)); });
  if ('IntersectionObserver' in window && targets.length) {
    var io = new IntersectionObserver(function (entries) {
      entries.forEach(function (en) {
        if (en.isIntersecting) {
          var i = targets.indexOf(en.target);
          links.forEach(function (l) { l.classList.remove('is-current'); });
          if (i >= 0) { links[i].classList.add('is-current'); links[i].scrollIntoView({ block: 'nearest' }); }
        }
      });
    }, { rootMargin: '-20% 0px -70% 0px' });
    targets.forEach(function (t) { if (t) io.observe(t); });
  }

  initTheme();
  apply();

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
