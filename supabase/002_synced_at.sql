-- 002: cursor de sincronização carimbado pelo servidor.
-- updated_at vem do relógio do aparelho e decide conflito ("último a editar vence").
-- Usá-lo também como cursor perdia edições feitas offline: chegavam ao banco com horário
-- anterior ao cursor de outro aparelho e nunca eram baixadas. synced_at registra quando a
-- linha chegou ao banco, e é por ele que o app pergunta "o que mudou desde a última vez".

alter table public.expenses   add column if not exists synced_at timestamptz not null default now();
alter table public.banks      add column if not exists synced_at timestamptz not null default now();
alter table public.categories add column if not exists synced_at timestamptz not null default now();

create or replace function public.touch_synced_at() returns trigger
language plpgsql security invoker set search_path = '' as $$
begin
  new.synced_at := clock_timestamp();
  return new;
end $$;

do $$
declare t text;
begin
  foreach t in array array['expenses','banks','categories'] loop
    execute format('drop trigger if exists %I on public.%I', t||'_synced', t);
    execute format('create trigger %I before insert or update on public.%I '
                   'for each row execute function public.touch_synced_at()', t||'_synced', t);
    execute format('create index if not exists %I on public.%I (user_id, synced_at, id)',
                   t||'_user_synced', t);
  end loop;
end $$;
