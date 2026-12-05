/* ============================================================
   GARK — Admin « محتوى الموقع » (admin-contenu.html)
   Enregistre dans la table site_contenu (voir supabase-contenu.sql) :
   images, faq, zones, bandeau, carte, legal.
   Le site public lit ces valeurs avec site-contenu.js.
   ============================================================ */
(function () {
  'use strict';
  var S = window.GARK_SUIVI, ui = S.ui, esc = S.esc;
  var supabase = window.MNA && window.MNA.getClient();
  var DICT = window.GARK_I18N_DICT || {};
  var BUCKET = 'realisations';
  var KEYS = ['images', 'faq', 'zones', 'bandeau', 'carte', 'legal'];

  var PAGES = [
    { k: 'index',        ar: 'الصفحة الرئيسية', fr: 'Accueil' },
    { k: 'services',     ar: 'الخدمات',          fr: 'Nos services' },
    { k: 'service',      ar: 'صفحة كل خدمة',     fr: 'Détail d\'un service' },
    { k: 'realisations', ar: 'الإنجازات',        fr: 'Nos réalisations' },
    { k: 'apropos',      ar: 'من نحن',           fr: 'Notre entreprise' },
    { k: 'contact',      ar: 'اتصل بنا',         fr: 'Contact' },
    { k: 'devis',        ar: 'طلب الديفي',       fr: 'Devis gratuit' },
    { k: 'estimation',   ar: 'التقدير أونلاين',  fr: 'Estimation caméras' },
    { k: 'faq',          ar: 'الأسئلة الشائعة',  fr: 'Questions fréquentes' }
  ];

  var LEGAL = [
    { k: 'raison_sociale',    ar: 'الاسم القانوني (Raison sociale)', ph: 'GARK' },
    { k: 'forme_juridique',   ar: 'الشكل القانوني (Forme juridique)', ph: 'Ex : Auto-entrepreneur, SARL AU…' },
    { k: 'siege',             ar: 'عنوان المقر (Siège social)', ph: 'Adresse complète, Fès, Maroc' },
    { k: 'rc',                ar: 'السجل التجاري (RC)', ph: '' },
    { k: 'ice',               ar: 'ICE', ph: '15 chiffres' },
    { k: 'if_fiscal',         ar: 'التعريف الضريبي (IF)', ph: '' },
    { k: 'patente',           ar: 'الباتانتا (Taxe professionnelle)', ph: '' },
    { k: 'responsable',       ar: 'المسؤول على النشر (اسم المسير)', ph: 'Prénom Nom' },
    { k: 'cndp',              ar: 'رقم التصريح عند CNDP (إلا كاين)', ph: '' },
    { k: 'hebergeur_nom',     ar: 'المستضيف: الاسم', ph: 'GitHub, Inc.' },
    { k: 'hebergeur_adresse', ar: 'المستضيف: العنوان', ph: '' },
    { k: 'hebergeur_site',    ar: 'المستضيف: الموقع', ph: 'https://…' }
  ];

  var ICONS = [
    ['fa-question', 'سؤال'], ['fa-tag', 'الثمن'], ['fa-shopping-cart', 'الماتريال'], ['fa-hand-holding-usd', 'الخلاص'],
    ['fa-clock', 'الوقت'], ['fa-shield-alt', 'الضمان'], ['fa-file-signature', 'الديفي'], ['fa-map-marker-alt', 'المنطقة'],
    ['fa-network-wired', 'الشبكة'], ['fa-video', 'الكاميرات'], ['fa-mobile-alt', 'التليفون'], ['fa-tools', 'التركيب'],
    ['fa-wifi', 'Wi-Fi'], ['fa-hdd', 'التسجيل']
  ];

  var saved = {};   // valeurs en base
  var draft = {};   // valeurs en cours de modification
  var tab = 'guide';
  var prevTheme = 'dark';
  var uploadFor = null;

  function clone(o) { return JSON.parse(JSON.stringify(o || {})); }
  function norm(s) { return String(s || '').replace(/\s+/g, ' ').trim(); }
  function $(id) { return document.getElementById(id); }
  function same(a, b) { return JSON.stringify(a || {}) === JSON.stringify(b || {}); }
  function isDirty(k) { return !same(clean(k, draft[k]), clean(k, saved[k])); }
  function anyDirty() { return KEYS.some(isDirty); }

  // Valeur propre à enregistrer (sans lignes vides)
  function clean(k, v) {
    v = clone(v);
    if (k === 'faq') v.items = (v.items || []).filter(function (it) { return it && (norm(it.q && it.q.fr) || norm(it.r && it.r.fr) || norm(it.q && it.q.ar) || norm(it.r && it.r.ar)); });
    if (k === 'zones') v.items = (v.items || []).filter(function (z) { return z && (norm(z.fr) || norm(z.ar) || norm(z.en)); });
    if (k === 'images' || k === 'legal') Object.keys(v).forEach(function (x) { if (!norm(v[x])) delete v[x]; });
    return v;
  }

  /* ---------------- Onglets ---------------- */
  function showTab(t) {
    tab = t;
    document.querySelectorAll('.tab').forEach(function (b) { b.setAttribute('aria-selected', String(b.dataset.tab === t)); });
    document.querySelectorAll('.panel').forEach(function (p) { p.hidden = p.dataset.panel !== t; });
    $('saveBar').hidden = t === 'guide';
    try { history.replaceState(null, '', '#' + t); } catch (e) {}
    refreshState();
  }

  function refreshState() {
    document.querySelectorAll('.tab[data-tab]').forEach(function (b) {
      b.classList.toggle('dirty', KEYS.indexOf(b.dataset.tab) >= 0 && isDirty(b.dataset.tab));
    });
    var st = $('saveState'), d = KEYS.indexOf(tab) >= 0 && isDirty(tab), other = anyDirty();
    st.className = 'state' + (other ? ' dirty' : '');
    st.textContent = d ? '⚠ كاين تبديلات ما تحفظاتش' : other ? '⚠ كاين تبديلات ما تحفظاتش فخانة أخرى (النقطة الصفرا)' : 'كلشي محفوظ ✓';
    $('saveBtn').disabled = !other;
    $('undoBtn').disabled = !d;
  }
  function changed() { refreshState(); }

  /* ---------------- Images ---------------- */
  function renderImages() {
    var imgs = draft.images || {};
    $('imgGrid').innerHTML = PAGES.map(function (p) {
      var u = window.GARK_SAFE.url(imgs[p.k]);
      return '<div class="img-card" data-k="' + p.k + '">' +
        '<div class="img-prev' + (prevTheme === 'light' ? ' light' : '') + '"' + (u ? ' style="background-image:url(\'' + u + '\')"' : '') + '>' +
          '<b>' + esc(p.ar) + '</b><small class="ltr" dir="ltr">' + esc(p.fr) + '</small>' +
          (u ? '' : '<span class="none">بلا صورة (التصميم العادي)</span>') +
        '</div>' +
        '<div class="img-body">' +
          '<div class="img-actions">' +
            '<button type="button" class="btn btn-primary btn-sm" data-act="up"><i class="fas fa-upload"></i> ' + (u ? 'بدل الصورة' : 'زيد صورة') + '</button>' +
            (u ? '<button type="button" class="btn btn-danger btn-sm" data-act="rm"><i class="fas fa-trash"></i> حيد</button>' : '') +
          '</div>' +
          '<input type="url" data-act="url" placeholder="ولا لصق رابط صورة https://…" value="' + esc(imgs[p.k] || '') + '">' +
        '</div></div>';
    }).join('');
  }

  async function uploadImage(file, page) {
    if (!/^image\/(jpeg|png|webp)$/.test(file.type)) { ui.toast('غير JPG ولا PNG ولا WebP', 'warning'); return; }
    if (file.size > 15 * 1024 * 1024) { ui.toast('الصورة كبيرة بزاف (أكثر من 15 MB)', 'warning'); return; }
    ui.loader(true);
    try {
      var f = window.GARK_IMG ? await window.GARK_IMG.compress(file, 1920, 0.8) : file;
      var ext = ({ 'image/png': 'png', 'image/jpeg': 'jpg', 'image/webp': 'webp' })[f.type] || 'jpg';
      var path = 'bannieres/' + page + '-' + Date.now() + '.' + ext;
      var r = await supabase.storage.from(BUCKET).upload(path, f, { cacheControl: '31536000', upsert: false, contentType: f.type });
      if (r.error) throw r.error;
      var url = supabase.storage.from(BUCKET).getPublicUrl(path).data.publicUrl;
      draft.images = draft.images || {};
      draft.images[page] = url;
      renderImages();
      changed();
      ui.toast('الصورة تطلعات. ضغط «حفظ» باش تبان فالموقع', 'info');
    } catch (err) {
      console.error(err);
      ui.toast(ui.errMsg(err), 'error');
    } finally { ui.loader(false); }
  }

  /* ---------------- FAQ ---------------- */
  function iconOptions(sel) {
    return ICONS.map(function (i) { return '<option value="' + i[0] + '"' + (i[0] === sel ? ' selected' : '') + '>' + esc(i[1]) + '</option>'; }).join('');
  }
  function lang3(prefix, idx, v, label, big) {
    v = v || {};
    var tag = big ? 'textarea' : 'input';
    function f(l, title, dir, req) {
      var val = esc(v[l] || '');
      var field = big ? '<textarea data-f="' + prefix + '.' + l + '" data-i="' + idx + '" dir="' + dir + '" maxlength="1500">' + val + '</textarea>'
                      : '<input data-f="' + prefix + '.' + l + '" data-i="' + idx + '" dir="' + dir + '" maxlength="300" value="' + val + '">';
      return '<div class="form-field"><label><span class="flag">' + l.toUpperCase() + '</span> ' + title + (req ? ' <span class="req">*</span>' : '') + '</label>' + field + '</div>';
    }
    return '<div class="hint" style="margin:0.4rem 0;">' + label + '</div><div class="lang3">' +
      f('fr', 'بالفرنسية', 'ltr', true) + f('ar', 'بالعربية', 'rtl') + f('en', 'بالإنجليزية', 'ltr') + '</div>';
  }
  function renderFaq() {
    var items = (draft.faq && draft.faq.items) || [];
    $('faqDefaultInfo').hidden = items.length > 0;
    $('faqRows').innerHTML = items.length ? items.map(function (it, i) {
      return '<div class="row-card">' +
        '<div class="row-head"><span class="num">' + (i + 1) + '</span>' +
          '<span class="grow">' + esc(norm(it.q && (it.q.ar || it.q.fr)) || 'سؤال جديد') + '</span>' +
          '<select data-f="icon" data-i="' + i + '" title="الأيقونة">' + iconOptions(it.icon || 'fa-question') + '</select>' +
          '<button type="button" class="icon-btn" data-move="-1" data-i="' + i + '" title="طلع"' + (i === 0 ? ' disabled' : '') + '><i class="fas fa-arrow-up"></i></button>' +
          '<button type="button" class="icon-btn" data-move="1" data-i="' + i + '" title="هبط"' + (i === items.length - 1 ? ' disabled' : '') + '><i class="fas fa-arrow-down"></i></button>' +
          '<button type="button" class="icon-btn del" data-del="' + i + '" title="حيد"><i class="fas fa-trash"></i></button>' +
        '</div>' +
        lang3('q', i, it.q, 'السؤال', false) +
        lang3('r', i, it.r, 'الجواب', true) +
      '</div>';
    }).join('') : '<div class="empty">ما كاين حتى سؤال هنا. الموقع كيبين الأسئلة الأصلية.</div>';
  }

  async function fetchDoc(url) {
    var r = await fetch(url, { cache: 'no-store' });
    if (!r.ok) throw new Error('HTTP ' + r.status);
    return new DOMParser().parseFromString(await r.text(), 'text/html');
  }
  function tr3(fr) {
    var k = norm(fr), e = DICT[k] || [];
    return { fr: k, ar: e[0] || '', en: e[1] || '' };
  }
  async function importFaq() {
    if (((draft.faq && draft.faq.items) || []).length && !confirm('غادي نزيدو الأسئلة الأصلية من بعد اللي كاينين. واخا؟')) return;
    ui.loader(true);
    try {
      var doc = await fetchDoc('faq.html');
      var list = Array.prototype.map.call(doc.querySelectorAll('.faq-list .faq-item'), function (d) {
        var ic = d.querySelector('.faq-q-icon i');
        var icon = ic ? (Array.prototype.find.call(ic.classList, function (c) { return /^fa-/.test(c) && c !== 'fa-fw'; }) || 'fa-question') : 'fa-question';
        return { q: tr3(d.querySelector('.faq-q-text').textContent), r: tr3(d.querySelector('.faq-answer').textContent), icon: icon };
      });
      draft.faq = draft.faq || {};
      draft.faq.items = (draft.faq.items || []).concat(list);
      renderFaq(); changed();
      ui.toast(list.length + ' أسئلة تزادو. راجعهم وضغط «حفظ»', 'info');
    } catch (err) { ui.toast('ما قدرناش نجيبو الأسئلة: ' + err.message, 'error'); }
    finally { ui.loader(false); }
  }

  /* ---------------- Zones ---------------- */
  function renderZones() {
    var items = (draft.zones && draft.zones.items) || [];
    $('zonesDefaultInfo').hidden = items.length > 0;
    $('zoneRows').innerHTML = items.length ? items.map(function (z, i) {
      return '<div class="zone-row">' +
        '<span class="row-head" style="margin:0"><span class="num">' + (i + 1) + '</span></span>' +
        '<input data-z="fr" data-i="' + i + '" dir="ltr" maxlength="60" placeholder="FR * (ex : Fès)" value="' + esc(z.fr || '') + '">' +
        '<input class="z-ar" data-z="ar" data-i="' + i + '" dir="rtl" maxlength="60" placeholder="AR (مثلا: فاس)" value="' + esc(z.ar || '') + '">' +
        '<input class="z-en" data-z="en" data-i="' + i + '" dir="ltr" maxlength="60" placeholder="EN (ex: Fez)" value="' + esc(z.en || '') + '">' +
        '<span class="acts">' +
          '<button type="button" class="icon-btn" data-zmove="-1" data-i="' + i + '" title="طلع"' + (i === 0 ? ' disabled' : '') + '><i class="fas fa-arrow-up"></i></button>' +
          '<button type="button" class="icon-btn del" data-zdel="' + i + '" title="حيد"><i class="fas fa-trash"></i></button>' +
        '</span></div>';
    }).join('') : '<div class="empty">ما كاينة حتى منطقة هنا. الموقع كيبين المناطق الأصلية.</div>';
  }
  async function importZones() {
    ui.loader(true);
    try {
      var doc = await fetchDoc('contact.html');
      var list = Array.prototype.map.call(doc.querySelectorAll('.zone-grid .zone-card span'), function (s) { return tr3(s.textContent); });
      draft.zones = draft.zones || {};
      draft.zones.items = (draft.zones.items || []).concat(list);
      renderZones(); changed();
      ui.toast(list.length + ' مناطق تزادو. ضغط «حفظ»', 'info');
    } catch (err) { ui.toast('ما قدرناش نجيبو المناطق: ' + err.message, 'error'); }
    finally { ui.loader(false); }
  }

  /* ---------------- Bandeau ---------------- */
  var PAGE_LINKS = ['devis.html', 'estimation.html', 'contact.html', 'services.html', 'realisations.html', 'faq.html'];
  function renderBandeau() {
    var b = draft.bandeau || {}, t = b.texte || {};
    $('banActif').checked = !!b.actif;
    $('banFr').value = t.fr || ''; $('banAr').value = t.ar || ''; $('banEn').value = t.en || '';
    var l = b.lien || '';
    $('banLienSel').value = !l ? '' : PAGE_LINKS.indexOf(l) >= 0 ? l : 'custom';
    $('banLien').hidden = $('banLienSel').value !== 'custom';
    $('banLien').value = PAGE_LINKS.indexOf(l) >= 0 ? '' : l;
    previewBandeau();
  }
  function readBandeau() {
    var sel = $('banLienSel').value;
    draft.bandeau = {
      actif: $('banActif').checked,
      texte: { fr: $('banFr').value.trim(), ar: $('banAr').value.trim(), en: $('banEn').value.trim() },
      lien: sel === 'custom' ? $('banLien').value.trim() : sel
    };
    $('banLien').hidden = sel !== 'custom';
    previewBandeau(); changed();
  }
  function previewBandeau() {
    var b = draft.bandeau || {}, t = b.texte || {}, p = $('banPrev');
    var txt = t.ar || t.fr;
    p.className = 'ban-prev' + (b.actif && txt ? '' : ' off');
    p.innerHTML = b.actif && txt ? '<i class="fas fa-bullhorn"></i> ' + esc(txt) + (b.lien ? ' <i class="fas fa-link" style="opacity:.7"></i>' : '')
      : (b.actif ? 'كتب النص بالفرنسية على الأقل' : 'الشريط مطفي (ما كيبانش فالموقع)');
  }

  /* ---------------- Carte ---------------- */
  function mapUrl(u) {
    u = String(u || '').trim();
    var m = u.match(/src="([^"]+)"/);
    if (m) u = m[1];
    u = u.replace(/&amp;/g, '&');
    return /^https:\/\/www\.google\.com\/maps\/embed\?[^\s"'<>]+$/.test(u) ? u : '';
  }
  function renderCarte(keepInput) {
    var raw = (draft.carte && draft.carte.url) || '';
    if (!keepInput) $('mapUrl').value = raw;
    var u = mapUrl($('mapUrl').value);
    var typed = $('mapUrl').value.trim();
    $('mapHint').textContent = typed && !u ? '⚠ هاد الرابط ما صالحش. خاصو يبدا بـ https://www.google.com/maps/embed' : '';
    $('mapHint').style.color = typed && !u ? '#f59e0b' : '';
    var box = $('mapPrev');
    if (box.__u === u) return;
    box.__u = u;
    box.innerHTML = u ? '<iframe src="' + esc(u) + '" loading="lazy" referrerpolicy="no-referrer-when-downgrade" title="Carte"></iframe>' : '<div class="empty">ما كايناش خريطة</div>';
  }

  /* ---------------- Légal ---------------- */
  function renderLegal() {
    var v = draft.legal || {};
    $('legalGrid').innerHTML = LEGAL.map(function (f) {
      return '<div class="form-field"><label for="lg_' + f.k + '">' + esc(f.ar) + '</label>' +
        '<input id="lg_' + f.k + '" data-l="' + f.k + '" dir="auto" maxlength="300" placeholder="' + esc(f.ph) + '" value="' + esc(v[f.k] || '') + '">' + '</div>';
    }).join('');
  }

  function renderAll() { renderImages(); renderFaq(); renderZones(); renderBandeau(); renderCarte(); renderLegal(); refreshState(); }

  /* ---------------- Vérifier & enregistrer ---------------- */
  function check(k, v) {
    if (k === 'faq') {
      for (var i = 0; i < v.items.length; i++) {
        var it = v.items[i];
        if (!norm(it.q && it.q.fr) || !norm(it.r && it.r.fr)) return 'السؤال رقم ' + (i + 1) + ': خاص السؤال والجواب بالفرنسية';
      }
    }
    if (k === 'zones') {
      for (var j = 0; j < v.items.length; j++) if (!norm(v.items[j].fr)) return 'المنطقة رقم ' + (j + 1) + ': خاص الاسم بالفرنسية';
    }
    if (k === 'bandeau' && v.actif) {
      if (!norm(v.texte && v.texte.fr)) return 'شريط الإعلان: كتب النص بالفرنسية';
      if (v.lien && PAGE_LINKS.indexOf(v.lien) < 0 && !/^https:\/\/[^\s"'<>]+\.[^\s"'<>]+$/.test(v.lien)) return 'شريط الإعلان: الرابط خاصو يبدا بـ https://';
    }
    if (k === 'carte' && norm(v.url) && !mapUrl(v.url)) return 'الخريطة: الرابط ما صالحش';
    if (k === 'images') {
      for (var p in v) if (!window.GARK_SAFE.url(v[p]) || !/^https:\/\//.test(v[p])) return 'صورة «' + p + '»: الرابط خاصو يبدا بـ https://';
    }
    return '';
  }

  async function saveAll() {
    var todo = KEYS.filter(isDirty);
    if (!todo.length) return;
    for (var i = 0; i < todo.length; i++) {
      var v0 = clean(todo[i], draft[todo[i]]);
      var msg = check(todo[i], v0);
      if (msg) { showTab(todo[i]); ui.toast(msg, 'warning'); return; }
    }
    ui.loader(true);
    try {
      for (var j = 0; j < todo.length; j++) {
        var k = todo[j], v = clean(k, draft[k]);
        if (k === 'carte') v.url = mapUrl(v.url);
        var r = await supabase.from('site_contenu').upsert({ cle: k, valeur: v, updated_at: new Date().toISOString() }, { onConflict: 'cle' });
        if (r.error) throw r.error;
        saved[k] = clone(v);
        draft[k] = clone(v);
      }
      try { localStorage.removeItem('gark-contenu-v1'); } catch (e) {}
      renderAll();
      ui.toast('تحفظ ✓ غادي يبان فالموقع فأقل من 10 دقايق');
    } catch (err) {
      console.error(err);
      ui.toast(ui.missingSql(err) ? 'خدم أولا supabase-contenu.sql فـ Supabase' : ui.errMsg(err), 'error');
    } finally { ui.loader(false); }
  }

  function undo() {
    if (!isDirty(tab)) return;
    draft[tab] = clone(saved[tab]);
    renderAll();
  }

  async function load() {
    ui.loader(true);
    try {
      var r = await supabase.from('site_contenu').select('cle, valeur');
      if (r.error) {
        if (ui.missingSql(r.error)) $('tableWarning').hidden = false;
        else throw r.error;
      }
      saved = {};
      (r.data || []).forEach(function (row) { saved[row.cle] = row.valeur || {}; });
      KEYS.forEach(function (k) { saved[k] = clean(k, saved[k] || {}); draft[k] = clone(saved[k]); });
      ui.connection(true);
      renderAll();
    } catch (err) {
      console.error(err);
      ui.connection(false);
      ui.toast(ui.errMsg(err), 'error');
    } finally { ui.loader(false); }
  }

  /* ---------------- Événements ---------------- */
  function boot() {
    document.querySelectorAll('.tab').forEach(function (b) { b.addEventListener('click', function () { showTab(b.dataset.tab); }); });
    document.querySelectorAll('[data-go]').forEach(function (b) { b.addEventListener('click', function () { showTab(b.dataset.go); window.scrollTo({ top: 0, behavior: 'smooth' }); }); });
    document.querySelectorAll('[data-prev-theme]').forEach(function (b) { b.addEventListener('click', function () { prevTheme = b.dataset.prevTheme; renderImages(); }); });

    // Images
    $('imgGrid').addEventListener('click', function (e) {
      var b = e.target.closest('[data-act]'); if (!b) return;
      var k = b.closest('.img-card').dataset.k;
      if (b.dataset.act === 'up') { uploadFor = k; $('imgFile').value = ''; $('imgFile').click(); }
      if (b.dataset.act === 'rm') { if (draft.images) delete draft.images[k]; renderImages(); changed(); }
    });
    $('imgGrid').addEventListener('change', function (e) {
      var inp = e.target.closest('[data-act="url"]'); if (!inp) return;
      var k = inp.closest('.img-card').dataset.k;
      draft.images = draft.images || {};
      var v = inp.value.trim();
      if (v) draft.images[k] = v; else delete draft.images[k];
      renderImages(); changed();
    });
    $('imgFile').addEventListener('change', function () { var f = this.files && this.files[0]; if (f && uploadFor) uploadImage(f, uploadFor); });

    // FAQ
    $('faqAdd').addEventListener('click', function () {
      draft.faq = draft.faq || {}; draft.faq.items = draft.faq.items || [];
      draft.faq.items.push({ q: { fr: '', ar: '', en: '' }, r: { fr: '', ar: '', en: '' }, icon: 'fa-question' });
      renderFaq(); changed();
      var last = $('faqRows').lastElementChild; if (last) { last.scrollIntoView({ behavior: 'smooth', block: 'center' }); var i = last.querySelector('input'); if (i) i.focus(); }
    });
    $('faqImport').addEventListener('click', importFaq);
    $('faqRows').addEventListener('input', function (e) {
      var el = e.target, f = el.dataset.f; if (!f) return;
      var it = draft.faq.items[+el.dataset.i];
      if (f === 'icon') it.icon = el.value;
      else { var p = f.split('.'); it[p[0]] = it[p[0]] || {}; it[p[0]][p[1]] = el.value; }
      if (f.indexOf('q.') === 0) { var g = el.closest('.row-card').querySelector('.grow'); g.textContent = norm(it.q.ar || it.q.fr) || 'سؤال جديد'; }
      changed();
    });
    $('faqRows').addEventListener('change', function (e) { if (e.target.dataset.f === 'icon') { draft.faq.items[+e.target.dataset.i].icon = e.target.value; changed(); } });
    $('faqRows').addEventListener('click', function (e) {
      var items = draft.faq && draft.faq.items; if (!items) return;
      var m = e.target.closest('[data-move]'), d = e.target.closest('[data-del]');
      if (m) { var i = +m.dataset.i, j = i + (+m.dataset.move); if (j < 0 || j >= items.length) return; var t = items[i]; items[i] = items[j]; items[j] = t; renderFaq(); changed(); }
      if (d) { if (!confirm('نحيدو هاد السؤال؟')) return; items.splice(+d.dataset.del, 1); renderFaq(); changed(); }
    });

    // Zones
    $('zoneAdd').addEventListener('click', function () {
      draft.zones = draft.zones || {}; draft.zones.items = draft.zones.items || [];
      draft.zones.items.push({ fr: '', ar: '', en: '' });
      renderZones(); changed();
      var ins = $('zoneRows').querySelectorAll('input[data-z="fr"]'); if (ins.length) ins[ins.length - 1].focus();
    });
    $('zoneImport').addEventListener('click', importZones);
    $('zoneRows').addEventListener('input', function (e) {
      var el = e.target; if (!el.dataset.z) return;
      draft.zones.items[+el.dataset.i][el.dataset.z] = el.value; changed();
    });
    $('zoneRows').addEventListener('click', function (e) {
      var items = draft.zones && draft.zones.items; if (!items) return;
      var m = e.target.closest('[data-zmove]'), d = e.target.closest('[data-zdel]');
      if (m) { var i = +m.dataset.i, j = i - 1; if (j < 0) return; var t = items[i]; items[i] = items[j]; items[j] = t; renderZones(); changed(); }
      if (d) { items.splice(+d.dataset.zdel, 1); renderZones(); changed(); }
    });

    // Bandeau
    ['banActif', 'banFr', 'banAr', 'banEn', 'banLienSel', 'banLien'].forEach(function (id) {
      $(id).addEventListener('input', readBandeau);
      $(id).addEventListener('change', readBandeau);
    });

    // Carte
    $('mapUrl').addEventListener('input', function () { draft.carte = { url: $('mapUrl').value.trim() }; renderCarte(true); changed(); });

    // Légal
    $('legalGrid').addEventListener('input', function (e) {
      var k = e.target.dataset.l; if (!k) return;
      draft.legal = draft.legal || {}; draft.legal[k] = e.target.value; changed();
    });
    $('legalGh').addEventListener('click', function () {
      draft.legal = draft.legal || {};
      draft.legal.hebergeur_nom = 'GitHub, Inc. (GitHub Pages)';
      draft.legal.hebergeur_adresse = '88 Colin P. Kelly Jr. Street, San Francisco, CA 94107, USA';
      draft.legal.hebergeur_site = 'https://pages.github.com';
      renderLegal(); changed();
    });

    $('saveBtn').addEventListener('click', saveAll);
    $('undoBtn').addEventListener('click', undo);
    window.addEventListener('beforeunload', function (e) { if (anyDirty()) { e.preventDefault(); e.returnValue = ''; } });
    document.addEventListener('keydown', function (e) { if ((e.ctrlKey || e.metaKey) && e.key === 's') { e.preventDefault(); saveAll(); } });

    var h = (location.hash || '').slice(1);
    showTab(KEYS.indexOf(h) >= 0 ? h : 'guide');
    load();
  }

  ui.onAuth(boot);
})();
