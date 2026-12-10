import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Colours come from the design-system tokens so dark mode can adapt them.
/// The Google button keeps Google's fixed brand colours on purpose.
const _allowed = [
  'lib/core/design_system/tokens/',
  'lib/core/design_system/atoms/google_sign_in_button.dart',
];

void main() {
  test('no raw Color(0x...) literals outside tokens', () {
    final raw = RegExp(r'Color\(\s*0x', caseSensitive: false);
    final offenders = <String>[];
    for (final f in Directory('lib').listSync(recursive: true)) {
      if (f is! File || !f.path.endsWith('.dart')) continue;
      final path = f.path.replaceAll(r'\', '/');
      if (_allowed.any(path.startsWith)) continue;
      final lines = f.readAsLinesSync();
      for (var i = 0; i < lines.length; i++) {
        if (raw.hasMatch(lines[i])) offenders.add('$path:${i + 1}');
      }
    }
    expect(offenders, isEmpty, reason: 'Use tokens/theme colours: $offenders');
  });
}
