import 'package:intl/intl.dart';

/// Every time HomeDeck shows is 12-hour with AM/PM.
abstract final class TimeText {
  static final _clock = DateFormat('h:mm a', 'en_US');
  static final _date = DateFormat('EEE, d MMM', 'en_US');
  static final _weekday = DateFormat('EEE', 'en_US');

  /// "3:30 PM", "12:05 AM".
  static String clock(DateTime time) => _clock.format(time);

  /// "Tue, 20 Oct".
  static String date(DateTime time) => _date.format(time);

  /// Under an old weather reading: "updated 3:30 PM" today, "updated Mon 9:15 PM" on an earlier day.
  static String updated(DateTime fetchedAt, DateTime now) {
    final local = fetchedAt.toLocal();
    final sameDay = local.year == now.year && local.month == now.month && local.day == now.day;
    return sameDay ? 'updated ${clock(local)}' : 'updated ${_weekday.format(local)} ${clock(local)}';
  }
}
