-- ============================================================
-- GARK — Réseaux sociaux (Paramètres admin)
-- À exécuter une seule fois dans Supabase > SQL Editor.
-- Ajoute les liens des réseaux sociaux à la table settings.
-- Lien vide = l'icône ne s'affiche pas sur le site.
-- Lecture publique / écriture admin : déjà gérées par les policies
-- "settings_read" et "settings_admin" (rien à changer).
-- ============================================================

alter table public.settings
  add column if not exists facebook_url  text default '',
  add column if not exists instagram_url text default '',
  add column if not exists youtube_url   text default '',
  add column if not exists tiktok_url    text default '',
  add column if not exists whatsapp      text default '',
  add column if not exists linkedin_url  text default '',
  add column if not exists x_url         text default '';

-- Longueur maximale (évite les textes abusifs)
alter table public.settings drop constraint if exists settings_social_len;
alter table public.settings add constraint settings_social_len check (
      char_length(coalesce(facebook_url,  '')) <= 300
  and char_length(coalesce(instagram_url, '')) <= 300
  and char_length(coalesce(youtube_url,   '')) <= 300
  and char_length(coalesce(tiktok_url,    '')) <= 300
  and char_length(coalesce(whatsapp,      '')) <= 300
  and char_length(coalesce(linkedin_url,  '')) <= 300
  and char_length(coalesce(x_url,         '')) <= 300
);

-- Les liens doivent commencer par https:// (ou rester vides)
alter table public.settings drop constraint if exists settings_social_https;
alter table public.settings add constraint settings_social_https check (
      coalesce(facebook_url,  '') ~* '^(https://.*)?$'
  and coalesce(instagram_url, '') ~* '^(https://.*)?$'
  and coalesce(youtube_url,   '') ~* '^(https://.*)?$'
  and coalesce(tiktok_url,    '') ~* '^(https://.*)?$'
  and coalesce(linkedin_url,  '') ~* '^(https://.*)?$'
  and coalesce(x_url,         '') ~* '^(https://.*)?$'
);
