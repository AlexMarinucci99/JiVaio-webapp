-- Dopo 202612100001_normalized_lines.sql. Aggiorna i controlli senza riscrivere le linee.
begin;
create or replace function private.jivaio_resolve_stops(items jsonb, feed uuid) returns jsonb
language plpgsql set search_path = '' as $$
declare s jsonb; result jsonb := '[]'; k text; name text; sid text; old_id text;
begin
  for s in select value from jsonb_array_elements(private.jivaio_array(items)) where jsonb_typeof(value)='object' loop
    name := coalesce(s->>'name','');
    k := private.jivaio_stop_key(name);
    if k = '' then
      raise exception 'Il nome della fermata è obbligatorio.' using errcode='J0002';
    end if;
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
      'isEstimated',coalesce((s->>'isEstimated')::boolean,false)));
  end loop;
  return result;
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
  if exists(select from public.stops where feed_id=feed and name_key=new_key and stop_id<>p_stop_id)
    or exists(select from public.stop_aliases where feed_id=feed and alias_key='name:'||new_key and stop_id<>p_stop_id) then
    raise exception 'Nome fermata già in uso.' using errcode='J0001';
  end if;
  update public.stops set name=btrim(p_new_name),name_key=new_key where feed_id=feed and stop_id=p_stop_id;
  insert into public.stop_aliases values(feed,'name:'||old_key,p_stop_id) on conflict do nothing;
  perform private.jivaio_rewrite_stop(p_stop_id,p_stop_id,btrim(p_new_name));
end $$;

-- Confronto indipendente con la fotografia prima del backfill. Esclude solo
-- gli ID delle fermate e il conteggio ricalcolato. Eventuali modifiche
-- editoriali successive sono riportate come differenze rispetto alla fotografia.
create function private.jivaio_without_stop_ids(payload jsonb) returns jsonb
language sql immutable set search_path = '' as $$
  select case jsonb_typeof(payload)
    when 'array' then (
      select coalesce(jsonb_agg(private.jivaio_without_stop_ids(value) order by ordinality),'[]')
      from jsonb_array_elements(payload) with ordinality
    )
    when 'object' then (
      select coalesce(jsonb_object_agg(key,private.jivaio_without_stop_ids(value)),'{}')
      from jsonb_each(payload - 'stopId')
    )
    else payload
  end
$$;

create function private.jivaio_normalization_backup_diff()
returns table(line_id text,path text,valore_backup jsonb,valore_ricomposto jsonb)
language sql stable set search_path = '' as $$
  with docs as materialized (
    select coalesce(b.id,r.legacy_line_id) id,
      private.jivaio_without_stop_ids(b.payload - 'stopCount') original,
      private.jivaio_without_stop_ids(private.jivaio_compose_line(r.legacy_line_id) - 'stopCount') projected
    from public.app_lines_backup_20261210 b full join (
      select legacy_line_id from public.routes join public.active_feed using(feed_id)
      where legacy_line_id is not null
    ) r on r.legacy_line_id=b.id
  )
  select id, case when key is null then '$' else '$.'||key end,
    case when key is null then original else original->key end,
    case when key is null then projected else projected->key end
  from docs cross join lateral (
    select k key from jsonb_object_keys(original) k
    union select k from jsonb_object_keys(projected) k
    union select null where original is null or projected is null
  ) keys
  where case when key is null then original is distinct from projected
    else original->key is distinct from projected->key end
$$;
revoke execute on function private.jivaio_without_stop_ids(jsonb),
  private.jivaio_normalization_backup_diff() from public,anon,authenticated;
commit;
