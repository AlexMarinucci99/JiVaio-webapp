\set fixture `cat fixtures/lines.json`
begin;
create temp table fixture(data jsonb);
insert into fixture values (:'fixture');
insert into auth.users values ('22222222-2222-2222-2222-222222222222');
insert into public.admin_users(user_id) values ('22222222-2222-2222-2222-222222222222');
insert into public.app_lines(id,payload,is_visible)
select value->>'id',value,(value->>'isVisible')::boolean from fixture,jsonb_array_elements(data);
do $$
begin
  if exists(select from private.jivaio_normalization_diff()) then raise exception 'Andata e ritorno non coincidono'; end if;
  if (select count(*) from public.stops where name_key='piazza duomo')<>1
    or (select count(*) from public.stop_aliases where alias_key like 'id:manual-fixture-%')<5 then
    raise exception 'Varianti e alias non conservati';
  end if;
  if (select payload->>'stopCount' from public.app_lines where id='fixture-AR') <> '2' then raise exception 'Conteggio errato'; end if;
  if not exists(select from public.stop_times where time_missing and arrival_time is null and departure_time is null)
    or not exists(select from public.stop_times where is_estimated)
    or not exists(select from public.stop_times where arrival_time='24:10:00') then raise exception 'Orari non conservati'; end if;
end $$;
create temp table ids as select
  (select stop_id from public.stops where name_key='piazza duomo') duomo,
  (select stop_id from public.stops where name_key='universita') univ;
grant select on ids to authenticated;
set local role authenticated;
set local request.jwt.claim.sub = '22222222-2222-2222-2222-222222222222';
select public.jivaio_rename_stop(duomo,'Piazza del Duomo') from ids;
do $$
begin
  if (select revision from public.app_lines where id='fixture-AR')<>2
    or not exists(select from public.app_lines where id='fixture-AR' and payload::text like '%Piazza del Duomo%') then
    raise exception 'Rinomina non propagata';
  end if;
end $$;
select public.jivaio_merge_stops(duomo,univ) from ids;
select public.jivaio_import_backup('[{"payload":{"id":"import","isVisible":true}}]','[]');
select public.jivaio_import_backup('[{"payload":{"id":"import","name":"Import","isVisible":true},"expectedRevision":1}]','[]');
update public.app_lines set payload=jsonb_set(jsonb_set(payload,'{directions,0,trips}','[]'),'{directions,0,departures}','[]')
where id='fixture-AR';
delete from public.app_lines where id='fixture-NB';
set local role anon;
do $$
begin
  if not exists(select from public.stops)
    or not exists(select from public.routes)
    or not exists(select from public.trips)
    or not exists(select from public.stop_times)
    or exists(select from public.routes where route_id='fixture-legacy')
    or exists(select from public.trips where route_id='fixture-legacy')
    or exists(select from public.stop_times where trip_id like 'fixture-legacy:%') then
    raise exception 'Lettura pubblica errata';
  end if;
end $$;
reset role;
do $$
begin
  if exists(select from private.jivaio_normalization_diff()) then raise exception 'Proiezione non aggiornata'; end if;
  if exists(select from public.trips where route_id='fixture-AR' and direction_key='1')
    or exists(select from public.stop_times where trip_id like 'fixture-AR:1:%')
    or exists(select from public.routes where route_id='fixture-NB')
    or not exists(select from public.stops where name_key='terminalbus')
    or exists(select from public.stops where stop_id=(select univ from ids))
    or (select revision from public.app_lines where id='import')<>2 then
    raise exception 'Update, eliminazione o import non sincronizzati';
  end if;
end $$;
rollback;
