-- Initial schema for the Schaeffler China market intelligence dashboard.
create extension if not exists pgcrypto;

create table if not exists public.profiles (
  user_id uuid primary key references auth.users(id) on delete cascade,
  display_name text,
  role text not null default 'viewer' check (role in ('admin', 'editor', 'viewer')),
  created_at timestamptz not null default now()
);

create table if not exists public.tags (
  id uuid primary key default gen_random_uuid(),
  name text not null unique,
  name_en text,
  created_at timestamptz not null default now()
);

create table if not exists public.news_items (
  id uuid primary key default gen_random_uuid(),
  published_date date not null,
  category text not null,
  segment text not null default 'BOTH',
  title_zh text not null,
  title_en text,
  summary_zh text,
  summary_en text,
  points_zh jsonb not null default '[]'::jsonb,
  points_en jsonb not null default '[]'::jsonb,
  source_name text,
  source_url text,
  status text not null default 'pending' check (status in ('pending', 'published', 'rejected', 'archived')),
  submitted_by uuid references auth.users(id) on delete set null,
  reviewed_by uuid references auth.users(id) on delete set null,
  reviewed_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create unique index if not exists news_items_source_url_unique
  on public.news_items(source_url) where source_url is not null and source_url <> '';
create index if not exists news_items_status_date_idx on public.news_items(status, published_date desc);

create table if not exists public.news_item_tags (
  news_item_id uuid not null references public.news_items(id) on delete cascade,
  tag_id uuid not null references public.tags(id) on delete cascade,
  primary key (news_item_id, tag_id)
);

create table if not exists public.analytics_events (
  id bigint generated always as identity primary key,
  event_type text not null check (event_type in ('page_view', 'news_impression', 'news_click', 'tag_click', 'search')),
  news_item_id uuid references public.news_items(id) on delete set null,
  tag_name text,
  search_term text,
  anonymous_id text,
  created_at timestamptz not null default now()
);
create index if not exists analytics_events_created_at_idx on public.analytics_events(created_at desc);
create index if not exists analytics_events_tag_idx on public.analytics_events(tag_name, created_at desc);

create table if not exists public.import_batches (
  id uuid primary key default gen_random_uuid(),
  file_name text not null,
  storage_path text,
  row_count integer not null default 0,
  status text not null default 'uploaded' check (status in ('uploaded', 'validated', 'imported', 'failed')),
  uploaded_by uuid references auth.users(id) on delete set null,
  created_at timestamptz not null default now()
);

create or replace function public.has_staff_role(allowed_roles text[])
returns boolean language sql stable security definer set search_path = '' as $$
  select exists (
    select 1 from public.profiles p
    where p.user_id = (select auth.uid()) and p.role = any(allowed_roles)
  );
$$;
revoke all on function public.has_staff_role(text[]) from public;
grant execute on function public.has_staff_role(text[]) to authenticated;

alter table public.profiles enable row level security;
alter table public.tags enable row level security;
alter table public.news_items enable row level security;
alter table public.news_item_tags enable row level security;
alter table public.analytics_events enable row level security;
alter table public.import_batches enable row level security;

create policy "users read own profile" on public.profiles for select to authenticated using (user_id = (select auth.uid()) or public.has_staff_role(array['admin']));
create policy "admins manage profiles" on public.profiles for all to authenticated using (public.has_staff_role(array['admin'])) with check (public.has_staff_role(array['admin']));

create policy "published tags are public" on public.tags for select to anon, authenticated using (true);
create policy "staff manage tags" on public.tags for all to authenticated using (public.has_staff_role(array['admin','editor'])) with check (public.has_staff_role(array['admin','editor']));

create policy "published news is public" on public.news_items for select to anon, authenticated using (status = 'published');
create policy "staff read all news" on public.news_items for select to authenticated using (public.has_staff_role(array['admin','editor','viewer']));
create policy "staff create news" on public.news_items for insert to authenticated with check (public.has_staff_role(array['admin','editor']) and submitted_by = (select auth.uid()) and status = 'pending');
create policy "editors update news" on public.news_items for update to authenticated using (public.has_staff_role(array['admin','editor'])) with check (public.has_staff_role(array['admin','editor']));
create policy "admins delete news" on public.news_items for delete to authenticated using (public.has_staff_role(array['admin']));

create policy "published news tags are public" on public.news_item_tags for select to anon, authenticated using (
  exists (select 1 from public.news_items n where n.id = news_item_id and n.status = 'published')
  or public.has_staff_role(array['admin','editor','viewer'])
);
create policy "editors manage news tags" on public.news_item_tags for all to authenticated using (public.has_staff_role(array['admin','editor'])) with check (public.has_staff_role(array['admin','editor']));

create policy "anonymous analytics insert" on public.analytics_events for insert to anon, authenticated with check (true);
create policy "staff read analytics" on public.analytics_events for select to authenticated using (public.has_staff_role(array['admin','editor','viewer']));
create policy "staff manage import batches" on public.import_batches for all to authenticated using (public.has_staff_role(array['admin','editor'])) with check (public.has_staff_role(array['admin','editor']));

-- Table grants expose only the operations needed; RLS above applies row-level rules.
grant select on public.tags, public.news_items, public.news_item_tags to anon, authenticated;
grant insert, update, delete on public.tags to authenticated;
grant insert, update, delete on public.news_items to authenticated;
grant insert, delete on public.news_item_tags to authenticated;
grant select, insert on public.analytics_events to anon, authenticated;
grant select, insert, update, delete on public.profiles, public.import_batches to authenticated;
