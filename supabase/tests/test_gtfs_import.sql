begin;
insert into public.app_lines (id,payload,is_visible) values ('gtfs-test',
'{"id":"gtfs-test","isVisible":false,"directions":[
  {"id":"1-gtfs","serviceId":"gtfs-fixture-1","gtfsCalendar":{
     "startDate":"2026-11-03","endDate":"2026-11-07","weekdays":[],
     "exceptions":{"2026-11-03":true,"2026-11-04":false}},
   "trips":[{"id":"gtfs-1","departureTime":"08:01","stops":[
     {"stopId":"ama:7001","name":"Terminalbus","time":"08:01","gtfs":{
        "stopId":"ama:7001","sequence":1,"arrivalTime":"08:00:00","departureTime":"08:01:00"}},
     {"stopId":"ama:7002","name":"Terminalbus","time":"08:10","gtfs":{
        "stopId":"ama:7002","sequence":2,"arrivalTime":"08:10:00","departureTime":"08:10:00"}},
     {"stopId":"ama:7001","name":"Terminalbus","time":"08:20","gtfs":{
        "stopId":"ama:7001","sequence":3,"arrivalTime":"08:20:00","departureTime":"08:20:00"}}
   ]}]}]}',false);
update public.app_lines set payload=payload where id='gtfs-test';
do $$
begin
  if exists(select from private.jivaio_normalization_diff()) then
    raise exception 'Metadati GTFS persi nella proiezione';
  end if;
  if (select count(*) from public.stops where name='Terminalbus') <> 2 then
    raise exception 'Fermate omonime non distinte';
  end if;
  if not exists (select from public.stop_times where stop_id='ama:7001'
                 and arrival_time='08:00:00' and departure_time='08:01:00')
    or (select count(*) from public.stop_times where stop_id='ama:7001') <> 2 then
    raise exception 'Arrivo, partenza o ripetizione persi';
  end if;
  if (select count(*) from public.calendar_dates where service_id='gtfs-fixture-1') <> 2
    or not exists(select from public.calendar_dates where service_id='gtfs-fixture-1'
                  and service_date='2026-11-04' and exception_type=2) then
    raise exception 'Eccezioni di calendario perse';
  end if;
end $$;
rollback;
