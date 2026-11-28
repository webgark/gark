-- ============================================================
--  GARK — Renforcement de la sécurité
--  À exécuter UNE FOIS dans Supabase > SQL Editor
--  (après supabase-gark.sql et supabase-estimation.sql).
--  Peut être relancé sans risque.
-- ============================================================

-- 1. Formulaires publics (demandes de devis / messages) ---------------
--    Un visiteur ne peut envoyer QUE les champs du formulaire :
--    les champs réservés à l'admin (devis chiffré, totaux, notes…) sont vidés,
--    les textes trop longs sont refusés et l'envoi en masse est bloqué.

create or replace function public.gark_clean_text(v text, maxlen int)
returns text language plpgsql immutable as $$
begin
  if v is null then return null; end if;
  v := btrim(v);
  if length(v) > maxlen then
    raise exception 'Texte trop long (max % caractères)', maxlen using errcode = '22001';
  end if;
  return nullif(v, '');
end $$;

create or replace function public.gark_check_contact_fields(p_email text, p_tel text)
returns void language plpgsql immutable as $$
begin
  if p_email is not null and p_email !~* '^[^\s@]+@[^\s@]+\.[^\s@]+$' then
    raise exception 'Adresse email non valide' using errcode = '22023';
  end if;
  if p_tel is not null and length(regexp_replace(p_tel, '\D', '', 'g')) < 8 then
    raise exception 'Numéro de téléphone non valide' using errcode = '22023';
  end if;
  if p_email is null and p_tel is null then
    raise exception 'Indiquez un téléphone ou un email' using errcode = '22023';
  end if;
end $$;

create or replace function public.gark_protect_devis_insert()
returns trigger language plpgsql security definer set search_path = public as $$
declare recent int;
begin
  if public.is_admin() then return new; end if;   -- l'admin crée ses devis librement

  -- champs du formulaire (longueurs limitées)
  new.prenom       := public.gark_clean_text(new.prenom, 80);
  new.nom          := public.gark_clean_text(new.nom, 80);
  new.email        := lower(public.gark_clean_text(new.email, 150));
  new.telephone    := public.gark_clean_text(new.telephone, 30);
  new.projet       := public.gark_clean_text(new.projet, 150);
  new.delai        := public.gark_clean_text(new.delai, 80);
  new.commune      := public.gark_clean_text(new.commune, 120);
  new.code_postal  := public.gark_clean_text(new.code_postal, 10);
  new.type_terrain := public.gark_clean_text(new.type_terrain, 80);
  new.budget       := public.gark_clean_text(new.budget, 80);
  new.message      := public.gark_clean_text(new.message, 3000);
  if new.surface is not null and (new.surface < 0 or new.surface > 200) then new.surface := null; end if;
  perform public.gark_check_contact_fields(new.email, new.telephone);

  -- estimation en ligne : seulement des nombres raisonnables
  if new.estimation is not null and (jsonb_typeof(new.estimation) <> 'object' or length(new.estimation::text) > 4000) then
    new.estimation := null;
  end if;
  if new.estimation_min is not null and (new.estimation_min < 0 or new.estimation_min > 10000000) then new.estimation_min := null; end if;
  if new.estimation_max is not null and (new.estimation_max < 0 or new.estimation_max > 10000000) then new.estimation_max := null; end if;

  -- champs réservés à l'admin : remis à zéro
  new.created_at   := now();
  new.status       := 'new';
  new.type         := 'demande';
  new.source       := case when new.source in ('formulaire', 'estimation') then new.source else 'formulaire' end;
  new.statut_devis := null;
  new.adresse      := null;
  new.devis_numero := null;
  new.devis_date   := null;
  new.tva_pct      := 20;
  new.total_ht     := null;
  new.total_tva    := null;
  new.total_ttc    := null;
  new.lignes       := '[]'::jsonb;
  new.notes        := null;
  new.devis_terrain := null;

  -- anti-spam : même numéro / email max 3 fois par heure, 40 demandes max par 10 minutes au total
  select count(*) into recent from public.devis
   where created_at > now() - interval '1 hour'
     and ((new.telephone is not null and telephone = new.telephone) or (new.email is not null and email = new.email));
  if recent >= 3 then
    raise exception 'Trop de demandes envoyées. Merci de nous appeler directement.' using errcode = '54000';
  end if;
  select count(*) into recent from public.devis where created_at > now() - interval '10 minutes';
  if recent >= 40 then
    raise exception 'Trop de demandes en ce moment. Réessayez plus tard.' using errcode = '54000';
  end if;
  return new;
end $$;

drop trigger if exists gark_protect_devis_insert on public.devis;
create trigger gark_protect_devis_insert before insert on public.devis
  for each row execute function public.gark_protect_devis_insert();

create or replace function public.gark_protect_contact_insert()
returns trigger language plpgsql security definer set search_path = public as $$
declare recent int;
begin
  if public.is_admin() then return new; end if;
  new.prenom    := public.gark_clean_text(new.prenom, 80);
  new.nom       := public.gark_clean_text(new.nom, 80);
  new.email     := lower(public.gark_clean_text(new.email, 150));
  new.telephone := public.gark_clean_text(new.telephone, 30);
  new.sujet     := public.gark_clean_text(new.sujet, 150);
  new.message   := public.gark_clean_text(new.message, 3000);
  perform public.gark_check_contact_fields(new.email, new.telephone);
  new.created_at := now();
  new.status     := 'new';

  select count(*) into recent from public.contacts
   where created_at > now() - interval '1 hour'
     and ((new.telephone is not null and telephone = new.telephone) or (new.email is not null and email = new.email));
  if recent >= 3 then
    raise exception 'Trop de messages envoyés. Merci de nous appeler directement.' using errcode = '54000';
  end if;
  select count(*) into recent from public.contacts where created_at > now() - interval '10 minutes';
  if recent >= 40 then
    raise exception 'Trop de messages en ce moment. Réessayez plus tard.' using errcode = '54000';
  end if;
  return new;
end $$;

drop trigger if exists gark_protect_contact_insert on public.contacts;
create trigger gark_protect_contact_insert before insert on public.contacts
  for each row execute function public.gark_protect_contact_insert();

-- 2. Profils : personne ne peut créer / supprimer un profil depuis le site,
--    ni changer son rôle (déjà bloqué par protect_profile_role).
drop policy if exists "profiles_insert_none" on public.profiles;
drop policy if exists "profiles_delete_admin" on public.profiles;
create policy "profiles_delete_admin" on public.profiles for delete using (public.is_admin());
revoke insert on public.profiles from anon, authenticated;

-- Les visiteurs (non connectés) n'ont rien à faire dans les profils
revoke all on public.profiles from anon;

-- 3. Images : seulement JPG / PNG / WEBP / GIF, 5 Mo maximum
update storage.buckets
   set allowed_mime_types = array['image/jpeg', 'image/png', 'image/webp', 'image/gif'],
       file_size_limit = 5242880
 where id in ('realisations', 'mna-assets');

-- 4. Recharger le cache de l'API
notify pgrst, 'reload schema';
