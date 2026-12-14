import 'rahu_kaal_engine.dart';
import 'sacred_collection_order.dart';

/// Everything the Home "Today" card shows about the current day, worked out
/// offline from sunrise and sunset so it never waits on the network.
class TodaySummary {
  final DateTime date;
  final DateTime sunrise;
  final DateTime sunset;

  /// Abhijit Muhurat: the 8th of the 15 daytime muhurtas.
  final (DateTime, DateTime) shubh;
  final (DateTime, DateTime) rahuKaal;

  /// Deity key traditionally worshipped on this weekday, e.g. 'Surya Dev'.
  final String deityKey;

  const TodaySummary({
    required this.date,
    required this.sunrise,
    required this.sunset,
    required this.shubh,
    required this.rahuKaal,
    required this.deityKey,
  });

  factory TodaySummary.compute({
    required DateTime date,
    required DateTime sunrise,
    required DateTime sunset,
  }) {
    final muhurta = sunset.difference(sunrise) ~/ 15;
    return TodaySummary(
      date: DateTime(date.year, date.month, date.day),
      sunrise: sunrise,
      sunset: sunset,
      shubh: (sunrise.add(muhurta * 7), sunrise.add(muhurta * 8)),
      rahuKaal: RahuKaalEngine.rahuKaal(sunrise, sunset, date.weekday),
      deityKey: weekdayWorshippedDeityKeys(date.weekday).first,
    );
  }

  /// Where [now] falls relative to Rahu Kaal, for the warning dot.
  RahuState rahuStateAt(DateTime now) {
    if (now.isBefore(rahuKaal.$1)) return RahuState.upcoming;
    if (now.isBefore(rahuKaal.$2)) return RahuState.now;
    return RahuState.over;
  }
}

enum RahuState { upcoming, now, over }

/// "रविवार, सूर्य देव का दिन" style heading for [weekday] (1 = Monday).
String weekdayDeityHeading(int weekday, String deityName, String lang) {
  final day = weekdayName(weekday, lang);
  return switch (lang) {
    'en' => "$day, $deityName's day",
    'mr' => '$day, $deityName यांचा दिवस',
    _ => '$day, $deityName का दिन',
  };
}

String weekdayName(int weekday, String lang) {
  const en = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];
  const hi = ['सोमवार', 'मंगलवार', 'बुधवार', 'गुरुवार', 'शुक्रवार', 'शनिवार', 'रविवार'];
  const mr = ['सोमवार', 'मंगळवार', 'बुधवार', 'गुरुवार', 'शुक्रवार', 'शनिवार', 'रविवार'];
  final list = switch (lang) {
    'en' => en,
    'mr' => mr,
    _ => hi,
  };
  return list[(weekday - 1) % 7];
}

/// Countdown label for a festival [days] away: "आज", "कल", "7 दिन".
String daysLeftLabel(int days, String lang) {
  if (days <= 0) return lang == 'en' ? 'Today' : 'आज';
  if (days == 1) {
    return switch (lang) {
      'en' => 'Tomorrow',
      'mr' => 'उद्या',
      _ => 'कल',
    };
  }
  return switch (lang) {
    'en' => '$days days',
    'mr' => '$days दिवस',
    _ => '$days दिन',
  };
}
