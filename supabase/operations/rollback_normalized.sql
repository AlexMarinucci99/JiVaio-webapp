-- Ripristina la fotografia precedente alla normalizzazione.
-- Conserva anche le modifiche intervenute dopo la migrazione, in una copia privata.
begin;
lock table public.app_lines in share row exclusive mode;
create table if not exists public.app_lines_before_normalized_rollback as table public.app_lines;
alter table public.app_lines_before_normalized_rollback enable row level security;
revoke all on public.app_lines_before_normalized_rollback from public,anon,authenticated;
drop trigger if exists app_lines_stable_stops on public.app_lines;
drop trigger if exists app_lines_project on public.app_lines;
revoke execute on function public.jivaio_stop_registry(),
  public.jivaio_rename_stop(text,text),public.jivaio_merge_stops(text,text) from authenticated;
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
commit;
