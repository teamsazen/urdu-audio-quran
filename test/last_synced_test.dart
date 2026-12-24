import 'package:flutter_test/flutter_test.dart';
import 'package:urdu_audio_quran/core/cloud/cloud.dart';

void main() {
  final now = DateTime(2026, 11, 19, 15, 0);

  test('today shows the time', () {
    expect(formatLastSynced(DateTime(2026, 11, 19, 14, 34), now: now), '02:34 PM');
    expect(formatLastSynced(DateTime(2026, 11, 19, 0, 5), now: now), '12:05 AM');
    expect(formatLastSynced(DateTime(2026, 11, 19, 12, 0), now: now), '12:00 PM');
  });

  test('another day shows day/month', () {
    expect(formatLastSynced(DateTime(2026, 10, 2, 9, 0), now: now), '02/10');
    expect(formatLastSynced(DateTime(2026, 11, 18, 23, 59), now: now), '18/11');
  });
}
