begin;
create extension if not exists pgtap with schema extensions;
select plan(50);

select has_table('public', 'profiles', 'profiles table exists');
select has_table('public', 'projects', 'projects table exists');
select has_table('public', 'datasets', 'datasets table exists');
select has_table('public', 'dataset_cases', 'dataset cases table exists');
select has_table('public', 'experiments', 'experiments table exists');
select has_table('public', 'runs', 'runs table exists');
select has_table('public', 'run_metric_configs', 'run metric configs table exists');
select has_table('public', 'run_results', 'run results table exists');
select has_table('public', 'metric_results', 'metric results table exists');

select col_is_unique(
  'public', 'run_metric_configs', array['id', 'run_id', 'project_id', 'user_id'],
  'metric config composite FK target is unique'
);

select has_fk('public', 'datasets', 'datasets_project_owner_fkey', 'datasets project owner FK exists');
select has_fk('public', 'dataset_cases', 'dataset_cases_dataset_scope_fkey', 'dataset cases scope FK exists');
select has_fk('public', 'experiments', 'experiments_dataset_scope_fkey', 'experiments dataset scope FK exists');
select has_fk('public', 'runs', 'runs_experiment_scope_fkey', 'runs experiment scope FK exists');
select has_fk('public', 'run_metric_configs', 'run_metric_configs_run_scope_fkey', 'run metric configs run scope FK exists');
select has_fk('public', 'run_results', 'run_results_run_scope_fkey', 'run results run scope FK exists');
select has_fk('public', 'metric_results', 'metric_results_run_result_scope_fkey', 'metric results run result scope FK exists');
select has_fk('public', 'metric_results', 'metric_results_metric_config_scope_fkey', 'metric results metric config scope FK exists');

select fk_ok('public', 'datasets', array['project_id', 'user_id'], 'public', 'projects', array['id', 'owner_id'], 'datasets are owned by their project owner');
select fk_ok('public', 'dataset_cases', array['dataset_id', 'project_id', 'user_id'], 'public', 'datasets', array['id', 'project_id', 'user_id'], 'dataset cases match their dataset scope');
select fk_ok('public', 'experiments', array['dataset_id', 'project_id', 'user_id'], 'public', 'datasets', array['id', 'project_id', 'user_id'], 'experiments match their dataset scope');
select fk_ok('public', 'runs', array['experiment_id', 'project_id', 'user_id'], 'public', 'experiments', array['id', 'project_id', 'user_id'], 'runs match their experiment scope');
select fk_ok('public', 'run_metric_configs', array['run_id', 'project_id', 'user_id'], 'public', 'runs', array['id', 'project_id', 'user_id'], 'metric configs match their run scope');
select fk_ok('public', 'run_results', array['run_id', 'project_id', 'user_id'], 'public', 'runs', array['id', 'project_id', 'user_id'], 'run results match their run scope');
select fk_ok('public', 'metric_results', array['run_result_id', 'run_id', 'project_id', 'user_id'], 'public', 'run_results', array['id', 'run_id', 'project_id', 'user_id'], 'metric results match their run result scope');
select fk_ok('public', 'metric_results', array['run_metric_config_id', 'run_id', 'project_id', 'user_id', 'metric_name'], 'public', 'run_metric_configs', array['id', 'run_id', 'project_id', 'user_id', 'metric_name'], 'metric results match their configured metric name and scope');

select ok((select relrowsecurity from pg_class where oid = 'public.profiles'::regclass), 'profiles RLS enabled');
select ok((select relrowsecurity from pg_class where oid = 'public.projects'::regclass), 'projects RLS enabled');
select ok((select relrowsecurity from pg_class where oid = 'public.datasets'::regclass), 'datasets RLS enabled');
select ok((select relrowsecurity from pg_class where oid = 'public.dataset_cases'::regclass), 'dataset cases RLS enabled');
select ok((select relrowsecurity from pg_class where oid = 'public.experiments'::regclass), 'experiments RLS enabled');
select ok((select relrowsecurity from pg_class where oid = 'public.runs'::regclass), 'runs RLS enabled');
select ok((select relrowsecurity from pg_class where oid = 'public.run_metric_configs'::regclass), 'run metric configs RLS enabled');
select ok((select relrowsecurity from pg_class where oid = 'public.run_results'::regclass), 'run results RLS enabled');
select ok((select relrowsecurity from pg_class where oid = 'public.metric_results'::regclass), 'metric results RLS enabled');

select ok(not has_table_privilege('authenticated', 'public.run_results', 'INSERT'), 'authenticated cannot insert run results');
select ok(not has_table_privilege('authenticated', 'public.metric_results', 'UPDATE'), 'authenticated cannot update metric results');
select ok(not has_table_privilege('authenticated', 'public.metric_results', 'DELETE'), 'authenticated cannot delete metric results');
select ok(not has_function_privilege('authenticated', 'public.initialize_run(uuid,uuid,uuid)', 'EXECUTE'), 'authenticated cannot initialize runs directly');

insert into auth.users (id, email)
values
  ('11111111-1111-1111-1111-111111111111', 'owner@example.com'),
  ('22222222-2222-2222-2222-222222222222', 'other@example.com');

insert into public.profiles (id, display_name)
values
  ('11111111-1111-1111-1111-111111111111', 'Owner'),
  ('22222222-2222-2222-2222-222222222222', 'Other');

insert into public.projects (id, owner_id, name)
values
  ('00000000-0000-0000-0000-000000000001', '11111111-1111-1111-1111-111111111111', 'Owner project'),
  ('00000000-0000-0000-0000-000000000002', '22222222-2222-2222-2222-222222222222', 'Other project');

insert into public.datasets (id, project_id, user_id, name)
values
  ('00000000-0000-0000-0000-000000000010', '00000000-0000-0000-0000-000000000001', '11111111-1111-1111-1111-111111111111', 'Owner dataset'),
  ('00000000-0000-0000-0000-000000000020', '00000000-0000-0000-0000-000000000002', '22222222-2222-2222-2222-222222222222', 'Other dataset');

insert into public.experiments (id, project_id, user_id, dataset_id, name, config)
values (
  '00000000-0000-0000-0000-000000000030',
  '00000000-0000-0000-0000-000000000001',
  '11111111-1111-1111-1111-111111111111',
  '00000000-0000-0000-0000-000000000010',
  'Owner experiment',
  '{"metrics":[{"name":"exact_match","config":{}}]}'::jsonb
);

insert into public.runs (id, project_id, user_id, experiment_id, config_snapshot)
values (
  '00000000-0000-0000-0000-000000000040',
  '00000000-0000-0000-0000-000000000001',
  '11111111-1111-1111-1111-111111111111',
  '00000000-0000-0000-0000-000000000030',
  '{"metrics":[{"name":"exact_match","config":{}}]}'::jsonb
);

insert into public.run_metric_configs (id, project_id, user_id, run_id, metric_name, config_snapshot)
values (
  '00000000-0000-0000-0000-000000000050',
  '00000000-0000-0000-0000-000000000001',
  '11111111-1111-1111-1111-111111111111',
  '00000000-0000-0000-0000-000000000040',
  'exact_match',
  '{}'::jsonb
);

insert into public.run_results (id, project_id, user_id, run_id, input_snapshot)
values (
  '00000000-0000-0000-0000-000000000060',
  '00000000-0000-0000-0000-000000000001',
  '11111111-1111-1111-1111-111111111111',
  '00000000-0000-0000-0000-000000000040',
  '{"prompt":"test"}'::jsonb
);

insert into public.metric_results (
  id, project_id, user_id, run_id, run_result_id, run_metric_config_id, metric_name, score
)
values (
  '00000000-0000-0000-0000-000000000070',
  '00000000-0000-0000-0000-000000000001',
  '11111111-1111-1111-1111-111111111111',
  '00000000-0000-0000-0000-000000000040',
  '00000000-0000-0000-0000-000000000060',
  '00000000-0000-0000-0000-000000000050',
  'exact_match',
  1
);

set local role authenticated;
set local request.jwt.claim.sub = '11111111-1111-1111-1111-111111111111';
select results_eq(
  $$select name from public.projects where id = '00000000-0000-0000-0000-000000000001'$$,
  array['Owner project'::text],
  'owner can read their project'
);
select lives_ok(
  $$update public.datasets set description = 'Owner update' where name = 'Owner dataset'$$,
  'owner can update their dataset'
);

set local request.jwt.claim.sub = '22222222-2222-2222-2222-222222222222';
select results_eq(
  $$select id from public.projects where id = '00000000-0000-0000-0000-000000000001'$$,
  array[]::uuid[],
  'other user cannot read owner project'
);
select results_eq(
  $$select id from public.runs where id = '00000000-0000-0000-0000-000000000040'$$,
  array[]::uuid[],
  'other user cannot read owner run'
);
select results_eq(
  $$select id from public.metric_results where id = '00000000-0000-0000-0000-000000000070'$$,
  array[]::uuid[],
  'other user cannot read owner metric result'
);
select results_eq(
  $$update public.datasets set description = 'Cross-user update' where name = 'Owner dataset' returning id$$,
  array[]::uuid[],
  'other user cannot update owner dataset'
);
select throws_ok(
  $$insert into public.datasets (project_id, user_id, name) values ('00000000-0000-0000-0000-000000000001', '22222222-2222-2222-2222-222222222222', 'Cross-user dataset')$$,
  '23503',
  'insert or update on table "datasets" violates foreign key constraint "datasets_project_owner_fkey"',
  'other user cannot insert into owner project'
);
select throws_ok(
  $$insert into public.run_results (project_id, user_id, run_id, input_snapshot) values ('00000000-0000-0000-0000-000000000001', '22222222-2222-2222-2222-222222222222', '00000000-0000-0000-0000-000000000003', '{}'::jsonb)$$,
  '42501',
  'permission denied for table run_results',
  'browser role cannot insert execution results'
);
select throws_ok(
  $$update public.metric_results set score = 0$$,
  '42501',
  'permission denied for table metric_results',
  'browser role cannot update execution results'
);
select throws_ok(
  $$delete from public.metric_results$$,
  '42501',
  'permission denied for table metric_results',
  'browser role cannot delete execution results'
);
select throws_ok(
  $$select * from public.initialize_run('00000000-0000-0000-0000-000000000001', '00000000-0000-0000-0000-000000000004', '22222222-2222-2222-2222-222222222222')$$,
  '42501',
  'permission denied for function initialize_run',
  'authenticated cannot execute initialize_run'
);

select * from finish();
rollback;
