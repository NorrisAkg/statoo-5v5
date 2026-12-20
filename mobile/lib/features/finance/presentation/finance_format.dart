import 'package:intl/intl.dart';

/// Ordinary spaces allow whole digit groups to wrap at large text sizes.
String financeMoney(int amount, {bool signed = false}) {
  final value = NumberFormat.decimalPattern('fr_FR')
      .format(amount.abs())
      .replaceAll(RegExp('[\u00a0\u202f]'), ' ');
  if (amount < 0) return '−$value';
  if (signed && amount > 0) return '+$value';
  return value;
}
