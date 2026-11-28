/* ============================================================
   GARK — Grille de tarifs (partagée)
   GARK ne vend pas de matériel : ces prix concernent uniquement
   l'installation et le raccordement (main d'œuvre).
   Utilisée par : estimation.html, admin-terrain.html, admin-tarifs.html
   - Les prix sont en DH TTC.
   - Les vrais prix sont lus dans Supabase (table "tarifs", modifiable
     dans l'admin > Tarifs). La liste ci-dessous ne sert que si la table
     n'est pas encore créée ou si internet coupe.
   ============================================================ */
(function () {
  'use strict';

  // [code, catégorie, texte du devis (FR), nom arabe, unité, prix TTC, ordre]
  // [code, catégorie, texte du devis (FR), nom arabe, unité, prix TTC, ordre]
  var DEFAULTS = [
    ["pose_cam_int", "pose", "Pose et fixation d'une caméra intérieure", "تركيب كاميرا داخلية", "u", 150, 10],
    ["pose_cam_ext", "pose", "Pose et fixation d'une caméra extérieure", "تركيب كاميرا خارجية", "u", 200, 11],
    ["diff_echelle", "pose", "Supplément pose en hauteur (grande échelle)", "زيادة: تركيب فالعلو (سلوم طويل)", "u", 50, 12],
    ["diff_echafaudage", "pose", "Supplément pose avec échafaudage", "زيادة: تركيب بالسقالة (إيشافوداج)", "u", 150, 13],
    ["racc_camera", "pose", "Branchement d'une caméra (connecteurs, boîte étanche, test)", "ربط كاميرا (كونيكتور، بواط، تجريب)", "u", 30, 14],
    ["config_cam_ip", "pose", "Configuration d'une caméra IP (adresse réseau, mot de passe, mise à jour)", "إعداد كاميرا IP (العنوان، كلمة السر، التحديث)", "u", 30, 15],
    ["config_cam_analog", "pose", "Réglage d'une caméra analogique HD (format vidéo, image)", "إعداد كاميرا أنالوج HD (الفورما والصورة)", "u", 10, 16],
    ["supp_ptz", "pose", "Supplément caméra motorisée PTZ (support renforcé, réglage des positions)", "زيادة: كاميرا كتدور PTZ (سوبور قوي وضبط البوزيسيونات)", "u", 200, 17],
    ["supp_vision_nuit", "pose", "Réglage de la vision de nuit et test dans le noir", "ضبط الرؤية الليلية والتجربة فالظلام", "u", 20, 18],
    ["supp_micro", "pose", "Raccordement et réglage du micro (son)", "ربط وضبط الميكرو (الصوت)", "u", 30, 19],
    ["pass_direct_placo", "passage", "Câble fixé directement (colliers) — mur en plâtre / placo", "كابل مكشوف (كوليي) — الجبص / البلاكو", "m", 4, 20],
    ["pass_direct_brique", "passage", "Câble fixé directement (colliers) — mur en brique", "كابل مكشوف (كوليي) — الياجور", "m", 5, 21],
    ["pass_direct_beton", "passage", "Câble fixé directement (colliers) — mur en béton", "كابل مكشوف (كوليي) — الباطون", "m", 7, 22],
    ["pass_direct_pierre", "passage", "Câble fixé directement (colliers) — mur en pierre", "كابل مكشوف (كوليي) — الحجر", "m", 8, 23],
    ["pass_goulotte_placo", "passage", "Câble en goulotte — mur en plâtre / placo", "كابل فالكولوط — الجبص / البلاكو", "m", 10, 24],
    ["pass_goulotte_brique", "passage", "Câble en goulotte — mur en brique", "كابل فالكولوط — الياجور", "m", 12, 25],
    ["pass_goulotte_beton", "passage", "Câble en goulotte — mur en béton", "كابل فالكولوط — الباطون", "m", 15, 26],
    ["pass_goulotte_pierre", "passage", "Câble en goulotte — mur en pierre", "كابل فالكولوط — الحجر", "m", 16, 27],
    ["pass_gaine_placo", "passage", "Câble en gaine (tube) — mur en plâtre / placo", "كابل فالكين (تيو) — الجبص / البلاكو", "m", 8, 28],
    ["pass_gaine_brique", "passage", "Câble en gaine (tube) — mur en brique", "كابل فالكين (تيو) — الياجور", "m", 10, 29],
    ["pass_gaine_beton", "passage", "Câble en gaine (tube) — mur en béton", "كابل فالكين (تيو) — الباطون", "m", 13, 30],
    ["pass_gaine_pierre", "passage", "Câble en gaine (tube) — mur en pierre", "كابل فالكين (تيو) — الحجر", "m", 14, 31],
    ["pass_saignee_placo", "passage", "Câble encastré (saignée + rebouchage) — mur en plâtre / placo", "كابل داخل الحيط (حفر + تسداد) — الجبص / البلاكو", "m", 15, 32],
    ["pass_saignee_brique", "passage", "Câble encastré (saignée + rebouchage) — mur en brique", "كابل داخل الحيط (حفر + تسداد) — الياجور", "m", 25, 33],
    ["pass_saignee_beton", "passage", "Câble encastré (saignée + rebouchage) — mur en béton", "كابل داخل الحيط (حفر + تسداد) — الباطون", "m", 40, 34],
    ["pass_saignee_pierre", "passage", "Câble encastré (saignée + rebouchage) — mur en pierre", "كابل داخل الحيط (حفر + تسداد) — الحجر", "m", 45, 35],
    ["route_enterre", "passage", "Passage enterré (tranchée + gaine)", "تحت الأرض (حفر + كين)", "m", 40, 40],
    ["mur_placo", "mur", "Perçage cloison plâtre / placo", "تثقاب حيط الجبص / البلاكو", "trou", 30, 50],
    ["mur_brique", "mur", "Perçage mur en brique", "تثقاب حيط الياجور", "trou", 50, 51],
    ["mur_beton", "mur", "Perçage mur en béton", "تثقاب حيط الباطون", "trou", 100, 52],
    ["mur_pierre", "mur", "Perçage mur en pierre", "تثقاب حيط الحجر", "trou", 120, 53],
    ["inst_enregistreur", "forfait", "Installation de l'enregistreur (DVR/NVR) et du disque dur", "تركيب جهاز التسجيل والديسك دور", "forfait", 200, 60],
    ["config_app", "forfait", "Configuration : date et heure, mode d'enregistrement (continu ou détection), application sur le téléphone du client et explication", "الإعدادات: الوقت والتاريخ، طريقة التسجيل، التطبيق فالتيليفون والشرح", "forfait", 200, 61],
    ["pose_alarme", "forfait", "Installation d'une alarme (centrale, détecteurs, sirène)", "تركيب إنذار (سنطرال، كاشفات، سيرينة)", "forfait", 500, 62],
    ["pose_interphone", "forfait", "Installation d'un interphone vidéo", "تركيب أنترفون بالفيديو", "forfait", 400, 63],
    ["pose_ecran", "forfait", "Installation d'un écran de visualisation", "تركيب شاشة", "forfait", 100, 64],
    ["deplacement", "forfait", "Déplacement", "التنقل", "forfait", 0, 70]
  ].map(function (r) {
    return { code: r[0], categorie: r[1], label: r[2], label_ar: r[3], unite: r[4], prix: r[5], valeur: null, tech: null, sort_order: r[6], active: true };
  });

  // Stockage conseillé : Go par caméra et par jour (enregistrement H.265)
  var GO_PAR_JOUR = { 2: 20, 4: 40, 8: 80 };

  function index(list) {
    var map = {};
    list.forEach(function (t) { map[t.code] = t; });
    return map;
  }

  /** Charge la grille depuis Supabase (sinon valeurs par défaut).
   *  includeInactive : pour l'admin. */
  async function load(client, includeInactive) {
    if (!client) return { list: DEFAULTS.slice(), fromDb: false };
    try {
      var q = client.from('tarifs').select('*').order('sort_order', { ascending: true });
      if (!includeInactive) q = q.eq('active', true);
      var res = await q;
      if (res.error) throw res.error;
      if (!res.data || !res.data.length) return { list: DEFAULTS.slice(), fromDb: false };
      var list = res.data.map(function (t) { t.prix = Number(t.prix) || 0; t.valeur = t.valeur == null ? null : Number(t.valeur); return t; });
      // un article de base absent de la base garde son prix par défaut
      var have = index(list);
      DEFAULTS.forEach(function (d) { if (!have[d.code]) list.push(Object.assign({ missing: true }, d)); });
      return { list: list, fromDb: true };
    } catch (e) {
      console.warn('⚠️ Tarifs : valeurs par défaut utilisées (' + (e.message || e) + ')');
      return { list: DEFAULTS.slice(), fromDb: false, error: e };
    }
  }

  function price(map, code) { return map[code] ? Number(map[code].prix) || 0 : 0; }

  /* Matériel conseillé (acheté par le client, pas facturé par GARK) */
  var REC_VOIES = [4, 8, 16, 32];
  var HDD_TO = [1, 2, 4, 6, 8];
  /** Enregistreur conseillé : nombre de voies pour n caméras */
  function recVoies(n) {
    if (n <= 0) return 0;
    for (var i = 0; i < REC_VOIES.length; i++) if (REC_VOIES[i] >= n) return REC_VOIES[i];
    return Math.ceil(n / 32) * 32;
  }
  /** Stockage nécessaire (To) pour garder `jours` d'enregistrement. cams : [{ mp: 2|4|8, qte }] */
  function storageNeededTo(cams, jours) {
    var go = 0;
    cams.forEach(function (c) { go += (GO_PAR_JOUR[c.mp] || 40) * c.qte * jours; });
    return go / 1000;
  }
  /** Disque conseillé (To) */
  function diskTo(to) {
    if (to <= 0) return 0;
    for (var i = 0; i < HDD_TO.length; i++) if (HDD_TO[i] >= to) return HDD_TO[i];
    return Math.ceil(to / 8) * 8;
  }

  function round100(x) { return Math.round(x / 100) * 100; }
  function fmt(n) {
    return Math.round(Number(n) || 0).toString().replace(/\B(?=(\d{3})+(?!\d))/g, ' ');
  }

  window.GARK_TARIFS = {
    DEFAULTS: DEFAULTS, BASE_CODES: DEFAULTS.map(function (d) { return d.code; }), GO_PAR_JOUR: GO_PAR_JOUR,
    load: load, index: index, price: price,
    recVoies: recVoies, diskTo: diskTo, storageNeededTo: storageNeededTo,
    round100: round100, fmt: fmt
  };
})();
