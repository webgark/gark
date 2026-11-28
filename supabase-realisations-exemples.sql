-- ============================================================
--  GARK — Ajouter des réalisations (exemples à modifier)
--  Supabase > SQL Editor > New query > coller > Run
--  category = slug d'un service (installation-cameras, acces-smartphone,
--             enregistreurs-dvr-nvr, maintenance-depannage, alarmes, interphones-video)
--  image / images : laisser '' puis ajouter les photos depuis l'admin (Réalisations > Modifier)
-- ============================================================
insert into public.realisations
  (title, category, year, location, surface, duree, image, images, description, featured, sort_order, status)
values
  ('Villa – 6 caméras 4K avec accès smartphone', 'installation-cameras', 2026, 'Fès, Route d''Imouzzer',
   '6 caméras', '1 jour', '', '[]'::jsonb,
   '4 caméras extérieures 4K avec vision de nuit, 2 caméras intérieures, enregistreur NVR 2 To et application configurée sur le téléphone du client.',
   true, 1, 'published'),

  ('Commerce – surveillance de la caisse et de l''entrée', 'installation-cameras', 2026, 'Fès, Ville Nouvelle',
   '4 caméras', '1 jour', '', '[]'::jsonb,
   'Caméras HD orientées vers la caisse, l''entrée et la réserve, avec accès à distance pour le gérant et panneau d''information pour les clients.',
   false, 2, 'published'),

  ('Entrepôt – 12 caméras et enregistrement 30 jours', 'enregistreurs-dvr-nvr', 2026, 'Fès, Sidi Brahim',
   '12 caméras', '2 jours', '', '[]'::jsonb,
   'Couverture des quais de chargement et du parking, enregistreur NVR 16 voies avec 30 jours de conservation et alertes de mouvement la nuit.',
   false, 3, 'published'),

  ('Immeuble – interphone vidéo et caméra d''entrée', 'interphones-video', 2026, 'Fès, Saïss',
   '8 appartements', '1 jour', '', '[]'::jsonb,
   'Interphone vidéo pour 8 appartements avec ouverture de porte à distance, et caméra sur l''entrée principale de l''immeuble.',
   false, 4, 'published');

-- Vérifier :
-- select title, location, status from public.realisations order by sort_order;
