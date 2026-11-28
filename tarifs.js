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

  var DEFAULTS = [
    ['pose_cam_int','pose',"Pose et fixation d'une caméra intérieure",'u',150,null,null,10],
    ['pose_cam_ext','pose',"Pose et fixation d'une caméra extérieure",'u',200,null,null,11],
    ['racc_camera','pose',"Raccordement d'une caméra (connecteurs, test)",'u',30,null,null,12],
    ['route_direct','cheminement','Passage du câble fixé directement (colliers)','m',5,null,null,20],
    ['route_goulotte','cheminement','Passage du câble en goulotte (pose de la goulotte)','m',12,null,null,21],
    ['route_gaine','cheminement','Passage du câble en gaine','m',10,null,null,22],
    ['route_enterre','cheminement','Passage enterré (creusage de la tranchée)','m',40,null,null,23],
    ['mur_placo','mur','Perçage cloison plâtre / placo','traversée',30,null,null,30],
    ['mur_brique','mur','Perçage mur en brique','traversée',50,null,null,31],
    ['mur_beton','mur','Perçage mur en béton','traversée',100,null,null,32],
    ['mur_pierre','mur','Perçage mur en pierre','traversée',120,null,null,33],
    ['inst_enregistreur','forfait',"Installation de l'enregistreur et du disque dur",'forfait',200,null,null,40],
    ['config_app','forfait','Configuration (enregistrement, détection, application smartphone)','forfait',200,null,null,41],
    ['pose_alarme','forfait',"Installation d'une alarme (centrale, détecteurs, sirène)",'forfait',500,null,null,42],
    ['pose_interphone','forfait',"Installation d'un interphone vidéo",'forfait',400,null,null,43],
    ['pose_ecran','forfait',"Installation d'un écran de visualisation",'forfait',100,null,null,44],
    ['deplacement','forfait','Déplacement','forfait',0,null,null,50]
  ].map(function (r) {
    return { code: r[0], categorie: r[1], label: r[2], unite: r[3], prix: r[4], valeur: r[5], tech: r[6], sort_order: r[7], active: true };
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
