-- Dopo 202611200001_ama_alert_sync.sql. Il backfill e i controlli sono atomici.
begin;
lock table public.app_lines in share row exclusive mode;
create table if not exists public.app_lines_backup_20261210 as table public.app_lines;
alter table public.app_lines_backup_20261210 enable row level security;
revoke all on public.app_lines_backup_20261210 from public, anon, authenticated;

do $$
begin
  if exists (select from public.feed_versions where status = 'active' and label <> 'JiVaio gestionale')
    or exists (select from public.active_feed a join public.feed_versions f on f.id=a.feed_id where f.label <> 'JiVaio gestionale') then
    raise exception 'Un feed diverso da JiVaio gestionale è già attivo';
  end if;
  insert into public.feed_versions(label,status)
  select 'JiVaio gestionale','active' where not exists (select from public.feed_versions where status='active');
  insert into public.active_feed(singleton,feed_id)
  select true,id from public.feed_versions where status='active' on conflict do nothing;
end $$;

create function private.jivaio_stop_key(text) returns text
language sql immutable strict set search_path = '' as $$
  select btrim(regexp_replace(
    translate(lower(translate($1,'ÀÁÂÄÈÉÊËÌÍÎÏÒÓÔÖÙÚÛÜÇÑ','aaaaeeeeiiiioooouuuucn')),
      'àáâäèéêëìíîïòóôöùúûüçñ''’.', 'aaaaeeeeiiiioooouuuucn'),
    '[[:space:]]+', ' ', 'g'));
$$;
alter table public.stops add column name_key text;
update public.stops set name_key=private.jivaio_stop_key(name);
alter table public.stops alter column name_key set not null;
create unique index jivaio_stop_name on public.stops(feed_id,name_key);
create table public.stop_aliases (
  feed_id uuid not null, alias_key text not null, stop_id text not null,
  primary key(feed_id,alias_key),
  foreign key(feed_id,stop_id) references public.stops(feed_id,stop_id) on delete cascade
);
alter table public.stop_aliases enable row level security;
revoke all on public.stop_aliases from public, anon, authenticated;
alter table public.routes
  add column legacy_line_id text unique, add column is_circular boolean,
  add column is_visible boolean, add column is_manual boolean,
  add column data_warning text, add column updated_at text;
create table public.route_directions (
  feed_id uuid not null, route_id text not null, direction_key text not null,
  sort_order integer not null, service_id text not null, service_label text not null,
  origin_name text not null, destination_name text not null, data_warning text,
  departure_times jsonb not null, display_id text not null,
  primary key(feed_id,route_id,direction_key),
  foreign key(feed_id,route_id) references public.routes(feed_id,route_id) on delete cascade
);
alter table public.route_directions enable row level security;
alter table public.trips add column direction_key text, add column sort_order integer,
  add column departure_time text, add column note text, add column display_id text;
alter table public.stop_times add column is_estimated boolean not null default false,
  add column time_missing boolean not null default false, add column display_name text,
  add column display_time text;
create table public.direction_stops (
  feed_id uuid not null, route_id text not null, direction_key text not null,
  seq integer not null, stop_id text not null, time text, is_estimated boolean not null,
  time_missing boolean not null, display_name text not null, display_time text not null,
  primary key(feed_id,route_id,direction_key,seq),
  foreign key(feed_id,route_id,direction_key)
    references public.route_directions(feed_id,route_id,direction_key) on delete cascade,
  foreign key(feed_id,stop_id) references public.stops(feed_id,stop_id)
);
alter table public.direction_stops enable row level security;
insert into public.service_calendars
  (feed_id,service_id,monday,tuesday,wednesday,thursday,friday,saturday,sunday,start_date,end_date)
select a.feed_id, v.id,v.mo,v.tu,v.we,v.th,v.fr,v.sa,v.su,date '2026-01-01',date '2099-12-31'
from public.active_feed a cross join (values
  ('1',true,true,true,true,true,false,false),
  ('2',false,false,false,false,false,true,false),
  ('FESTIVO',false,false,false,false,false,false,true),
  ('NIGHT_THSAT',false,false,false,true,false,true,false)
) v(id,mo,tu,we,th,fr,sa,su);

create function private.jivaio_array(value jsonb) returns jsonb
language sql immutable set search_path = '' as $$
  select case when jsonb_typeof(value)='array' then value else '[]'::jsonb end
$$;

-- La fusione per nome è intenzionale: il gestionale identifica le fermate per nome.
create function private.jivaio_resolve_stops(items jsonb, feed uuid) returns jsonb
language plpgsql set search_path = '' as $$
declare s jsonb; result jsonb := '[]'; k text; name text; sid text; old_id text;
begin
  for s in select value from jsonb_array_elements(private.jivaio_array(items)) where jsonb_typeof(value)='object' loop
    name := coalesce(s->>'name','');
    k := private.jivaio_stop_key(name);
    old_id := nullif(s->>'stopId','');
    select stop_id into sid from public.stops where feed_id=feed and name_key=k;
    if sid is null then
      select stop_id into sid from public.stop_aliases where feed_id=feed and alias_key='name:'||k;
    end if;
    if sid is null then
      insert into public.stops(feed_id,stop_id,name,name_key)
      values(feed,'s-'||left(replace(gen_random_uuid()::text,'-',''),10),name,k)
      on conflict (feed_id,name_key) do update set name_key=excluded.name_key
      returning stop_id into sid;
    end if;
    if old_id is not null and old_id <> sid then
      insert into public.stop_aliases values(feed,'id:'||old_id,sid) on conflict do nothing;
    end if;
    result := result || jsonb_build_array(jsonb_build_object(
      'stopId',sid,'name',name,'time',coalesce(s->>'time',''),
      'isEstimated',coalesce(s->'isEstimated','false'::jsonb)));
  end loop;
  return result;
end $$;

create function private.jivaio_normalize_line() returns trigger
language plpgsql security definer set search_path = '' as $$
declare feed uuid; d jsonb; t jsonb; dirs jsonb := '[]'; ts jsonb;
  ds jsonb; ss jsonb; legacy_departures jsonb; p jsonb := new.payload; total int;
begin
  if not (session_user = 'postgres' and current_setting('role') in ('none','postgres'))
     and not private.is_jivaio_admin() then
    raise exception 'Non autorizzato' using errcode='42501';
  end if;
  select feed_id into strict feed from public.active_feed;
  for d in select value from jsonb_array_elements(private.jivaio_array(p->'directions')) where jsonb_typeof(value)='object' loop
    ds := private.jivaio_resolve_stops(d->'stops',feed);
    ts := '[]';
    legacy_departures := private.jivaio_array(d->'departures');
    for t in select value from jsonb_array_elements(private.jivaio_array(d->'trips')) where jsonb_typeof(value)='object' loop
      ss := private.jivaio_resolve_stops(t->'stops',feed);
      ts := ts || jsonb_build_array(jsonb_build_object('id',coalesce(t->>'id',''),
        'departureTime',coalesce(t->>'departureTime',''),'headsign',coalesce(t->>'headsign',''),
        'note',coalesce(t->>'note',''),'stops',ss));
    end loop;
    if ts='[]' then
      select coalesce(jsonb_agg(jsonb_build_object('id',coalesce(d->>'id','legacy')||'-'||(ordinality-1),
        'departureTime',value,'headsign','','note','','stops',case when ordinality=1 then ds else '[]'::jsonb end)
        order by ordinality),'[]')
      into ts from jsonb_array_elements_text(legacy_departures) with ordinality;
    end if;
    dirs := dirs || jsonb_build_array(jsonb_build_object(
      'id',coalesce(d->>'id','0'),'originName',coalesce(d->>'originName',''),
      'destinationName',coalesce(d->>'destinationName',''),'serviceId',coalesce(d->>'serviceId',''),
      'serviceLabel',coalesce(d->>'serviceLabel',''),'dataWarning',d->'dataWarning',
      'departures',legacy_departures,'stops',ds,'trips',ts));
  end loop;
  select count(distinct s->>'stopId') into total
  from jsonb_array_elements(dirs) a(d)
  cross join lateral (
    select value from jsonb_array_elements(a.d->'stops')
    union all
    select s.value from jsonb_array_elements(a.d->'trips') t cross join lateral jsonb_array_elements(t.value->'stops') s
  ) stops(s);
  new.payload := jsonb_build_object('id',new.id,'code',coalesce(p->>'code',''),
    'name',coalesce(p->>'name',''),'isManual',coalesce(p->'isManual','false'),
    'isCircular',coalesce(p->'isCircular','false'),'isVisible',new.is_visible,
    'dataWarning',p->'dataWarning','updatedAt',p->'updatedAt','stopCount',total,'directions',dirs);
  return new;
end $$;

create function private.jivaio_gtfs_time(value text) returns text
language sql immutable set search_path = '' as $$
  select case when value ~ '^[0-9]{1,3}:[0-5][0-9]:[0-5][0-9]$' then value
              when value ~ '^[0-9]{1,3}:[0-5][0-9]$' then value||':00' end
$$;
create function private.jivaio_project_line() returns trigger
language plpgsql security definer set search_path = '' as $$
declare feed uuid; p jsonb; d jsonb; t jsonb; dk text; tk text; di integer; ti integer;
begin
  if not (session_user = 'postgres' and current_setting('role') in ('none','postgres'))
     and not private.is_jivaio_admin() then
    raise exception 'Non autorizzato' using errcode='42501';
  end if;
  select feed_id into strict feed from public.active_feed;
  if tg_op <> 'INSERT' then
    delete from public.routes where feed_id=feed and legacy_line_id=old.id;
  end if;
  if tg_op='DELETE' then return old; end if;
  p := new.payload;
  insert into public.routes(feed_id,route_id,short_name,long_name,legacy_line_id,is_circular,is_visible,is_manual,data_warning,updated_at)
  values(feed,new.id,p->>'code',p->>'name',new.id,(p->>'isCircular')::boolean,new.is_visible,
    (p->>'isManual')::boolean,p->>'dataWarning',p->>'updatedAt');
  for d,di in select value,ordinality::int from jsonb_array_elements(p->'directions') with ordinality loop
    dk := di::text;
    insert into public.route_directions values(feed,new.id,dk,di,d->>'serviceId',d->>'serviceLabel',
      d->>'originName',d->>'destinationName',d->>'dataWarning',d->'departures',d->>'id');
    insert into public.direction_stops
    select feed,new.id,dk,o::int,s->>'stopId',private.jivaio_gtfs_time(s->>'time'),
      (s->>'isEstimated')::boolean,s->>'time'='--:--',s->>'name',s->>'time'
    from jsonb_array_elements(d->'stops') with ordinality x(s,o);
    for t,ti in select value,ordinality::int from jsonb_array_elements(d->'trips') with ordinality loop
      tk := new.id||':'||dk||':'||(t->>'id');
      if exists(select from public.trips where feed_id=feed and trip_id=tk) then
        tk := tk||':'||ti;
      end if;
      insert into public.trips(feed_id,trip_id,route_id,service_id,headsign,direction_id,
        direction_key,sort_order,departure_time,note,display_id)
      values(feed,tk,new.id,d->>'serviceId',t->>'headsign',
        case when d->>'id' in ('0','1') then (d->>'id')::smallint end,dk,ti,t->>'departureTime',t->>'note',t->>'id');
      insert into public.stop_times(feed_id,trip_id,stop_sequence,stop_id,arrival_time,departure_time,
        is_estimated,time_missing,display_name,display_time)
      select feed,tk,o::int,s->>'stopId',private.jivaio_gtfs_time(s->>'time'),private.jivaio_gtfs_time(s->>'time'),
        (s->>'isEstimated')::boolean,s->>'time'='--:--',s->>'name',s->>'time'
      from jsonb_array_elements(t->'stops') with ordinality x(s,o);
    end loop;
  end loop;
  return new;
end $$;
create trigger app_lines_stable_stops before insert or update on public.app_lines
for each row execute function private.jivaio_normalize_line();
create trigger app_lines_project after insert or update or delete on public.app_lines
for each row execute function private.jivaio_project_line();

create function private.jivaio_compose_line(p_line_id text) returns jsonb
language sql stable set search_path = '' as $$
select jsonb_build_object('id',r.legacy_line_id,'code',r.short_name,'name',r.long_name,
  'isCircular',r.is_circular,'isVisible',r.is_visible,'isManual',r.is_manual,
  'dataWarning',r.data_warning,'updatedAt',r.updated_at,
  'stopCount',(
    select count(*) from (
      select s.stop_id from public.direction_stops s where (s.feed_id,s.route_id)=(r.feed_id,r.route_id)
      union
      select s.stop_id from public.trips t join public.stop_times s using(feed_id,trip_id)
      where (t.feed_id,t.route_id)=(r.feed_id,r.route_id)
    ) distinct_stops
  ),
  'directions',coalesce((
    select jsonb_agg(jsonb_build_object('id',d.display_id,'originName',d.origin_name,
      'destinationName',d.destination_name,'serviceId',d.service_id,'serviceLabel',d.service_label,
      'dataWarning',d.data_warning,'departures',d.departure_times,
      'stops',coalesce((
        select jsonb_agg(jsonb_build_object('stopId',s.stop_id,'name',s.display_name,
          'time',s.display_time,'isEstimated',s.is_estimated) order by s.seq)
        from public.direction_stops s
        where (s.feed_id,s.route_id,s.direction_key)=(d.feed_id,d.route_id,d.direction_key)
      ),'[]'),
      'trips',coalesce((
        select jsonb_agg(jsonb_build_object('id',t.display_id,'departureTime',t.departure_time,
          'headsign',t.headsign,'note',t.note,'stops',coalesce((
            select jsonb_agg(jsonb_build_object('stopId',s.stop_id,'name',s.display_name,
              'time',s.display_time,'isEstimated',s.is_estimated) order by s.stop_sequence)
            from public.stop_times s where (s.feed_id,s.trip_id)=(t.feed_id,t.trip_id)
          ),'[]')) order by t.sort_order)
        from public.trips t where (t.feed_id,t.route_id,t.direction_key)=(d.feed_id,d.route_id,d.direction_key)
      ),'[]')
    ) order by d.sort_order)
    from public.route_directions d where (d.feed_id,d.route_id)=(r.feed_id,r.route_id)
  ),'[]'))
from public.routes r join public.active_feed a using(feed_id)
where r.legacy_line_id=p_line_id
$$;

create function private.jivaio_normalization_diff()
returns table(line_id text,path text,valore_app_lines jsonb,valore_ricomposto jsonb)
language sql stable set search_path = '' as $$
with docs as materialized (
  select coalesce(l.id,r.legacy_line_id) id,l.payload,
    private.jivaio_compose_line(r.legacy_line_id) composed
  from public.app_lines l full join (
    select legacy_line_id from public.routes join public.active_feed using(feed_id)
    where legacy_line_id is not null
  ) r on r.legacy_line_id=l.id
)
select d.id,case when key is null then '$' else '$.'||key end,
  case when key is null then d.payload else d.payload->key end,
  case when key is null then d.composed else d.composed->key end
from docs d cross join lateral (
  select k key from jsonb_object_keys(d.payload) k
  union select k from jsonb_object_keys(d.composed) k
  union select null where d.payload is null or d.composed is null
) keys
where case when key is null then d.payload is distinct from d.composed
  else d.payload->key is distinct from d.composed->key end
$$;

create function private.jivaio_rewrite_stop_items(items jsonb, old_id text, new_id text, new_name text)
returns jsonb language sql immutable set search_path = '' as $$
select coalesce(jsonb_agg(case when value->>'stopId'=old_id then
  value||jsonb_build_object('stopId',new_id,'name',new_name) else value end order by ordinality),'[]')
from jsonb_array_elements(items) with ordinality
$$;
create function private.jivaio_rewrite_stop(old_id text,new_id text,new_name text)
returns void language sql set search_path = '' as $$
update public.app_lines l set payload=jsonb_set(l.payload,'{directions}',(
  select coalesce(jsonb_agg(d.value||jsonb_build_object(
    'stops',private.jivaio_rewrite_stop_items(d.value->'stops',old_id,new_id,new_name),
    'trips',(select coalesce(jsonb_agg(t.value||jsonb_build_object(
      'stops',private.jivaio_rewrite_stop_items(t.value->'stops',old_id,new_id,new_name)
    ) order by t.ordinality),'[]')
    from jsonb_array_elements(d.value->'trips') with ordinality t)
  ) order by d.ordinality),'[]')
  from jsonb_array_elements(l.payload->'directions') with ordinality d
))
where exists (
  select from public.active_feed a join public.routes r using(feed_id)
  where r.legacy_line_id=l.id and (
    exists(select from public.direction_stops s where (s.feed_id,s.route_id,s.stop_id)=(a.feed_id,r.route_id,old_id))
    or exists(select from public.trips t join public.stop_times s using(feed_id,trip_id)
      where (t.feed_id,t.route_id,s.stop_id)=(a.feed_id,r.route_id,old_id))
  )
)
$$;

create function public.jivaio_rename_stop(p_stop_id text,p_new_name text) returns void
language plpgsql security definer set search_path = '' as $$
declare feed uuid; old_key text; new_key text := private.jivaio_stop_key(p_new_name);
begin
  if not private.is_jivaio_admin() then raise exception 'Non autorizzato' using errcode='42501'; end if;
  lock table public.app_lines in share row exclusive mode;
  select feed_id into strict feed from public.active_feed;
  select name_key into strict old_key from public.stops where feed_id=feed and stop_id=p_stop_id;
  if coalesce(new_key,'')='' then raise exception 'Nome fermata vuoto'; end if;
  if exists(select from public.stops where feed_id=feed and name_key=new_key and stop_id<>p_stop_id)
    or exists(select from public.stop_aliases where feed_id=feed and alias_key='name:'||new_key and stop_id<>p_stop_id) then
    raise exception 'Nome fermata già in uso' using errcode='23505';
  end if;
  update public.stops set name=btrim(p_new_name),name_key=new_key where feed_id=feed and stop_id=p_stop_id;
  insert into public.stop_aliases values(feed,'name:'||old_key,p_stop_id) on conflict do nothing;
  perform private.jivaio_rewrite_stop(p_stop_id,p_stop_id,btrim(p_new_name));
end $$;

create function public.jivaio_merge_stops(p_keep text,p_drop text) returns void
language plpgsql security definer set search_path = '' as $$
declare feed uuid; keep_name text; drop_key text;
begin
  if not private.is_jivaio_admin() then raise exception 'Non autorizzato' using errcode='42501'; end if;
  if p_keep=p_drop then raise exception 'Scegli due fermate distinte'; end if;
  lock table public.app_lines in share row exclusive mode;
  select feed_id into strict feed from public.active_feed;
  select name into strict keep_name from public.stops where feed_id=feed and stop_id=p_keep;
  select name_key into strict drop_key from public.stops where feed_id=feed and stop_id=p_drop;
  perform private.jivaio_rewrite_stop(p_drop,p_keep,keep_name);
  update public.stop_aliases set stop_id=p_keep where feed_id=feed and stop_id=p_drop;
  insert into public.stop_aliases values(feed,'name:'||drop_key,p_keep),(feed,'id:'||p_drop,p_keep)
  on conflict (feed_id,alias_key) do update set stop_id=excluded.stop_id;
  delete from public.stops where feed_id=feed and stop_id=p_drop;
end $$;

revoke execute on function private.jivaio_array(jsonb),private.jivaio_stop_key(text),
  private.jivaio_resolve_stops(jsonb,uuid),private.jivaio_normalize_line(),private.jivaio_project_line(),
  private.jivaio_gtfs_time(text),private.jivaio_compose_line(text),private.jivaio_normalization_diff(),
  private.jivaio_rewrite_stop_items(jsonb,text,text,text),private.jivaio_rewrite_stop(text,text,text)
  from public,anon,authenticated;
revoke execute on function public.jivaio_rename_stop(text,text),public.jivaio_merge_stops(text,text)
  from public,anon;
grant execute on function public.jivaio_rename_stop(text,text),public.jivaio_merge_stops(text,text)
  to authenticated;

-- Le policy restrittive si sommano ai controlli sul feed attivo.
create policy jivaio_visible_trips on public.trips as restrictive for select to anon,authenticated
  using (exists(select from public.routes r where (r.feed_id,r.route_id)=(trips.feed_id,trips.route_id)));
create policy jivaio_visible_times on public.stop_times as restrictive for select to anon,authenticated
  using (exists(select from public.trips t where (t.feed_id,t.trip_id)=(stop_times.feed_id,stop_times.trip_id)));
-- La funzione admin non è eseguibile da anon; la sua policy non la invoca.
create policy jivaio_visible_routes on public.routes as restrictive for select to anon using (coalesce(is_visible,true));
create policy jivaio_visible_routes_authenticated on public.routes as restrictive for select to authenticated
  using (coalesce(is_visible,true) or (select private.is_jivaio_admin()));
-- Il registro del gestionale include anche le varianti di nome.
create function public.jivaio_stop_registry()
returns table(stop_id text,name text,name_key text)
language plpgsql stable security definer set search_path = '' as $$
begin
  if not private.is_jivaio_admin() then raise exception 'Non autorizzato' using errcode='42501'; end if;
  return query
    select s.stop_id,s.name,s.name_key from public.stops s join public.active_feed a using(feed_id)
    union
    select s.stop_id,s.name,substr(al.alias_key,6) from public.stops s join public.active_feed a using(feed_id)
    join public.stop_aliases al on (al.feed_id,al.stop_id)=(s.feed_id,s.stop_id)
    where al.alias_key like 'name:%';
end $$;
revoke execute on function public.jivaio_stop_registry() from public,anon;
grant execute on function public.jivaio_stop_registry() to authenticated;

update public.app_lines set payload=payload;
do $$
begin
  if exists(select from private.jivaio_normalization_diff()) then
    raise exception 'Il confronto con la proiezione normalizzata ha rilevato differenze';
  end if;
end $$;
commit;
