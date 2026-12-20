import '../../finance/domain/financial_point.dart';

/// Describes recording only, never whether members have paid their balances.
enum SessionFinancialStatus {
  pending,
  recorded,
  cancelled,
  upcoming,
  beforeOpening,
}

SessionFinancialStatus sessionFinancialStatus({
  required DateTime playedAt,
  required DateTime now,
  DateTime? opening,
  FinancialPoint? point,
}) {
  if (point != null) {
    return point.cancelled
        ? SessionFinancialStatus.cancelled
        : SessionFinancialStatus.recorded;
  }
  if (opening != null && playedAt.isBefore(opening)) {
    return SessionFinancialStatus.beforeOpening;
  }
  if (!playedAt.isBefore(DateTime(now.year, now.month, now.day + 1))) {
    return SessionFinancialStatus.upcoming;
  }
  return SessionFinancialStatus.pending;
}
