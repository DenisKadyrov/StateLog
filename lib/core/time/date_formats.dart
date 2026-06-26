import 'package:intl/intl.dart';

final dayKeyFormat = DateFormat('yyyy-MM-dd');
final shortDayFormat = DateFormat('dd MMM');
final fullDayFormat = DateFormat('dd MMMM yyyy');

String localTimezoneName(DateTime dateTime) => dateTime.timeZoneName;

String dayKey(DateTime dateTime) => dayKeyFormat.format(dateTime.toLocal());
