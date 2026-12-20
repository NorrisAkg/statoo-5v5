import 'package:flutter_test/flutter_test.dart';
import 'package:statoo/features/finance/domain/financial_member_filter.dart';
import 'package:statoo/features/finance/domain/financial_report.dart';

void main() {
  const cases =
      <String, (MemberFinancialPosition, List<FinancialMemberFilter>)>{
        'zero': (MemberFinancialPosition(), [FinancialMemberFilter.upToDate]),
        'paid': (
          MemberFinancialPosition(
            contributionsExpected: 100,
            contributionsPaid: 100,
          ),
          [FinancialMemberFilter.upToDate],
        ),
        'contribution debt': (
          MemberFinancialPosition(
            contributionsExpected: 100,
            contributionsPaid: 40,
          ),
          [FinancialMemberFilter.toSettle],
        ),
        'penalty debt': (
          MemberFinancialPosition(penaltiesExpected: 40),
          [FinancialMemberFilter.toSettle],
        ),
        'advance': (
          MemberFinancialPosition(
            contributionsPaid: 200,
            contributionsExpected: 100,
          ),
          [FinancialMemberFilter.inAdvance],
        ),
        'mixed': (
          MemberFinancialPosition(
            contributionsPaid: 200,
            contributionsExpected: 100,
            penaltiesExpected: 20,
          ),
          [FinancialMemberFilter.toSettle, FinancialMemberFilter.inAdvance],
        ),
        'penalty credit': (
          MemberFinancialPosition(penaltiesPaid: 50),
          [FinancialMemberFilter.upToDate],
        ),
        'penalty credit cannot pay contributions': (
          MemberFinancialPosition(
            contributionsExpected: 50,
            penaltiesPaid: 100,
          ),
          [FinancialMemberFilter.toSettle],
        ),
        'opening debt': (
          MemberFinancialPosition(openingContributionBalance: -80),
          [FinancialMemberFilter.toSettle],
        ),
        'opening advance and penalty': (
          MemberFinancialPosition(
            openingContributionBalance: 80,
            openingPenaltyDebt: 40,
          ),
          [FinancialMemberFilter.toSettle, FinancialMemberFilter.inAdvance],
        ),
        'large advance': (
          MemberFinancialPosition(
            contributionsPaid: 999999999999,
            contributionsExpected: 1,
          ),
          [FinancialMemberFilter.inAdvance],
        ),
      };
  for (final complete in [true, false]) {
    for (final c in cases.entries) {
      test('FG01 ${c.key} complete=$complete', () {
        for (final filter in FinancialMemberFilter.values) {
          final expected =
              filter == FinancialMemberFilter.all ||
              (c.value.$2.contains(filter) &&
                  (filter != FinancialMemberFilter.upToDate || complete));
          expect(
            filter.matches(c.value.$1, reportComplete: complete),
            expected,
            reason: filter.name,
          );
        }
      });
    }
  }
}
