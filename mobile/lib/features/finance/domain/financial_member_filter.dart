import 'financial_report.dart';

/// Views of existing balances; these do not partition the roster.
enum FinancialMemberFilter {
  all,
  toSettle,
  upToDate,
  inAdvance;

  bool matches(
    MemberFinancialPosition position, {
    required bool reportComplete,
  }) => switch (this) {
    all => true,
    toSettle => position.amountToSettle > 0,
    inAdvance => position.advance > 0,
    upToDate =>
      reportComplete && position.amountToSettle == 0 && position.advance == 0,
  };
}
