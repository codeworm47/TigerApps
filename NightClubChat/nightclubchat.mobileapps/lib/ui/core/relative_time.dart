import 'package:intl/intl.dart';

String relativeTime(DateTime time, DateTime now) {
  final elapsed = now.difference(time);
  if (elapsed.inMinutes < 1) return 'Now';
  if (elapsed.inHours < 1) return '${elapsed.inMinutes} min';
  if (elapsed.inHours < 12) return '${elapsed.inHours} h';

  final days = DateTime.utc(
    now.year,
    now.month,
    now.day,
  ).difference(DateTime.utc(time.year, time.month, time.day)).inDays;
  if (days == 0) return DateFormat('HH:mm').format(time);
  if (days == 1) return 'Yesterday';
  if (days < 7) return DateFormat('EEEE').format(time);
  if (time.year == now.year) return DateFormat('d MMM').format(time);
  return DateFormat('d MMM y').format(time);
}
