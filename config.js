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
