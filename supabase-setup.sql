-- 投票表：每人一行，scores 是 jsonb，键为俱乐部名，值为 0-8 的整数
create table if not exists public.ballots (
  id uuid primary key default gen_random_uuid(),
  voter_name text not null unique,          -- 用名字标识身份（匿名，前端约束）
  scores jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

-- 朋友自助提议的俱乐部（上限 30 个，前端+触发器双重限制）
create table if not exists public.destinations (
  id uuid primary key default gen_random_uuid(),
  name text not null unique,
  created_at timestamptz not null default now()
);

-- 开启 RLS
alter table public.ballots enable row level security;
alter table public.destinations enable row level security;

-- 匿名投票：允许任何人读写（安全边界见 README，仅小群够用）
drop policy if exists "ballots_anon_all" on public.ballots;
create policy "ballots_anon_all" on public.ballots
  for all using (true) with check (true);

drop policy if exists "destinations_anon_all" on public.destinations;
create policy "destinations_anon_all" on public.destinations
  for all using (true) with check (true);

-- 触发器：updated_at 自动更新
create or replace function public.touch_updated_at()
returns trigger language plpgsql as $$
begin new.updated_at = now(); return new; end $$;

drop trigger if exists trg_ballots_touch on public.ballots;
create trigger trg_ballots_touch before update on public.ballots
  for each row execute function public.touch_updated_at();

-- 触发器：destinations 上限 30
create or replace function public.enforce_destination_limit()
returns trigger language plpgsql as $$
begin
  if (select count(*) from public.destinations) >= 30 then
    raise exception '候选地点已达上限 30 个';
  end if;
  return new;
end $$;

drop trigger if exists trg_dest_limit on public.destinations;
create trigger trg_dest_limit before insert on public.destinations
  for each row execute function public.enforce_destination_limit();
