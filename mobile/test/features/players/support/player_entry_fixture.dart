import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

// The platform fake exercises image_picker without a device or filesystem.
// ignore: depend_on_referenced_packages
import 'package:image_picker_platform_interface/image_picker_platform_interface.dart';
import 'package:statoo/core/data/app_database.dart';
import 'package:statoo/features/players/data/players_repository.dart';
import 'package:statoo/features/players/domain/player.dart';
import 'package:statoo/features/shared/data/shared_service.dart';

final entryDate = DateTime(2026, 12, 22);
Player entryPlayer(
  String id,
  String group,
  String name, {
  bool active = true,
  String? photo,
}) => Player(
  id: id,
  teamId: group,
  name: name,
  isActive: active,
  avatarUrl: photo,
  createdAt: entryDate,
  updatedAt: entryDate,
);
final Uint8List validEntryPhoto = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR4nGP4z8DwHwAFAAH/iZk9HQAAAABJRU5ErkJggg==',
);

class EntryRepository implements PlayersRepository {
  final players = <Player>[];
  final created =
      <({String name, String? nickname, String? photo, String group})>[];
  final lookups = <String>[];
  bool failCheck = false;
  bool failCreate = false;
  Completer<bool>? checkGate;
  Completer<void>? createGate;
  @override
  Future<List<Player>> getPlayers({String? teamId}) async =>
      players.where((p) => p.teamId == teamId).toList();
  @override
  Future<bool> isNameTaken({
    required String name,
    required String teamId,
    String? excludePlayerId,
  }) async {
    lookups.add(teamId);
    if (failCheck) throw StateError('PRIVATE duplicate database detail');
    if (checkGate != null) return await checkGate!.future;
    return players.any(
      (p) =>
          p.teamId == teamId &&
          p.id != excludePlayerId &&
          p.name.trim().toLowerCase() == name.trim().toLowerCase(),
    );
  }

  @override
  Future<Player> createPlayer({
    required String name,
    String? nickname,
    String? avatarUrl,
    String? teamId,
  }) async {
    created.add((
      name: name,
      nickname: nickname,
      photo: avatarUrl,
      group: teamId!,
    ));
    await createGate?.future;
    if (failCreate) throw StateError('PRIVATE storage path');
    final p = entryPlayer(
      'created-${created.length}',
      teamId,
      name,
      photo: avatarUrl,
    ).copyWith(nickname: nickname);
    players.add(p);
    return p;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => throw StateError(
    'Unexpected repository operation: ${invocation.memberName}',
  );
}

class EntryService extends SharedService {
  EntryService() : super(AppDatabase.instance);
  Completer<void>? permissionGate;
  bool deny = false;
  final checks = <String>[];
  @override
  Future<void> requireWrite(
    String group,
    String domain, {
    String? sessionId,
  }) async {
    checks.add('$group:$domain');
    await permissionGate?.future;
    if (deny || !canWrite(group, domain)) {
      throw StateError('PRIVATE permission response');
    }
  }
}

class EntryGallery extends ImagePickerPlatform {
  XFile? file;
  Error? error;
  Completer<XFile?>? gate;
  int calls = 0;
  @override
  Future<XFile?> getImageFromSource({
    required ImageSource source,
    ImagePickerOptions options = const ImagePickerOptions(),
  }) async {
    calls++;
    if (error != null) throw error!;
    if (gate != null) return await gate!.future;
    return file;
  }

  void valid() => file = XFile.fromData(
    Uint8List.fromList(validEntryPhoto),
    mimeType: 'image/png',
    name: 'photo.png',
  );
}
