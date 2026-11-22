import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Acceptance (BACKLOG slice 0): a user-visible string written in code without
/// an ARB key must fail a test. This is a heuristic scan, not a parser: it
/// looks in lib/features and lib/widgets for a string literal that contains at
/// least two letters (after removing `$interpolation`) in the places Flutter
/// puts user-visible text: `Text(...)`, `Text.rich(...)`, `TextSpan(text:)` and
/// the common label-like named arguments.
///
/// Mock content lives in lib/data (it is data, not UI chrome) and is not scanned.
/// To allow a literal on purpose, add `file suffix -> literal` to [allowList]
/// with a reason.

const _keys = [
  'label',
  'hint',
  'hintText',
  'helperText',
  'errorText',
  'prefixText',
  'suffixText',
  'tooltip',
  'semanticLabel',
  'semanticsLabel',
  'title',
  'subtitle',
  'text',
  'message',
  'body',
  'value',
  'actionLabel',
  'increasedValue',
  'decreasedValue',
];

final RegExp _literalArg = RegExp(
  r'''(?:\bText\(\s*|\bText\.rich\(\s*|\b(?:''' +
      _keys.join('|') +
      r''')\s*:\s*)(?:const\s+)?r?(?:'((?:[^'\\\n]|\\.)*)'|"((?:[^"\\\n]|\\.)*)")''',
);

/// file path suffix -> literals that are allowed there (with reason).
const Map<String, Set<String>> allowList = {
  // None needed yet. Example:
  // 'widgets/fmw_mark.dart': {'FMW'},  // brand initials, not translated
};

String _stripComments(String src) {
  final noBlock = src.replaceAll(RegExp(r'/\*[\s\S]*?\*/'), '');
  return noBlock
      .split('\n')
      .map((line) {
        // Remove // comments that are not inside a string (good enough: no quote before //).
        final i = line.indexOf('//');
        if (i < 0) return line;
        final before = line.substring(0, i);
        final quotes = "'".allMatches(before).length + '"'.allMatches(before).length;
        return quotes.isEven ? before : line;
      })
      .join('\n');
}

/// Returns the offending literals found in [source].
List<String> findHardcodedStrings(String source) {
  final found = <String>[];
  for (final m in _literalArg.allMatches(_stripComments(source))) {
    final lit = m.group(1) ?? m.group(2) ?? '';
    final visible = lit.replaceAll(RegExp(r'\$\{[^}]*\}'), '').replaceAll(RegExp(r'\$\w+'), '');
    if (RegExp('[A-Za-z]{2,}').hasMatch(visible)) found.add(lit);
  }
  return found;
}

void main() {
  group('heuristic self-test', () {
    test('flags literal Text, label:, hintText:', () {
      expect(findHardcodedStrings("child: Text('Hello there')"), ['Hello there']);
      expect(findHardcodedStrings("Text( const 'Hello')"), ['Hello']);
      expect(findHardcodedStrings('FmwButton(label: "Save", onPressed: x)'), ['Save']);
      expect(findHardcodedStrings("decoration: InputDecoration(hintText: 'Search')"), ['Search']);
      expect(findHardcodedStrings("TextSpan(text: 'Rs ')"), ['Rs ']);
      expect(findHardcodedStrings("Semantics(label: 'Close')"), ['Close']);
    });

    test('ignores ARB access, numbers, symbols, comments', () {
      expect(findHardcodedStrings('Text(l.jobsHeader)'), isEmpty);
      expect(findHardcodedStrings("Text('\$count')"), isEmpty);
      expect(findHardcodedStrings("Text('9+')"), isEmpty);
      expect(findHardcodedStrings("Text('(\${post.count})')"), isEmpty);
      expect(findHardcodedStrings("// Text('Hello there')"), isEmpty);
      expect(findHardcodedStrings("/* label: 'Hello' */"), isEmpty);
      expect(findHardcodedStrings("final x = FontVariation('wght', 400);"), isEmpty);
      expect(findHardcodedStrings("key: ValueKey('post')"), isEmpty);
    });
  });

  test('no hard-coded user-visible strings in lib/features and lib/widgets', () {
    final offenders = <String>[];
    for (final dir in ['lib/features', 'lib/widgets']) {
      for (final f in Directory(dir).listSync(recursive: true).whereType<File>()) {
        if (!f.path.endsWith('.dart')) continue;
        final path = f.path.replaceAll('\\', '/');
        final allowed = allowList.entries.where((e) => path.endsWith(e.key)).expand((e) => e.value).toSet();
        for (final lit in findHardcodedStrings(f.readAsStringSync())) {
          if (!allowed.contains(lit)) offenders.add('$path: "$lit"');
        }
      }
    }
    expect(
      offenders,
      isEmpty,
      reason: 'Move these into lib/l10n/app_en.arb and read them via AppLocalizations:\n${offenders.join('\n')}',
    );
  });

  test('every ARB key is used in lib (no dead strings)', () {
    final arb = File('lib/l10n/app_en.arb').readAsStringSync();
    final keys = RegExp(
      r'^  "([a-zA-Z][a-zA-Z0-9]*)":',
      multiLine: true,
    ).allMatches(arb).map((m) => m.group(1)!).where((k) => !k.startsWith('@')).toSet();
    final code = Directory('lib')
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart') && !f.path.contains('l10n'))
        .map((f) => f.readAsStringSync())
        .join('\n');
    final unused = keys.where((k) => !code.contains('.$k')).toList()..sort();
    expect(unused, isEmpty, reason: 'ARB keys never referenced: $unused');
  });
}
