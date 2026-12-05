-- ============================================================
--  GARK — Sécurité (3) : verrouillage des droits
--  À exécuter UNE FOIS dans Supabase > SQL Editor > New query > Run
--  (après supabase-securite-2.sql et supabase-admin-suivi.sql).
--  Peut être relancé sans risque. Rien n'est effacé.
--
--  Ce qui change :
--  1. Les visiteurs (non connectés) ne passent plus jamais par is_admin() :
--     les règles « admin » sont réservées aux comptes connectés.
--     → supprime les 2 alertes Supabase « SECURITY DEFINER exécutable ».
--  2. Les visiteurs perdent les droits d'écriture qu'ils n'utilisent pas
--     (double protection en plus des règles RLS).
--  3. Les fonctions internes ne sont plus appelables depuis l'API.
--  Le site public et l'admin marchent exactement comme avant.
-- ============================================================

-- ------------------------------------------------------------
-- 1. Lecture publique : seulement le contenu publié, sans is_admin()
--    (l'admin lit tout grâce à la règle *_admin, réservée aux connectés)
-- ------------------------------------------------------------
alter policy "avant_apres_read"  on public.avant_apres  to anon, authenticated using (status = 'published');
alter policy "realisations_read" on public.realisations to anon, authenticated using (status = 'published');
alter policy "services_read"     on public.services     to anon, authenticated using (status = 'published');
alter policy "pages_read"        on public.pages        to anon, authenticated using (status = 'published');
alter policy "tarifs_read"       on public.tarifs       to anon, authenticated using (active = true);
alter policy "avis_read"         on public.avis         to anon, authenticated using (approuve = true);

-- settings : lecture publique (nom, téléphone, logo, réseaux…), toujours vraie
drop policy if exists "settings_read" on public.settings;
create policy "settings_read" on public.settings for select to anon, authenticated using (true);

-- ------------------------------------------------------------
-- 2. Règles « admin » : seulement pour les comptes connectés
-- ------------------------------------------------------------
alter policy "avant_apres_admin"  on public.avant_apres  to authenticated;
alter policy "realisations_admin" on public.realisations to authenticated;
alter policy "services_admin"     on public.services     to authenticated;
alter policy "pages_admin"        on public.pages        to authenticated;
alter policy "tarifs_admin"       on public.tarifs       to authenticated;
alter policy "settings_admin"     on public.settings     to authenticated;
alter policy "devis_admin"        on public.devis        to authenticated;
alter policy "contacts_admin"     on public.contacts     to authenticated;
alter policy "profiles_select_own"   on public.profiles  to authenticated;
alter policy "profiles_update_own"   on public.profiles  to authenticated;
alter policy "profiles_delete_admin" on public.profiles  to authenticated;

-- ------------------------------------------------------------
-- 3. Droits des visiteurs (anon) réduits au strict nécessaire
--    - contenu du site : lecture seulement
--    - devis / contacts : envoi du formulaire seulement (pas de lecture)
-- ------------------------------------------------------------
revoke insert, update, delete, truncate, references, trigger
  on public.avant_apres, public.realisations, public.services, public.pages,
     public.tarifs, public.settings, public.avis, public.site_textes
  from anon;
revoke select, update, delete, truncate, references, trigger
  on public.devis, public.contacts
  from anon;
grant insert on public.devis, public.contacts to anon;
revoke truncate, references, trigger on public.avis from anon, authenticated;

-- ------------------------------------------------------------
-- 4. Fonctions : rien d'appelable par les visiteurs
--    is_admin() reste utilisable par les comptes connectés (règles RLS).
--    Les déclencheurs continuent de marcher (ils tournent avec les droits
--    du propriétaire).
-- ------------------------------------------------------------
revoke execute on function public.is_admin() from public, anon;
grant  execute on function public.is_admin() to authenticated;

revoke execute on function public.gark_clean_text(text, int)            from public, anon, authenticated;
revoke execute on function public.gark_check_contact_fields(text, text) from public, anon, authenticated;
revoke execute on function public.gark_client_ip_hash()                 from public, anon, authenticated;
revoke execute on function public.gark_suivi_devis_insert()             from public, anon, authenticated;
revoke execute on function public.gark_suivi_contact_insert()           from public, anon, authenticated;

-- ------------------------------------------------------------
-- 5. Recharger le cache de l'API
-- ------------------------------------------------------------
notify pgrst, 'reload schema';
