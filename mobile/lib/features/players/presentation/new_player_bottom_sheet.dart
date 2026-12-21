import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:remixicon/remixicon.dart';

import '../../../core/media/player_photo.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/primary_button.dart';
import '../../shared/application/shared_providers.dart';
import '../../team/application/team_provider.dart';
import '../application/players_provider.dart';

class NewPlayerBottomSheet extends ConsumerStatefulWidget {
  const NewPlayerBottomSheet({super.key});
  @override
  ConsumerState<NewPlayerBottomSheet> createState() =>
      _NewPlayerBottomSheetState();
}

const _createAnotherLabel = 'Créer et ajouter un autre joueur';

class _NewPlayerBottomSheetState extends ConsumerState<NewPlayerBottomSheet> {
  final _nameController = TextEditingController();
  final _nicknameController = TextEditingController();
  final _nameFocusNode = FocusNode();
  final _nicknameFocusNode = FocusNode();
  final ImagePicker _picker = ImagePicker();
  late final String? _groupId;
  late final Object _openingScope;
  String? _photo;
  Uint8List? _imageBytes;
  String? _nameError;
  String? _photoError;
  bool _submitting = false;
  bool _picking = false;
  bool _closed = false;
  int _added = 0;

  Object get _scope {
    final service = ref.read(sharedServiceProvider);
    return (
      ref.read(activeTeamIdProvider),
      service,
      service.identity,
      service.groupId,
      service.accountId,
      service.token,
      service.baseUrl,
    );
  }

  bool get _contextMatches =>
      mounted &&
      _groupId != null &&
      _scope == _openingScope &&
      ref.read(canWriteProvider('members'));

  bool get _usable =>
      _contextMatches && !_closed && ModalRoute.of(context)?.isCurrent == true;

  bool get _canSubmit =>
      _usable &&
      !_submitting &&
      !_picking &&
      _nameController.text.trim().isNotEmpty;

  @override
  void initState() {
    super.initState();
    _groupId = ref.read(activeTeamIdProvider);
    _openingScope = _scope;
  }

  void _dismiss() {
    if (!mounted ||
        _closed ||
        _submitting ||
        _picking ||
        ModalRoute.of(context)?.isCurrent != true) {
      return;
    }
    _closed = true;
    Navigator.of(context).pop();
  }

  Future<void> _pickImage() async {
    if (!_usable || _submitting || _picking) return;
    setState(() {
      _picking = true;
      _photoError = null;
    });
    try {
      final image = await _picker.pickImage(source: ImageSource.gallery);
      if (image == null || !_usable) return;
      if (await image.length() > PlayerPhoto.maxBytes) {
        throw const FormatException('Photo trop volumineuse.');
      }
      final bytes = await image.readAsBytes();
      final photo = await PlayerPhoto.encode(bytes);
      if (!_usable) return;
      setState(() {
        _photo = photo;
        _imageBytes = bytes;
      });
    } on Object {
      if (_usable) {
        setState(
          () => _photoError = 'Photo non ajoutée. Choisissez une image PNG, JPEG ou WebP de 2 Mio maximum.',
        );
      }
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }

  void _removePhoto() {
    if (!_usable || _submitting || _picking) return;
    setState(() {
      _photo = null;
      _imageBytes = null;
      _photoError = null;
    });
  }

  void _clearForm() {
    _nameController.clear();
    _nicknameController.clear();
    setState(() {
      _photo = null;
      _imageBytes = null;
      _nameError = null;
      _photoError = null;
      _added++;
    });
    // Wait until the fields are enabled again after a genuinely slow write.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_usable && !_submitting) _nameFocusNode.requestFocus();
    });
  }

  Future<void> _submit({required bool createAnother}) async {
    if (!_canSubmit) return;
    final name = _nameController.text.trim();
    final nick = _nicknameController.text.trim();
    final photo = _photo;
    setState(() {
      _submitting = true;
      _nameError = null;
    });
    try {
      final taken = await ref
          .read(playersListProvider.notifier)
          .isNameTaken(name);
      if (!_usable) return;
      if (taken) {
        setState(
          () => _nameError =
              'Un joueur nommé « $name » existe déjà. Modifiez légèrement le nom.',
        );
        return;
      }
      await ref
          .read(playersListProvider.notifier)
          .addPlayer(
            name: name,
            nickname: nick.isEmpty ? null : nick,
            avatarUrl: photo,
          );
      if (!mounted || !_usable || ModalRoute.of(context)?.isCurrent != true) {
        return;
      }
      if (createAnother) {
        _clearForm();
      } else {
        _closed = true;
        Navigator.of(context).pop();
      }
    } on Object {
      if (_usable) setState(() => _nameError = 'Ajout impossible. Réessayez.');
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _nicknameController.dispose();
    _nameFocusNode.dispose();
    _nicknameFocusNode.dispose();
    super.dispose();
  }

  InputDecoration _decoration(String example) => InputDecoration(
    hintText: example,
    filled: true,
    fillColor: context.colors.background800,
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: BorderSide(color: context.colors.background700),
    ),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: BorderSide(color: context.colors.background700),
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: BorderSide(color: context.colors.primary500),
    ),
    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 16),
  );

  Widget _error(String message) => Padding(
    padding: const EdgeInsets.only(top: 8),
    child: Semantics(
      liveRegion: true,
      child: Text(
        message,
        style: Theme.of(context).textTheme.bodyMedium
            ?.copyWith(color: context.colors.danger, height: 1.5),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    ref
      ..watch(activeTeamIdProvider)
      ..watch(sharedStatusProvider)
      ..watch(canWriteProvider('members'));
    final keyboard = MediaQuery.viewInsetsOf(context).bottom;
    final keyboardOpen = keyboard > 0;
    final usable = _usable;
    final theme = Theme.of(context).textTheme;
    final colors = context.colors;
    final editable = usable && !_submitting;
    final canSubmit = _canSubmit;
    final stacked = MediaQuery.textScalerOf(context).scale(14) > 18;
    final photo = IconButton(
      tooltip: 'Choisir une photo',
      padding: EdgeInsets.zero,
      constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
      onPressed: usable && !_submitting && !_picking
          ? () => unawaited(_pickImage())
          : null,
      icon: CircleAvatar(
        radius: 24,
        backgroundColor: colors.background800,
        backgroundImage: _imageBytes == null ? null : MemoryImage(_imageBytes!),
        child: _picking
            ? const SizedBox(
                width: 24,
                height: 24,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : _imageBytes == null
            ? Icon(Remix.camera_line, color: colors.primary500, size: 24)
            : null,
      ),
    );
    final title = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Ajouter à l’effectif',
          style: theme.titleLarge?.copyWith(
            fontWeight: FontWeight.w700,
            height: 1.5,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'Ajout rapide en série',
          style: theme.bodyMedium?.copyWith(
            color: colors.foreground400,
            height: 1.5,
          ),
        ),
      ],
    );
    final tools = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (keyboardOpen)
          IconButton(
            tooltip: 'Masquer le clavier',
            icon: const Icon(Remix.keyboard_line),
            onPressed: () => FocusManager.instance.primaryFocus?.unfocus(),
          ),
        IconButton(
          tooltip: 'Annuler',
          icon: const Icon(Remix.close_line),
          onPressed: _submitting || _picking ? null : _dismiss,
        ),
      ],
    );
    final next = Tooltip(
      message: _createAnotherLabel,
      excludeFromSemantics: true,
      child: OutlinedButton.icon(
        onPressed: canSubmit
            ? () => unawaited(_submit(createAnother: true))
            : null,
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(48, 52),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 16),
          textStyle: theme.labelLarge?.copyWith(
            fontWeight: FontWeight.w700,
            height: 1.5,
          ),
          foregroundColor: colors.primary500,
          side: BorderSide(color: colors.background700),
        ),
        icon: const Icon(Remix.add_line, size: 20),
        label: const Text(
          'Créer et suivant',
          semanticsLabel: _createAnotherLabel,
          textAlign: TextAlign.center,
        ),
      ),
    );
    final create = PrimaryButton(
      label: _submitting ? 'Création…' : 'Créer',
      isLoading: _submitting,
      onPressed: canSubmit
          ? () => unawaited(_submit(createAnother: false))
          : null,
    );
    return ConstrainedBox(
      constraints: BoxConstraints(
        maxWidth: 640,
        maxHeight: MediaQuery.sizeOf(context).height * 0.95,
      ),
      child: Container(
        key: const ValueKey('player-form-surface'),
        decoration: BoxDecoration(
          color: colors.background900,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          border: Border.all(color: colors.background700),
        ),
        padding: EdgeInsets.fromLTRB(
          16,
          12,
          16,
          keyboard + (keyboardOpen ? 12 : 24),
        ),
        child: SafeArea(
          top: false,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: colors.background700,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                if (!_contextMatches) ...[
                  Text(
                    _groupId == null
                        ? 'Choisissez un groupe avant d’ajouter un joueur.'
                        : 'Le groupe ou vos droits ont changé. Rouvrez le formulaire.',
                    style: theme.bodyMedium?.copyWith(
                      color: colors.foreground400,
                      height: 1.5,
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
                if (stacked) ...[
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(child: title),
                      tools,
                    ],
                  ),
                  const SizedBox(height: 8),
                  photo,
                ] else
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      photo,
                      const SizedBox(width: 12),
                      Expanded(child: title),
                      tools,
                    ],
                  ),
                if (_imageBytes != null) ...[
                  const SizedBox(height: 8),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                      style: TextButton.styleFrom(
                        minimumSize: const Size(48, 48),
                      ),
                      onPressed: usable && !_submitting && !_picking
                          ? _removePhoto
                          : null,
                      icon: const Icon(Remix.delete_bin_line, size: 18),
                      label: const Text('Retirer la photo'),
                    ),
                  ),
                ],
                if (_photoError != null) _error(_photoError!),
                if (_picking) ...[
                  const SizedBox(height: 8),
                  Semantics(
                    liveRegion: true,
                    child: Text(
                      'Préparation de la photo…',
                      style: theme.bodyMedium,
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                Text(
                  'Nom ou prénom affiché *',
                  style: theme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                    height: 1.5,
                  ),
                ),
                const SizedBox(height: 8),
                Semantics(
                  label: 'Nom (obligatoire)',
                  child: TextField(
                    controller: _nameController,
                    focusNode: _nameFocusNode,
                    autofocus: true,
                    enabled: editable,
                    textCapitalization: TextCapitalization.words,
                    textInputAction: TextInputAction.next,
                    decoration: _decoration('Karim Benali'),
                    onChanged: (_) => setState(() => _nameError = null),
                    onSubmitted: (_) {
                      if (_usable && !_submitting) {
                        _nicknameFocusNode.requestFocus();
                      }
                    },
                  ),
                ),
                if (_nameError != null) _error(_nameError!),
                const SizedBox(height: 16),
                Text(
                  'Surnom (facultatif)',
                  style: theme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                    height: 1.5,
                  ),
                ),
                const SizedBox(height: 8),
                Semantics(
                  label: 'Surnom (facultatif)',
                  child: TextField(
                    controller: _nicknameController,
                    focusNode: _nicknameFocusNode,
                    enabled: editable,
                    textCapitalization: TextCapitalization.words,
                    textInputAction: TextInputAction.done,
                    decoration: _decoration('Kaka'),
                    onSubmitted: (_) => unawaited(_submit(createAnother: true)),
                  ),
                ),
                if (_added > 0) ...[
                  const SizedBox(height: 12),
                  Semantics(
                    liveRegion: true,
                    child: Text(
                      '$_added ${_added == 1 ? 'joueur ajouté' : 'joueurs ajoutés'}',
                      style: theme.bodyMedium?.copyWith(
                        color: colors.primary500,
                        height: 1.5,
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                if (stacked) ...[
                  next,
                  const SizedBox(height: 12),
                  create,
                ] else
                  IntrinsicHeight(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(child: next),
                        const SizedBox(width: 12),
                        Expanded(child: create),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
