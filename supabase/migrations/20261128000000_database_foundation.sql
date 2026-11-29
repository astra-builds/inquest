create extension if not exists pgcrypto with schema extensions;

create table public.profiles (
  id uuid primary key references auth.users (id) on delete cascade,
  display_name text,
  preferences jsonb not null default '{}'::jsonb
    check (jsonb_typeof(preferences) = 'object'),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table public.projects (
  id uuid primary key default gen_random_uuid(),
  owner_id uuid not null references auth.users (id) on delete cascade,
  name text not null check (length(trim(name)) between 1 and 120),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (id, owner_id)
);

create table public.datasets (
  id uuid primary key default gen_random_uuid(),
  project_id uuid not null,
  user_id uuid not null,
  name text not null check (length(trim(name)) between 1 and 160),
  description text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (id, project_id, user_id),
  constraint datasets_project_owner_fkey
    foreign key (project_id, user_id)
    references public.projects (id, owner_id) on delete cascade
);

create table public.dataset_cases (
  id uuid primary key default gen_random_uuid(),
  project_id uuid not null,
  user_id uuid not null,
  dataset_id uuid not null,
  input jsonb not null,
  expected_output jsonb,
  metadata jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (id, project_id, user_id),
  constraint dataset_cases_dataset_scope_fkey
    foreign key (dataset_id, project_id, user_id)
    references public.datasets (id, project_id, user_id) on delete cascade
);

create table public.experiments (
  id uuid primary key default gen_random_uuid(),
  project_id uuid not null,
  user_id uuid not null,
  dataset_id uuid not null,
  name text not null check (length(trim(name)) between 1 and 160),
  description text,
  config jsonb not null check (jsonb_typeof(config) = 'object'),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (id, project_id, user_id),
  constraint experiments_dataset_scope_fkey
    foreign key (dataset_id, project_id, user_id)
    references public.datasets (id, project_id, user_id) on delete restrict
);

create table public.runs (
  id uuid primary key default gen_random_uuid(),
  project_id uuid not null,
  user_id uuid not null,
  experiment_id uuid not null,
  status text not null default 'pending'
    check (status in ('pending', 'running', 'completed', 'failed')),
  started_at timestamptz,
  finished_at timestamptz,
  config_snapshot jsonb not null check (jsonb_typeof(config_snapshot) = 'object'),
  aggregate_summary jsonb,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (id, project_id, user_id),
  constraint runs_experiment_scope_fkey
    foreign key (experiment_id, project_id, user_id)
    references public.experiments (id, project_id, user_id) on delete cascade
);

create table public.run_metric_configs (
  id uuid primary key default gen_random_uuid(),
  project_id uuid not null,
  user_id uuid not null,
  run_id uuid not null,
  metric_name text not null,
  config_snapshot jsonb not null check (jsonb_typeof(config_snapshot) = 'object'),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (id, run_id, project_id, user_id),
  unique (id, run_id, project_id, user_id, metric_name),
  unique (run_id, metric_name),
  constraint run_metric_configs_run_scope_fkey
    foreign key (run_id, project_id, user_id)
    references public.runs (id, project_id, user_id) on delete cascade
);

create table public.run_results (
  id uuid primary key default gen_random_uuid(),
  project_id uuid not null,
  user_id uuid not null,
  run_id uuid not null,
  source_case_id uuid,
  input_snapshot jsonb not null,
  expected_output_snapshot jsonb,
  case_metadata_snapshot jsonb not null default '{}'::jsonb,
  application_output jsonb,
  status text not null default 'pending'
    check (status in ('pending', 'passed', 'failed', 'error')),
  error text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (id, run_id, project_id, user_id),
  constraint run_results_run_scope_fkey
    foreign key (run_id, project_id, user_id)
    references public.runs (id, project_id, user_id) on delete cascade
);

create table public.metric_results (
  id uuid primary key default gen_random_uuid(),
  project_id uuid not null,
  user_id uuid not null,
  run_id uuid not null,
  run_result_id uuid not null,
  run_metric_config_id uuid not null,
  metric_name text not null,
  score double precision check (score is null or (score >= 0 and score <= 1)),
  details jsonb not null default '{}'::jsonb,
  error text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (run_result_id, run_metric_config_id),
  constraint metric_results_run_result_scope_fkey
    foreign key (run_result_id, run_id, project_id, user_id)
    references public.run_results (id, run_id, project_id, user_id) on delete cascade,
  constraint metric_results_metric_config_scope_fkey
    foreign key (run_metric_config_id, run_id, project_id, user_id, metric_name)
    references public.run_metric_configs (id, run_id, project_id, user_id, metric_name)
    on delete cascade
);

create index datasets_project_created_idx on public.datasets (project_id, created_at desc);
create index dataset_cases_dataset_idx on public.dataset_cases (dataset_id);
create index experiments_project_created_idx on public.experiments (project_id, created_at desc);
create index experiments_dataset_idx on public.experiments (dataset_id, project_id, user_id);
create index runs_experiment_created_idx on public.runs (experiment_id, created_at desc);
create index runs_project_status_idx on public.runs (project_id, status, created_at desc);
create index run_metric_configs_run_idx on public.run_metric_configs (run_id);
create index run_results_run_idx on public.run_results (run_id);
create index metric_results_run_result_idx on public.metric_results (run_result_id);
create index metric_results_project_run_idx on public.metric_results (project_id, run_id);
create index metric_results_metric_config_idx
  on public.metric_results (run_metric_config_id, run_id, project_id, user_id);

create or replace function public.set_updated_at()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  new.updated_at = now();
  return new;
end;
$$;

create trigger profiles_set_updated_at
before update on public.profiles
for each row execute function public.set_updated_at();

create trigger projects_set_updated_at
before update on public.projects
for each row execute function public.set_updated_at();

create trigger datasets_set_updated_at
before update on public.datasets
for each row execute function public.set_updated_at();

create trigger dataset_cases_set_updated_at
before update on public.dataset_cases
for each row execute function public.set_updated_at();

create trigger experiments_set_updated_at
before update on public.experiments
for each row execute function public.set_updated_at();

create trigger runs_set_updated_at
before update on public.runs
for each row execute function public.set_updated_at();

create trigger run_metric_configs_set_updated_at
before update on public.run_metric_configs
for each row execute function public.set_updated_at();

create trigger run_results_set_updated_at
before update on public.run_results
for each row execute function public.set_updated_at();

create trigger metric_results_set_updated_at
before update on public.metric_results
for each row execute function public.set_updated_at();

create or replace function public.initialize_run(
  p_project_id uuid,
  p_experiment_id uuid,
  p_user_id uuid
)
returns table (run_id uuid, run_result_ids uuid[], run_metric_config_ids uuid[])
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_experiment public.experiments%rowtype;
  v_dataset_id uuid;
  v_run_id uuid;
  v_case_ids uuid[];
  v_metric_ids uuid[];
begin
  select e.* into v_experiment
  from public.experiments as e
  join public.projects as p on p.id = e.project_id and p.owner_id = e.user_id
  where e.id = p_experiment_id and e.project_id = p_project_id and e.user_id = p_user_id
  for share of e;
  if not found then
    raise exception 'experiment not found or not owned by user' using errcode = '42501';
  end if;

  perform 1 from public.projects where id = p_project_id and owner_id = p_user_id for share;
  if not found then
    raise exception 'project not found or not owned by user' using errcode = '42501';
  end if;

  select d.id into v_dataset_id
  from public.datasets as d
  where d.id = v_experiment.dataset_id
    and d.project_id = p_project_id
    and d.user_id = p_user_id
  for update;
  if not found then
    raise exception 'dataset not found or not owned by user' using errcode = '42501';
  end if;

  perform 1
  from public.dataset_cases as c
  where c.dataset_id = v_dataset_id
    and c.project_id = p_project_id
    and c.user_id = p_user_id
  for share;

  insert into public.runs (project_id, user_id, experiment_id, config_snapshot)
  values (p_project_id, p_user_id, v_experiment.id, v_experiment.config)
  returning id into v_run_id;

  with inserted as (
    insert into public.run_metric_configs (project_id, user_id, run_id, metric_name, config_snapshot)
    select p_project_id, p_user_id, v_run_id, metric->>'name', coalesce(metric->'config', '{}'::jsonb)
    from jsonb_array_elements(coalesce(v_experiment.config->'metrics', '[]'::jsonb)) as metric
    returning id
  ) select coalesce(array_agg(id), '{}'::uuid[]) into v_metric_ids from inserted;

  with inserted as (
    insert into public.run_results
      (project_id, user_id, run_id, source_case_id, input_snapshot, expected_output_snapshot, case_metadata_snapshot)
    select p_project_id, p_user_id, v_run_id, c.id, c.input, c.expected_output, c.metadata
    from public.dataset_cases as c
    where c.dataset_id = v_dataset_id and c.project_id = p_project_id and c.user_id = p_user_id
    returning id
  ) select coalesce(array_agg(id), '{}'::uuid[]) into v_case_ids from inserted;

  return query select v_run_id, v_case_ids, v_metric_ids;
end;
$$;

revoke all on function public.initialize_run(uuid, uuid, uuid) from public, anon, authenticated;
grant execute on function public.initialize_run(uuid, uuid, uuid) to service_role;

alter table public.profiles enable row level security;
alter table public.projects enable row level security;
alter table public.datasets enable row level security;
alter table public.dataset_cases enable row level security;
alter table public.experiments enable row level security;
alter table public.runs enable row level security;
alter table public.run_metric_configs enable row level security;
alter table public.run_results enable row level security;
alter table public.metric_results enable row level security;

create policy profiles_select_own on public.profiles for select to authenticated using (id = (select auth.uid()));
create policy profiles_insert_own on public.profiles for insert to authenticated with check (id = (select auth.uid()));
create policy profiles_update_own on public.profiles for update to authenticated using (id = (select auth.uid())) with check (id = (select auth.uid()));
create policy profiles_delete_own on public.profiles for delete to authenticated using (id = (select auth.uid()));

create policy projects_select_own on public.projects for select to authenticated using (owner_id = (select auth.uid()));
create policy projects_insert_own on public.projects for insert to authenticated with check (owner_id = (select auth.uid()));
create policy projects_update_own on public.projects for update to authenticated using (owner_id = (select auth.uid())) with check (owner_id = (select auth.uid()));
create policy projects_delete_own on public.projects for delete to authenticated using (owner_id = (select auth.uid()));

create policy datasets_select_own on public.datasets for select to authenticated using (user_id = (select auth.uid()));
create policy datasets_insert_own on public.datasets for insert to authenticated with check (user_id = (select auth.uid()));
create policy datasets_update_own on public.datasets for update to authenticated using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()));
create policy datasets_delete_own on public.datasets for delete to authenticated using (user_id = (select auth.uid()));

create policy dataset_cases_select_own on public.dataset_cases for select to authenticated using (user_id = (select auth.uid()));
create policy dataset_cases_insert_own on public.dataset_cases for insert to authenticated with check (user_id = (select auth.uid()));
create policy dataset_cases_update_own on public.dataset_cases for update to authenticated using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()));
create policy dataset_cases_delete_own on public.dataset_cases for delete to authenticated using (user_id = (select auth.uid()));

create policy experiments_select_own on public.experiments for select to authenticated using (user_id = (select auth.uid()));
create policy experiments_insert_own on public.experiments for insert to authenticated with check (user_id = (select auth.uid()));
create policy experiments_update_own on public.experiments for update to authenticated using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()));
create policy experiments_delete_own on public.experiments for delete to authenticated using (user_id = (select auth.uid()));

create policy runs_select_own on public.runs for select to authenticated using (user_id = (select auth.uid()));
create policy run_metric_configs_select_own on public.run_metric_configs for select to authenticated using (user_id = (select auth.uid()));
create policy run_results_select_own on public.run_results for select to authenticated using (user_id = (select auth.uid()));
create policy metric_results_select_own on public.metric_results for select to authenticated using (user_id = (select auth.uid()));

grant usage on schema public to anon, authenticated, service_role;
grant select, insert, update, delete on public.profiles, public.projects, public.datasets, public.dataset_cases, public.experiments to authenticated;
grant select on public.runs, public.run_metric_configs, public.run_results, public.metric_results to authenticated;
grant all on public.profiles, public.projects, public.datasets, public.dataset_cases, public.experiments,
  public.runs, public.run_metric_configs, public.run_results, public.metric_results to service_role;
revoke insert, update, delete on public.runs, public.run_metric_configs, public.run_results, public.metric_results from anon, authenticated;
