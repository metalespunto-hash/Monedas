-- Link corto para vendedores: los días, horarios y precios del formulario se guardan en Supabase.
-- El formulario (sin clave) solo los puede leer; la app (con la clave) los guarda.
-- Requiere haber corrido antes seguridad.sql (tabla ajustes y función clave_ok).
create or replace function public.datos_link() returns jsonb language sql stable security definer set search_path = public as $$
  select coalesce((select valor::jsonb from public.ajustes where clave = 'link'), '{}'::jsonb)
$$;
grant execute on function public.datos_link() to anon, authenticated;

create or replace function public.guardar_link(datos jsonb) returns void language plpgsql security definer set search_path = public as $$
begin
  if not public.clave_ok() then raise exception 'Falta la clave de la app'; end if;
  insert into public.ajustes (clave, valor) values ('link', datos::text)
  on conflict (clave) do update set valor = excluded.valor;
end $$;
grant execute on function public.guardar_link(jsonb) to anon, authenticated;
