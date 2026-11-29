/* ============================================================
   GARK — Configuration Supabase
   Fichier : config.js
   ============================================================ */

// 🔑 IDENTIFIANTS SUPABASE
const SUPABASE_CONFIG = {
  url: 'https://stzydjjbhgyzdtqxvnvj.supabase.co',
  anonKey: 'sb_publishable_aiC53eITTqIzxN74Ky5hOw_j4o0euHx'
};

// 🌍 INFOS SITE (fallback)
const SITE_CONFIG = {
  name: 'GARK',
  phone: '+212 7 83 28 13 79',
  email: 'webgark@gmail.com',
  zone: 'Fès et ses environs',
  siret: ''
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
    theme.content = '#3b82f6';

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
