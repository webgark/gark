-- ============================================================
--  GARK — Villes desservies (Admin > Paramètres > Zone d'intervention)
--  Ajoute le bloc « villes » dans la table site_contenu.
--  À exécuter UNE FOIS dans Supabase > SQL Editor > New query > Run
--  (après supabase-contenu.sql). Peut être relancé sans risque.
--
--  valeur = { items: [ {fr, ar, en} ], environs: true|false }
--  Le site remplace {villes}, {ville} et {zone} dans les textes
--  par ces villes. Liste vide = « Fès » comme avant.
-- ============================================================

-- 1. Autoriser la nouvelle clé « villes »
alter table public.site_contenu drop constraint if exists site_contenu_cle_ok;
alter table public.site_contenu add constraint site_contenu_cle_ok
  check (cle in ('legal','images','faq','zones','bandeau','carte','villes'));

-- 2. Ligne de départ : Fès (comme le site actuel)
insert into public.site_contenu (cle, valeur) values (
  'villes',
  '{"items":[{"fr":"Fès","ar":"فاس","en":"Fès"}],"environs":true}'::jsonb
)
on conflict (cle) do nothing;

-- Les règles de sécurité de site_contenu restent les mêmes :
-- lecture publique, écriture seulement pour le rôle admin (is_admin()).

notify pgrst, 'reload schema';
