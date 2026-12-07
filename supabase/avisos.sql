-- Avisos en el celular cuando alguien se anota con el link para vendedores.
-- Requiere haber corrido antes seguridad.sql (tabla ajustes y función clave_ok)
-- y haber creado la función "avisar" (supabase/functions/avisar/index.ts) en Edge Functions.

-- Aparatos que reciben los avisos (los guarda la app, con la clave)
create table if not exists public.push_subs (endpoint text primary key, sub jsonb not null, creado timestamptz not null default now());
alter table public.push_subs enable row level security;
drop policy if exists "con clave" on public.push_subs;
create policy "con clave" on public.push_subs for all to anon, authenticated using (public.clave_ok()) with check (public.clave_ok());

-- Cuando entra un vendedor del link, se llama a la función "avisar"
create extension if not exists pg_net;
create or replace function public.avisar_link() returns trigger language plpgsql security definer set search_path = public as $$
begin
  if new.monedas ? '_link' then
    perform net.http_post(
      url := 'https://zwzptyzkugdtldfkzmmf.supabase.co/functions/v1/avisar',
      body := jsonb_build_object('id', new.id),
      headers := '{"Content-Type": "application/json"}'::jsonb);
  end if;
  return new;
end $$;
drop trigger if exists avisar_link on public.vendedores;
create trigger avisar_link after insert on public.vendedores for each row execute function public.avisar_link();
