create or replace function public.gm_factures_admin_seul()
returns trigger
language plpgsql
security definer
set search_path to 'public'
as $function$
declare
  v_role text;
  v_contenu_modifie boolean;
begin
  if auth.uid() is null then
    return new;
  end if;
  if old.type is distinct from 'facture' and new.type is distinct from 'facture' then
    return new;
  end if;
  v_role := public.gm_role();
  if v_role = 'admin' then
    return new;
  end if;
  v_contenu_modifie :=
    (to_jsonb(new) - array['statut','valide','valide_par','date_validation','updated_at','modifie_par','modifie_le'])
    is distinct from
    (to_jsonb(old) - array['statut','valide','valide_par','date_validation','updated_at','modifie_par','modifie_le']);
  if v_contenu_modifie then
    raise exception 'Seul un administrateur peut modifier une facture.';
  end if;
  if new.valide is distinct from old.valide and coalesce(v_role, '') <> 'gerant' then
    raise exception 'Seul un administrateur ou le gérant peut valider une facture.';
  end if;
  return new;
end;
$function$;

drop trigger if exists gm_factures_admin_seul on public.factures;
create trigger gm_factures_admin_seul
  before update on public.factures
  for each row execute function public.gm_factures_admin_seul();

drop policy if exists ecriture_factures on public.factures;
drop policy if exists update_factures on public.factures;
create policy update_factures on public.factures
  for update to authenticated
  using (public.gm_role() = any (array['admin','gerant','comptable']))
  with check (public.gm_role() = any (array['admin','gerant','comptable']));

drop policy if exists delete_factures on public.factures;
create policy delete_factures on public.factures
  for delete to authenticated
  using (
    public.gm_role() = 'admin'
    or (public.gm_role() = any (array['gerant','comptable']) and type = 'proforma')
  );

drop policy if exists ecriture_facture_lignes on public.facture_lignes;
drop policy if exists insert_facture_lignes on public.facture_lignes;
drop policy if exists update_facture_lignes on public.facture_lignes;
drop policy if exists delete_facture_lignes on public.facture_lignes;

create policy insert_facture_lignes on public.facture_lignes
  for insert to authenticated
  with check (
    public.gm_role() = 'admin'
    or (
      public.gm_role() = any (array['gerant','comptable'])
      and exists (
        select 1 from public.factures f
        where f.id = facture_lignes.facture_id
          and (
            f.type = 'proforma'
            or (f.created_by = auth.uid() and f.created_at > now() - interval '10 minutes')
          )
      )
    )
  );

create policy update_facture_lignes on public.facture_lignes
  for update to authenticated
  using (
    public.gm_role() = 'admin'
    or (
      public.gm_role() = any (array['gerant','comptable'])
      and exists (select 1 from public.factures f where f.id = facture_lignes.facture_id and f.type = 'proforma')
    )
  );

create policy delete_facture_lignes on public.facture_lignes
  for delete to authenticated
  using (
    public.gm_role() = 'admin'
    or (
      public.gm_role() = any (array['gerant','comptable'])
      and exists (select 1 from public.factures f where f.id = facture_lignes.facture_id and f.type = 'proforma')
    )
  );
