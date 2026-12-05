/* ============================================================
   GARK — Configuration Supabase
   Fichier : config.js
   ============================================================ */

// 🛡️ Anti-clickjacking : le site ne s'affiche pas caché dans le cadre
// (iframe) d'un autre site. GitHub Pages ne permet pas l'en-tête
// X-Frame-Options, donc on le fait ici.
(function () {
  try {
    if (window.top !== window.self) {
      var sameSite = false;
      try { sameSite = window.top.location.origin === window.location.origin; } catch (e) {}
      if (!sameSite) {
        document.documentElement.style.display = 'none';
        window.top.location = window.self.location.href;
      }
    }
  } catch (e) {}
})();

// 🔑 IDENTIFIANTS SUPABASE
const SUPABASE_CONFIG = {
  url: 'https://stzydjjbhgyzdtqxvnvj.supabase.co',
  anonKey: 'sb_publishable_aiC53eITTqIzxN74Ky5hOw_j4o0euHx'
};

// 🌍 INFOS SITE (fallback)
const SITE_CONFIG = {
  name: 'GARK',
  phone: '+212 7 89 60 66 68',
  email: 'webgark@gmail.com',
  zone: 'Fès et ses environs',
  siret: '',
  // ID Google Analytics (ex : 'G-ABC123XYZ9'). Laisser vide : on le règle
  // plutôt dans Admin > Paramètres. Ce n'est pas une clé secrète.
  gaId: 'G-CXT603L89B'
};

// 🚀 CLIENT SUPABASE
let supabaseClient = null;

function initSupabase() {
  if (supabaseClient) return supabaseClient;

  if (typeof window.supabase === 'undefined') {
    console.error('❌ SDK Supabase non chargé. Ajoutez le CDN avant config.js');
    return null;
  }

  if (SUPABASE_CONFIG.url.includes('VOTRE-PROJET')) {
    console.warn('⚠️ Supabase non configuré.');
    return null;
  }

  try {
    supabaseClient = window.supabase.createClient(
      SUPABASE_CONFIG.url,
      SUPABASE_CONFIG.anonKey
    );
    console.log('✅ Supabase initialisé :', SUPABASE_CONFIG.url);
    return supabaseClient;
  } catch (err) {
    console.error('❌ Erreur init Supabase :', err);
    return null;
  }
}

function getSupabase() {
  return supabaseClient || initSupabase();
}

async function testSupabaseConnection() {
  const client = getSupabase();
  if (!client) return false;
  try {
    const { error } = await client.from('pages').select('id').limit(1);
    if (error) throw error;
    console.log('✅ Connexion Supabase OK');
    return true;
  } catch (err) {
    console.error('❌ Erreur connexion :', err.message);
    return false;
  }
}

// 🌐 API PUBLIQUE
window.MNA = {
  SUPABASE_CONFIG,
  SITE_CONFIG,
  init: initSupabase,
  getClient: getSupabase,
  testConnection: testSupabaseConnection
};

// 🔥 AUTO-INIT
initSupabase();

console.log('📦 config.js chargé — MNA:', window.MNA);
// ============================================================
// 🎨 FAVICON + TITLE DYNAMIQUES depuis Supabase
// S'exécute automatiquement sur TOUTES les pages qui chargent config.js
// ============================================================
(async function applyBrandFromSupabase() {
  const client = getSupabase();
  if (!client) return;

  try {
    const { data, error } = await client
      .from('settings')
      .select('logo_url, favicon_url, site_title, name')
      .eq('id', 1)
      .maybeSingle();

    if (error) {
      console.warn('⚠️ Favicon: erreur Supabase', error.message);
      return;
    }
    if (!data) return;

    // ---------- 🖼️ FAVICON ----------
    // Priorité : favicon_url > logo_url
    const favUrl = data.favicon_url || data.logo_url;

    if (favUrl && favUrl.trim()) {
      // 1. Supprimer les anciens favicons (statiques + dynamiques)
      document.querySelectorAll(
        'link[rel="icon"], link[rel="shortcut icon"], link[rel="apple-touch-icon"]'
      ).forEach(el => el.remove());

      // 2. Détecter le type MIME selon l'extension
      const ext = (favUrl.split('.').pop() || '').toLowerCase().split('?')[0];
      const mimeMap = {
        svg:  'image/svg+xml',
        png:  'image/png',
        ico:  'image/x-icon',
        jpg:  'image/jpeg',
        jpeg: 'image/jpeg',
        webp: 'image/webp',
        gif:  'image/gif'
      };
      const mime = mimeMap[ext] || 'image/png';

      // 3. Cache busting pour forcer le navigateur à recharger
      const finalUrl = favUrl.includes('?')
        ? favUrl + '&v=' + Date.now()
        : favUrl + '?v=' + Date.now();

      // 4. Ajouter les liens favicon (multiple tailles)
      const faviconLinks = [
        { rel: 'icon',             sizes: '32x32', type: mime },
        { rel: 'icon',             sizes: '16x16', type: mime },
        { rel: 'shortcut icon',                    type: mime },
        { rel: 'apple-touch-icon', sizes: '180x180' }
      ];

      faviconLinks.forEach(({ rel, sizes, type }) => {
        const link = document.createElement('link');
        link.rel = rel;
        if (sizes) link.sizes = sizes;
        if (type)  link.type  = type;
        link.href = finalUrl;
        document.head.appendChild(link);
      });

      console.log('✅ Favicon chargé depuis Supabase:', favUrl);
    }

    // ---------- 📝 TITLE ----------
    // Ne remplace que si le title actuel contient "GARK" ou est vide
    // (pour préserver les titres spécifiques comme "Nos Réalisations")
    if (data.site_title && data.site_title.trim()) {
      const current = document.title || '';
      // Si le title est vide ou juste "GARK", on remplace
      if (!current || current === 'GARK' || current.trim() === '') {
        document.title = data.site_title;
      }
    }

    // ---------- 🎨 THEME COLOR ----------
    let theme = document.querySelector('meta[name="theme-color"]');
    if (!theme) {
      theme = document.createElement('meta');
      theme.name = 'theme-color';
      document.head.appendChild(theme);
    }
    theme.content = '#0D1A26';

  } catch (err) {
    console.warn('⚠️ Favicon Supabase:', err.message);
  }
})();
/* ============================================================
   🔒 Affichage sûr du contenu venant de la base
   (évite qu'un texte contenant du code soit exécuté dans la page)
   ============================================================ */
window.GARK_SAFE = {
  // texte → HTML échappé
  esc: function (s) {
    return String(s == null ? '' : s)
      .replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;')
      .replace(/"/g, '&quot;').replace(/'/g, '&#39;');
  },
  // texte avec retours à la ligne → HTML
  text: function (s) { return window.GARK_SAFE.esc(s).replace(/\n/g, '<br>'); },
  // URL d'image utilisable dans style="background-image:url(...)"
  url: function (u) {
    u = String(u || '').trim();
    if (!/^(https:\/\/|data:image\/(png|jpe?g|webp|gif|svg\+xml)[;,])/i.test(u)) return '';
    return u.replace(/["'()\\\s<>]/g, function (c) { return '%' + c.charCodeAt(0).toString(16).toUpperCase().padStart(2, '0'); });
  },
  // classe d'icône (lettres, chiffres, tirets et espaces seulement)
  icon: function (c) { return String(c || '').replace(/[^\w\s-]/g, ''); }
};

/* ============================================================
   🛡️ Anti-spam des formulaires publics
   - champ piège invisible (les robots le remplissent)
   - temps minimum de remplissage (3 secondes)
   ============================================================ */
window.GARK_SPAM = {
  arm: function (form) {
    if (!form || form.dataset.garkArmed) return;
    form.dataset.garkArmed = '1';
    form.dataset.garkT0 = String(Date.now());
    var wrap = document.createElement('div');
    wrap.setAttribute('aria-hidden', 'true');
    wrap.style.cssText = 'position:absolute!important;left:0!important;top:0;width:1px;height:1px;overflow:hidden;clip:rect(0 0 0 0);clip-path:inset(50%);white-space:nowrap;opacity:0;pointer-events:none;';
    wrap.innerHTML = '<label>Ne pas remplir<input type="text" name="site_web" tabindex="-1" autocomplete="off"></label>';
    form.appendChild(wrap);
  },
  // true = probablement un robot (on fait semblant d'envoyer, sans rien enregistrer)
  isBot: function (form) {
    var hp = form.querySelector('input[name="site_web"]');
    if (hp && hp.value) return true;
    var t0 = parseInt(form.dataset.garkT0, 10) || 0;
    return t0 > 0 && (Date.now() - t0) < 3000;
  },
  // message clair selon l'erreur renvoyée par la base
  message: function (err) {
    var c = err && err.code, m = (err && err.message) || '';
    if (c === '54000' || /Trop de demandes/i.test(m)) return 'Trop de demandes envoyées. Réessayez plus tard ou appelez-nous.';
    if (c === '22001' || /trop long/i.test(m)) return 'Un des champs est trop long.';
    if (c === '22023' || /invalide|obligatoire/i.test(m)) return 'Vérifiez votre téléphone ou votre email.';
    return 'Erreur d\'envoi. Réessayez ou appelez-nous.';
  }
};

/* ============================================================
   📱 Réseaux sociaux (liens réglés dans Admin > Paramètres)
   - Seuls les réseaux qui ont un lien s'affichent.
   - Un conteneur [data-social-list] vide reste caché
     (ainsi que son bloc parent [data-social-block]).
   ============================================================ */
window.GARK_SOCIAL = (function () {
  var X_SVG = '<svg viewBox="0 0 24 24" width="1em" height="1em" fill="currentColor" aria-hidden="true"><path d="M18.244 2.25h3.308l-7.227 8.26 8.502 11.24H16.17l-5.214-6.817L4.99 21.75H1.68l7.73-8.835L1.254 2.25H8.08l4.713 6.231zm-1.161 17.52h1.833L7.084 4.126H5.117z"/></svg>';
  var NETWORKS = [
    { key: 'facebook_url',  name: 'Facebook',  icon: '<i class="fab fa-facebook-f" aria-hidden="true"></i>' },
    { key: 'instagram_url', name: 'Instagram', icon: '<i class="fab fa-instagram" aria-hidden="true"></i>' },
    { key: 'youtube_url',   name: 'YouTube',   icon: '<i class="fab fa-youtube" aria-hidden="true"></i>' },
    { key: 'tiktok_url',    name: 'TikTok',    icon: '<i class="fab fa-tiktok" aria-hidden="true"></i>' },
    { key: 'whatsapp',      name: 'WhatsApp',  icon: '<i class="fab fa-whatsapp" aria-hidden="true"></i>' },
    { key: 'linkedin_url',  name: 'LinkedIn',  icon: '<i class="fab fa-linkedin-in" aria-hidden="true"></i>' },
    { key: 'x_url',         name: 'X',         icon: X_SVG }
  ];

  // Lien sûr : https seulement. WhatsApp accepte aussi un numéro.
  function href(key, value) {
    var v = String(value || '').trim();
    if (!v) return '';
    if (key === 'whatsapp' && !/^https?:\/\//i.test(v)) {
      var digits = v.replace(/[^\d]/g, '');
      if (digits.indexOf('00') === 0) digits = digits.slice(2);
      if (digits.indexOf('0') === 0) digits = '212' + digits.slice(1);
      return digits.length >= 8 ? 'https://wa.me/' + digits : '';
    }
    if (/^http:\/\//i.test(v)) v = 'https://' + v.slice(7);
    if (!/^https:\/\//i.test(v)) v = 'https://' + v.replace(/^\/+/, '');
    try {
      var u = new URL(v);
      if (u.protocol !== 'https:' || !u.hostname || u.hostname.indexOf('.') < 0) return '';
      return u.href;
    } catch (e) { return ''; }
  }

  function render(settings) {
    var esc = window.GARK_SAFE.esc;
    var items = NETWORKS.map(function (n) {
      var h = href(n.key, settings && settings[n.key]);
      if (!h) return '';
      return '<a class="gark-social-link gark-social-' + n.key.replace('_url', '') + '" href="' + esc(h) +
        '" target="_blank" rel="noopener noreferrer" title="' + esc(n.name) + '" aria-label="' + esc(n.name) + '">' + n.icon + '</a>';
    }).join('');
    document.querySelectorAll('[data-social-list]').forEach(function (box) {
      box.innerHTML = items;
      box.hidden = !items;
      var block = box.closest('[data-social-block]');
      if (block) block.hidden = !items;
    });
  }

  return { NETWORKS: NETWORKS, href: href, render: render };
})();

/* ============================================================
   📊 Google Analytics (GA4) — avec accord du visiteur
   - L'ID se règle dans Admin > Paramètres (colonne settings.ga_id,
     voir supabase-avis-analytics.sql) ou dans SITE_CONFIG.gaId.
   - Pas d'ID = rien ne se charge, aucun bandeau.
   - Jamais sur les pages admin / login.
   - Le script Google se charge seulement si le visiteur accepte.
   ============================================================ */
(function garkAnalytics() {
  var KEY = 'gark-analytics-consent';
  var page = (location.pathname.split('/').pop() || 'index.html').toLowerCase();
  if (/^admin|^login/.test(page)) return;

  function valid(id) { return /^G-[A-Z0-9]{4,20}$/.test(String(id || '').trim()); }
  function getChoice() { try { return localStorage.getItem(KEY); } catch (e) { return null; } }
  function setChoice(v) { try { localStorage.setItem(KEY, v); } catch (e) {} }

  function load(id) {
    if (window.__garkGA) return;
    window.__garkGA = id;
    var s = document.createElement('script');
    s.async = true;
    s.src = 'https://www.googletagmanager.com/gtag/js?id=' + encodeURIComponent(id);
    document.head.appendChild(s);
    window.dataLayer = window.dataLayer || [];
    window.gtag = function () { window.dataLayer.push(arguments); };
    window.gtag('js', new Date());
    window.gtag('config', id);
  }

  function banner(id) {
    if (document.getElementById('garkConsent')) return;
    var css = document.createElement('style');
    css.textContent =
      '#garkConsent{position:fixed;right:16px;bottom:16px;z-index:100001;max-width:380px;padding:16px 18px;border-radius:14px;' +
      'background:var(--g-surface,rgba(13,17,23,.96));color:var(--g-ink,#e2e8f0);border:1px solid var(--g-line-2,rgba(59,130,246,.45));box-shadow:0 10px 28px rgba(0,0,0,.16);' +
      'font:14px/1.55 var(--g-font-body,system-ui),sans-serif}' +
      '#garkConsent p{margin:0 0 12px}#garkConsent a{color:var(--g-cam-2,#93c5fd);text-decoration:underline}' +
      '#garkConsent .gc-btns{display:flex;gap:8px;flex-wrap:wrap}' +
      '#garkConsent button{flex:1;min-height:40px;border-radius:8px;border:1px solid var(--g-line-2,rgba(59,130,246,.6));cursor:pointer;font:600 14px var(--g-font-body,system-ui),sans-serif;padding:0 14px}' +
      '#garkConsent .gc-yes{background:var(--g-cam,#3b82f6);color:#fff;border-color:var(--g-cam,#3b82f6)}#garkConsent .gc-no{background:transparent;color:var(--g-ink,#cbd5e1)}' +
      'html[dir="rtl"] #garkConsent{right:auto;left:16px}' +
      '@media (max-width:600px){#garkConsent,html[dir="rtl"] #garkConsent{left:12px;right:12px;bottom:60px;max-width:none}}';
    document.head.appendChild(css);
    var box = document.createElement('div');
    box.id = 'garkConsent';
    box.setAttribute('role', 'dialog');
    box.setAttribute('aria-label', 'Statistiques de visite');
    box.innerHTML =
      '<p><span>Nous aimerions compter les visites du site avec Google Analytics (pages vues, appareil, pays). Acceptez-vous ?</span> ' +
      '<a href="politique-confidentialite.html#cookies">En savoir plus</a></p>' +
      '<div class="gc-btns"><button type="button" class="gc-no">Refuser</button>' +
      '<button type="button" class="gc-yes">Accepter</button></div>';
    box.querySelector('.gc-yes').onclick = function () { setChoice('yes'); box.remove(); load(id); };
    box.querySelector('.gc-no').onclick = function () { setChoice('no'); box.remove(); };
    document.body.appendChild(box);
  }

  function start(id) {
    if (!valid(id)) return;
    id = String(id).trim();
    var c = getChoice();
    if (c === 'yes') load(id);
    else if (c !== 'no') {
      if (document.body) banner(id);
      else document.addEventListener('DOMContentLoaded', function () { banner(id); });
    }
  }

  if (valid(SITE_CONFIG.gaId)) { start(SITE_CONFIG.gaId); return; }
  var client = getSupabase();
  if (!client) return;
  client.from('settings').select('ga_id').eq('id', 1).maybeSingle()
    .then(function (r) { if (!r.error && r.data) start(r.data.ga_id); })
    .catch(function () {});
})();

/* ============================================================
   ⚡ IMAGES DIFFÉRÉES
   Un élément avec data-bg="URL" ne charge son image de fond
   qu'en approchant de l'écran (cartes services, réalisations…).
   Marche aussi pour les cartes ajoutées plus tard par JavaScript.
   ============================================================ */
(function () {
  'use strict';
  function show(el) {
    var url = el.getAttribute('data-bg');
    if (!url) return;
    el.style.backgroundImage = "url('" + url.replace(/'/g, '%27') + "')";
    el.removeAttribute('data-bg');
  }
  var io = 'IntersectionObserver' in window
    ? new IntersectionObserver(function (entries) {
        entries.forEach(function (e) {
          if (e.isIntersecting) { io.unobserve(e.target); show(e.target); }
        });
      }, { rootMargin: '300px 0px' })
    : null;
  function scan(root) {
    if (!root || !root.querySelectorAll) return;
    if (root.hasAttribute && root.hasAttribute('data-bg')) { io ? io.observe(root) : show(root); }
    root.querySelectorAll('[data-bg]').forEach(function (el) { io ? io.observe(el) : show(el); });
  }
  function start() {
    scan(document.body);
    new MutationObserver(function (muts) {
      muts.forEach(function (m) { m.addedNodes.forEach(scan); });
    }).observe(document.body, { childList: true, subtree: true });
  }
  if (document.body) start();
  else document.addEventListener('DOMContentLoaded', start);
})();

/* ============================================================
   🖼️ COMPRESSION DES PHOTOS AVANT ENVOI (admin)
   Une photo de téléphone (4-8 MB) devient ~200-400 KB :
   max 1920 px de large, WebP (ou JPEG si le navigateur ne sait pas).
   Si le résultat n'est pas plus léger, on garde le fichier d'origine.
   ============================================================ */
window.GARK_IMG = {
  compress: function (file, maxSide, quality) {
    maxSide = maxSide || 1920;
    quality = quality || 0.82;
    if (!file || !/^image\/(jpe?g|png|webp)$/i.test(file.type)) return Promise.resolve(file);
    return new Promise(function (resolve) {
      var url = URL.createObjectURL(file);
      var img = new Image();
      img.onload = function () {
        URL.revokeObjectURL(url);
        var scale = Math.min(1, maxSide / Math.max(img.naturalWidth, img.naturalHeight));
        var w = Math.round(img.naturalWidth * scale), h = Math.round(img.naturalHeight * scale);
        var c = document.createElement('canvas');
        c.width = w; c.height = h;
        c.getContext('2d').drawImage(img, 0, 0, w, h);
        function done(blob, type, ext) {
          if (!blob || blob.size >= file.size) return resolve(file);
          var name = file.name.replace(/\.[a-z0-9]+$/i, '') + '.' + ext;
          resolve(new File([blob], name, { type: type, lastModified: Date.now() }));
        }
        c.toBlob(function (blob) {
          if (blob && blob.type === 'image/webp') return done(blob, 'image/webp', 'webp');
          c.toBlob(function (jpg) { done(jpg, 'image/jpeg', 'jpg'); }, 'image/jpeg', quality);
        }, 'image/webp', quality);
      };
      img.onerror = function () { URL.revokeObjectURL(url); resolve(file); };
      img.src = url;
    });
  }
};

/* ============================================================
   📣 D'où vient le visiteur (pour les statistiques de l'admin)
   - lien avec ?utm_source=… , fbclid (Facebook), gclid (Google)
   - sinon le site d'où il arrive (facebook.com, instagram.com, google…)
   - gardé pour la visite (premier site d'arrivée seulement)
   Rien de personnel : seulement le nom du site.
   ============================================================ */
window.GARK_ORIGINE = (function () {
  var KEY = 'gark-origine';
  function detect() {
    try {
      var q = new URLSearchParams(location.search);
      var utm = (q.get('utm_source') || '').toLowerCase().trim();
      if (utm) return utm.replace(/[^a-z0-9._-]/g, '').slice(0, 60);
      if (q.get('fbclid')) return 'facebook';
      if (q.get('gclid')) return 'google';
      if (!document.referrer) return '';
      var h = new URL(document.referrer).hostname.toLowerCase();
      if (!h || h === location.hostname) return '';
      if (/(^|\.)instagram\.com$/.test(h)) return 'instagram';
      if (/(^|\.)(facebook\.com|fb\.com|fb\.me|messenger\.com)$/.test(h)) return 'facebook';
      if (/(^|\.)google\./.test(h)) return 'google';
      if (/(^|\.)(tiktok\.com)$/.test(h)) return 'tiktok';
      if (/(^|\.)(youtube\.com|youtu\.be)$/.test(h)) return 'youtube';
      if (/(^|\.)(whatsapp\.com|wa\.me)$/.test(h)) return 'whatsapp';
      if (/(^|\.)(bing\.com|duckduckgo\.com|yahoo\.com)$/.test(h)) return 'moteur';
      return h.replace(/^www\./, '').slice(0, 60);
    } catch (e) { return ''; }
  }
  try {
    if (sessionStorage.getItem(KEY) === null) sessionStorage.setItem(KEY, detect() || 'direct');
  } catch (e) {}
  function get() {
    try { return sessionStorage.getItem(KEY) || 'direct'; } catch (e) { return detect() || 'direct'; }
  }
  return {
    get: get,
    // Envoie la ligne avec l'origine ; si la base n'a pas encore ces colonnes
    // (script supabase-admin-suivi.sql pas encore lancé), renvoie sans elles.
    insert: async function (client, table, row, connuPar) {
      var extra = { origine: get() };
      if (connuPar) extra.connu_par = connuPar;
      var res = await client.from(table).insert([Object.assign({}, row, extra)]);
      if (res.error && (res.error.code === 'PGRST204' || /connu_par|origine/i.test(res.error.message || ''))) {
        res = await client.from(table).insert([row]);
      }
      return res;
    }
  };
})();

/* ============================================================
   GARK — Finitions visuelles (site public uniquement)
   - En-tête : ombre légère dès qu'on fait défiler la page.
   - Sections et cartes : apparition douce quand elles entrent à l'écran.
   Rien ne se passe si le visiteur a demandé moins d'animations.
   ============================================================ */
(function garkFx() {
  var page = (location.pathname.split('/').pop() || 'index.html').toLowerCase();
  if (/^admin|^login/.test(page)) return;

  function start() {
    // En-tête
    var ticking = false;
    function onScroll() {
      if (ticking) return;
      ticking = true;
      requestAnimationFrame(function () {
        var h = document.querySelector('.site-header');
        if (h) h.classList.toggle('g-scrolled', window.scrollY > 8);
        ticking = false;
      });
    }
    window.addEventListener('scroll', onScroll, { passive: true });
    onScroll();

    // Apparition
    if (!('IntersectionObserver' in window)) return;
    if (window.matchMedia && window.matchMedia('(prefers-reduced-motion: reduce)').matches) return;
    var SEL = '.section-header, .duo-card, .combo-band, .roadmap-step, .service-card, .value-card, .feature-card, ' +
      '.step-card, .info-card, .contact-card, .team-card, .zone-card, .quick-card, .stat-card, .cta-box, .faq-item';
    var obs = new IntersectionObserver(function (entries) {
      entries.forEach(function (e) {
        if (!e.isIntersecting) return;
        e.target.classList.add('g-in');
        obs.unobserve(e.target);
      });
    }, { threshold: 0.12, rootMargin: '0px 0px -40px 0px' });

    function prepare(root) {
      var list = (root || document).querySelectorAll(SEL);
      Array.prototype.forEach.call(list, function (el) {
        if (el.classList.contains('g-reveal') || el.closest('.site-header, .mna-footer, .hero')) return;
        // déjà visible au chargement : on ne cache rien
        var r = el.getBoundingClientRect();
        if (r.top < window.innerHeight * 0.92 && r.bottom > 0) return;
        // petit décalage entre cartes voisines
        var sib = el.parentElement ? Array.prototype.indexOf.call(el.parentElement.children, el) : 0;
        el.style.setProperty('--g-delay', Math.min(sib, 4) * 0.07 + 's');
        el.classList.add('g-reveal');
        obs.observe(el);
      });
    }
    prepare();
    // contenus ajoutés plus tard (Supabase)
    setTimeout(prepare, 1200);
  }

  if (document.readyState === 'loading') document.addEventListener('DOMContentLoaded', start);
  else start();
})();
