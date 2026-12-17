-- Dopo 202612100002_harden_normalized_lines.sql. Conserva metadati GTFS e
-- calendari datati nei nuovi gruppi. Le linee esistenti non vengono riscritte.
begin;
alter table public.route_directions add column gtfs_calendar jsonb;
alter table public.direction_stops add column gtfs jsonb;
alter table public.stop_times add column gtfs jsonb;

create or replace function private.jivaio_resolve_stops(items jsonb, feed uuid) returns jsonb
language plpgsql set search_path = '' as $$
declare s jsonb; result jsonb := '[]'; k text; name text; sid text; old_id text; source_id text; metadata jsonb;
begin
  for s in select value from jsonb_array_elements(private.jivaio_array(items)) where jsonb_typeof(value)='object' loop
    name := coalesce(s->>'name','');
    k := private.jivaio_stop_key(name);
    if k = '' then
      raise exception 'Il nome della fermata è obbligatorio.' using errcode='J0002';
    end if;
    old_id := nullif(s->>'stopId','');
    metadata := case when jsonb_typeof(s->'gtfs')='object' then s->'gtfs' end;
    source_id := nullif(metadata->>'stopId','');
    sid := null;
    if source_id is not null then
      if source_id !~ '^ama:[0-9]+$' then
        raise exception 'Identificativo GTFS non valido';
      end if;
      -- A manual rename/merge may already have selected a registered stop.
      select stop_id into sid from public.stops
      where feed_id=feed and stop_id=old_id;
      if sid is null then
        select stop_id into sid from public.stop_aliases
        where feed_id=feed and alias_key='id:'||source_id;
      end if;
      if sid is null then
        -- Register physical GTFS stops separately from name-based legacy stops.
        insert into public.stops(feed_id,stop_id,name,name_key,latitude,longitude)
        values(feed,source_id,name,'gtfs:'||source_id,
          (metadata->>'latitude')::double precision,(metadata->>'longitude')::double precision)
        on conflict (feed_id,stop_id) do nothing;
        sid := source_id;
      end if;
      if source_id <> sid then
        insert into public.stop_aliases values(feed,'id:'||source_id,sid)
        on conflict (feed_id,alias_key) do nothing;
      end if;
    else
      -- Explicit selections from the register also work without GTFS metadata.
      select stop_id into sid from public.stops
      where feed_id=feed and stop_id=old_id
        and (private.jivaio_stop_key(stops.name)=k
          or exists(select from public.stop_aliases a
            where a.feed_id=feed and a.stop_id=stops.stop_id and a.alias_key='name:'||k));
      if sid is null then
        select stop_id into sid from public.stops where feed_id=feed and name_key=k;
      end if;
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
    end if;
    result := result || jsonb_build_array(jsonb_build_object(
      'stopId',sid,'name',name,'time',coalesce(s->>'time',''),
      'isEstimated',coalesce((s->>'isEstimated')::boolean,false)) ||
      case when metadata is null then '{}'::jsonb else jsonb_build_object('gtfs',metadata) end);
  end loop;
  return result;
end $$;

create or replace function private.jivaio_normalize_line() returns trigger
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
      'departures',legacy_departures,'stops',ds,'trips',ts) ||
      case when jsonb_typeof(d->'gtfsCalendar')='object'
           then jsonb_build_object('gtfsCalendar',d->'gtfsCalendar') else '{}'::jsonb end);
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

create or replace function private.jivaio_project_line() returns trigger
language plpgsql security definer set search_path = '' as $$
declare feed uuid; p jsonb; d jsonb; t jsonb; dk text; tk text; di integer; ti integer; calendar jsonb;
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
      d->>'originName',d->>'destinationName',d->>'dataWarning',d->'departures',d->>'id',d->'gtfsCalendar');
    calendar := d->'gtfsCalendar';
    if calendar is not null then
      insert into public.service_calendars values(
        feed,d->>'serviceId',calendar->'weekdays' @> '[1]',calendar->'weekdays' @> '[2]',
        calendar->'weekdays' @> '[3]',calendar->'weekdays' @> '[4]',calendar->'weekdays' @> '[5]',
        calendar->'weekdays' @> '[6]',calendar->'weekdays' @> '[7]',
        (calendar->>'startDate')::date,(calendar->>'endDate')::date)
      on conflict (feed_id,service_id) do nothing;
      insert into public.calendar_dates
      select feed,d->>'serviceId',key::date,case when value::boolean then 1 else 2 end
      from jsonb_each_text(calendar->'exceptions')
      on conflict (feed_id,service_id,service_date) do nothing;
    end if;
    insert into public.direction_stops
    select feed,new.id,dk,o::int,s->>'stopId',private.jivaio_gtfs_time(s->>'time'),
      (s->>'isEstimated')::boolean,s->>'time'='--:--',s->>'name',s->>'time',s->'gtfs'
    from jsonb_array_elements(d->'stops') with ordinality x(s,o);
    for t,ti in select value,ordinality::int from jsonb_array_elements(d->'trips') with ordinality loop
      tk := new.id||':'||dk||':'||(t->>'id');
      if exists(select from public.trips where feed_id=feed and trip_id=tk) then
        tk := tk||':'||ti;
      end if;
      insert into public.trips(feed_id,trip_id,route_id,service_id,headsign,direction_id,
        direction_key,sort_order,departure_time,note,display_id)
      values(feed,tk,new.id,d->>'serviceId',t->>'headsign',
        case when d->>'id' ~ '^[01]($|-)' then left(d->>'id',1)::smallint end,dk,ti,t->>'departureTime',t->>'note',t->>'id');
      insert into public.stop_times(feed_id,trip_id,stop_sequence,stop_id,arrival_time,departure_time,
        is_estimated,time_missing,display_name,display_time,gtfs)
      select feed,tk,o::int,s->>'stopId',case when s ? 'gtfs' then private.jivaio_gtfs_time(s->'gtfs'->>'arrivalTime')
           else private.jivaio_gtfs_time(s->>'time') end,
      case when s ? 'gtfs' then private.jivaio_gtfs_time(s->'gtfs'->>'departureTime')
           else private.jivaio_gtfs_time(s->>'time') end,
        (s->>'isEstimated')::boolean,s->>'time'='--:--',s->>'name',s->>'time',s->'gtfs'
      from jsonb_array_elements(t->'stops') with ordinality x(s,o);
    end loop;
  end loop;
  return new;
end $$;

create or replace function private.jivaio_compose_line(p_line_id text) returns jsonb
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
          'time',s.display_time,'isEstimated',s.is_estimated) ||
          case when s.gtfs is null then '{}'::jsonb else jsonb_build_object('gtfs',s.gtfs) end order by s.seq)
        from public.direction_stops s
        where (s.feed_id,s.route_id,s.direction_key)=(d.feed_id,d.route_id,d.direction_key)
      ),'[]'),
      'trips',coalesce((
        select jsonb_agg(jsonb_build_object('id',t.display_id,'departureTime',t.departure_time,
          'headsign',t.headsign,'note',t.note,'stops',coalesce((
            select jsonb_agg(jsonb_build_object('stopId',s.stop_id,'name',s.display_name,
              'time',s.display_time,'isEstimated',s.is_estimated) ||
          case when s.gtfs is null then '{}'::jsonb else jsonb_build_object('gtfs',s.gtfs) end order by s.stop_sequence)
            from public.stop_times s where (s.feed_id,s.trip_id)=(t.feed_id,t.trip_id)
          ),'[]')) order by t.sort_order)
        from public.trips t where (t.feed_id,t.route_id,t.direction_key)=(d.feed_id,d.route_id,d.direction_key)
      ),'[]')
    ) || case when d.gtfs_calendar is null then '{}'::jsonb
              else jsonb_build_object('gtfsCalendar',d.gtfs_calendar) end order by d.sort_order)
    from public.route_directions d where (d.feed_id,d.route_id)=(r.feed_id,r.route_id)
  ),'[]'))
from public.routes r join public.active_feed a using(feed_id)
where r.legacy_line_id=p_line_id
$$;

create or replace function public.jivaio_stop_registry()
returns table(stop_id text,name text,name_key text)
language plpgsql stable security definer set search_path = '' as $$
begin
  if not private.is_jivaio_admin() then raise exception 'Non autorizzato' using errcode='42501'; end if;
  return query
    select s.stop_id,s.name,s.name_key from public.stops s join public.active_feed a using(feed_id)
    union
    select s.stop_id,s.name,private.jivaio_stop_key(s.name)
    from public.stops s join public.active_feed a using(feed_id)
    where s.name_key like 'gtfs:%'
      and not exists(select from public.stops other where other.feed_id=s.feed_id
        and other.stop_id<>s.stop_id and private.jivaio_stop_key(other.name)=private.jivaio_stop_key(s.name))
      and not exists(select from public.stop_aliases al where al.feed_id=s.feed_id
        and al.alias_key='name:'||private.jivaio_stop_key(s.name))
    union
    select s.stop_id,s.name,substr(al.alias_key,6) from public.stops s join public.active_feed a using(feed_id)
    join public.stop_aliases al on (al.feed_id,al.stop_id)=(s.feed_id,s.stop_id)
    where al.alias_key like 'name:%';
end $$;
create or replace function public.jivaio_rename_stop(p_stop_id text,p_new_name text) returns void
language plpgsql security definer set search_path = '' as $$
declare feed uuid; old_key text; new_key text := private.jivaio_stop_key(p_new_name);
begin
  if not private.is_jivaio_admin() then raise exception 'Non autorizzato' using errcode='42501'; end if;
  lock table public.app_lines in share row exclusive mode;
  select feed_id into strict feed from public.active_feed;
  select name_key into strict old_key from public.stops where feed_id=feed and stop_id=p_stop_id;
  if coalesce(new_key,'')='' then raise exception 'Il nome della fermata è obbligatorio.' using errcode='J0002'; end if;
  if exists(select from public.stops where feed_id=feed and private.jivaio_stop_key(name)=new_key and stop_id<>p_stop_id)
    or exists(select from public.stop_aliases where feed_id=feed and alias_key='name:'||new_key and stop_id<>p_stop_id) then
    raise exception 'Nome fermata già in uso.' using errcode='J0001';
  end if;
  update public.stops set name=btrim(p_new_name),
    name_key=case when old_key like 'gtfs:%' then old_key else new_key end where feed_id=feed and stop_id=p_stop_id;
  if old_key not like 'gtfs:%' then
    insert into public.stop_aliases values(feed,'name:'||old_key,p_stop_id) on conflict do nothing;
  end if;
  perform private.jivaio_rewrite_stop(p_stop_id,p_stop_id,btrim(p_new_name));
end $$;
commit;
