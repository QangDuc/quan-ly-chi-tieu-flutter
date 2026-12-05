-- Schema PostgreSQL trên Supabase cho Ứng dụng Quản lý Chi tiêu Cá nhân (Expense Manager)
-- Chạy toàn bộ script này trong SQL Editor của Supabase Dashboard trước khi bật Cloud Sync thật.
-- Sử dụng khóa chính kép (user_id, id) để nhiều tài khoản đồng bộ độc lập không trùng ID dữ liệu mẫu.

create table if not exists public.accounts (
  id text not null,
  user_id uuid not null references auth.users(id) on delete cascade,
  name text not null,
  type text not null,
  initial_balance bigint not null default 0,
  color_value bigint not null,
  icon_code bigint not null,
  is_archived boolean not null default false,
  created_at timestamptz not null,
  updated_at timestamptz not null,
  deleted_at timestamptz,
  primary key (user_id, id)
);

create table if not exists public.categories (
  id text not null,
  user_id uuid not null references auth.users(id) on delete cascade,
  name text not null,
  type text not null,
  color_value bigint not null,
  icon_code bigint not null,
  is_default boolean not null default false,
  is_archived boolean not null default false,
  created_at timestamptz not null,
  updated_at timestamptz not null,
  deleted_at timestamptz,
  primary key (user_id, id)
);

create table if not exists public.recurring_rules (
  id text not null,
  user_id uuid not null references auth.users(id) on delete cascade,
  type text not null,
  amount bigint not null,
  account_id text not null,
  category_id text,
  note text,
  frequency text not null,
  anchor_day integer not null default 1,
  next_run_date timestamptz not null,
  is_active boolean not null default true,
  created_at timestamptz not null,
  updated_at timestamptz not null,
  deleted_at timestamptz,
  primary key (user_id, id),
  foreign key (user_id, account_id) references public.accounts(user_id, id),
  foreign key (user_id, category_id) references public.categories(user_id, id)
);

create table if not exists public.budgets (
  id text not null,
  user_id uuid not null references auth.users(id) on delete cascade,
  category_id text not null,
  amount_limit bigint not null,
  month integer not null,
  year integer not null,
  notified_80 boolean not null default false,
  notified_100 boolean not null default false,
  created_at timestamptz not null,
  updated_at timestamptz not null,
  deleted_at timestamptz,
  primary key (user_id, id),
  foreign key (user_id, category_id) references public.categories(user_id, id),
  unique (user_id, category_id, month, year)
);

create table if not exists public.transactions (
  id text not null,
  user_id uuid not null references auth.users(id) on delete cascade,
  type text not null,
  amount bigint not null,
  account_id text not null,
  to_account_id text,
  category_id text,
  transaction_date timestamptz not null,
  note text,
  recurring_rule_id text,
  created_at timestamptz not null,
  updated_at timestamptz not null,
  deleted_at timestamptz,
  primary key (user_id, id),
  foreign key (user_id, account_id) references public.accounts(user_id, id),
  foreign key (user_id, category_id) references public.categories(user_id, id)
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

-- Cấp quyền đọc/ghi cho role authenticated (mọi thao tác vẫn được lọc chặt theo RLS auth.uid() = user_id)
grant usage on schema public to authenticated;
grant select, insert, update, delete on public.accounts to authenticated;
grant select, insert, update, delete on public.categories to authenticated;
grant select, insert, update, delete on public.recurring_rules to authenticated;
grant select, insert, update, delete on public.budgets to authenticated;
grant select, insert, update, delete on public.transactions to authenticated;
