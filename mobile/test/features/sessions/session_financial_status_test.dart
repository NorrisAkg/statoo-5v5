import 'package:flutter_test/flutter_test.dart';
import 'package:statoo/features/finance/domain/financial_point.dart';
import 'package:statoo/features/sessions/domain/session_financial_status.dart';

void main() {
  final now = DateTime(2026, 10, 15, 12);
  for (final entry in <DateTime, SessionFinancialStatus>{
    DateTime(2026, 10, 14): SessionFinancialStatus.pending,
    DateTime(2026, 10, 15, 23, 59): SessionFinancialStatus.pending,
    DateTime(2026, 10, 16): SessionFinancialStatus.upcoming,
  }.entries) {
    test('calendar boundary ${entry.key}', () {
      expect(
        sessionFinancialStatus(playedAt: entry.key, now: now),
        entry.value,
      );
    });
  }
  test('opening before/exact boundary', () {
    final opening = DateTime(2026, 10, 15);
    expect(
      sessionFinancialStatus(
        playedAt: DateTime(2026, 10, 14, 23, 59),
        now: now,
        opening: opening,
      ),
      SessionFinancialStatus.beforeOpening,
    );
    expect(
      sessionFinancialStatus(playedAt: opening, now: now, opening: opening),
      SessionFinancialStatus.pending,
    );
  });
  for (final cancelled in [true, false]) {
    test('saved takes priority over date, opening, payment $cancelled', () {
      final p = FinancialPoint(
        playedAt: now,
        rate: 100,
        lines: const [],
        cancelled: cancelled,
      );
      for (final d in [DateTime(2000), DateTime(2200)]) {
        expect(
          sessionFinancialStatus(playedAt: d, now: now, opening: now, point: p),
          cancelled
              ? SessionFinancialStatus.cancelled
              : SessionFinancialStatus.recorded,
        );
      }
    });
  }
}
