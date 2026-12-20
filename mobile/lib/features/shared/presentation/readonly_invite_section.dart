import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:remixicon/remixicon.dart';

import '../../../core/data/shared_http_error.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/primary_button.dart';
import '../data/shared_service.dart';

class ReadonlyInviteSection extends StatefulWidget {
  const ReadonlyInviteSection({
    required this.service,
    required this.groupName,
    super.key,
  });

  final SharedService service;
  final String groupName;

  @override
  State<ReadonlyInviteSection> createState() => _ReadonlyInviteSectionState();
}

class _ReadonlyInviteSectionState extends State<ReadonlyInviteSection> {
  late final Object _origin;
  bool _invalidated = false;

  Object get _scope => (
    widget.service,
    widget.service.identity,
    widget.service.baseUrl,
    widget.service.groupId,
    widget.service.accountId,
    widget.service.token,
  );

  @override
  void initState() {
    super.initState();
    _origin = _scope;
  }

  bool get _canManage {
    if (_scope != _origin ||
        !widget.service.identityValid ||
        !widget.service.permits('admin') ||
        widget.service.groupId == null) {
      _invalidated = true;
    }
    return !_invalidated;
  }

  bool _busy = false;
  bool _confirmingRevoke = false;
  bool _copied = false;
  String? _generatedCode;
  String? _error;

  bool get _enabled {
    final invite = widget.service.snapshot?['readonly_invite'];
    return invite is Map && invite['enabled'] == true;
  }

  Future<void> _rotate() async {
    if (_busy || !_canManage) return;
    setState(() {
      _busy = true;
      _error = null;
      _copied = false;
      _confirmingRevoke = false;
    });
    try {
      final result = await widget.service.rotateReadonlyInvite();
      if (!mounted || !_canManage) return;
      setState(() {
        _generatedCode = result['invite_code'] as String?;
      });
    } on SharedApiException catch (error) {
      if (!mounted || !_canManage) return;
      setState(() => _error = error.message);
    } on Object catch (error) {
      if (!mounted || !_canManage) return;
      setState(() => _error = '$error');
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _revoke() async {
    if (_busy || !_canManage) return;
    setState(() {
      _busy = true;
      _error = null;
      _copied = false;
    });
    try {
      await widget.service.revokeReadonlyInvite();
      if (!mounted || !_canManage) return;
      setState(() {
        _generatedCode = null;
        _confirmingRevoke = false;
      });
    } on SharedApiException catch (error) {
      if (!mounted || !_canManage) return;
      setState(() => _error = error.message);
    } on Object catch (error) {
      if (!mounted || !_canManage) return;
      setState(() => _error = '$error');
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _copyCode() async {
    if (_busy || !_canManage) return;
    final code = _generatedCode;
    final groupId = widget.service.groupId;
    if (code == null || groupId == null) return;
    setState(() {
      _busy = true;
      _copied = false;
      _error = null;
    });
    try {
      await Clipboard.setData(
        ClipboardData(
          text:
              'Groupe : ${widget.groupName} ($groupId)\n'
              "Code d'invitation lecture seule : $code",
        ),
      );
      if (!mounted || !_canManage) return;
      setState(() => _copied = true);
    } on Object {
      if (!mounted || !_canManage) return;
      setState(() => _error = 'Impossible de copier l’invitation. Réessayez.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_canManage) {
      return const AppCard(
        child: Text(
          'Accès administrateur requis. Fermez cette fenêtre puis reconnectez-vous au groupe concerné.',
        ),
      );
    }
    final colors = context.colors;
    final enabled = _enabled;

    return Padding(
      padding: const EdgeInsets.all(8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Icon(
                enabled ? Remix.shield_check_line : Remix.shield_line,
                color: enabled ? colors.primary500 : colors.foreground400,
                size: 20,
              ),
              Text(
                "Code d'invitation lecture seule",
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  color: colors.foreground50,
                  fontWeight: FontWeight.w600,
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: (enabled ? colors.primary500 : colors.foreground400)
                      .withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  enabled ? 'Actif' : 'Désactivé',
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: enabled ? colors.primary500 : colors.foreground400,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            enabled
                ? "Les membres peuvent consulter le groupe avec son identifiant et ce code d'invitation. Régénérer ou révoquer déconnecte les accès précédents."
                : "Aucun code d'invitation actif. Activez-en un pour permettre aux membres de consulter le groupe en lecture seule.",
            style: Theme.of(context).textTheme.bodySmall
                ?.copyWith(color: colors.foreground400),
          ),
          if (_error != null) ...[
            const SizedBox(height: 12),
            Semantics(
              liveRegion: true,
              child: Text(
                _error!,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: colors.danger,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ],
          if (_generatedCode != null) ...[
            const SizedBox(height: 12),
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SelectableText(
                    _generatedCode!,
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      color: colors.foreground50,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1.1,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Copiez ce code maintenant : il ne sera plus affiché après fermeture.',
                    style: Theme.of(context).textTheme.bodySmall
                        ?.copyWith(color: colors.foreground400),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(0, 48),
                        ),
                        onPressed: _busy ? null : () => unawaited(_copyCode()),
                        icon: const Icon(Remix.file_copy_line, size: 18),
                        label: const Text('Copier le code'),
                      ),
                      if (_copied)
                        Semantics(
                          liveRegion: true,
                          child: Text(
                            'Code copié',
                            style: Theme.of(context).textTheme.bodySmall
                                ?.copyWith(
                                  color: colors.primary500,
                                  fontWeight: FontWeight.w600,
                                ),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 16),
          if (!enabled)
            PrimaryButton(
              label: 'Activer et générer un code',
              isLoading: _busy,
              onPressed: _busy ? null : () => unawaited(_rotate()),
            )
          else ...[
            PrimaryButton(
              label: 'Régénérer un code',
              isLoading: _busy,
              onPressed: _busy ? null : () => unawaited(_rotate()),
            ),
            const SizedBox(height: 8),
            if (!_confirmingRevoke)
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: colors.danger,
                  side: BorderSide(color: colors.danger),
                  minimumSize: const Size(0, 48),
                ),
                onPressed: _busy
                    ? null
                    : () => setState(() => _confirmingRevoke = true),
                icon: const Icon(Remix.close_circle_line, size: 18),
                label: const Text("Révoquer l'accès"),
              )
            else
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      "Révoquer le code d'invitation ? Les membres connectés en lecture seule seront déconnectés.",
                      style: Theme.of(context).textTheme.bodySmall
                          ?.copyWith(color: colors.foreground50),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        FilledButton(
                          style: FilledButton.styleFrom(
                            backgroundColor: colors.danger,
                            foregroundColor: colors.onHeader,
                            minimumSize: const Size(0, 48),
                          ),
                          onPressed: _busy ? null : () => unawaited(_revoke()),
                          child: const Text('Confirmer la révocation'),
                        ),
                        TextButton(
                          style: TextButton.styleFrom(
                            minimumSize: const Size(0, 48),
                          ),
                          onPressed: _busy
                              ? null
                              : () => setState(() => _confirmingRevoke = false),
                          child: const Text('Annuler'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
          ],
        ],
      ),
    );
  }
}
