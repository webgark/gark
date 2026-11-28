-- ============================================================
--  GARK — Le site propose maintenant DEUX services seulement :
--    1. Installation de caméras      (slug : installation-cameras)
--    2. Installation réseau local    (slug : installation-reseau-local)
--
--  À exécuter UNE fois : Supabase > SQL Editor > New query > coller > Run
--  Sans danger si on le relance.
-- ============================================================

-- 1. Service caméras (créé seulement s'il n'existe pas déjà)
insert into public.services (slug, title, short_description, description, badge, icon, sort_order, status) values
('installation-cameras', 'Installation de caméras',
 'Caméras intérieures et extérieures, enregistreur et accès depuis le smartphone.',
 'Nous étudions vos lieux, choisissons les bons emplacements et posons vos caméras intérieures et extérieures. Nous raccordons et configurons l''enregistreur (DVR / NVR) et installons l''application sur votre smartphone pour voir vos caméras en direct, où que vous soyez. Câblage propre et discret, système testé avant notre départ.',
 'Le plus demandé', 'fas fa-video', 1, 'published')
on conflict (slug) do nothing;

-- 2. Nouveau service réseau local
insert into public.services (slug, title, short_description, description, badge, icon, sort_order, status) values
('installation-reseau-local', 'Installation réseau local',
 'Câblage RJ45, prises réseau, coffret de brassage et Wi-Fi dans toutes les pièces.',
 'Nous tirons les câbles réseau (Cat6) jusqu''aux prises RJ45, posons le coffret ou la baie de brassage, raccordons le switch et les points d''accès Wi-Fi, puis testons chaque prise. Idéal pour une maison, un bureau, un commerce ou pour relier des caméras IP. Un réseau stable et bien rangé, sans câbles qui traînent.',
 '', 'fas fa-network-wired', 2, 'published')
on conflict (slug) do nothing;

-- On s'assure que les deux services sont visibles et dans le bon ordre
update public.services set status = 'published', sort_order = 1 where slug = 'installation-cameras';
update public.services set status = 'published', sort_order = 2 where slug = 'installation-reseau-local';

-- 3. Les anciens services passent en brouillon (cachés du site, pas supprimés)
update public.services
   set status = 'draft'
 where slug not in ('installation-cameras', 'installation-reseau-local');

-- 4. Réalisations : les anciennes catégories caméras vont dans « Installation de caméras »
update public.realisations
   set category = 'installation-cameras'
 where category in ('acces-smartphone', 'enregistreurs-dvr-nvr', 'maintenance-depannage');
update public.avant_apres
   set category = 'installation-cameras'
 where category in ('acces-smartphone', 'enregistreurs-dvr-nvr', 'maintenance-depannage');

--    Réalisations alarme / interphone : cachées (brouillon), pas supprimées
update public.realisations
   set status = 'draft'
 where category in ('alarmes', 'interphones-video');

-- 5. Tarifs : alarme et interphone ne sont plus proposés
delete from public.tarifs where code in ('pose_alarme', 'pose_interphone');

-- Vérifier :
-- select slug, title, status, sort_order from public.services order by sort_order;
