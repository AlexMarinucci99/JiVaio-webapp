import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

/// Translates public notice text only; editorial translations take priority.
class NoticeTranslator {
  NoticeTranslator({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;
  final _memory = <String, String>{};
  final _inFlight = <String, Future<String?>>{};
  final _failedAt = <String, DateTime>{};
  static const _storageKey = 'jivaio_notice_translations_v1';
  static const _maxCache = 120;
  static const _maxBytes = 450;
  Future<void>? _loadFuture;
  Future<void> _writes = Future.value();

  Future<void> _loadCache() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_storageKey);
      if (raw == null) return;
      final entries = jsonDecode(raw);
      if (entries is Map) {
        for (final entry in entries.entries) {
          if (entry.key is String && entry.value is String) {
            _memory[entry.key as String] = entry.value as String;
          }
        }
      }
    } catch (_) {
      // Storage is optional: translations still work for this session.
    }
  }

  void clearFailure(String locale, String source) {
    _failedAt.remove(jsonEncode([locale, source]));
  }

  String? cached(String locale, String source) =>
      _memory[jsonEncode([locale, source])];

  Future<String?> translate(String locale, String source) {
    if (!const {'en', 'de', 'ar', 'uk', 'ru'}.contains(locale) ||
        source.trim().isEmpty ||
        utf8.encode(source).length > 10000) {
      return Future.value(null);
    }
    final key = jsonEncode([locale, source]);
    final failure = _failedAt[key];
    if (failure != null &&
        DateTime.now().difference(failure) < const Duration(minutes: 5)) {
      return Future.value(null);
    }
    return _inFlight.putIfAbsent(key, () async {
      try {
        await (_loadFuture ??= _loadCache());
        if (_memory.containsKey(key)) return _memory[key];
        final translatedLines = <String>[];
        for (final line in source.split('\n')) {
          if (line.trim().isEmpty) {
            translatedLines.add('');
            continue;
          }
          final parts = _splitLine(line);
          if (parts == null) throw const FormatException('Text is too long');
          final results = <String>[];
          for (final part in parts) {
            final uri = Uri.https('api.mymemory.translated.net', '/get', {
              'q': part,
              'langpair': 'it|$locale',
            });
            final response = await _client
                .get(uri)
                .timeout(const Duration(seconds: 12));
            if (response.statusCode != 200) {
              throw const FormatException('Translation unavailable');
            }
            final body = jsonDecode(utf8.decode(response.bodyBytes));
            if (body is! Map ||
                body['responseStatus'] != 200 ||
                body['responseData'] is! Map) {
              throw const FormatException('Translation unavailable');
            }
            final value = (body['responseData'] as Map)['translatedText'];
            if (value is! String || value.trim().isEmpty) {
              throw const FormatException('Empty translation');
            }
            final clean = _decodeEntities(value.trim());
            if (!_numbersMatch(part, clean)) {
              throw const FormatException('Numbers changed');
            }
            results.add(clean);
          }
          translatedLines.add(results.join(' '));
        }
        final translated = translatedLines.join('\n');
        _memory[key] = translated;
        while (_memory.length > _maxCache) {
          _memory.remove(_memory.keys.first);
        }
        _writes = _writes.then((_) async {
          try {
            final prefs = await SharedPreferences.getInstance();
            await prefs.setString(_storageKey, jsonEncode(_memory));
          } catch (_) {
            // Browser storage may be unavailable.
          }
        });
        await _writes;
        return translated;
      } catch (_) {
        _failedAt[key] = DateTime.now();
        return null;
      } finally {
        _inFlight.remove(key);
      }
    });
  }

  List<String>? _splitLine(String line) {
    final parts = <String>[];
    var current = '';
    for (final word in line.trim().split(RegExp(r'\s+'))) {
      if (utf8.encode(word).length > _maxBytes) return null;
      final candidate = current.isEmpty ? word : '$current $word';
      if (utf8.encode(candidate).length > _maxBytes) {
        parts.add(current);
        current = word;
      } else {
        current = candidate;
      }
    }
    if (current.isNotEmpty) parts.add(current);
    return parts;
  }

  String _decodeEntities(String text) => text.replaceAllMapped(
    RegExp(r'&(?:amp|lt|gt|quot|apos|#\d+|#x[0-9a-fA-F]+);'),
    (match) {
      final entity = match[0]!;
      const named = {
        '&amp;': '&',
        '&lt;': '<',
        '&gt;': '>',
        '&quot;': '"',
        '&apos;': "'",
      };
      if (named.containsKey(entity)) return named[entity]!;
      final raw = entity.substring(2, entity.length - 1);
      final number = raw.startsWith('x')
          ? int.tryParse(raw.substring(1), radix: 16)
          : int.tryParse(raw);
      if (number == null ||
          number > 0x10ffff ||
          number >= 0xd800 && number <= 0xdfff) {
        return entity;
      }
      return String.fromCharCode(number);
    },
  );

  bool _numbersMatch(String source, String translated) {
    String normalize(String value) {
      const arabic = '٠١٢٣٤٥٦٧٨٩';
      const persian = '۰۱۲۳۴۵۶۷۸۹';
      return value.split('').map((char) {
        final a = arabic.indexOf(char);
        if (a >= 0) return '$a';
        final p = persian.indexOf(char);
        return p >= 0 ? '$p' : char;
      }).join();
    }

    List<String> numbers(String text) =>
        RegExp(r'\d+')
            .allMatches(normalize(text))
            .map((m) => int.tryParse(m[0]!)?.toString() ?? m[0]!)
            .toList()
          ..sort();
    final before = numbers(source);
    final after = numbers(translated);
    return before.length == after.length &&
        List.generate(
          before.length,
          (i) => before[i] == after[i],
        ).every((same) => same);
  }
}
