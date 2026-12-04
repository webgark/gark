/* ============================================================
   GARK — Outils communs du suivi des clients (admin)
   Étapes des devis, origine des clients, export Excel (CSV).
   Utilisé par : admin-devis.html, admin-stats.html, admin-agenda.html
   ============================================================ */
window.GARK_SUIVI = (function () {
  'use strict';

  // Ordre du parcours d'un client
  var ETAPES = [
    { key: 'nouveau',      label: 'Nouveau',       icon: 'fa-bell',          color: '#ef4444' },
    { key: 'appele',       label: 'Appelé',        icon: 'fa-phone',         color: '#f59e0b' },
    { key: 'visite',       label: 'Visite',        icon: 'fa-walking',       color: '#a855f7' },
    { key: 'devis_envoye', label: 'Devis envoyé',  icon: 'fa-paper-plane',   color: '#3b82f6' },
    { key: 'accepte',      label: 'Accepté',       icon: 'fa-handshake',     color: '#10b981' },
    { key: 'termine',      label: 'Terminé',       icon: 'fa-check-double',  color: '#22c55e' },
    { key: 'perdu',        label: 'Perdu',         icon: 'fa-times-circle',  color: '#94a3b8' }
  ];
  var BY_KEY = {};
  ETAPES.forEach(function (e) { BY_KEY[e.key] = e; });

  var SOURCES = {
    facebook: 'Facebook', instagram: 'Instagram', google: 'Google', tiktok: 'TikTok',
    youtube: 'YouTube', whatsapp: 'WhatsApp', recommandation: 'Bouche à oreille',
    passage: 'Vu sur place', moteur: 'Autre moteur de recherche', autre: 'Autre',
    direct: 'Direct (lien tapé / favori)'
  };

  function esc(s) {
    return String(s == null ? '' : s)
      .replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;')
      .replace(/"/g, '&quot;').replace(/'/g, '&#39;');
  }

  function etapeOf(d) { return (d && BY_KEY[d.etape]) ? d.etape : 'nouveau'; }

  function badge(key) {
    var e = BY_KEY[key] || BY_KEY.nouveau;
    return '<span class="badge" style="background:' + e.color + '22;color:' + e.color + ';">' +
      '<i class="fas ' + e.icon + '"></i> ' + esc(e.label) + '</span>';
  }

  // D'où vient le client : sa réponse d'abord, sinon ce qu'on a détecté
  function sourceKey(d) {
    var s = (d && (d.connu_par || d.origine)) || '';
    s = String(s).toLowerCase();
    if (!s) return 'inconnu';
    return s;
  }
  function sourceLabel(key) {
    if (key === 'inconnu') return 'Non renseigné';
    return SOURCES[key] || key;
  }

  // Export Excel : CSV avec « ; » et BOM UTF-8 (Excel français l'ouvre directement)
  function downloadCSV(filename, columns, rows) {
    function cell(v) {
      if (v == null) return '';
      var s = String(v);
      if (/^[=+\-@]/.test(s)) s = "'" + s;   // évite les formules dans Excel
      return '"' + s.replace(/"/g, '""').replace(/\r?\n/g, ' ') + '"';
    }
    var lines = [columns.map(function (c) { return cell(c.label); }).join(';')];
    rows.forEach(function (r) {
      lines.push(columns.map(function (c) { return cell(c.get(r)); }).join(';'));
    });
    var blob = new Blob(['﻿' + lines.join('\r\n')], { type: 'text/csv;charset=utf-8' });
    var url = URL.createObjectURL(blob);
    var a = document.createElement('a');
    a.href = url; a.download = filename;
    document.body.appendChild(a); a.click(); a.remove();
    setTimeout(function () { URL.revokeObjectURL(url); }, 1000);
  }

  function fmtDate(d) {
    if (!d) return '';
    var x = new Date(d);
    if (isNaN(x)) return '';
    var p = function (n) { return String(n).padStart(2, '0'); };
    return p(x.getDate()) + '/' + p(x.getMonth() + 1) + '/' + x.getFullYear() + ' ' + p(x.getHours()) + ':' + p(x.getMinutes());
  }

  function exportDevis(list) {
    var cols = [
      { label: 'Date',            get: function (d) { return fmtDate(d.created_at); } },
      { label: 'Nom',             get: function (d) { return ((d.prenom || '') + ' ' + (d.nom || '')).trim(); } },
      { label: 'Téléphone',       get: function (d) { return d.telephone ? '\t' + d.telephone : ''; } },   // tabulation : Excel garde le 0 du début
      { label: 'Email',           get: function (d) { return d.email; } },
      { label: 'Ville / quartier',get: function (d) { return d.commune; } },
      { label: 'Service',         get: function (d) { return d.projet; } },
      { label: 'Nombre',          get: function (d) { return d.surface; } },
      { label: 'Type de lieu',    get: function (d) { return d.type_terrain; } },
      { label: 'Délai',           get: function (d) { return d.delai; } },
      { label: 'Budget',          get: function (d) { return d.budget; } },
      { label: 'Étape',           get: function (d) { return (BY_KEY[etapeOf(d)] || {}).label; } },
      { label: 'Connu par',       get: function (d) { return sourceLabel(sourceKey(d)); } },
      { label: 'Envoyé depuis',   get: function (d) { return d.source; } },
      { label: 'Estimation min (DH)', get: function (d) { return d.estimation_min; } },
      { label: 'Estimation max (DH)', get: function (d) { return d.estimation_max; } },
      { label: 'N° devis',        get: function (d) { return d.devis_numero; } },
      { label: 'Total TTC (DH)',  get: function (d) { return d.total_ttc; } },
      { label: 'Message',         get: function (d) { return d.message; } }
    ];
    downloadCSV('devis-gark-' + new Date().toISOString().slice(0, 10) + '.csv', cols, list);
  }

  // Petits outils d'interface pour les pages admin
  var ui = {
    loader: function (on) {
      var el = document.getElementById('globalLoader');
      if (el) el.classList.toggle('active', !!on);
    },
    toast: function (message, type) {
      type = type || 'success';
      var icons = { success: 'fa-check-circle', error: 'fa-exclamation-circle', warning: 'fa-exclamation-triangle', info: 'fa-info-circle' };
      var box = document.getElementById('toastContainer');
      if (!box) return;
      var el = document.createElement('div');
      el.className = 'toast ' + type;
      el.innerHTML = '<i class="fas ' + (icons[type] || icons.info) + '"></i><span>' + esc(message) + '</span>';
      box.appendChild(el);
      setTimeout(function () { el.style.transition = 'opacity .3s'; el.style.opacity = '0'; setTimeout(function () { el.remove(); }, 300); }, 3400);
    },
    connection: function (ok) {
      var b = document.getElementById('connectionBadge');
      if (!b) return;
      b.classList.toggle('offline', !ok);
      var sp = b.querySelector('span');
      if (sp) sp.textContent = ok ? 'Connecté' : 'Hors ligne';
    },
    // Table ou colonne absente = script SQL pas encore lancé
    missingSql: function (err) {
      var m = (err && err.message) || '';
      return !!err && (err.code === '42P01' || err.code === 'PGRST205' || err.code === 'PGRST204' || err.code === '42703' ||
        /does not exist|schema cache|Could not find/i.test(m));
    },
    errMsg: function (err) {
      var m = (err && err.message) || 'Erreur inconnue';
      if (err && (err.code === '42501' || /permission denied|row-level/i.test(m))) return 'Permission refusée (compte admin requis).';
      if (err && err.code === '23514') return 'Valeur refusée : vérifiez les champs.';
      return m;
    },
    // Lance boot() une fois l'admin connecté
    onAuth: function (boot) {
      function go() {
        if (document.readyState === 'loading') document.addEventListener('DOMContentLoaded', boot);
        else boot();
      }
      if (window.__MNA_AUTH_OK__) go();
      else document.addEventListener('mna-auth-ok', go);
    }
  };

  return {
    ui: ui,
    ETAPES: ETAPES, BY_KEY: BY_KEY, SOURCES: SOURCES,
    esc: esc, etapeOf: etapeOf, badge: badge,
    sourceKey: sourceKey, sourceLabel: sourceLabel,
    downloadCSV: downloadCSV, exportDevis: exportDevis, fmtDate: fmtDate
  };
})();
