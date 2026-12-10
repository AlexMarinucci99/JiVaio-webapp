begin;
insert into auth.users values ('33333333-3333-3333-3333-333333333333');
insert into public.admin_users(user_id) values ('33333333-3333-3333-3333-333333333333');
set local role authenticated;
set local request.jwt.claim.sub = '33333333-3333-3333-3333-333333333333';
insert into public.app_lines(id,payload,is_visible) values ('validation',
  '{"id":"validation","isVisible":true,"directions":[{"stops":[{"name":"Prima","isEstimated":null},{"name":"Seconda"}]}]}',true);
do $$
declare sid text;
begin
  if (select payload#>'{directions,0,stops,0,isEstimated}' from public.app_lines where id='validation')
     is distinct from 'false'::jsonb then raise exception 'isEstimated null non normalizzato'; end if;
  select stop_id into strict sid from public.stops where name_key='prima';
  begin
    perform public.jivaio_rename_stop(sid,' seconda ');
    raise exception 'Rinomina duplicata accettata';
  exception when sqlstate 'J0001' then null;
  end;
  begin
    update public.app_lines set payload=jsonb_set(payload,'{directions,0,stops,0,name}','"  "')
    where id='validation';
    raise exception 'Nome vuoto accettato';
  exception when sqlstate 'J0002' then null;
  end;
end $$;
reset role;
insert into public.app_lines_backup_20261210 select * from public.app_lines where id='validation';
select * from private.jivaio_normalization_backup_diff();
do $$
begin
  if exists(select from private.jivaio_normalization_backup_diff()) then raise exception 'Backup uguale segnalato'; end if;
  update public.app_lines set payload=jsonb_set(payload,'{name}','"Modificato"') where id='validation';
  if exists(select from private.jivaio_normalization_diff()) then raise exception 'Proiezione non sincronizzata'; end if;
  if not exists(select from private.jivaio_normalization_backup_diff() where line_id='validation' and path='$.name')
  then raise exception 'Modifica rispetto al backup non rilevata'; end if;
end $$;
rollback;
