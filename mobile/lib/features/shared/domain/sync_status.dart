/// Truthful state of the active group's remote synchronization.
enum SyncStatus {
  local,
  reconnect,
  unverified,
  syncing,
  pending,
  review,
  retry,
  upToDate,
}

/// Browser timers cannot represent a full 30-day identity lifetime. Recheck
/// long lifetimes daily and never schedule a negative delay.
Duration syncExpiryDelay(DateTime expiresAt, DateTime now) {
  final remaining = expiresAt.difference(now);
  if (remaining.isNegative) return Duration.zero;
  return remaining > const Duration(days: 1)
      ? const Duration(days: 1)
      : remaining;
}
