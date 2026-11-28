-- ============================================================
--  GARK — Estimation en ligne + Devis sur place
--  À exécuter dans Supabase > SQL Editor (après supabase-gark.sql).
--  GARK ne vend pas de matériel : les prix ci-dessous concernent
--  UNIQUEMENT l'installation et le raccordement (main d'œuvre).
--  Prix PROVISOIRES, en DH TTC : modifiez-les ensuite dans l'admin > Tarifs.
--  Le script peut être relancé sans risque : il ne change jamais un prix déjà en place.
-- ============================================================

-- 1. Grille de tarifs ------------------------------------------------
create table if not exists public.tarifs (
  id          uuid primary key default gen_random_uuid(),
  code        text unique not null,
  categorie   text not null,     -- pose | passage | mur | forfait | autre
  label       text not null,     -- texte en français (sur le devis PDF)
  label_ar    text,              -- nom en arabe (page Tarifs)
  unite       text default 'u',  -- u | m | trou | forfait
  prix        numeric not null default 0,   -- prix TTC en DH
  valeur      numeric,
  tech        text,
  sort_order  integer default 0,
  active      boolean default true,
  updated_at  timestamptz default now()
);
alter table public.tarifs add column if not exists label_ar text;

alter table public.tarifs enable row level security;
drop policy if exists "tarifs_read" on public.tarifs;
create policy "tarifs_read" on public.tarifs for select using (active = true or public.is_admin());
drop policy if exists "tarifs_admin" on public.tarifs;
create policy "tarifs_admin" on public.tarifs for all using (public.is_admin()) with check (public.is_admin());
-- droits d'accès (lecture pour tous, modification réservée à l'admin via la règle ci-dessus)
grant select on public.tarifs to anon, authenticated;
grant insert, update, delete on public.tarifs to authenticated;

-- Anciennes versions de ce script : on retire le matériel et l'ancien prix du câble au mètre
delete from public.tarifs where code in (
  'cam_2mp_int','cam_2mp_ext','cam_4mp_int','cam_4mp_ext','cam_4k_int','cam_4k_ext',
  'opt_audio','opt_couleur','rec_4','rec_8','rec_16','rec_32','hdd_1','hdd_2','hdd_4','hdd_6',
  'cable_rj45','cable_coax','mo_camera','acc_camera','mo_config','alarme_kit','interphone_kit',
  'route_direct','route_goulotte','route_gaine'
);

-- Prix au mètre du câble = type de mur × façon de passer le câble (pass_<façon>_<mur>)
insert into public.tarifs (code, categorie, label, label_ar, unite, prix, sort_order) values
('pose_cam_int', 'pose', 'Pose et fixation d''une caméra intérieure', 'تركيب كاميرا داخلية', 'u', 150, 10),
('pose_cam_ext', 'pose', 'Pose et fixation d''une caméra extérieure', 'تركيب كاميرا خارجية', 'u', 200, 11),
('diff_echelle', 'pose', 'Supplément pose en hauteur (grande échelle)', 'زيادة: تركيب فالعلو (سلوم طويل)', 'u', 50, 12),
('diff_echafaudage', 'pose', 'Supplément pose avec échafaudage', 'زيادة: تركيب بالسقالة (إيشافوداج)', 'u', 150, 13),
('racc_camera', 'pose', 'Branchement d''une caméra (connecteurs, boîte étanche, test)', 'ربط كاميرا (كونيكتور، بواط، تجريب)', 'u', 30, 14),
('config_cam_ip', 'pose', 'Configuration d''une caméra IP (adresse réseau, mot de passe, mise à jour)', 'إعداد كاميرا IP (العنوان، كلمة السر، التحديث)', 'u', 30, 15),
('config_cam_analog', 'pose', 'Réglage d''une caméra analogique HD (format vidéo, image)', 'إعداد كاميرا أنالوج HD (الفورما والصورة)', 'u', 10, 16),
('supp_ptz', 'pose', 'Supplément caméra motorisée PTZ (support renforcé, réglage des positions)', 'زيادة: كاميرا كتدور PTZ (سوبور قوي وضبط البوزيسيونات)', 'u', 200, 17),
('supp_vision_nuit', 'pose', 'Réglage de la vision de nuit et test dans le noir', 'ضبط الرؤية الليلية والتجربة فالظلام', 'u', 20, 18),
('supp_micro', 'pose', 'Raccordement et réglage du micro (son)', 'ربط وضبط الميكرو (الصوت)', 'u', 30, 19),
('pass_direct_placo', 'passage', 'Câble fixé directement (colliers) — mur en plâtre / placo', 'كابل مكشوف (كوليي) — الجبص / البلاكو', 'm', 4, 20),
('pass_direct_brique', 'passage', 'Câble fixé directement (colliers) — mur en brique', 'كابل مكشوف (كوليي) — الياجور', 'm', 5, 21),
('pass_direct_beton', 'passage', 'Câble fixé directement (colliers) — mur en béton', 'كابل مكشوف (كوليي) — الباطون', 'm', 7, 22),
('pass_direct_pierre', 'passage', 'Câble fixé directement (colliers) — mur en pierre', 'كابل مكشوف (كوليي) — الحجر', 'm', 8, 23),
('pass_goulotte_placo', 'passage', 'Câble en goulotte — mur en plâtre / placo', 'كابل فالكولوط — الجبص / البلاكو', 'm', 10, 24),
('pass_goulotte_brique', 'passage', 'Câble en goulotte — mur en brique', 'كابل فالكولوط — الياجور', 'm', 12, 25),
('pass_goulotte_beton', 'passage', 'Câble en goulotte — mur en béton', 'كابل فالكولوط — الباطون', 'm', 15, 26),
('pass_goulotte_pierre', 'passage', 'Câble en goulotte — mur en pierre', 'كابل فالكولوط — الحجر', 'm', 16, 27),
('pass_gaine_placo', 'passage', 'Câble en gaine (tube) — mur en plâtre / placo', 'كابل فالكين (تيو) — الجبص / البلاكو', 'm', 8, 28),
('pass_gaine_brique', 'passage', 'Câble en gaine (tube) — mur en brique', 'كابل فالكين (تيو) — الياجور', 'm', 10, 29),
('pass_gaine_beton', 'passage', 'Câble en gaine (tube) — mur en béton', 'كابل فالكين (تيو) — الباطون', 'm', 13, 30),
('pass_gaine_pierre', 'passage', 'Câble en gaine (tube) — mur en pierre', 'كابل فالكين (تيو) — الحجر', 'm', 14, 31),
('pass_saignee_placo', 'passage', 'Câble encastré (saignée + rebouchage) — mur en plâtre / placo', 'كابل داخل الحيط (حفر + تسداد) — الجبص / البلاكو', 'm', 15, 32),
('pass_saignee_brique', 'passage', 'Câble encastré (saignée + rebouchage) — mur en brique', 'كابل داخل الحيط (حفر + تسداد) — الياجور', 'm', 25, 33),
('pass_saignee_beton', 'passage', 'Câble encastré (saignée + rebouchage) — mur en béton', 'كابل داخل الحيط (حفر + تسداد) — الباطون', 'm', 40, 34),
('pass_saignee_pierre', 'passage', 'Câble encastré (saignée + rebouchage) — mur en pierre', 'كابل داخل الحيط (حفر + تسداد) — الحجر', 'm', 45, 35),
('route_enterre', 'passage', 'Passage enterré (tranchée + gaine)', 'تحت الأرض (حفر + كين)', 'm', 40, 40),
('mur_placo', 'mur', 'Perçage cloison plâtre / placo', 'تثقاب حيط الجبص / البلاكو', 'trou', 30, 50),
('mur_brique', 'mur', 'Perçage mur en brique', 'تثقاب حيط الياجور', 'trou', 50, 51),
('mur_beton', 'mur', 'Perçage mur en béton', 'تثقاب حيط الباطون', 'trou', 100, 52),
('mur_pierre', 'mur', 'Perçage mur en pierre', 'تثقاب حيط الحجر', 'trou', 120, 53),
('inst_enregistreur', 'forfait', 'Installation de l''enregistreur (DVR/NVR) et du disque dur', 'تركيب جهاز التسجيل والديسك دور', 'forfait', 200, 60),
('config_app', 'forfait', 'Configuration : date et heure, mode d''enregistrement (continu ou détection), application sur le téléphone du client et explication', 'الإعدادات: الوقت والتاريخ، طريقة التسجيل، التطبيق فالتيليفون والشرح', 'forfait', 200, 61),
('pose_alarme', 'forfait', 'Installation d''une alarme (centrale, détecteurs, sirène)', 'تركيب إنذار (سنطرال، كاشفات، سيرينة)', 'forfait', 500, 62),
('pose_interphone', 'forfait', 'Installation d''un interphone vidéo', 'تركيب أنترفون بالفيديو', 'forfait', 400, 63),
('pose_ecran', 'forfait', 'Installation d''un écran de visualisation', 'تركيب شاشة', 'forfait', 100, 64),
('deplacement', 'forfait', 'Déplacement', 'التنقل', 'forfait', 0, 70)
on conflict (code) do update
  set categorie = excluded.categorie, label = excluded.label, label_ar = excluded.label_ar,
      unite = excluded.unite, sort_order = excluded.sort_order
  where public.tarifs.label_ar is null;   -- seulement les lignes d'une ancienne version (le prix n'est jamais touché)

-- 2. Nouveaux champs dans les demandes de devis ----------------------
alter table public.devis add column if not exists source          text default 'formulaire';  -- formulaire | estimation | terrain
alter table public.devis add column if not exists estimation      jsonb;     -- réponses du client (estimation en ligne)
alter table public.devis add column if not exists estimation_min  numeric;
alter table public.devis add column if not exists estimation_max  numeric;
alter table public.devis add column if not exists devis_terrain   jsonb;     -- relevé fait sur place (caméras, distances, murs…)

-- 3. Recharger le cache de l'API Supabase (nouvelles colonnes visibles tout de suite)
notify pgrst, 'reload schema';
