import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/data/app_database.dart';
import '../../players/application/players_provider.dart';
import '../../team/application/team_provider.dart';
import '../data/shared_service.dart';
import '../domain/sync_status.dart';

// Separate from data/permission invalidations: progress must not reload the page.
final StreamProvider<int> sharedSyncEventsProvider = StreamProvider<int>((ref) {
  return ref.watch(sharedServiceProvider).syncChanges;
});

final Provider<SyncStatus> Function(String?)
sharedSyncStatusProvider = Provider.family<SyncStatus, String?>((ref, group) {
  ref.watch(sharedSyncEventsProvider);
  ref.watch(sharedStatusProvider);
  final service = ref.watch(sharedServiceProvider);
  final expiry = DateTime.tryParse('${service.identity?['expires_at'] ?? ''}');
  if (expiry != null && expiry.isAfter(DateTime.now())) {
    final timer = Timer(
      syncExpiryDelay(expiry, DateTime.now()),
      ref.invalidateSelf,
    );
    ref.onDispose(timer.cancel);
  }
  final status = service.syncStatusFor(group);
  if (status == SyncStatus.upToDate &&
      ref.watch(activeTeamIdProvider) == group) {
    final players = ref.watch(playersListProvider);
    if (players.isLoading || players.hasError || players.value == null) {
      return SyncStatus.unverified;
    }
    final local = players.value!.where((p) => p.teamId == group).toList();
    final remote = service.snapshot?['members'] as List?;
    if (remote == null) return SyncStatus.unverified;
    final byId = {for (final member in remote) (member as Map)['id']: member};
    if (byId.length != local.length) return SyncStatus.review;
    for (final player in local) {
      final member = byId[player.id];
      if (member == null ||
          member['name'] != player.name ||
          member['nickname'] != player.nickname ||
          member['avatar_url'] != player.avatarUrl ||
          (member['is_active'] == null ||
                  member['is_active'] == true ||
                  member['is_active'] == 1) !=
              player.isActive) {
        return SyncStatus.review;
      }
    }
  }
  return status;
});

final sharedServiceProvider = Provider<SharedService>((ref) {
  final service = SharedService(AppDatabase.instance);
  return service;
});

/// Manual notifier to refresh permissions and cached remote views after sync.
class SharedRevision extends Notifier<int> {
  @override
  int build() => 0;
  void refresh() => state++;
}

final sharedStatusProvider = NotifierProvider<SharedRevision, int>(
  SharedRevision.new,
);

final Provider<bool> Function(String) canWriteProvider =
    Provider.family<bool, String>((ref, domain) {
      ref.watch(sharedStatusProvider);
      return ref
          .watch(sharedServiceProvider)
          .canWrite(ref.watch(activeTeamIdProvider), domain);
    });

/// La propriété d'une séance est relue en base, en plus du rôle de l'identité.
/// Pendant cette lecture l'interface reste en consultation.
final FutureProvider<bool> Function(({String domain, String sessionId}))
canWriteSessionProvider =
    FutureProvider.family<bool, ({String domain, String sessionId})>((
      ref,
      target,
    ) async {
      ref.watch(sharedStatusProvider);
      final group = ref.watch(activeTeamIdProvider);
      final service = ref.watch(sharedServiceProvider);
      if (!service.canWrite(group, target.domain) || group == null) {
        return false;
      }
      if (!service.connected || group != service.groupId) return true;
      try {
        await service.requireWrite(
          group,
          target.domain,
          sessionId: target.sessionId,
        );
        return true;
      } on Object {
        return false;
      }
    });
