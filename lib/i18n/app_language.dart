import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/transit_models.dart';
import 'notice_translator.dart';

const languageNames = <String, String>{
  'it': 'Italiano',
  'en': 'English',
  'de': 'Deutsch',
  'ar': 'العربية',
  'uk': 'Українська',
  'ru': 'Русский',
};

class AppLanguage extends ChangeNotifier {
  AppLanguage._(
    this.code,
    this._translations,
    this._notices, {
    this._automatic = false,
    NoticeTranslator? translator,
  }) : _translator = translator ?? NoticeTranslator();

  @visibleForTesting
  AppLanguage.forTesting({bool automatic = false, NoticeTranslator? translator})
    : this._('it', {}, {}, automatic: automatic, translator: translator);
  final Map<String, Map<String, String>> _notices;
  String code;
  final Map<String, Map<String, String>> _translations;
  static const _preferenceKey = 'jivaio_language';
  final bool _automatic;
  final NoticeTranslator _translator;
  final _requested = <String>{};
  final _pending = <String>{};
  bool _disposed = false;

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  static Future<AppLanguage> load() async {
    String code = 'it';
    try {
      final preferences = await SharedPreferences.getInstance();
      final saved = preferences.getString(_preferenceKey);
      if (saved != null && languageNames.containsKey(saved)) code = saved;
    } catch (_) {
      // The interface still works if browser storage is unavailable.
    }
    final language = AppLanguage._('it', {}, {}, automatic: kIsWeb);
    if (await language._prepare(code)) language.code = code;
    return language;
  }

  static Future<void>? _arabicFonts;
  static Future<void> _loadArabicFonts() async {
    final loader = FontLoader('NotoSansArabic');
    for (final weight in ['Regular', 'Bold']) {
      loader.addFont(
        rootBundle.load('assets/fonts/NotoSansArabic-$weight.ttf'),
      );
    }
    try {
      await loader.load();
    } catch (_) {
      _arabicFonts = null;
      rethrow;
    }
  }

  int _selection = 0;
  bool _catalogLoaded = false;

  // Italian strings are built in. Other dictionaries are fetched once, when
  // requested. A failed transfer must not block opening or changing language.
  Future<bool> _prepare(String next) async {
    if (next == 'it' || _translations.containsKey(next)) return true;
    try {
      final (results, _) = await (
        Future.wait([
          rootBundle.loadString('assets/i18n/$next.json'),
          if (!_catalogLoaded)
            rootBundle.loadString('assets/i18n/notices.json'),
        ]),
        next == 'ar' && kIsWeb
            ? (_arabicFonts ??= _loadArabicFonts())
            : Future<void>.value(),
      ).wait;
      if (results.length == 2) {
        _notices.addAll(
          (jsonDecode(results.last) as Map<String, dynamic>).map(
            (key, value) =>
                MapEntry(key, Map<String, String>.from(value as Map)),
          ),
        );
        _catalogLoaded = true;
      }
      _translations[next] = Map<String, String>.from(
        jsonDecode(results.first) as Map,
      );
      return true;
    } catch (_) {
      return false;
    }
  }

  // Compile dynamic label patterns once; route lists may contain many items.
  static final _patterns = <(String, String)>[
    (
      r'^Linea (.+?) · circolare · (\d+) fermate$',
      'Linea {value} · circolare · {n} fermate',
    ),
    (r'^Linea (.+?) · (\d+) fermate$', 'Linea {value} · {n} fermate'),
    (
      r'^Indica il nome della fermata alla riga (\d+)$',
      'Indica il nome della fermata alla riga {n}',
    ),
    (
      r'^Orario non valido alla riga (\d+): usa HH:MM$',
      'Orario non valido alla riga {n}: usa HH:MM',
    ),
    (r'^Eliminare la linea (.+)\?$', 'Eliminare la linea {value}?'),
    (r'^Modifica linea (.+)$', 'Modifica linea {value}'),
    (
      r'^Modifica percorso \((\d+) fermate\)$',
      'Modifica percorso ({n} fermate)',
    ),
    (r'^Parte da (.+?) · (\d+) fermate$', 'Parte da {value} · {n} fermate'),
    (r'^Parte da ([^·]+)$', 'Parte da {value}'),
    (r'^(\d+) gruppi circuito/orario$', '{n} gruppi circuito/orario'),
    (r'^(\d+) gruppi direzione/orario$', '{n} gruppi direzione/orario'),
    (
      r'^Non riesco a importare il backup: (.+)$',
      'Non riesco a importare il backup: {value}',
    ),
    (r'^(\d+) direzioni$', '{n} direzioni'),
    (r'^(\d+) fermate$', '{n} fermate'),
    (r'^(\d+) linee$', '{n} linee'),
    (r'^(\d+) avvisi$', '{n} avvisi'),
    (
      r'^Linea da verificare \(GTFS route_id (.+)\)$',
      'Linea da verificare (GTFS route_id {value})',
    ),
    (
      r'^Questo calendario include (\d+) varianti di percorso; ogni corsa conserva il proprio elenco di fermate\.$',
      'Questo calendario include {n} varianti di percorso; ogni corsa conserva il proprio elenco di fermate.',
    ),
    (r'^Linea (.+)$', 'Linea {value}'),
    (r'^Orari di partenza · (.+)$', 'Orari di partenza · {value}'),
    (r'^Corsa delle (.+)$', 'Corsa delle {value}'),
    (r'^Dal (.+)$', 'Dal {value}'),
    (r'^Linee (.+)$', 'Linee {value}'),
    (r'^(.+) \(scolastica\)$', '{value} (scolastica)'),
    (r'^(.+) \(stimato\)$', '{value} (stimato)'),
    (r'^(.+)\norario previsto \(stima\)$', '{value}\norario previsto (stima)'),
    (r'^Calendario (.+)$', 'Calendario {value}'),
    (r'^Circuito ([^·]+)$', 'Circuito {value}'),
    (r'^Inizio: (.+)$', 'Inizio: {value}'),
    (r'^Ultima sincronizzazione: (.+)$', 'Ultima sincronizzazione: {value}'),
    (r'^Fine: (.+)$', 'Fine: {value}'),
  ].map((entry) => (RegExp(entry.$1), entry.$2)).toList(growable: false);

  // Never apply UI patterns or translate fragments of an operator's notice.
  String notice(String source, Map<String, Map<String, String>> translations) =>
      code == 'it'
      ? source
      : translations[code]?[source] ?? _notices[code]?[source] ?? source;

  String _automaticKey(String locale, String source) =>
      jsonEncode([locale, source]);

  String alertField(
    ServiceAlert alert,
    String field,
    String source, {
    bool allowAutomatic = true,
  }) {
    if (code == 'it') return source;
    final reviewed =
        alert.translationFor(code, field, source) ?? _notices[code]?[source];
    if (reviewed != null) return reviewed;
    if (!_automatic ||
        !allowAutomatic ||
        !alert.isPublished ||
        source.trim().isEmpty) {
      return source;
    }
    final cached = _translator.cached(code, source);
    if (cached != null) return cached;
    final locale = code;
    final key = _automaticKey(locale, source);
    if (_requested.add(key)) {
      _pending.add(key);
      scheduleMicrotask(() async {
        await _translator.translate(locale, source);
        _pending.remove(key);
        if (!_disposed) notifyListeners();
      });
    }
    return source;
  }

  bool isAutomatic(ServiceAlert alert, String field, String source) =>
      code != 'it' &&
      alert.isPublished &&
      alert.translationFor(code, field, source) == null &&
      _notices[code]?[source] == null &&
      _translator.cached(code, source) != null;

  bool translationPending(ServiceAlert alert, String source) =>
      alert.isPublished && _pending.contains(_automaticKey(code, source));

  bool translationUnavailable(
    ServiceAlert alert,
    String field,
    String source,
  ) =>
      code != 'it' &&
      _automatic &&
      alert.isPublished &&
      source.trim().isNotEmpty &&
      alert.translationFor(code, field, source) == null &&
      _notices[code]?[source] == null &&
      _translator.cached(code, source) == null &&
      _requested.contains(_automaticKey(code, source)) &&
      !_pending.contains(_automaticKey(code, source));

  void retryAutomatic(ServiceAlert alert) {
    for (final source in [alert.title, alert.summary, alert.details]) {
      final key = _automaticKey(code, source);
      if (!_pending.contains(key)) {
        _requested.remove(key);
        _translator.clearFailure(code, source);
      }
    }
    notifyListeners();
  }

  static final _missingMetadata = RegExp(
    r'^Nel GTFS mancano i metadati di route_id (.+?)\. (\d+) corse lo usano(?:; i trip_headsign suggeriscono la linea (.+?), da confermare)?\.$',
  );

  String routeName(String name, String id) =>
      name == 'Navetta ex Caserma Rossi' ||
          name == 'Linea Notturna' ||
          name == 'Linea $id' ||
          name == 'Linea da verificare (GTFS route_id $id)'
      ? translate(name)
      : name;

  String translate(String value) {
    final dictionary = _translations[code];
    if (dictionary == null) return value;
    final exact = dictionary[value];
    if (exact != null) return exact;

    final metadata = _missingMetadata.firstMatch(value);
    if (metadata != null) {
      final warning =
          dictionary['Nel GTFS mancano i metadati di route_id {id}. {n} corse lo usano.']!
              .replaceAll('{id}', metadata[1]!)
              .replaceAll('{n}', metadata[2]!);
      final line = metadata[3];
      if (line == null) return warning;
      final hint =
          dictionary['I trip_headsign suggeriscono la linea {value}, da confermare.']!;
      return '$warning ${hint.replaceAll('{value}', line)}';
    }
    for (final (pattern, template) in _patterns) {
      final match = pattern.firstMatch(value);
      final translated = dictionary[template];
      if (match == null || translated == null) continue;
      if (template.contains('{value}') && template.contains('{n}')) {
        return translated
            .replaceAll('{value}', match[1]!)
            .replaceAll('{n}', match[2]!);
      }
      final content = match[1]!;
      final localizeContent =
          template == 'Calendario {value}' ||
          template == 'Orari di partenza · {value}' ||
          template == 'Corsa delle {value}';
      final label = localizeContent ? translate(content) : content;
      return translated.replaceAll('{n}', content).replaceAll('{value}', label);
    }
    // Combined labels can include a schedule name and place names. Translate
    // known fragments only, leaving names and user-authored content intact.
    for (final separator in [' · ', '\n']) {
      if (value.contains(separator)) {
        return value.split(separator).map(translate).join(separator);
      }
    }
    return value;
  }

  Future<void> select(String next) async {
    if (!languageNames.containsKey(next)) return;
    final selection = ++_selection;
    if (next == code ||
        !await _prepare(next) ||
        _disposed ||
        selection != _selection) {
      return;
    }
    code = next;
    notifyListeners();
    try {
      final preferences = await SharedPreferences.getInstance();
      await preferences.setString(_preferenceKey, next);
    } catch (_) {
      // Keep the selection for this session even if storage is unavailable.
    }
  }
}

class LanguageScope extends InheritedNotifier<AppLanguage> {
  const LanguageScope({
    required AppLanguage language,
    required super.child,
    super.key,
  }) : super(notifier: language);
  static AppLanguage of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<LanguageScope>()!.notifier!;
}

String tr(BuildContext context, String value) =>
    LanguageScope.of(context).translate(value);

String trFormat(
  BuildContext context,
  String template,
  Map<String, String> values,
) {
  var result = tr(context, template);
  for (final entry in values.entries) {
    result = result.replaceAll('{${entry.key}}', entry.value);
  }
  return result;
}

/// Localizes app-owned UI copy at the point it is presented.
class TText extends Text {
  const TText(
    super.data, {
    super.key,
    super.style,
    super.strutStyle,
    super.textAlign,
    super.textDirection,
    super.locale,
    super.softWrap,
    super.overflow,
    super.textScaler,
    super.maxLines,
    super.semanticsLabel,
    super.semanticsIdentifier,
    super.textWidthBasis,
    super.textHeightBehavior,
    super.selectionColor,
  });

  @override
  Widget build(BuildContext context) => Text(
    tr(context, data!),
    style: (style ?? const TextStyle()).copyWith(
      fontFamilyFallback: const ['NotoSansArabic'],
    ),
    strutStyle: strutStyle,
    textAlign: textAlign,
    textDirection: textDirection,
    locale: locale,
    softWrap: softWrap,
    overflow: overflow,
    textScaler: textScaler,
    maxLines: maxLines,
    semanticsLabel: semanticsLabel == null
        ? null
        : tr(context, semanticsLabel!),
    semanticsIdentifier: semanticsIdentifier,
    textWidthBasis: textWidthBasis,
    textHeightBehavior: textHeightBehavior,
    selectionColor: selectionColor,
  );
}

class LanguageButton extends StatelessWidget {
  const LanguageButton({super.key});
  @override
  Widget build(BuildContext context) {
    final language = LanguageScope.of(context);
    return PopupMenuButton<String>(
      tooltip: tr(context, 'Lingua'),
      position: PopupMenuPosition.under,
      offset: const Offset(0, 6),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      onSelected: language.select,
      itemBuilder: (context) => [
        for (final entry in languageNames.entries)
          CheckedPopupMenuItem(
            value: entry.key,
            checked: entry.key == language.code,
            child: Text(entry.value),
          ),
      ],
      child: Container(
        constraints: const BoxConstraints(minHeight: 44),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: ShapeDecoration(
          shape: StadiumBorder(
            side: BorderSide(
              color:
                  Theme.of(context).dividerTheme.color ??
                  Theme.of(context).colorScheme.outlineVariant,
            ),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          textDirection: TextDirection.ltr,
          children: [
            // The menu tooltip already provides the accessible name.
            Flexible(
              child: ExcludeSemantics(
                child: TText(
                  'Lingua',
                  style: Theme.of(context).textTheme.labelLarge,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Icon(
              Icons.language,
              size: 20,
              color: Theme.of(context).colorScheme.primary,
            ),
          ],
        ),
      ),
    );
  }
}
