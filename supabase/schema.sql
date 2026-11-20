-- Schema PostgreSQL trên Supabase cho Ứng dụng Quản lý Chi tiêu Cá nhân (Expense Manager)
-- Chạy script này trong SQL Editor của Supabase Dashboard trước khi bật Cloud Sync thật.

create table if not exists public.accounts (
  id text primary key,
  user_id uuid not null references auth.users(id) on delete cascade,
  name text not null,
  type text not null,
  initial_balance bigint not null default 0,
  color_value bigint not null,
  icon_code bigint not null,
  is_archived boolean not null default false,
  created_at timestamptz not null,
  updated_at timestamptz not null,
  deleted_at timestamptz
);

create table if not exists public.categories (
  id text primary key,
  user_id uuid not null references auth.users(id) on delete cascade,
  name text not null,
  type text not null,
  color_value bigint not null,
  icon_code bigint not null,
  is_default boolean not null default false,
  is_archived boolean not null default false,
  created_at timestamptz not null,
  updated_at timestamptz not null,
  deleted_at timestamptz
);

create table if not exists public.recurring_rules (
  id text primary key,
  user_id uuid not null references auth.users(id) on delete cascade,
  type text not null,
  amount bigint not null,
  account_id text not null references public.accounts(id),
  category_id text references public.categories(id),
  note text,
  frequency text not null,
  anchor_day integer not null default 1,
  next_run_date timestamptz not null,
  is_active boolean not null default true,
  created_at timestamptz not null,
  updated_at timestamptz not null,
  deleted_at timestamptz
);

create table if not exists public.budgets (
  id text primary key,
  user_id uuid not null references auth.users(id) on delete cascade,
  category_id text not null references public.categories(id),
  amount_limit bigint not null,
  month integer not null,
  year integer not null,
  notified_80 boolean not null default false,
  notified_100 boolean not null default false,
  created_at timestamptz not null,
  updated_at timestamptz not null,
  deleted_at timestamptz,
  unique (user_id, category_id, month, year)
);

create table if not exists public.transactions (
  id text primary key,
  user_id uuid not null references auth.users(id) on delete cascade,
  type text not null,
  amount bigint not null,
  account_id text not null references public.accounts(id),
  to_account_id text,
  category_id text references public.categories(id),
  transaction_date timestamptz not null,
  note text,
  recurring_rule_id text,
  created_at timestamptz not null,
  updated_at timestamptz not null,
  deleted_at timestamptz
);

create index if not exists idx_accounts_user_id on public.accounts (user_id);
create index if not exists idx_categories_user_id on public.categories (user_id);
create index if not exists idx_recurring_rules_user_id on public.recurring_rules (user_id);
create index if not exists idx_budgets_user_id on public.budgets (user_id);
create index if not exists idx_transactions_user_id on public.transactions (user_id);

-- Bật Row Level Security (RLS): mỗi người dùng chỉ đọc/ghi dữ liệu của chính mình
alter table public.accounts enable row level security;
alter table public.categories enable row level security;
alter table public.recurring_rules enable row level security;
alter table public.budgets enable row level security;
alter table public.transactions enable row level security;

drop policy if exists "Users manage own accounts" on public.accounts;
create policy "Users manage own accounts"
  on public.accounts for all
  using (auth.uid() = user_id)
  with check (auth.uid() = user_id);

drop policy if exists "Users manage own categories" on public.categories;
create policy "Users manage own categories"
  on public.categories for all
  using (auth.uid() = user_id)
  with check (auth.uid() = user_id);

drop policy if exists "Users manage own recurring_rules" on public.recurring_rules;
create policy "Users manage own recurring_rules"
  on public.recurring_rules for all
  using (auth.uid() = user_id)
  with check (auth.uid() = user_id);

drop policy if exists "Users manage own budgets" on public.budgets;
create policy "Users manage own budgets"
  on public.budgets for all
  using (auth.uid() = user_id)
  with check (auth.uid() = user_id);

drop policy if exists "Users manage own transactions" on public.transactions;
create policy "Users manage own transactions"
  on public.transactions for all
  using (auth.uid() = user_id)
  with check (auth.uid() = user_id);

