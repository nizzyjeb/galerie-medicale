drop policy if exists ecriture_profiles on public.profiles;

create policy ecriture_profiles_admin on public.profiles
  for all to authenticated
  using (public.gm_role() = 'admin')
  with check (public.gm_role() = 'admin');

create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = ''
as $function$
begin
  insert into public.profiles (id, nom, email, role, actif)
  values (
    new.id,
    coalesce(new.raw_user_meta_data->>'nom', split_part(new.email, '@', 1)),
    new.email,
    'comptable',
    false
  );
  return new;
end;
$function$;

alter table public.produits_ref_backup_20260705 enable row level security;
revoke all on public.produits_ref_backup_20260705 from anon, authenticated;
