# JiVaio Web

Web app per consultare linee, fermate e orari del trasporto pubblico dell’Aquila, con un gestionale per aggiornare dati e avvisi di servizio.

**[Apri JiVaio Web](https://alexmarinucci99.github.io/JiVaio-webapp/)**

## Funzionalità

- Ricerca delle linee, percorsi per direzione e prossime partenze.
- Avvisi di servizio e linee preferite, salvate nel browser.
- Gestionale riservato per modificare orari, linee e avvisi e gestire backup JSON.
- Acquisizione degli avvisi AMA come bozze da verificare prima della pubblicazione.

Gli orari disponibili sono un’anteprima storica incompleta e devono essere verificati. Posizione dei mezzi e ritardi automatici richiedono un feed in tempo reale dell’operatore.

## Orario del giorno

Ogni linea mostra una sola scheda **Andata** e una **Ritorno** (i circuiti A e B restano separati), senza menu del calendario: il sito sceglie da solo l’orario valido oggi a L’Aquila e lo stesso criterio vale per elenco, dettaglio, ricerca e fermate vicine sulla mappa.

1. Le tabelle curate nel gestionale (feriale, sabato, festivo) hanno la precedenza, come per le linee 1 e 14D.
2. Poi i calendari GTFS nelle loro date esatte.
3. Fuori dalle date del feed, gli orari importati diventano la base ordinaria: un calendario attivo nei giorni feriali vale dal lunedì al venerdì, quello del sabato il sabato. Non valgono nei festivi né nelle date coperte da un altro feed importato. Le date originali restano salvate nel database.

Quando oggi non c’è servizio nei dati (domeniche, festivi), la pagina lo dichiara, rimanda agli orari ufficiali AMA e mostra l’orario del prossimo giorno con servizio, indicandone la data. Le corse identiche (stessa partenza, fermate e orari) sono mostrate una volta sola; `tool/prepare_gtfs_import.py` le scarta già in importazione e le elenca in `report.json`.

## Lingue e avvisi

Il selettore della lingua conserva la scelta nel browser. Per tradurre un avviso nuovo o già pubblicato, aprilo nel gestionale, espandi **Traduzioni**, scegli la lingua e compila titolo, riepilogo e dettagli. Salva l’avviso. Se modifichi un campo italiano, le traduzioni precedenti restano nel gestionale ma non vengono mostrate ai lettori finché non le verifichi e modifichi per il nuovo testo. Un messaggio segnala quelle da aggiornare.

Il sito cerca prima la traduzione salvata nell’avviso, poi una corrispondenza esatta nel catalogo degli avvisi inclusi. Se entrambe mancano, per gli avvisi pubblicati richiede una traduzione automatica a MyMemory e la conserva nel browser. La traduzione è segnalata e il testo originale è consultabile nella pagina degli avvisi. Se il servizio non è disponibile o raggiunge il limite gratuito, resta visibile il testo originale. Le bozze non sono inviate al servizio e seguono lo stesso flusso di revisione.

## Ricerca per fermate e vie

La ricerca usa le fermate salvate nelle direzioni e nelle varianti delle corse, e un indice separato di località ricavate dagli itinerari pubblicati da [AMA](https://www.ama.laquila.it/linee-e-orari/elenco-linee-ama/). Per A, B e 1 include anche fermate del GTFS già nel progetto, solo quando il feed le associa alla stessa linea storica e il nome inizia con una via presente nell’itinerario AMA. Sono candidate da verificare: l’incrocio dei dati non conferma che la fermata sia ancora attiva o servita. La 14D include solo località documentate; la navetta notturna usa le fermate già presenti nelle corse.

I percorsi sono stati consultati il 30 novembre 2026 e possono cambiare. Per la 14D la pagina itinerari e l’[avviso AMA del 16 settembre 2026](https://www.ama.laquila.it/nuovo-anno-scolastico-aggiornamenti-al-servizio-di-trasporto-pubblico/) riportano indicazioni discordanti su Sassa Scalo: il supplemento non usa quel tratto; gli eventuali dati già inseriti nel gestionale rimangono da verificare. I risultati distinguono le vie dalle fermate, indicano la fonte e non aggiungono orari o fermate alle corse. Le partenze nelle schede sono quelle della linea, non gli orari alla fermata cercata.

L’indice è una fotografia statica, non un feed in tempo reale. Per aggiornarlo, confrontare le fonti ufficiali, modificare le associazioni in `tool/build_search_index.py`, eseguire `python3 tool/build_search_index.py` e verificare il file `assets/search/ama_search_index.json`. I nomi e gli identificativi delle linee devono corrispondere ai dati pubblicati; non associare automaticamente fermate solo perché sono geograficamente vicine.

## Tecnologie

Flutter Web · Supabase Auth · PostgreSQL · Row Level Security

## Avvio locale

```sh
flutter pub get
flutter run -d web-server --web-port=8765 --web-hostname=127.0.0.1
```

Apri `http://127.0.0.1:8765/`; il gestionale è disponibile su `/#/admin` per gli utenti autorizzati. Per i dettagli sullo sviluppo dell’interfaccia consulta la [guida a VS Code](docs/guida-ui-vscode.md).

## Pubblicazione

Per GitHub Pages, compila con `flutter build web --release --base-href /JiVaio-webapp/` e pubblica il contenuto di `build/web` sul ramo `gh-pages`.

## Sicurezza e privacy

Consulta [SECURITY.md](SECURITY.md) per le segnalazioni di sicurezza e [PRIVACY.md](PRIVACY.md) per la bozza dell’informativa. Le chiavi segrete e service-role non devono essere inserite nel client o nel repository.

## Percorsi sulla mappa

La mappa della linea disegna il percorso stradale della corsa scelta, con un tratto sottile a matita e due spille: blu alla partenza, rossa all'arrivo. I tracciati vengono dal file `shapes.txt` del GTFS AMA, semplificati in `assets/gtfs/shapes.json`:

```
python3 -I tool/build_route_shapes.py GTFS.zip assets/gtfs/shapes.json
```

Se nessun tracciato tocca le fermate della corsa, la mappa le unisce in linea retta.

