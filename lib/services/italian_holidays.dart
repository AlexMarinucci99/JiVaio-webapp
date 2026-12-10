class ItalianHoliday {
  const ItalianHoliday(this.name, {this.isLocal = false});

  final String name;
  final bool isLocal;
}

// Verificare con AMA il servizio previsto per il patrono dell'Aquila.
const bool includeLocalPatron = true;

// Solo date fisse. Pasqua e Pasquetta sono escluse intenzionalmente.
ItalianHoliday? italianHolidayOn(DateTime civilDate) =>
    switch ((civilDate.month, civilDate.day)) {
      (1, 1) => const ItalianHoliday('Capodanno'),
      (1, 6) => const ItalianHoliday('Epifania'),
      (4, 25) => const ItalianHoliday('Festa della Liberazione'),
      (5, 1) => const ItalianHoliday('Festa dei Lavoratori'),
      (6, 2) => const ItalianHoliday('Festa della Repubblica'),
      (6, 10) when includeLocalPatron => const ItalianHoliday(
        "San Massimo, patrono dell'Aquila",
        isLocal: true,
      ),
      (8, 15) => const ItalianHoliday('Ferragosto'),
      (10, 4) when civilDate.year >= 2026 => const ItalianHoliday(
        "San Francesco d'Assisi",
      ),
      (11, 1) => const ItalianHoliday('Ognissanti'),
      (12, 8) => const ItalianHoliday('Immacolata Concezione'),
      (12, 25) => const ItalianHoliday('Natale'),
      (12, 26) => const ItalianHoliday('Santo Stefano'),
      _ => null,
    };
