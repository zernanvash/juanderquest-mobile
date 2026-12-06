import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:juanderquest_app/core/audio/game_audio.dart';

void main() {
  test('Every sound in GameAudio.sfxNames is used outside core/audio and pixel_lab', () {
    final libDir = Directory('lib');
    expect(libDir.existsSync(), isTrue);

    final sources = libDir
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) {
          final p = f.path.replaceAll('\\', '/');
          return p.endsWith('.dart') &&
              !p.contains('/core/audio/') &&
              !p.contains('/pixel_lab/');
        })
        .map((f) => f.readAsStringSync())
        .toList();

    final missing = <String>[];
    for (final name in GameAudio.sfxNames) {
      final single = "'$name'";
      final doubleQ = '"$name"';
      final used = sources.any((s) => s.contains(single) || s.contains(doubleQ));
      if (!used) missing.add(name);
    }

    expect(
      missing,
      isEmpty,
      reason: 'Unused SFX names outside core/audio and pixel_lab: $missing',
    );
  });
}
