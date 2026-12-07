-- Plantilla: la app arma este texto con la clave real (Configuración → Seguridad → Copiar texto para Supabase).
-- Seguridad de la app de monedas: solo con la clave se leen o cambian datos; sin clave solo se envía el formulario del link.
create table if not exists public.ajustes (clave text primary key, valor text not null);
alter table public.ajustes enable row level security;
insert into public.ajustes (clave, valor) values ('clave_app', 'TU-CLAVE') on conflict (clave) do update set valor = excluded.valor;

create or replace function public.clave_ok() returns boolean language sql stable security definer set search_path = public as $$
  select coalesce(current_setting('request.headers', true)::json ->> 'x-clave', '') = coalesce((select valor from public.ajustes where clave = 'clave_app'), '#sin-clave#')
$$;
grant execute on function public.clave_ok() to anon, authenticated;

alter table public.vendedores enable row level security;
alter table public.movimientos enable row level security;
do $$ declare r record; begin
  for r in select policyname, tablename from pg_policies where schemaname = 'public' and tablename in ('vendedores', 'movimientos') loop
    execute format('drop policy %I on public.%I', r.policyname, r.tablename);
  end loop;
end $$;
create policy app_vendedores on public.vendedores for all to anon, authenticated using (public.clave_ok()) with check (public.clave_ok());
create policy form_link on public.vendedores for insert to anon with check ((monedas::jsonb) ? '_link' and retirado = false);
create policy app_movimientos on public.movimientos for all to anon, authenticated using (public.clave_ok()) with check (public.clave_ok());
