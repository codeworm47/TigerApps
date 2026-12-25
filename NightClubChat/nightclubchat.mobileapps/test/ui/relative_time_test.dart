import 'package:flutter_test/flutter_test.dart';
import 'package:nightclubchat/ui/core/relative_time.dart';

void main() {
  final now = DateTime(2026, 12, 26, 14);

  for (final (time, label) in [
    (DateTime(2026, 12, 26, 13, 59, 30), 'Now'),
    (DateTime(2026, 12, 26, 14, 1), 'Now'),
    (DateTime(2026, 12, 26, 13, 15), '45 min'),
    (DateTime(2026, 12, 26, 9), '5 h'),
    (DateTime(2026, 12, 26, 1, 42), '01:42'),
    (DateTime(2026, 12, 25, 23), 'Yesterday'),
    (DateTime(2026, 12, 21, 22), 'Monday'),
    (DateTime(2026, 11, 3), '3 Nov'),
    (DateTime(2025, 12, 31), '31 Dec 2025'),
  ]) {
    test('$time reads "$label"', () => expect(relativeTime(time, now), label));
  }
}
