// Material remains the supported API for the pinned Flutter 3.47 SDK.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:remixicon/remixicon.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/app_card.dart';
import '../application/shared_providers.dart';
import '../domain/account_roles.dart';
import '../domain/sync_status.dart';

/// The connected group, which may differ from the group currently open locally.
class SharedGroupIdentityCard extends ConsumerStatefulWidget {
  const SharedGroupIdentityCard({super.key});

  @override
  ConsumerState<SharedGroupIdentityCard> createState() =>
      _SharedGroupIdentityCardState();
}

class _SharedGroupIdentityCardState
    extends ConsumerState<SharedGroupIdentityCard> {
  bool _copying = false;
  String? _message;
  bool _error = false;
  Object? _messageScope;

  Object get _scope {
    final service = ref.read(sharedServiceProvider);
    return (
      service,
      service.identity,
      service.baseUrl,
      service.groupId,
      service.accountId,
      service.token,
    );
  }

  Future<void> _copy() async {
    if (_copying) return;
    final service = ref.read(sharedServiceProvider);
    final group = service.groupId;
    if (group == null || group.isEmpty) return;
    final scope = _scope;
    setState(() {
      _copying = true;
      _message = null;
    });
    String result;
    var error = false;
    try {
      await Clipboard.setData(ClipboardData(text: group));
      result = 'Identifiant copié';
    } on Object {
      result = 'Impossible de copier l’identifiant. Réessayez.';
      error = true;
    }
    if (!mounted) return;
    setState(() {
      _copying = false;
      if (scope == _scope) {
        _message = result;
        _error = error;
        _messageScope = scope;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(sharedStatusProvider);
    final service = ref.watch(sharedServiceProvider);
    final status = ref.watch(sharedSyncStatusProvider(service.groupId));
    final account = service.identity?['account'] as Map?;
    final shared = account?['shared'] == true;
    final username = account?['username'] as String?;
    final label = switch (status) {
      SyncStatus.local => 'Local',
      SyncStatus.reconnect => 'À reconnecter',
      SyncStatus.unverified => 'À actualiser',
      SyncStatus.syncing => 'Synchronisation…',
      SyncStatus.pending => 'En attente',
      SyncStatus.review => 'À vérifier',
      SyncStatus.retry => 'À réessayer',
      SyncStatus.upToDate => 'À jour',
    };
    final colors = context.colors;
    final statusColor = switch (status) {
      SyncStatus.upToDate => colors.primary500,
      SyncStatus.reconnect ||
      SyncStatus.retry ||
      SyncStatus.review => colors.warning,
      _ => colors.foreground400,
    };
    final showMessage = _message != null && _messageScope == _scope;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Icon(Remix.team_line, color: colors.primary500, size: 28),
          const SizedBox(height: 12),
          Text(
            service.snapshot?['name'] as String? ?? 'Votre groupe',
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
              color: colors.foreground50,
              fontWeight: FontWeight.w600,
              height: 1.5,
            ),
          ),
          if (username != null && username.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              username,
              style: TextStyle(color: colors.foreground200, height: 1.5),
            ),
          ],
          const SizedBox(height: 8),
          if (shared)
            const Text('Accès collectif · Lecture seule')
          else
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final role in service.roles)
                  Text(
                    roleLabels[role] ?? role,
                    style: TextStyle(color: colors.foreground200, height: 1.5),
                  ),
              ],
            ),
          const SizedBox(height: 8),
          Semantics(
            liveRegion: true,
            child: Text(
              label,
              style: TextStyle(
                color: statusColor,
                fontWeight: FontWeight.w600,
                height: 1.5,
              ),
            ),
          ),
          const SizedBox(height: 16),
          const Text('Identifiant du groupe'),
          const SizedBox(height: 4),
          SelectableText(
            service.groupId ?? '',
            style: TextStyle(
              color: colors.foreground50,
              fontSize: 18,
              fontWeight: FontWeight.w600,
              height: 1.5,
            ),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed:
                _copying || service.groupId == null || service.groupId!.isEmpty
                ? null
                : _copy,
            icon: const Icon(Remix.file_copy_line),
            label: const Text('Copier l’ID'),
          ),
          const SizedBox(height: 8),
          Text(
            'Saisie acceptée avec ou sans le signe #.',
            style: TextStyle(color: colors.foreground400, height: 1.5),
          ),
          if (showMessage) ...[
            const SizedBox(height: 8),
            Semantics(
              liveRegion: true,
              child: Text(
                _message!,
                style: TextStyle(
                  color: _error ? colors.danger : colors.primary500,
                  height: 1.5,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
