import 'package:flutter_test/flutter_test.dart';
import 'package:homedeck/domain/time_text.dart';

void main() {
  test('stale line shows the time today and the weekday on an earlier day', () {
    final now = DateTime(2026, 10, 20, 18);
    expect(TimeText.updated(DateTime(2026, 10, 20, 15, 30), now), 'updated 3:30 PM');
    expect(TimeText.updated(DateTime(2026, 10, 19, 21, 15), now), 'updated Mon 9:15 PM');
  });
}
