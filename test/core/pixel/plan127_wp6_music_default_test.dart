import 'package:flutter_test/flutter_test.dart';
import 'package:juanderquest_app/core/pixel/pixel_grid.dart';

void main() {
  test('Fresh PixelSettings has music off and sounds on by default', () {
    const settings = PixelSettings();
    expect(settings.music, isFalse);
    expect(settings.sounds, isTrue);
  });
}
