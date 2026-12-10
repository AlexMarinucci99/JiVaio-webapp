begin;
insert into auth.users values ('11111111-1111-1111-1111-111111111111');
insert into public.admin_users(user_id) values ('11111111-1111-1111-1111-111111111111');
set local role authenticated;
set local request.jwt.claim.sub = '11111111-1111-1111-1111-111111111111';
insert into public.app_lines (id,payload,is_visible) values
  ('visible','{"id":"visible","isVisible":true}',true),
  ('hidden','{"id":"hidden","isVisible":false}',false);
update public.app_lines set payload = payload || '{"name":"Linea"}' where id = 'visible';
do $$
begin
  if (select revision from public.app_lines where id = 'visible') is distinct from 2::bigint then
    raise exception 'La revisione non è aumentata';
  end if;
end
$$;
set local role anon;
do $$
begin
  if (select array_agg(id order by id) from public.app_lines) is distinct from array['visible'] then
    raise exception 'Visibilità pubblica inattesa';
  end if;
end
$$;
rollback;
