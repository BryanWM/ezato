-- Ezato: tabelas do app, isoladas por usuário via RLS.
create extension if not exists pgcrypto;

create table if not exists public.expenses (
  id           text primary key,
  user_id      uuid not null default auth.uid() references auth.users(id) on delete cascade,
  batch_id     text,
  date         date not null,
  created_at   timestamptz not null default now(),
  updated_at   timestamptz not null default now(),
  amount_cents integer not null check (amount_cents >= 0),
  description  text not null default '',
  category     text not null default 'Outros',
  bank         text not null default '',
  payment      text not null default 'Outros',
  invoice      text,
  merchant     text,
  installments integer,
  notes        text,
  shared       boolean not null default false,
  message      text,
  deleted      boolean not null default false
);

create table if not exists public.banks (
  id         text primary key,
  user_id    uuid not null default auth.uid() references auth.users(id) on delete cascade,
  name       text not null,
  aliases    jsonb not null default '[]'::jsonb,
  closing    integer,
  due        integer,
  updated_at timestamptz not null default now(),
  deleted    boolean not null default false
);

create table if not exists public.categories (
  id         text primary key,
  user_id    uuid not null default auth.uid() references auth.users(id) on delete cascade,
  name       text not null,
  updated_at timestamptz not null default now(),
  deleted    boolean not null default false
);

create index if not exists expenses_user_updated on public.expenses (user_id, updated_at);
create index if not exists expenses_user_date    on public.expenses (user_id, date);
create index if not exists banks_user_updated    on public.banks (user_id, updated_at);
create index if not exists categories_user_updated on public.categories (user_id, updated_at);

alter table public.expenses   enable row level security;
alter table public.banks      enable row level security;
alter table public.categories enable row level security;

do $$
declare t text;
begin
  foreach t in array array['expenses','banks','categories'] loop
    execute format('drop policy if exists %I on public.%I', t||'_select', t);
    execute format('drop policy if exists %I on public.%I', t||'_insert', t);
    execute format('drop policy if exists %I on public.%I', t||'_update', t);
    execute format('drop policy if exists %I on public.%I', t||'_delete', t);
    execute format('create policy %I on public.%I for select using (user_id = auth.uid())', t||'_select', t);
    execute format('create policy %I on public.%I for insert with check (user_id = auth.uid())', t||'_insert', t);
    execute format('create policy %I on public.%I for update using (user_id = auth.uid()) with check (user_id = auth.uid())', t||'_update', t);
    execute format('create policy %I on public.%I for delete using (user_id = auth.uid())', t||'_delete', t);
  end loop;
end $$;

-- o cliente manda updated_at; o banco garante que nunca venha vazio
create or replace function public.touch_updated_at() returns trigger
language plpgsql security invoker set search_path = '' as $$
begin
  if new.updated_at is null then new.updated_at := now(); end if;
  return new;
end $$;

drop trigger if exists expenses_touch on public.expenses;
create trigger expenses_touch before insert or update on public.expenses
  for each row execute function public.touch_updated_at();
drop trigger if exists banks_touch on public.banks;
create trigger banks_touch before insert or update on public.banks
  for each row execute function public.touch_updated_at();
drop trigger if exists categories_touch on public.categories;
create trigger categories_touch before insert or update on public.categories
  for each row execute function public.touch_updated_at();
