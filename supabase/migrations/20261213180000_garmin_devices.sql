-- GymBuilder per Garmin (F2, 13/12/2026):
-- Dispositivi collegati (solo impronta sha256 del gettone) e codici temporanei di abbinamento (10 min).
-- RLS: l'utente autenticato vede e puo' revocare solo i propri dispositivi;
-- creazione dispositivi e tabella pairing sono riservate al server (service_role).

create table if not exists public.garmin_devices (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  token_hash text not null unique check (token_hash ~ '^[0-9a-f]{64}$'),
  nome text not null default 'Garmin Forerunner 255' check (length(trim(nome)) between 1 and 80),
  creato timestamptz not null default now(),
  ultimo_uso timestamptz,
  revocato timestamptz
);

create index if not exists garmin_devices_user_idx
  on public.garmin_devices (user_id, creato desc);

alter table public.garmin_devices enable row level security;

create policy "garmin devices select own"
  on public.garmin_devices
  for select to authenticated
  using ((select auth.uid()) = user_id);

create policy "garmin devices revoke own"
  on public.garmin_devices
  for update to authenticated
  using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);

-- Impedisce a un utente autenticato via PostgREST di alterare campi immutabili (token_hash, user_id, creato, ultimo_uso).
create or replace function public.garmin_devices_guard_update()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  if auth.uid() is not null then
    if new.user_id is distinct from old.user_id
       or new.token_hash is distinct from old.token_hash
       or new.creato is distinct from old.creato
       or new.ultimo_uso is distinct from old.ultimo_uso then
      raise exception 'Solo revoca o nome sono modificabili dal client';
    end if;
  end if;
  return new;
end;
$$;

drop trigger if exists trg_garmin_devices_guard_update on public.garmin_devices;
create trigger trg_garmin_devices_guard_update
  before update on public.garmin_devices
  for each row execute function public.garmin_devices_guard_update();

create table if not exists public.garmin_pairing (
  id uuid primary key default gen_random_uuid(),
  codice text not null unique check (codice ~ '^[0-9]{6}$'),
  segreto_hash text not null unique check (segreto_hash ~ '^[0-9a-f]{64}$'),
  nome text not null default 'Garmin Forerunner 255' check (length(trim(nome)) between 1 and 80),
  creato timestamptz not null default now(),
  scade timestamptz not null,
  user_id uuid references auth.users(id) on delete cascade,
  confermato timestamptz,
  consegnato timestamptz,
  tentativi integer not null default 0 check (tentativi >= 0)
);

create index if not exists garmin_pairing_scade_idx
  on public.garmin_pairing (scade);

-- Nessuna policy per anon o authenticated: accesso consentito solo al server (service_role).
alter table public.garmin_pairing enable row level security;
