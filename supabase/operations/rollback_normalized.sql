-- Ripristina la fotografia precedente alla normalizzazione.
-- Conserva anche le modifiche intervenute dopo la migrazione, in una copia privata.
begin;
lock table public.app_lines in share row exclusive mode;
create table if not exists public.app_lines_before_normalized_rollback as table public.app_lines;
alter table public.app_lines_before_normalized_rollback enable row level security;
revoke all on public.app_lines_before_normalized_rollback from public,anon,authenticated;
drop trigger if exists app_lines_stable_stops on public.app_lines;
drop trigger if exists app_lines_project on public.app_lines;
alter table public.app_lines disable trigger app_lines_revision;
delete from public.app_lines;
insert into public.app_lines select * from public.app_lines_backup_20261210;
alter table public.app_lines enable trigger app_lines_revision;
delete from public.active_feed where feed_id in (
  select id from public.feed_versions where label='JiVaio gestionale' and status='active'
);
-- Stop times and representative stops reference the stop catalogue.
delete from public.routes where feed_id in (
  select id from public.feed_versions where label='JiVaio gestionale' and status='active'
);
delete from public.feed_versions where label='JiVaio gestionale' and status='active';
drop policy if exists jivaio_visible_times on public.stop_times;
drop policy if exists jivaio_visible_trips on public.trips;
drop policy if exists jivaio_visible_routes on public.routes;
drop policy if exists jivaio_visible_routes_authenticated on public.routes;

drop function if exists private.jivaio_normalization_backup_diff();
drop function if exists private.jivaio_without_stop_ids(jsonb);
drop function if exists private.jivaio_normalization_diff();
drop function if exists private.jivaio_compose_line(text);
drop function if exists public.jivaio_stop_registry();
drop function if exists public.jivaio_rename_stop(text,text);
drop function if exists public.jivaio_merge_stops(text,text);
drop function if exists private.jivaio_rewrite_stop(text,text,text);
drop function if exists private.jivaio_rewrite_stop_items(jsonb,text,text,text);
drop function if exists private.jivaio_project_line();
drop function if exists private.jivaio_normalize_line();
drop function if exists private.jivaio_resolve_stops(jsonb,uuid);
drop function if exists private.jivaio_gtfs_time(text);
drop function if exists private.jivaio_array(jsonb);

drop table if exists public.direction_stops;
drop table if exists public.route_directions;
drop table if exists public.stop_aliases;
drop index if exists public.jivaio_stop_name;
alter table public.stops drop column if exists name_key;
alter table public.routes
  drop column if exists legacy_line_id, drop column if exists is_circular,
  drop column if exists is_visible, drop column if exists is_manual,
  drop column if exists data_warning, drop column if exists updated_at;
alter table public.trips
  drop column if exists direction_key, drop column if exists sort_order,
  drop column if exists departure_time, drop column if exists note, drop column if exists display_id;
alter table public.stop_times
  drop column if exists is_estimated, drop column if exists time_missing,
  drop column if exists display_name, drop column if exists display_time,
  drop column if exists gtfs;
drop function if exists private.jivaio_stop_key(text);
commit;
