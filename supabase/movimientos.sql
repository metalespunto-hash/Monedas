-- Caja del negocio: tabla "movimientos" (pegar una sola vez en Supabase → SQL Editor → Run)
create table if not exists public.movimientos (
  id uuid primary key default gen_random_uuid(),
  creado timestamptz not null default now(),
  tipo text not null,                 -- capital, retiro, ajuste, compra, venta
  monto numeric not null default 0,   -- positivo entra, negativo sale
  kilos numeric not null default 0,
  kilos_plat numeric not null default 0,
  monto_plat numeric not null default 0,
  vendedor_id text,
  detalle text
);

-- Mismo acceso que usa la app para la tabla vendedores (sin usuario ni clave)
alter table public.movimientos enable row level security;
drop policy if exists "app_monedas" on public.movimientos;
create policy "app_monedas" on public.movimientos for all to anon, authenticated using (true) with check (true);

-- Para que el iPhone y el iPad se actualicen solos
alter publication supabase_realtime add table public.movimientos;
