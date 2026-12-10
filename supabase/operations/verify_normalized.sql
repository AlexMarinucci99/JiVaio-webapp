select
  (select count(*) from public.routes join public.active_feed using(feed_id)) as linee,
  (select count(*) from public.stops join public.active_feed using(feed_id)) as fermate,
  (select count(*) from public.trips join public.active_feed using(feed_id)) as corse,
  (select count(*) from public.stop_times join public.active_feed using(feed_id)) as orari;
-- Attese zero righe.
select * from private.jivaio_normalization_diff();

-- Confronto con il backup prima della migrazione. Le modifiche successive
-- alla migrazione appaiono qui anche quando la sincronizzazione è corretta.
select * from private.jivaio_normalization_backup_diff();
