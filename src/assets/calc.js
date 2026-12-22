/* GravelStats calculators. Plain JS, no dependencies.
   Densities are planning values in US short tons per cubic yard. */
(function () {
  'use strict';

  var MATERIALS = {
    average:    { name: 'Average gravel (mixed)',      d: 1.40 },
    pea:        { name: 'Pea gravel',                  d: 1.45 },
    crushed:    { name: 'Crushed stone (#57)',         d: 1.60 },
    river:      { name: 'River rock',                  d: 1.40 },
    dg:         { name: 'Decomposed granite',          d: 1.50 },
    limestone:  { name: 'Crushed limestone',           d: 1.60 },
    crusherrun: { name: 'Crusher run / road base',     d: 1.62 },
    bank:       { name: 'Bank run gravel',             d: 1.50 },
    sand:       { name: 'Sand',                        d: 1.35 },
    riprap:     { name: 'Rip rap',                     d: 1.55 },
    topsoil:    { name: 'Topsoil (dry)',               d: 1.10 },
    mulch:      { name: 'Mulch',                       d: 0.30 },
    custom:     { name: 'Custom density',              d: null }
  };
  var FT_PER_M = 3.28084;
  var M3_PER_YD3 = 0.764555;
  var TONNE_PER_TON = 0.907185;
  var KG_PER_LB = 0.453592;
  var TRUCK_TONS = 12;

  function num(v) { var n = parseFloat(String(v).replace(/,/g, '')); return isFinite(n) ? n : NaN; }
  function fmt(n, d) {
    if (d === undefined) d = 2;
    if (!isFinite(n)) return '—';
    return n.toLocaleString('en-US', { minimumFractionDigits: d, maximumFractionDigits: d });
  }
  function money(n) { return isFinite(n) ? '$' + fmt(n, 2) : '—'; }
  function $(root, sel) { return root.querySelector(sel); }
  function $$(root, sel) { return Array.prototype.slice.call(root.querySelectorAll(sel)); }
  function radio(root, name) { var r = $(root, 'input[name="' + name + '"]:checked'); return r ? r.value : ''; }
  function setText(root, key, txt) { $$(root, '[data-o="' + key + '"]').forEach(function (el) { el.textContent = txt; }); }
  function markSeg(root) {
    $$(root, '.seg label').forEach(function (l) { var i = l.querySelector('input'); l.classList.toggle('on', !!(i && i.checked)); });
  }
  function wireMaterial(root) {
    var sel = $(root, '[name="material"]'), den = $(root, '[name="density"]');
    if (!sel || !den) return;
    sel.addEventListener('change', function () {
      var m = MATERIALS[sel.value];
      if (m && m.d) den.value = m.d.toFixed(2);
      if (sel.value === 'custom') den.focus();
    });
    den.addEventListener('input', function () {
      var m = MATERIALS[sel.value];
      if (m && m.d && Math.abs(num(den.value) - m.d) > 1e-9) sel.value = 'custom';
    });
  }

  /* ---------- Main gravel calculator ---------- */
  function initGravel(root) {
    var defaults = {};
    $$(root, 'input,select').forEach(function (el) {
      defaults[el.name + '|' + el.value] = el.type === 'radio' ? el.checked : el.value;
    });

    function labels() {
      var metric = radio(root, 'units') === 'metric';
      var shape = radio(root, 'shape');
      var lu = metric ? 'm' : 'ft', du = metric ? 'cm' : 'in';
      var lenLbl = shape === 'circle' ? 'Diameter' : shape === 'triangle' ? 'Base' : 'Length';
      var widLbl = shape === 'triangle' ? 'Height' : 'Width';
      setText(root, 'lbl-len', lenLbl);
      setText(root, 'lbl-wid', widLbl);
      setText(root, 'u-len', lu);
      setText(root, 'u-wid', lu);
      setText(root, 'u-dep', du);
      var w = $(root, '[data-f="width"]');
      if (w) w.hidden = shape === 'circle';
      var pu = $(root, '[name="priceunit"]');
      if (pu) {
        pu.options[0].text = metric ? 'per tonne' : 'per ton';
        pu.options[1].text = metric ? 'per m³' : 'per cubic yard';
      }
      markSeg(root);
    }

    function convertInputs(toMetric) {
      ['length', 'width'].forEach(function (n) {
        var el = $(root, '[name="' + n + '"]'); var v = num(el.value);
        if (isFinite(v)) el.value = +(toMetric ? v / FT_PER_M : v * FT_PER_M).toFixed(toMetric ? 3 : 2);
      });
      var d = $(root, '[name="depth"]'); var dv = num(d.value);
      if (isFinite(dv)) d.value = +(toMetric ? dv * 2.54 : dv / 2.54).toFixed(1);
    }

    function calc() {
      var metric = radio(root, 'units') === 'metric';
      var shape = radio(root, 'shape');
      var L = num($(root, '[name="length"]').value);
      var W = num($(root, '[name="width"]').value);
      var D = num($(root, '[name="depth"]').value);
      var waste = num($(root, '[name="waste"]').value); if (!isFinite(waste)) waste = 0;
      var dens = num($(root, '[name="density"]').value);
      var price = num($(root, '[name="price"]').value);
      var priceUnit = $(root, '[name="priceunit"]').value;
      var bag = $(root, '[name="bag"]').value.split(':');
      var bagPrice = num($(root, '[name="bagprice"]').value);

      var lf = metric ? L * FT_PER_M : L;
      var wf = metric ? W * FT_PER_M : W;
      var dft = metric ? (D / 100) * FT_PER_M : D / 12;
      var area = shape === 'circle' ? Math.PI * Math.pow(lf / 2, 2)
               : shape === 'triangle' ? 0.5 * lf * wf
               : lf * wf;
      var cuftExact = area * dft;
      var yd3Exact = cuftExact / 27;
      var f = 1 + waste / 100;
      var cuft = cuftExact * f, yd3 = yd3Exact * f;
      var tons = yd3 * dens, lbs = tons * 2000;
      var m3 = yd3 * M3_PER_YD3, tonnes = tons * TONNE_PER_TON, kg = lbs * KG_PER_LB;

      var ok = area > 0 && dft > 0 && dens > 0;
      if (!ok) { cuft = yd3 = tons = lbs = m3 = tonnes = kg = NaN; }

      // Bags
      var bags = NaN, bagLabel = '';
      var bsize = num(bag[1]);
      if (ok && bsize > 0) {
        if (bag[0] === 'cuft') { bags = Math.ceil(cuft / bsize - 1e-9); bagLabel = bsize + ' cu ft bags'; }
        else if (bag[0] === 'lb') { bags = Math.ceil(lbs / bsize - 1e-9); bagLabel = bsize + ' lb bags'; }
        else if (bag[0] === 'kg') { bags = Math.ceil(kg / bsize - 1e-9); bagLabel = bsize + ' kg bags'; }
      }
      // Bulk cost
      var cost = NaN;
      if (ok && price >= 0) {
        if (metric) cost = priceUnit === 'volume' ? price * m3 : price * tonnes;
        else cost = priceUnit === 'volume' ? price * yd3 : price * tons;
      }
      var coverPerTon = ok ? (27 / dens) / dft : NaN; // sq ft per short ton at this depth
      var trucks = tons / TRUCK_TONS;

      if (metric) {
        setText(root, 'vol', fmt(m3, 2)); setText(root, 'vol-u', 'Cubic meters (m³)');
        setText(root, 'vol-sub', fmt(yd3, 2) + ' cu yd');
        setText(root, 'wt', fmt(tonnes, 2)); setText(root, 'wt-u', 'Metric tonnes');
        setText(root, 'wt-sub', fmt(kg, 0) + ' kg');
        setText(root, 'area', fmt(area / (FT_PER_M * FT_PER_M), 2) + ' m²');
        setText(root, 'cuft', fmt(m3, 3) + ' m³ (' + fmt(cuft, 1) + ' cu ft)');
        setText(root, 'cover', fmt(coverPerTon / (FT_PER_M * FT_PER_M) / TONNE_PER_TON, 1) + ' m² per tonne');
        setText(root, 'pricenote', isFinite(price) ? money(price) + (priceUnit === 'volume' ? ' / m³' : ' / tonne') : '');
      } else {
        setText(root, 'vol', fmt(yd3, 2)); setText(root, 'vol-u', 'Cubic yards');
        setText(root, 'vol-sub', fmt(cuft, 1) + ' cu ft');
        setText(root, 'wt', fmt(tons, 2)); setText(root, 'wt-u', 'Tons (US)');
        setText(root, 'wt-sub', fmt(lbs, 0) + ' lbs');
        setText(root, 'area', fmt(area, 1) + ' sq ft');
        setText(root, 'cuft', fmt(cuft, 1) + ' cu ft');
        setText(root, 'cover', fmt(coverPerTon, 0) + ' sq ft per ton');
        setText(root, 'pricenote', isFinite(price) ? money(price) + (priceUnit === 'volume' ? ' / cu yd' : ' / ton') : '');
      }
      setText(root, 'cost', money(cost));
      setText(root, 'bags', isFinite(bags) ? fmt(bags, 0) : '—');
      setText(root, 'bags-sub', bagLabel + (isFinite(bags) && bagPrice >= 0 ? ' · ' + money(bags * bagPrice) : ''));
      setText(root, 'trucks', isFinite(trucks) ? (trucks <= 1 ? '1 load (' + fmt(trucks * 100, 0) + '% of a 12-ton truck)' : fmt(Math.ceil(trucks), 0) + ' loads (12-ton trucks)') : '—');
      setText(root, 'exact', ok ? (metric
        ? fmt(yd3Exact * M3_PER_YD3, 2) + ' m³ / ' + fmt(yd3Exact * dens * TONNE_PER_TON, 2) + ' t before ' + fmt(waste, 0) + '% extra'
        : fmt(yd3Exact, 2) + ' yd³ / ' + fmt(yd3Exact * dens, 2) + ' tons before ' + fmt(waste, 0) + '% extra') : '—');
      setText(root, 'dens', isFinite(dens) ? fmt(dens, 2) + ' t/yd³ (' + fmt(dens * 2000 / 27, 0) + ' lb/ft³)' : '—');
    }

    $$(root, 'input[name="units"]').forEach(function (r) {
      r.addEventListener('change', function () { convertInputs(r.value === 'metric'); labels(); });
    });
    $$(root, 'input[name="shape"]').forEach(function (r) { r.addEventListener('change', function () { labels(); }); });
    wireMaterial(root);
    function validate() {
      var metric = radio(root, 'units') === 'metric', shape = radio(root, 'shape');
      var lu = metric ? 'meters' : 'feet';
      var lenName = shape === 'circle' ? 'diameter' : shape === 'triangle' ? 'base' : 'length';
      var widName = shape === 'triangle' ? 'height' : 'width';
      if (!(num($(root, '[name="length"]').value) > 0)) return ['length', 'Please enter the ' + lenName + ' in ' + lu + '.'];
      if (shape !== 'circle' && !(num($(root, '[name="width"]').value) > 0)) return ['width', 'Please enter the ' + widName + ' in ' + lu + '.'];
      if (!(num($(root, '[name="depth"]').value) > 0)) return ['depth', 'Please enter the depth in ' + (metric ? 'centimeters' : 'inches') + '.'];
      if (!(num($(root, '[name="density"]').value) > 0)) return ['density', 'Please enter a gravel density above 0.'];
      var w = num($(root, '[name="waste"]').value);
      if (isFinite(w) && w < 0) return ['waste', 'Extra / waste cannot be negative.'];
      return null;
    }

    // Labels and units update instantly; results wait for the button.
    root.addEventListener('input', function () { markStale(root); });
    root.addEventListener('change', function () { markStale(root); });
    root.addEventListener('submit', function (e) {
      e.preventDefault();
      var bad = validate();
      if (bad) { showError(root, bad[1], bad[0]); return; }
      showError(root, '');
      calc();
      showResults(root);
    });
    var reset = $(root, '[data-reset]');
    if (reset) reset.addEventListener('click', function () {
      $$(root, 'input,select').forEach(function (el) {
        if (el.type === 'radio') el.checked = !!defaults[el.name + '|' + el.value];
      });
      $$(root, 'input:not([type=radio]),select').forEach(function (el) {
        var k = Object.keys(defaults).filter(function (x) { return x.indexOf(el.name + '|') === 0; })[0];
        if (k) el.value = defaults[k];
      });
      labels(); hideResults(root); showError(root, '');
    });
    labels();
    root._refresh = labels;
  }

  /* ---------- Results helpers (results appear only after the button is pressed) ---------- */
  function showResults(root) {
    var o = $(root, '.gcalc-out'); if (!o) return;
    var wasHidden = o.hidden;
    o.hidden = false; o.classList.remove('stale'); root.classList.add('has-results');
    o.classList.remove('pop'); void o.offsetWidth; o.classList.add('pop');
    var r = o.getBoundingClientRect();
    if (wasHidden || r.top > window.innerHeight - 120 || r.top < 0) {
      o.scrollIntoView({ behavior: 'smooth', block: 'nearest' });
    }
    try { o.focus({ preventScroll: true }); } catch (e) {}
  }
  function hideResults(root) {
    var o = $(root, '.gcalc-out'); if (o) { o.hidden = true; o.classList.remove('stale'); }
    root.classList.remove('has-results');
  }
  function markStale(root) {
    var o = $(root, '.gcalc-out');
    if (o && !o.hidden) o.classList.add('stale');
  }
  function showError(root, msg, field) {
    var e = $(root, '.gcalc-err'); if (!e) return;
    $$(root, '.inp.bad').forEach(function (x) { x.classList.remove('bad'); });
    e.textContent = msg || ''; e.hidden = !msg;
    if (msg) {
      hideResults(root);
      var f = field && $(root, '[name="' + field + '"]');
      if (f) { if (f.parentNode.classList.contains('inp')) f.parentNode.classList.add('bad'); f.focus(); }
    }
  }

  /* ---------- Yards / tons converter ---------- */
  function initConvert(root) {
    var UNITS = {
      yd2t: ['cubic yards', 'tons'], t2yd: ['tons', 'cubic yards'],
      ft2t: ['cubic feet', 'tons'], t2ft: ['tons', 'cubic feet'],
      m2t: ['cubic meters', 'metric tonnes'], t2m: ['metric tonnes', 'cubic meters']
    };
    function calc() {
      var a = num($(root, '[name="amount"]').value);
      var dir = $(root, '[name="dir"]').value;
      var d = num($(root, '[name="density"]').value);   // short tons per yd3
      var dm = d * TONNE_PER_TON / M3_PER_YD3;           // tonnes per m3
      var r = NaN, how = '';
      if (a >= 0 && d > 0) {
        switch (dir) {
          case 'yd2t': r = a * d; how = fmt(a, 2) + ' yd³ × ' + fmt(d, 2) + ' t/yd³'; break;
          case 't2yd': r = a / d; how = fmt(a, 2) + ' t ÷ ' + fmt(d, 2) + ' t/yd³'; break;
          case 'ft2t': r = a / 27 * d; how = fmt(a, 2) + ' ft³ ÷ 27 × ' + fmt(d, 2); break;
          case 't2ft': r = a / d * 27; how = fmt(a, 2) + ' t ÷ ' + fmt(d, 2) + ' × 27'; break;
          case 'm2t': r = a * dm; how = fmt(a, 2) + ' m³ × ' + fmt(dm, 2) + ' t/m³'; break;
          case 't2m': r = a / dm; how = fmt(a, 2) + ' t ÷ ' + fmt(dm, 2) + ' t/m³'; break;
        }
      }
      var u = UNITS[dir];
      setText(root, 'res', isFinite(r) ? fmt(r, 2) + ' ' + u[1] : '—');
      setText(root, 'how', how ? how + ' = ' + fmt(r, 2) : '—');
      setText(root, 'lbft', isFinite(d) ? fmt(d * 2000 / 27, 1) + ' lb per cu ft · ' + fmt(d * 2000, 0) + ' lb per cu yd' : '—');
      setText(root, 'metric', isFinite(dm) ? fmt(dm * 1000, 0) + ' kg/m³' : '—');
      setText(root, 'yd-per-ton', isFinite(d) ? fmt(1 / d, 3) + ' cu yd per ton' : '—');
    }
    function unitLabel() { setText(root, 'from-u', UNITS[$(root, '[name="dir"]').value][0]); }
    var defaults = {};
    $$(root, 'input,select').forEach(function (el) { defaults[el.name] = el.value; });
    wireMaterial(root);
    $(root, '[name="dir"]').addEventListener('change', unitLabel);
    root.addEventListener('input', function () { markStale(root); });
    root.addEventListener('change', function () { markStale(root); });
    root.addEventListener('submit', function (e) {
      e.preventDefault();
      if (!(num($(root, '[name="amount"]').value) >= 0) || $(root, '[name="amount"]').value === '') { showError(root, 'Please enter an amount to convert.', 'amount'); return; }
      if (!(num($(root, '[name="density"]').value) > 0)) { showError(root, 'Please enter a density above 0.', 'density'); return; }
      showError(root, '');
      calc();
      showResults(root);
    });
    var reset = $(root, '[data-reset]');
    if (reset) reset.addEventListener('click', function () {
      $$(root, 'input,select').forEach(function (el) { if (el.name in defaults) el.value = defaults[el.name]; });
      unitLabel(); hideResults(root); showError(root, '');
    });
    unitLabel();
    root._refresh = unitLabel;
  }

  /* ---------- Result actions: Copy, Print / Save as PDF, Share ---------- */
  var ICONS = {
    copy: '<svg viewBox="0 0 24 24" aria-hidden="true"><rect x="9" y="9" width="11" height="11" rx="2"/><path d="M5 15V6a2 2 0 0 1 2-2h9"/></svg>',
    print: '<svg viewBox="0 0 24 24" aria-hidden="true"><path d="M7 9V3h10v6"/><rect x="3" y="9" width="18" height="8" rx="2"/><path d="M7 14h10v7H7z"/></svg>',
    share: '<svg viewBox="0 0 24 24" aria-hidden="true"><circle cx="18" cy="5" r="3"/><circle cx="6" cy="12" r="3"/><circle cx="18" cy="19" r="3"/><path d="M8.6 13.5l6.8 4M15.4 6.5l-6.8 4"/></svg>'
  };
  function clean(s) { return String(s || '').replace(/\s+/g, ' ').trim(); }
  function esc(s) { return String(s).replace(/[&<>"]/g, function (c) { return { '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;' }[c]; }); }
  function siteName() {
    var b = document.querySelector('.site-header .logo span'); return clean(b && b.textContent) || 'GravelStats';
  }

  // What the user typed, as [label, value] pairs (hidden fields skipped).
  function readInputs(root) {
    var out = [];
    $$(root, '.gcalc-form .seg').forEach(function (s) {
      var t = s.parentNode.querySelector('.seg-title');
      var on = s.querySelector('input:checked');
      if (on) out.push([clean(t ? t.textContent : s.getAttribute('aria-label')), clean(on.parentNode.textContent)]);
    });
    $$(root, '.gcalc-form .fld').forEach(function (f) {
      if (f.hidden || f.closest('[hidden]')) return;
      var lb = clean($(f, '.lb') && $(f, '.lb').textContent);
      var sel = $(f, 'select'), inp = $(f, 'input');
      if (sel) {
        var st = clean(sel.options[sel.selectedIndex] ? sel.options[sel.selectedIndex].text : sel.value);
        if (sel.name === 'material') st = st.replace(/\s*\([^)]*t\/yd³\)$/, '');   // density is listed on its own row
        out.push([lb, st]); return;
      }
      if (!inp) return;
      var v = clean(inp.value); if (v === '') v = '—';
      var pre = '', post = '';
      $$(f, '.inp em').forEach(function (em) {
        if (inp.compareDocumentPosition(em) & Node.DOCUMENT_POSITION_PRECEDING) pre += clean(em.textContent);
        else post += ' ' + clean(em.textContent);
      });
      out.push([lb, pre + v + post]);
    });
    return out;
  }
  // What the calculator returned, as [label, value] pairs.
  function readResults(root) {
    var o = $(root, '.gcalc-out'), out = [];
    var cr = $(o, '.conv-result'); if (cr) out.push(['Result', clean(cr.textContent)]);
    $$(o, '.big .stat').forEach(function (s) {
      var b = clean($(s, 'b').textContent), sm = clean($(s, 'small').textContent), i = clean($(s, 'i') && $(s, 'i').textContent);
      out.push([sm, b + (i ? ' (' + i + ')' : '')]);
    });
    $$(o, '.rows li').forEach(function (li) {
      var sp = li.querySelectorAll('span'); if (sp.length > 1) out.push([clean(sp[0].textContent), clean(sp[1].textContent)]);
    });
    return out;
  }
  // Form state as URL parameters, so a shared link reopens the same estimate.
  function stateParams(root) {
    var p = [];
    $$(root, '.gcalc-form input, .gcalc-form select').forEach(function (el) {
      if (!el.name || (el.type === 'radio' && !el.checked)) return;
      p.push(encodeURIComponent(el.name) + '=' + encodeURIComponent(el.value));
    });
    return p.join('&');
  }
  function applyParams(root) {
    if (!window.URLSearchParams || !location.search) return false;
    var q = new URLSearchParams(location.search), hit = false;
    $$(root, '.gcalc-form input, .gcalc-form select').forEach(function (el) {
      if (!el.name || !q.has(el.name)) return;
      var v = q.get(el.name); hit = true;
      if (el.type === 'radio') el.checked = el.value === v;
      else if (el.tagName === 'SELECT') { if ($$(el, 'option').some(function (o) { return o.value === v; })) el.value = v; }
      else el.value = v;
    });
    return hit;
  }

  function initActions(root) {
    var out = $(root, '.gcalc-out'), head = out && $(out, '.out-head');
    if (!head) return;
    var title = clean($(root, '.gcalc-head h2') && $(root, '.gcalc-head h2').textContent) || document.title;
    var bar = document.createElement('div');
    bar.className = 'out-actions';
    bar.innerHTML =
      '<span class="oa-label">Save or share this estimate</span>' +
      '<button type="button" class="oa" data-act="copy">' + ICONS.copy + '<span>Copy results</span></button>' +
      '<button type="button" class="oa" data-act="print">' + ICONS.print + '<span>Print / Save PDF</span></button>' +
      '<div class="oa-share"><button type="button" class="oa oa-main" data-act="share" aria-expanded="false" aria-haspopup="true">' + ICONS.share + '<span>Share</span></button>' +
      '<div class="share-menu" hidden role="menu" aria-label="Share your estimate">' +
        '<a role="menuitem" data-net="whatsapp" target="_blank" rel="noopener">WhatsApp</a>' +
        '<a role="menuitem" data-net="facebook" target="_blank" rel="noopener">Facebook</a>' +
        '<a role="menuitem" data-net="x" target="_blank" rel="noopener">X (Twitter)</a>' +
        '<a role="menuitem" data-net="gmail" target="_blank" rel="noopener">Gmail</a>' +
        '<a role="menuitem" data-net="email">Email</a>' +
        '<button type="button" role="menuitem" data-net="link">Copy link</button>' +
        (navigator.share ? '<button type="button" role="menuitem" data-net="native">More apps…</button>' : '') +
      '</div></div>' +
      '<span class="oa-msg" role="status" aria-live="polite"></span>';
    out.appendChild(bar);   // sits below the results and the fine print

    // Snapshot taken when Calculate is pressed, so later edits don't leak into copy/print/share.
    var snap = null;
    root.addEventListener('submit', function () {
      if (out.hidden) { snap = null; return; }
      snap = { inputs: readInputs(root), results: readResults(root), params: stateParams(root), when: new Date() };
    });
    root.addEventListener('reset', function () { snap = null; });
    var resetBtn = $(root, '[data-reset]');
    if (resetBtn) resetBtn.addEventListener('click', function () { snap = null; closeMenu(); });

    var msgTimer;
    function say(t) {
      var m = $(bar, '.oa-msg'); m.textContent = t;
      clearTimeout(msgTimer); msgTimer = setTimeout(function () { m.textContent = ''; }, 2600);
    }
    function shareUrl() {
      return location.origin + location.pathname + (snap && snap.params ? '?' + snap.params : '') + '#calculator';
    }
    function asText(withLink) {
      var s = snap, lines = [title + ' – ' + siteName(), '', 'Your entries:'];
      s.inputs.forEach(function (r) { lines.push('• ' + r[0] + ': ' + r[1]); });
      lines.push('', 'Results:');
      s.results.forEach(function (r) { lines.push('• ' + r[0] + ': ' + r[1]); });
      if (withLink) lines.push('', 'Open this estimate: ' + shareUrl());
      return lines.join('\n');
    }
    function copyText(t, okMsg) {
      function fallback() {
        var ta = document.createElement('textarea');
        ta.value = t; ta.setAttribute('readonly', ''); ta.style.position = 'fixed'; ta.style.opacity = '0';
        document.body.appendChild(ta); ta.select();
        var ok = false; try { ok = document.execCommand('copy'); } catch (e) {}
        document.body.removeChild(ta);
        say(ok ? okMsg : 'Copy failed. Select the text and copy it manually.');
      }
      if (navigator.clipboard && window.isSecureContext) navigator.clipboard.writeText(t).then(function () { say(okMsg); }, fallback);
      else fallback();
    }
    function ready() {
      if (!snap || out.hidden) { say('Press Calculate first.'); return false; }
      return true;
    }

    function printSheet() {
      var s = snap, d = s.when;
      var rows = function (arr) { return arr.map(function (r) { return '<tr><th>' + esc(r[0]) + '</th><td>' + esc(r[1]) + '</td></tr>'; }).join(''); };
      var fine = $(out, '.fine');
      var el = document.getElementById('gm-print');
      if (!el) { el = document.createElement('div'); el.id = 'gm-print'; document.body.appendChild(el); }
      el.innerHTML =
        '<div class="pr-head"><strong>' + esc(siteName()) + '</strong><span>' + esc(d.toLocaleDateString('en-US', { year: 'numeric', month: 'long', day: 'numeric' })) + '</span></div>' +
        '<h1>' + esc(title) + '</h1>' +
        '<h2>Your entries</h2><table>' + rows(s.inputs) + '</table>' +
        '<h2>Results</h2><table class="pr-res">' + rows(s.results) + '</table>' +
        (fine ? '<p class="pr-fine">' + esc(clean(fine.textContent)) + '</p>' : '') +
        '<p class="pr-url">' + esc(shareUrl()) + '</p>';
      var oldTitle = document.title;
      document.title = title + ' – ' + siteName() + ' estimate';   // becomes the PDF file name
      document.documentElement.classList.add('print-calc');
      var done = function () {
        document.documentElement.classList.remove('print-calc');
        document.title = oldTitle;
        window.removeEventListener('afterprint', done);
      };
      window.addEventListener('afterprint', done);
      setTimeout(function () { window.print(); setTimeout(done, 1500); }, 30);
    }

    var menu = $(bar, '.share-menu'), shareBtn = $(bar, '[data-act="share"]');
    function closeMenu() { menu.hidden = true; shareBtn.setAttribute('aria-expanded', 'false'); }
    function openMenu() {
      var u = shareUrl(), txt = asText(false), enc = encodeURIComponent;
      var subj = title + ' – my estimate';
      $(menu, '[data-net="whatsapp"]').href = 'https://wa.me/?text=' + enc(txt + '\n\n' + u);
      $(menu, '[data-net="facebook"]').href = 'https://www.facebook.com/sharer/sharer.php?u=' + enc(u);
      var short = snap.results.slice(0, 2).map(function (r) { return r[1].split(' (')[0] + ' ' + r[0].toLowerCase(); }).join(', ');
      $(menu, '[data-net="x"]').href = 'https://twitter.com/intent/tweet?text=' + enc(title + ': ' + short) + '&url=' + enc(u);
      $(menu, '[data-net="gmail"]').href = 'https://mail.google.com/mail/?view=cm&fs=1&su=' + enc(subj) + '&body=' + enc(txt + '\n\n' + u);
      $(menu, '[data-net="email"]').href = 'mailto:?subject=' + enc(subj) + '&body=' + enc(txt + '\n\n' + u);
      menu.style.left = '0'; menu.style.right = 'auto';
      menu.hidden = false; shareBtn.setAttribute('aria-expanded', 'true');
      // Keep the menu on screen whichever line the Share button wrapped to.
      var r = menu.getBoundingClientRect(), vw = document.documentElement.clientWidth;
      if (r.right > vw - 8) { menu.style.left = 'auto'; menu.style.right = '0'; }
    }

    bar.addEventListener('click', function (e) {
      var b = e.target.closest('[data-act],[data-net]'); if (!b) return;
      var act = b.getAttribute('data-act'), net = b.getAttribute('data-net');
      if (act === 'copy') { if (ready()) copyText(asText(true), 'Results copied to clipboard.'); return; }
      if (act === 'print') { if (ready()) printSheet(); return; }
      if (act === 'share') {
        if (!ready()) return;
        var touch = window.matchMedia && matchMedia('(pointer: coarse)').matches;
        if (navigator.share && touch) {
          navigator.share({ title: title, text: asText(false), url: shareUrl() }).catch(function () {});
          return;
        }
        if (menu.hidden) openMenu(); else closeMenu();
        return;
      }
      if (net === 'link') { copyText(shareUrl(), 'Link copied. Anyone who opens it sees this estimate.'); closeMenu(); return; }
      if (net === 'native') { navigator.share({ title: title, text: asText(false), url: shareUrl() }).catch(function () {}); closeMenu(); return; }
      if (net) setTimeout(closeMenu, 0);
    });
    document.addEventListener('click', function (e) { if (!menu.hidden && !e.target.closest('.oa-share')) closeMenu(); });
    document.addEventListener('keydown', function (e) { if (e.key === 'Escape' && !menu.hidden) { closeMenu(); shareBtn.focus(); } });
    root.addEventListener('input', closeMenu);

    // A shared link (?length=..&depth=..) reopens the same entries and shows the result.
    if (root.id === 'calculator' && applyParams(root)) {
      if (root._refresh) root._refresh();
      var ev; try { ev = new Event('submit', { cancelable: true }); } catch (x) { ev = document.createEvent('Event'); ev.initEvent('submit', false, true); }
      root.dispatchEvent(ev);
      setTimeout(function () { if (!out.hidden) out.scrollIntoView({ block: 'start' }); }, 60);
    }
  }

  function boot() {
    $$(document, '[data-calc="gravel"]').forEach(initGravel);
    $$(document, '[data-calc="convert"]').forEach(initConvert);
    $$(document, '[data-calc]').forEach(initActions);
    // Mobile nav
    var btn = document.querySelector('.menu-btn'), nav = document.getElementById('nav');
    if (btn && nav) btn.addEventListener('click', function () {
      var open = nav.classList.toggle('open'); btn.setAttribute('aria-expanded', open ? 'true' : 'false');
    });
    $$(document, '.dd>button').forEach(function (b) {
      b.addEventListener('click', function () {
        var p = b.parentNode, open = p.classList.toggle('open'); b.setAttribute('aria-expanded', open ? 'true' : 'false');
      });
    });
  }
  if (document.readyState === 'loading') document.addEventListener('DOMContentLoaded', boot); else boot();
})();
