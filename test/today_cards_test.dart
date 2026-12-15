import 'package:flutter_test/flutter_test.dart';
import 'package:nitya_aarti/presentation/screens/today/today_view.dart';

void main() {
  group('rahuKaalStatus', () {
    final rahu = (
      DateTime(2026, 12, 15, 15, 14),
      DateTime(2026, 12, 15, 16, 37),
    );

    test('shows the span before Rahu Kaal starts', () {
      expect(
        rahuKaalStatus(rahu, DateTime(2026, 12, 15, 10), 'mr'),
        'राहू काळ 15:14–16:37',
      );
    });

    test('counts down while it runs', () {
      expect(
        rahuKaalStatus(rahu, DateTime(2026, 12, 15, 16, 20), 'mr'),
        'राहू काळ · 17 मिनिटे बाकी',
      );
      expect(
        rahuKaalStatus(rahu, DateTime(2026, 12, 15, 15, 20), 'en'),
        'Rahu Kaal · 1 h 17 min left',
      );
    });

    test('says it is over afterwards', () {
      expect(
        rahuKaalStatus(rahu, DateTime(2026, 12, 15, 17), 'hi'),
        'राहु काल समाप्त · 15:14–16:37',
      );
    });
  });
}
