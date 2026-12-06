/* ============================================================
   GARK — Contenu du site réglé dans l'admin (page « محتوى الموقع »)
   Fichier : site-contenu.js (chargé après config.js sur le site public)
   - Coordonnées : tous les liens tel:, mailto: et WhatsApp suivent
     Admin > Paramètres (téléphone, email, WhatsApp).
   - Informations légales  : éléments [data-c="legal.xxx"]
   - Photo de la bannière  : bannière (hero) de chaque page
   - FAQ                   : liste [data-c-faq] (page faq.html)
   - Zones d'intervention  : [data-c-zones] (contact.html, services.html)
   - Bandeau d'annonce     : en haut de toutes les pages
   - Carte Google Maps     : [data-c-map] (contact.html)
   - Villes desservies     : {villes} / {ville} / {zone} dans les textes
                             (remplis par i18n.js), liste [data-c-villes]
                             (footer) et zone de SEO (JSON-LD)
   Un bloc vide dans l'admin = le site garde son contenu d'origine.
   ============================================================ */
(function () {
  'use strict';
  var page = (location.pathname.split('/').pop() || 'index.html').toLowerCase();
  if (/^admin|^login/.test(page)) return;
  page = page.replace(/\.html$/, '') || 'index';

  var KEY = 'gark-contenu-v1';
  var TTL = 10 * 60 * 1000;
  var data = null;   // { settings:{...}, legal:{}, images:{}, faq:{}, zones:{}, bandeau:{}, carte:{}, villes:{} }

  function esc(s) {
    return window.GARK_SAFE ? window.GARK_SAFE.esc(s) : String(s == null ? '' : s).replace(/[&<>"']/g, function (c) {
      return { '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c];
    });
  }
  function lang() { return (window.GARK_I18N && window.GARK_I18N.get()) || document.documentElement.lang || 'fr'; }
  // texte en 3 langues { fr, ar, en } → langue du visiteur (sinon le français)
  function pick(v) {
    if (v == null) return '';
    if (typeof v === 'string') return v;
    var l = lang();
    return String(v[l] || v.fr || '').trim();
  }
  function t(s) { return window.GARK_I18N ? window.GARK_I18N.t(s) : s; }
  // écrit seulement si ça change (évite de relancer les observateurs)
  function setText(el, v) {
    if (el.textContent.replace(/[⁦-⁩]/g, '').trim() !== v) el.textContent = v;
  }
  function setHref(a, v) { if (a.getAttribute('href') !== v) a.setAttribute('href', v); }

  /* ---------- 1. Coordonnées (téléphone, email, WhatsApp) ---------- */
  function applyContact(s) {
    if (!s) return;
    var phone = String(s.phone || '').trim();
    var tel = phone.replace(/[^\d+]/g, '');
    if (tel.length >= 8) {
      document.querySelectorAll('a[href^="tel:"]').forEach(function (a) { setHref(a, 'tel:' + tel); });
      document.querySelectorAll('[data-brand-phone]').forEach(function (el) { setText(el, phone); });
    }
    var email = String(s.email || '').trim();
    if (/^[^\s@<>"']+@[^\s@<>"']+\.[a-z]{2,}$/i.test(email)) {
      document.querySelectorAll('a[href^="mailto:"]').forEach(function (a) {
        var q = (a.getAttribute('href').split('?')[1] || '');
        setHref(a, 'mailto:' + email + (q ? '?' + q : ''));
      });
      document.querySelectorAll('[data-brand-email]').forEach(function (el) { setText(el, email); });
    }
    var name = String(s.name || '').trim();
    if (name) document.querySelectorAll('[data-brand-name]').forEach(function (el) { setText(el, name); });
    // WhatsApp : numéro réglé dans Paramètres (sinon le téléphone)
    var wa = window.GARK_SOCIAL ? window.GARK_SOCIAL.href('whatsapp', s.whatsapp || phone) : '';
    if (/^https:\/\/wa\.me\/\d+/.test(wa)) {
      document.querySelectorAll('a[href*="wa.me/"]').forEach(function (a) {
        if (a.closest('[data-social-list]')) return;
        var h = a.getAttribute('href'), q = h.indexOf('?') >= 0 ? h.slice(h.indexOf('?')) : '';
        setHref(a, wa + q);
      });
    }
  }

  /* ---------- 2. Informations légales ---------- */
  function applyLegal(legal) {
    if (!legal) return;
    var missing = 0;
    document.querySelectorAll('[data-c^="legal."]').forEach(function (el) {
      var k = el.getAttribute('data-c').slice(6);
      var v = String(legal[k] || '').trim();
      if (!el.__garkOrig) el.__garkOrig = el.innerHTML;
      if (v) {
        if (/^https?:\/\//i.test(v) && el.hasAttribute('data-c-link')) {
          var u = window.GARK_SOCIAL ? window.GARK_SOCIAL.href('site', v) : '';
          el.innerHTML = u ? '<a href="' + esc(u) + '" target="_blank" rel="noopener noreferrer">' + esc(v) + '</a>' : esc(v);
        } else {
          setText(el, v);
        }
      } else {
        if (el.innerHTML !== el.__garkOrig) el.innerHTML = el.__garkOrig;
        if (el.hasAttribute('data-c-required')) missing++;
      }
    });
    // Le message « À compléter » disparaît quand tout est rempli
    document.querySelectorAll('[data-c-todo]').forEach(function (el) { el.hidden = missing === 0; });
  }

  /* ---------- 3. Photo de la bannière (hero) ---------- */
  var HERO = '.hero, .hero-services, .hero-story, .hero-realisations, .hero-contact, .hero-devis, .hero-legal, .hero-service';
  function applyImage(images) {
    var url = images && window.GARK_SAFE ? window.GARK_SAFE.url(images[page]) : '';
    var hero = document.querySelector(HERO);
    if (!hero) return;
    if (url) {
      hero.style.setProperty('--g-hero-photo', "url('" + url + "')");
      hero.classList.add('g-has-photo');
    } else {
      hero.style.removeProperty('--g-hero-photo');
      hero.classList.remove('g-has-photo');
    }
  }

  /* ---------- 4. FAQ ---------- */
  function applyFaq(faq) {
    var box = document.querySelector('[data-c-faq]');
    if (!box) return;
    if (!box.__garkOrig) box.__garkOrig = box.innerHTML;
    var items = (faq && Array.isArray(faq.items) ? faq.items : []).filter(function (it) { return it && pick(it.q) && pick(it.r); });
    if (!items.length) { if (box.__garkDyn) { box.innerHTML = box.__garkOrig; box.__garkDyn = false; } return; }
    var icon = window.GARK_SAFE ? window.GARK_SAFE.icon : function (c) { return c; };
    box.innerHTML = items.map(function (it, i) {
      return '<details class="faq-item"' + (i === 0 ? ' open' : '') + '><summary>' +
        '<span class="faq-q-icon"><i class="fas ' + icon(it.icon || 'fa-question') + '" aria-hidden="true"></i></span>' +
        '<span class="faq-q-text">' + esc(pick(it.q)) + '</span>' +
        '<i class="fas fa-chevron-down faq-chevron" aria-hidden="true"></i></summary>' +
        '<p class="faq-answer">' + esc(pick(it.r)).replace(/\n/g, '<br>') + '</p></details>';
    }).join('');
    box.__garkDyn = true;
  }

  /* ---------- 5. Zones d'intervention ---------- */
  // Villes dans la langue du visiteur (Admin > Paramètres > Zone d'intervention)
  function villes(l) { return window.GARK_I18N && window.GARK_I18N.villes ? window.GARK_I18N.villes(l) : []; }

  function applyZones(zones) {
    var list = (zones && Array.isArray(zones.items) ? zones.items : []).map(pick).filter(Boolean);
    // Pas de quartiers réglés : on montre les villes desservies
    if (!list.length) list = villes();
    document.querySelectorAll('[data-c-zones]').forEach(function (box) {
      if (!box.__garkOrig) box.__garkOrig = box.innerHTML;
      if (!list.length) { if (box.__garkDyn) { box.innerHTML = box.__garkOrig; box.__garkDyn = false; } return; }
      box.__garkDyn = true;
      if (box.getAttribute('data-c-zones') === 'chips') {
        box.innerHTML = list.map(function (z, i) {
          return '<span class="zone-city' + (i === 0 ? ' active' : '') + '">' + (i === 0 ? '📍 ' : '') + esc(z) + '</span>';
        }).join('');
      } else {
        box.innerHTML = list.map(function (z) {
          return '<div class="zone-card"><i class="fas fa-location-dot"></i><span>' + esc(z) + '</span></div>';
        }).join('');
      }
    });
  }

  /* ---------- 6. Bandeau d'annonce ---------- */
  var BAN_HIDE = 'gark-bandeau-ferme';
  function applyBandeau(b) {
    var old = document.getElementById('garkBandeau');
    var txt = b && b.actif ? pick(b.texte) : '';
    var sig = txt + '|' + (b && b.lien || '');
    var closed = false;
    try { closed = sessionStorage.getItem(BAN_HIDE) === sig; } catch (e) {}
    if (!txt || closed) { if (old) old.remove(); return; }
    var link = '';
    var raw = String(b.lien || '').trim();
    if (/^[a-z0-9-]+\.html(#[\w-]*)?$/i.test(raw)) link = raw;
    else if (window.GARK_SOCIAL && /^https:\/\//i.test(raw)) link = window.GARK_SOCIAL.href('site', raw);
    var el = old || document.createElement('div');
    el.id = 'garkBandeau';
    el.className = 'g-bandeau';
    el.setAttribute('role', 'note');
    el.innerHTML = '<div class="g-bandeau-in"><i class="fas fa-bullhorn" aria-hidden="true"></i>' +
      (link ? '<a href="' + esc(link) + '"' + (/^https:/.test(link) ? ' target="_blank" rel="noopener noreferrer"' : '') + '>' + esc(txt) + '</a>'
            : '<span>' + esc(txt) + '</span>') +
      '<button type="button" class="g-bandeau-x" aria-label="' + esc(t('Fermer')) + '">&times;</button></div>';
    el.querySelector('.g-bandeau-x').onclick = function () {
      try { sessionStorage.setItem(BAN_HIDE, sig); } catch (e) {}
      el.remove();
    };
    if (!old) document.body.insertBefore(el, document.body.firstChild);
  }

  /* ---------- 7. Carte Google Maps ---------- */
  function mapUrl(u) {
    u = String(u || '').trim();
    var m = u.match(/src="([^"]+)"/);        // code <iframe> collé en entier
    if (m) u = m[1];
    u = u.replace(/&amp;/g, '&');
    return /^https:\/\/www\.google\.com\/maps\/embed\?[^\s"'<>]+$/.test(u) ? u : '';
  }
  function applyCarte(c) {
    document.querySelectorAll('[data-c-map]').forEach(function (box) {
      var u = mapUrl(c && c.url);
      if (!u) { box.hidden = true; box.innerHTML = ''; return; }
      if (box.__garkUrl === u) { box.hidden = false; return; }
      box.__garkUrl = u;
      box.innerHTML = '<iframe src="' + esc(u) + '" title="' + esc(t('Carte')) + '" loading="lazy" referrerpolicy="no-referrer-when-downgrade" allowfullscreen></iframe>';
      box.hidden = false;
    });
  }

  /* ---------- 8. Villes desservies ---------- */
  function applyVillesList() {
    var list = villes();
    if (!list.length) return;
    document.querySelectorAll('[data-c-villes]').forEach(function (ul) {
      var html = list.map(function (v) {
        return '<li><span class="mna-footer-item"><i class="fas fa-map-marker-alt"></i> ' + esc(v) + '</span></li>';
      }).join('');
      if (ul.__garkHtml !== html) { ul.innerHTML = html; ul.__garkHtml = html; }
    });
  }
  function applyVillesLd() {
    var noms = villes('fr');
    if (!noms.length) return;
    var zone = noms.map(function (n) { return { '@type': 'City', name: n }; });
    document.querySelectorAll('script[type="application/ld+json"][data-villes-ld]').forEach(function (sc) {
      try {
        var ld = JSON.parse(sc.textContent);
        ld.areaServed = zone;
        var offers = ld.hasOfferCatalog && ld.hasOfferCatalog.itemListElement || [];
        offers.forEach(function (o) { if (o && o.itemOffered) o.itemOffered.areaServed = zone; });
        var txt = JSON.stringify(ld, null, 2);
        if (sc.textContent !== txt) sc.textContent = txt;
      } catch (e) {}
    });
  }
  function applyVilles(v) {
    if (window.GARK_I18N && window.GARK_I18N.setVilles) window.GARK_I18N.setVilles(v);
    applyVillesList();
    applyVillesLd();
  }

  function applyAll() {
    if (!data) return;
    try { applyVilles(data.villes); } catch (e) {}
    try { applyContact(data.settings); } catch (e) {}
    try { applyLegal(data.legal); } catch (e) {}
    try { applyImage(data.images); } catch (e) {}
    try { applyFaq(data.faq); } catch (e) {}
    try { applyZones(data.zones); } catch (e) {}
    try { applyBandeau(data.bandeau); } catch (e) {}
    try { applyCarte(data.carte); } catch (e) {}
  }

  function setData(d) { data = d; applyAll(); }

  function load() {
    var cfg = window.MNA && window.MNA.SUPABASE_CONFIG;
    if (!cfg || !window.fetch) return;
    try {
      var c = JSON.parse(localStorage.getItem(KEY) || 'null');
      if (c && c.d) setData(c.d);
      if (c && c.t && Date.now() - c.t < TTL) return;
    } catch (e) {}
    var h = { headers: { apikey: cfg.anonKey, Authorization: 'Bearer ' + cfg.anonKey } };
    function get(path) { return fetch(cfg.url + '/rest/v1/' + path, h).then(function (r) { return r.ok ? r.json() : []; }).catch(function () { return []; }); }
    Promise.all([
      get('settings?select=name,phone,email,whatsapp&id=eq.1'),
      get('site_contenu?select=cle,valeur')
    ]).then(function (res) {
      var d = { settings: (res[0] && res[0][0]) || null };
      (Array.isArray(res[1]) ? res[1] : []).forEach(function (r) { if (r && r.cle) d[r.cle] = r.valeur || {}; });
      try { localStorage.setItem(KEY, JSON.stringify({ t: Date.now(), d: d })); } catch (e) {}
      setData(d);
    });
  }

  // Header / footer arrivent après : on réapplique les coordonnées
  function watch() {
    var n = 0, timer = null;
    var mo = new MutationObserver(function () {
      if (timer) return;
      timer = setTimeout(function () { timer = null; if (data) { try { applyContact(data.settings); applyVillesList(); } catch (e) {} } }, 150);
      if (++n > 200) mo.disconnect();
    });
    mo.observe(document.body, { childList: true, subtree: true });
    setTimeout(function () { mo.disconnect(); }, 15000);
  }

  // Changement de langue : on réaffiche les textes en 3 langues
  document.addEventListener('gark:lang', function () {
    if (!data) return;
    try { applyFaq(data.faq); applyZones(data.zones); applyBandeau(data.bandeau); applyVillesList(); } catch (e) {}
  });

  // Choix d'une zone (services.html)
  document.addEventListener('click', function (e) {
    var z = e.target.closest && e.target.closest('[data-c-zones="chips"] .zone-city');
    if (!z) return;
    z.parentNode.querySelectorAll('.zone-city').forEach(function (c) { c.classList.remove('active'); });
    z.classList.add('active');
  });

  function start() { load(); watch(); }
  if (document.readyState === 'loading') document.addEventListener('DOMContentLoaded', start);
  else start();
})();
