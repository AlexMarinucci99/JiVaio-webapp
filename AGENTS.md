# JiVaio Web

- Esegui `flutter analyze --no-fatal-infos`, `flutter test`, `node --test test/ama_sync/` e `deno test --allow-env supabase/functions/ama-sync/`.
- Usa `TText`, `tr()` o `trFormat()` per i testi visibili. Aggiorna i dizionari en, de, ar, ru e uk in `assets/i18n/`.
- Il gestionale legge e scrive i documenti in `public.app_lines`. Conserva i flussi e i formati di inserimento esistenti.
- Numera le migrazioni Supabase come `AAAAMMGGNNNN_nome.sql`. Non inserire mai una chiave service-role nel client.
