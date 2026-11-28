begin;
select plan(21);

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
select has_fk('public', 'metric_results', 'metric_results has composite FKs');

select ok((select relrowsecurity from pg_class where oid = 'public.projects'::regclass), 'projects RLS enabled');
select ok((select relrowsecurity from pg_class where oid = 'public.datasets'::regclass), 'datasets RLS enabled');
select ok((select relrowsecurity from pg_class where oid = 'public.dataset_cases'::regclass), 'dataset cases RLS enabled');
select ok((select relrowsecurity from pg_class where oid = 'public.experiments'::regclass), 'experiments RLS enabled');
select ok((select relrowsecurity from pg_class where oid = 'public.runs'::regclass), 'runs RLS enabled');
select ok((select relrowsecurity from pg_class where oid = 'public.run_metric_configs'::regclass), 'run metric configs RLS enabled');
select ok((select relrowsecurity from pg_class where oid = 'public.run_results'::regclass), 'run results RLS enabled');
select ok((select relrowsecurity from pg_class where oid = 'public.metric_results'::regclass), 'metric results RLS enabled');

select ok(not has_table_privilege('anon', 'public.runs', 'INSERT'), 'anon cannot insert runs');
select ok(not has_table_privilege('authenticated', 'public.metric_results', 'UPDATE'), 'authenticated cannot update metric results');
select ok(not has_function_privilege('authenticated', 'public.initialize_run(uuid,uuid,uuid)', 'EXECUTE'), 'authenticated cannot initialize runs directly');

select * from finish();
rollback;
