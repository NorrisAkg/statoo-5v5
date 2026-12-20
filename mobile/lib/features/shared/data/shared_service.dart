import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:sqflite/sqflite.dart';

import '../../../core/data/app_database.dart';
import '../../../core/data/occurrence_registry.dart';
import '../../../core/data/shared_http.dart';
import '../domain/group_id.dart';
import '../domain/sync_status.dart';
import 'collective_access_key.dart';

class SharedService {
  SharedService(this.database, {FlutterSecureStorage? storage})
    : storage = storage ?? const FlutterSecureStorage();
  final AppDatabase database;
  final FlutterSecureStorage storage;
  Map<String, dynamic>? identity;
  Map<String, dynamic>? snapshot;
  String? syncWarning;
  String? baseUrl;
  String? token;
  String? get accountId => (identity?['account'] as Map?)?['id'] as String?;
  String? get groupId => identity?['group_id'] as String?;
  List<String> get roles =>
      ((identity?['account'] as Map?)?['roles'] as List?)?.cast<String>() ??
      const [];
  bool get connected => identity != null;
  final Set<String> protectedGroups = {};
  bool get identityValid {
    final expiry = DateTime.tryParse('${identity?['expires_at'] ?? ''}');
    return expiry != null && DateTime.now().toUtc().isBefore(expiry.toUtc());
  }

  bool canWrite(String? group, String domain) =>
      group != null &&
      ((!protectedGroups.contains(group) && group != groupId) ||
          (connected && group == groupId && identityValid && permits(domain)));
  bool permits(String domain) =>
      (identity?['account'] as Map?)?['shared'] != true &&
      roles.any(
        (r) =>
            (domain == 'sport'
                    ? ['ADMIN', 'PDT', 'VP', 'SG', 'SGA']
                    : domain == 'finance_settings'
                    ? ['ADMIN', 'TR', 'TGA']
                    : domain == 'finance'
                    ? ['TR', 'TGA']
                    : ['ADMIN'])
                .contains(r),
      );
  Timer? _timer;
  bool _syncing = false;
  int _connectionGeneration = 0;
  Future<void> _connectionStorage = Future<void>.value();
  void Function()? onChanged;
  final _syncChanges = StreamController<int>.broadcast();
  Stream<int> get syncChanges => _syncChanges.stream;
  int _syncRevision = 0;
  String get _syncScope =>
      jsonEncode([_connectionGeneration, groupId, accountId]);
  String? _successfulScope;
  String? _runningScope;
  final Map<String, SyncStatus> _outboxStatus = {};

  SyncStatus syncStatusFor(String? group) {
    if (group == null) return SyncStatus.local;
    if (group != groupId || !connected) {
      return protectedGroups.contains(group)
          ? SyncStatus.reconnect
          : SyncStatus.local;
    }
    if (!identityValid) return SyncStatus.reconnect;
    if (_runningScope == _syncScope) return SyncStatus.syncing;
    if (_outboxStatus[_syncScope] == SyncStatus.review) {
      return SyncStatus.review;
    }
    if (syncWarning != null) return SyncStatus.retry;
    if (_outboxStatus[_syncScope] == SyncStatus.pending) {
      return SyncStatus.pending;
    }
    return _successfulScope == _syncScope
        ? SyncStatus.upToDate
        : SyncStatus.unverified;
  }

  void _notifySync() {
    if (!_syncChanges.isClosed) _syncChanges.add(++_syncRevision);
  }

  void dispose() {
    _timer?.cancel();
    unawaited(_syncChanges.close());
  }

  // Serialize credential writes/deletion so an in-flight save cannot undo logout.
  Future<void> _updateConnectionStorage(Future<void> Function() action) {
    final operation = _connectionStorage.then((_) => action());
    _connectionStorage = operation.catchError((Object _) {});
    return operation;
  }

  Future<void> load() async {
    final generation = _connectionGeneration;
    final localDb = await database.database;
    final sharedGroups = await localDb.query(
      'meta',
      where: 'substr(key,1,13) = ?',
      whereArgs: ['shared_group_'],
    );
    protectedGroups.addAll(
      sharedGroups.map((r) => (r['key']! as String).substring(13)),
    );
    final value = await storage.read(key: 'statoo_connection');
    if (generation != _connectionGeneration) return;
    if (value != null) {
      final saved = jsonDecode(value) as Map<String, dynamic>;
      identity = saved['identity'] as Map<String, dynamic>;
      baseUrl = saved['url'] as String;
      token = saved['token'] as String;
      final db = await database.database;
      final rows = await db.query(
        'meta',
        where: 'key = ?',
        whereArgs: ['shared_snapshot_$groupId'],
      );
      if (generation != _connectionGeneration) return;
      if (rows.isNotEmpty) {
        snapshot =
            jsonDecode(rows.single['value']! as String) as Map<String, dynamic>;
      }
      await _refreshSyncWarning(db);
      if (generation != _connectionGeneration) return;
      startAutomaticSync();
    }
    _notifySync();
  }

  Future<Map<String, dynamic>> request(
    String method,
    String path, [
    Object? body,
  ]) async {
    return await sendSharedRequest(
      method,
      Uri.parse('$baseUrl${path.replaceAll('#', '%23')}'),
      token,
      body,
    );
  }

  Future<void> joinReadonly(String url, String group, String inviteCode) =>
      _authenticateWith(url, '/groups/join-readonly', {
        'group_id': normalizeGroupId(group),
        'invite_code': inviteCode.trim(),
      });

  Future<Map<String, dynamic>> rotateReadonlyInvite() async {
    final result = await request('POST', '/groups/$groupId/readonly-invite');
    await synchronize();
    return result;
  }

  Future<Map<String, dynamic>> revokeReadonlyInvite() async {
    final result = await request('DELETE', '/groups/$groupId/readonly-invite');
    await synchronize();
    return result;
  }

  Future<void> connect(
    String url,
    String group,
    String username,
    String password, {
    Map<String, dynamic>? registration,
  }) => _authenticateWith(
    url,
    registration == null ? '/auth/login' : '/groups',
    registration ??
        {
          'group_id': normalizeGroupId(group),
          'username': username,
          'password': password,
        },
  );

  /// Authenticate without replacing the transport of the current connection.
  /// In particular, the current group's bearer token must never accompany login.
  Future<Map<String, dynamic>> requestAuthentication(
    String url,
    String path,
    Map<String, dynamic> body,
  ) => sendSharedRequest('POST', Uri.parse('$url$path'), null, body);

  Future<void> _authenticateWith(
    String url,
    String path,
    Map<String, dynamic> body,
  ) async {
    final uri = Uri.parse(url.trim());
    if (uri.scheme != 'https' &&
        !(uri.scheme == 'http' &&
            ['localhost', '127.0.0.1', '10.0.2.2'].contains(uri.host))) {
      throw const FormatException(
        'Utilisez une adresse HTTPS (HTTP seulement en développement local).',
      );
    }
    final generation = ++_connectionGeneration;
    void requireCurrentConnection() {
      if (generation != _connectionGeneration) {
        throw StateError('Connexion annulée.');
      }
    }

    final targetUrl = url.trim().replaceAll(RegExp(r'/+$'), '');
    final result = await requestAuthentication(targetUrl, path, body);
    requireCurrentConnection();
    final nextToken = result['token'];
    final nextGroup = result['group_id'];
    if (nextToken is! String ||
        nextToken.isEmpty ||
        nextGroup is! String ||
        nextGroup.isEmpty) {
      throw const FormatException('Réponse de connexion invalide.');
    }
    // Publish the accepted identity and its transport together. A refused or
    // superseded attempt has not changed the current connection or its storage.
    baseUrl = targetUrl;
    token = nextToken;
    identity = result;
    snapshot = null;
    syncWarning = null;
    final saved = jsonEncode({
      'identity': result,
      'url': baseUrl,
      'token': token,
    });
    await _updateConnectionStorage(() async {
      if (generation != _connectionGeneration) return;
      await storage.write(key: 'statoo_connection', value: saved);
    });
    requireCurrentConnection();
    protectedGroups.add(groupId!);
    final db = await database.database;
    requireCurrentConnection();
    await db.insert('meta', {
      'key': 'shared_group_$groupId',
      'value': '1',
    }, conflictAlgorithm: ConflictAlgorithm.replace);
    await synchronize();
    requireCurrentConnection();
    startAutomaticSync();
  }

  Future<Map<String, dynamic>> recover({
    required String url,
    required String groupId,
    required String username,
    required String recoveryCode,
    required String newPassword,
    required String newRecoveryCode,
  }) async {
    final uri = Uri.tryParse(url.trim());
    if (uri == null ||
        (uri.scheme != 'https' &&
            !(uri.scheme == 'http' &&
                ['localhost', '127.0.0.1', '10.0.2.2'].contains(uri.host)))) {
      throw const FormatException(
        'Utilisez une adresse HTTPS (HTTP seulement en développement local).',
      );
    }
    final cleanUrl = url.trim().replaceAll(RegExp(r'/+$'), '');
    final payload = <String, dynamic>{
      'group_id': normalizeGroupId(groupId),
      'username': username.trim(),
      'recovery_code': recoveryCode,
      'new_password': newPassword,
      'new_recovery_code': newRecoveryCode,
    };
    return await sendSharedRequest(
      'POST',
      Uri.parse('$cleanUrl/auth/recover'),
      null,
      payload,
    );
  }

  Future<void> establishSession(String url, Map<String, dynamic> result) async {
    final generation = ++_connectionGeneration;
    void requireCurrentConnection() {
      if (generation != _connectionGeneration) {
        throw StateError('Connexion annulée.');
      }
    }

    baseUrl = url.trim().replaceAll(RegExp(r'/+$'), '');
    token = result['token'] as String;
    identity = result;

    final saved = jsonEncode({
      'identity': result,
      'url': baseUrl,
      'token': token,
    });
    await _updateConnectionStorage(() async {
      if (generation != _connectionGeneration) return;
      await storage.write(key: 'statoo_connection', value: saved);
    });
    requireCurrentConnection();

    final currentGroupId = groupId;
    if (currentGroupId != null) {
      protectedGroups.add(currentGroupId);
      final db = await database.database;
      requireCurrentConnection();
      await db.insert('meta', <String, Object?>{
        'key': 'shared_group_$currentGroupId',
        'value': '1',
      }, conflictAlgorithm: ConflictAlgorithm.replace);
    }

    await synchronize();
    requireCurrentConnection();
    startAutomaticSync();
  }

  void startAutomaticSync() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 45), (_) {
      unawaited(synchronize().catchError((Object _) {}));
    });
  }

  Future<void> disconnect() async {
    var accessKey = collectiveAccessKey(baseUrl, groupId, accountId);
    if (groupId != null) protectedGroups.add(groupId!);
    // Capture the old transport context before clearing it. Revocation is best
    // effort; local logout must also complete when the server never responds.
    if (connected) {
      unawaited(() async {
        try {
          await request('POST', '/auth/logout');
        } on Object {
          // No credential is retained for retrying a remote logout.
        }
      }());
    }
    _connectionGeneration++;
    _timer?.cancel();
    identity = null;
    token = null;
    baseUrl = null;
    snapshot = null;
    syncWarning = null;
    _successfulScope = null;
    _notifySync();
    await _updateConnectionStorage(() async {
      try {
        // Initial loading may not have populated the in-memory identity yet.
        if (accessKey == null) {
          final value = await storage.read(key: 'statoo_connection');
          if (value != null) {
            final saved = jsonDecode(value) as Map<String, dynamic>;
            final savedIdentity = saved['identity'] as Map<String, dynamic>;
            accessKey = collectiveAccessKey(
              saved['url'] as String?,
              savedIdentity['group_id'] as String?,
              (savedIdentity['account'] as Map?)?['id'] as String?,
            );
          }
        }
      } finally {
        await storage.delete(key: 'statoo_connection');
      }
    });
    if (accessKey != null) {
      final values = await storage.readAll();
      for (final key
          in values.keys
              .where(
                (k) => k == accessKey || k.startsWith('${accessKey}_manager_'),
              )
              .toList()) {
        await storage.delete(key: key);
      }
    }
    onChanged?.call();
  }

  Future<void> requireWrite(
    String group,
    String domain, {
    String? sessionId,
  }) async {
    // Existing personal groups remain usable until explicitly connected to the service.
    final localDb = await database.database;
    final marker = await localDb.query(
      'meta',
      where: 'key = ?',
      whereArgs: ['shared_group_$group'],
    );
    if (marker.isNotEmpty) protectedGroups.add(group);
    if (!protectedGroups.contains(group) && group != groupId) {
      if (connected) {
        final local = await localDb.query(
          'teams',
          columns: ['id'],
          where: 'id = ?',
          whereArgs: [group],
        );
        if (local.isEmpty) {
          throw StateError('Groupe local introuvable ou autre groupe partagé.');
        }
      }
      return;
    }
    if (!connected) {
      if (protectedGroups.contains(group)) {
        throw StateError('Reconnectez-vous pour modifier ce groupe partagé.');
      }
      return;
    }
    if (!identityValid) {
      throw StateError('Connexion expirée ; reconnectez-vous en ligne.');
    }
    if (group != groupId || !permits(domain)) {
      throw StateError('Vous ne disposez pas du rôle requis.');
    }
    if (sessionId != null) {
      final db = await database.database;
      final owner = await db.query(
        'meta',
        where: 'key = ?',
        whereArgs: ['shared_owner_${domain}_$sessionId'],
      );
      if (owner.isNotEmpty && owner.single['value'] != accountId) {
        throw StateError('Cette séance a un autre responsable.');
      }
    }
  }

  String operationId() {
    final random = Random.secure();
    return List.generate(
      16,
      (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0'),
    ).join();
  }

  Future<void> enqueue(
    DatabaseExecutor db,
    String group,
    String domain,
    String sessionId,
    Map<String, dynamic> payload, {
    String reason = '',
  }) async {
    if (!connected || group != groupId) return;
    final scope = _syncScope;
    final actor = accountId;
    void requireCurrent() {
      if (_syncScope != scope || !connected) {
        throw StateError('Connexion modifiée pendant la saisie.');
      }
    }

    final day =
        (domain == 'finance'
                ? payload['played_at']
                : (payload['session'] as Map)['played_at'])
            as String;
    final identity = await reserveOccurrence(
      db,
      group,
      sessionId,
      DateTime.parse(day),
    );
    final occurrence = identity.reference;
    final revisionRows = await db.query(
      'meta',
      where: 'key = ?',
      whereArgs: ['shared_revision_${domain}_$sessionId'],
    );
    final generationRows = await db.query(
      'meta',
      where: 'key = ?',
      whereArgs: ['shared_generation_${domain}_$sessionId'],
    );
    requireCurrent();
    final waiting = await db.query(
      'meta',
      where: 'substr(key,1,7) = ?',
      whereArgs: ['outbox_'],
    );
    requireCurrent();
    for (final row in waiting) {
      final old = jsonDecode(row['value']! as String) as Map;
      if (old['status'] == 'pending' &&
          old['attempted'] != true &&
          old['actor'] == actor &&
          old['domain'] == domain &&
          old['group_id'] == group &&
          old['local_session_id'] == sessionId) {
        await db.delete('meta', where: 'key = ?', whereArgs: [row['key']]);
      }
    }
    if (domain == 'finance') {
      await db.insert('meta', {
        'key': 'shared_finance_alias_${group}_$occurrence',
        'value': sessionId,
      }, conflictAlgorithm: ConflictAlgorithm.ignore);
    }
    requireCurrent();
    final id = operationId();
    await db.insert('meta', {
      'key': 'outbox_$id',
      'value': jsonEncode({
        'operation_id': id,
        'occurrence_id': occurrence,
        'domain': domain,
        'base_revision': revisionRows.isEmpty
            ? 0
            : int.parse(revisionRows.single['value']! as String),
        'generation': generationRows.isEmpty
            ? 0
            : int.parse(generationRows.single['value']! as String),
        'payload': payload,
        'reason': reason.isEmpty ? 'Saisie de séance' : reason,
        'local_session_id': sessionId,
        'group_id': group,
        'status': 'pending',
        'actor': actor,
      }),
    }, conflictAlgorithm: ConflictAlgorithm.abort);
    await db.insert('meta', {
      'key': 'shared_owner_${domain}_$sessionId',
      'value': actor,
    }, conflictAlgorithm: ConflictAlgorithm.ignore);
    if (_syncScope == scope) {
      _outboxStatus[scope] = SyncStatus.pending;
      _notifySync();
    }
  }

  Future<void> queueSport(
    String group,
    String sessionId, {
    bool cancelled = false,
  }) async {
    if (!connected || group != groupId) return;
    final db = await database.database;
    final sessionRows = await db.query(
      'sessions',
      where: 'id = ? AND team_id = ?',
      whereArgs: [sessionId, group],
    );
    if (sessionRows.isEmpty) return;
    final parts = await db.query(
      'participations',
      where: 'session_id = ?',
      whereArgs: [sessionId],
    );
    final row = Map<String, dynamic>.from(sessionRows.single);
    if (cancelled) row['status'] = 'CANCELLED';
    final active = await db.query(
      'meta',
      where: 'key = ?',
      whereArgs: ['active_session_id_$group'],
    );
    final isActive =
        !cancelled &&
        row['status'] == 'DRAFT' &&
        active.isNotEmpty &&
        active.single['value'] == sessionId;
    await db.transaction(
      (txn) => enqueue(
        txn,
        group,
        'sport',
        sessionId,
        {
          'session': row,
          'is_active': isActive,
          'participations': cancelled ? <Map<String, dynamic>>[] : parts,
        },
        reason: cancelled
            ? 'Annulation de la séance'
            : 'Actualisation de la séance',
      ),
    );
  }

  Future<void> cancelSport(String group, String sessionId) async {
    final db = await database.database;
    await db.transaction((txn) async {
      final rows = await txn.query(
        'sessions',
        where: 'id = ? AND team_id = ?',
        whereArgs: [sessionId, group],
      );
      if (rows.isEmpty) return;
      final occurrence = await txn.query(
        'meta',
        where: 'key = ?',
        whereArgs: ['shared_occurrence_$sessionId'],
      );
      final alias = occurrence.isEmpty
          ? <Map<String, Object?>>[]
          : await txn.query(
              'meta',
              where: 'key = ?',
              whereArgs: [
                'shared_finance_alias_${group}_${occurrence.single['value']}',
              ],
            );
      final financialId = alias.isEmpty
          ? sessionId
          : alias.single['value']! as String;
      final key = 'finance_point_${group}_$financialId';
      final points = await txn.query(
        'meta',
        where: 'key = ?',
        whereArgs: [key],
      );
      if (points.isNotEmpty) {
        final point = jsonDecode(
          points.single['value']! as String,
        ) as Map<String, dynamic>;
        final lines = (point['lines'] as List<dynamic>)
            .cast<Map<String, dynamic>>();
        if (lines.any(
              (l) =>
                  l['contribution'] != 0 ||
                  l['penalty_paid'] != 0 ||
                  l['penalty_due'] != 0,
            ) ||
            (point['expenses'] as List).isNotEmpty ||
            (point['donations'] as List).isNotEmpty) {
          throw StateError(
            'Le trésorier doit corriger le point financier avant l’annulation.',
          );
        }
        point['cancelled'] = true;
        await txn.update(
          'meta',
          {'value': jsonEncode(point)},
          where: 'key = ?',
          whereArgs: [key],
        );
      }
      if (connected && group == groupId) {
        await enqueue(txn, group, 'sport', sessionId, {
          'session': {...rows.single, 'status': 'CANCELLED'},
          'participations': <dynamic>[],
        }, reason: 'Annulation de la séance');
      }
      await txn.delete(
        'sessions',
        where: 'id = ? AND team_id = ?',
        whereArgs: [sessionId, group],
      );
      await txn.delete(
        'meta',
        where: 'key = ? AND value = ?',
        whereArgs: ['active_session_id_$group', sessionId],
      );
    });
  }

  Future<void> synchronize() async {
    if (!connected || _syncing) return;
    final generation = _connectionGeneration;
    final scope = _syncScope;
    bool isCurrent() =>
        connected && scope == _syncScope && generation == _connectionGeneration;
    _syncing = true;
    _runningScope = scope;
    _notifySync();
    try {
      final db = await database.database;
      if (!isCurrent()) return;
      final firstSnapshot = await request('GET', '/groups/$groupId');
      if (!isCurrent()) return;
      snapshot = firstSnapshot;
      identity!['account'] = snapshot!['account'];
      await importSnapshot(snapshot!);
      if (!isCurrent()) return;
      final pending = await db.query(
        'meta',
        where: 'substr(key,1,7) = ?',
        whereArgs: ['outbox_'],
        orderBy: 'rowid',
      );
      final refusedDocuments = <String>{};
      var processedOutbox = false;
      for (final row in pending) {
        if (!isCurrent()) return;
        final event =
            jsonDecode(row['value']! as String) as Map<String, dynamic>;
        final documentKey = '${event['domain']}:${event['occurrence_id']}';
        if (event['status'] != 'pending' ||
            refusedDocuments.contains(documentKey) ||
            event['group_id'] != groupId ||
            event['actor'] != accountId) {
          continue;
        }
        processedOutbox = true;
        if (event['attempted'] != true) {
          final rows = await db.query(
            'meta',
            where: 'key = ?',
            whereArgs: [
              'shared_revision_${event['domain']}_${event['local_session_id']}',
            ],
          );
          if (!isCurrent()) return;
          if (rows.isNotEmpty) {
            event['base_revision'] = int.parse(rows.single['value']! as String);
          }
          event['attempted'] = true;
          await db.update(
            'meta',
            {'value': jsonEncode(event)},
            where: 'key = ?',
            whereArgs: [row['key']],
          );
        }
        final wire = Map<String, dynamic>.from(event)
          ..remove('local_session_id')
          ..remove('group_id')
          ..remove('status')
          ..remove('actor')
          ..remove('attempted')
          ..remove('error')
          ..remove('error_status');
        Map<String, dynamic> result;
        if (!isCurrent()) return;
        try {
          result = await request('POST', '/groups/$groupId/sync', wire);
        } on Object catch (error) {
          if (!isCurrent()) return;
          final apiError = error is SharedApiException ? error : null;
          final activeConflict =
              apiError?.statusCode == 409 &&
              apiError?.code == 'active_session_conflict' &&
              event['domain'] == 'sport' &&
              (event['payload'] as Map)['is_active'] == true;
          final permanent =
              apiError != null &&
              const [
                400,
                403,
                404,
                409,
                410,
                422,
              ].contains(apiError.statusCode);
          event['status'] = activeConflict
              ? 'blocked'
              : permanent
              ? 'rejected'
              : 'pending';
          event['error'] = apiError?.message ?? '$error';
          if (apiError != null) {
            event['error_status'] = apiError.statusCode;
          } else {
            event.remove('error_status');
          }
          await db.update(
            'meta',
            {'value': jsonEncode(event)},
            where: 'key = ?',
            whereArgs: [row['key']],
          );
          if (!isCurrent()) return;
          if (!permanent) rethrow;
          refusedDocuments.add(documentKey);
          continue;
        }
        if (!isCurrent()) return;
        event
          ..['status'] = result['status']
          ..remove('error')
          ..remove('error_status');
        await db.update(
          'meta',
          {'value': jsonEncode(event)},
          where: 'key = ?',
          whereArgs: [row['key']],
        );
        if (!isCurrent()) return;
        if (result['status'] == 'conflict' && event['domain'] == 'sport') {
          await db.update(
            'sessions',
            {'status': 'DRAFT'},
            where: 'id = ? AND team_id = ?',
            whereArgs: [event['local_session_id'], groupId],
          );
        }
        if (result['status'] == 'accepted') {
          await db.insert('meta', {
            'key':
                'shared_revision_${event['domain']}_${event['local_session_id']}',
            'value': '${result['revision']}',
          }, conflictAlgorithm: ConflictAlgorithm.replace);
        }
      }
      final previousWarning = syncWarning;
      await _refreshSyncWarning(db);
      if (!isCurrent()) return;
      if (processedOutbox) {
        final finalSnapshot = await request('GET', '/groups/$groupId');
        if (!isCurrent()) return;
        snapshot = finalSnapshot;
        identity!['account'] = snapshot!['account'];
      }
      final saved = jsonEncode({
        'identity': identity,
        'url': baseUrl,
        'token': token,
      });
      await _updateConnectionStorage(() async {
        if (!isCurrent()) return;
        await storage.write(key: 'statoo_connection', value: saved);
      });
      if (!isCurrent()) return;
      if (processedOutbox) {
        await importSnapshot(snapshot!);
      } else if (syncWarning != previousWarning) {
        onChanged?.call();
      }
      if (!isCurrent()) return;
      await _refreshSyncWarning(db);
      if (!isCurrent()) return;
      _successfulScope = scope;
    } on Object catch (error) {
      if (isCurrent()) {
        syncWarning = '$error';
        onChanged?.call();
        rethrow;
      }
    } finally {
      _syncing = false;
      if (_runningScope == scope) _runningScope = null;
      _notifySync();
    }
  }

  Future<void> _refreshSyncWarning(DatabaseExecutor db) async {
    final generation = _connectionGeneration;
    final rows = await db.query(
      'meta',
      where: 'substr(key,1,7) = ?',
      whereArgs: ['outbox_'],
      orderBy: 'rowid DESC',
    );
    final scope = _syncScope;
    final latest = <String, Map<String, dynamic>>{};
    final current = rows
        .map(
          (row) => jsonDecode(row['value']! as String) as Map<String, dynamic>,
        )
        .where(
          (event) =>
              event['group_id'] == groupId && event['actor'] == accountId,
        )
        .toList();
    final latestStatuses = <String, String>{};
    for (final event in current) {
      latestStatuses.putIfAbsent(
        '${event['domain']}:${event['occurrence_id']}',
        () => '${event['status']}',
      );
    }
    if (generation == _connectionGeneration && scope == _syncScope) {
      _outboxStatus[scope] =
          latestStatuses.values.any(
            (s) => const ['blocked', 'rejected', 'conflict'].contains(s),
          )
          ? SyncStatus.review
          : current.any((e) => e['status'] == 'pending')
          ? SyncStatus.pending
          : SyncStatus.upToDate;
    }
    for (final row in rows) {
      final event = jsonDecode(row['value']! as String) as Map<String, dynamic>;
      if (event['group_id'] == groupId && event['actor'] == accountId) {
        // A queued correction is not yet an acknowledgement of an older refusal.
        if (event['status'] == 'pending' && event['error'] == null) continue;
        latest.putIfAbsent(
          '${event['domain']}:${event['occurrence_id']}',
          () => event,
        );
      }
    }
    final blocked = latest.values.where(
      (event) =>
          event['status'] == 'blocked' ||
          event['status'] == 'rejected' ||
          (event['status'] == 'pending' && event['error'] != null),
    );
    if (generation != _connectionGeneration) return;
    syncWarning = blocked.isEmpty ? null : '${blocked.first['error']}';
  }

  Set<String> _unpublishedDocuments(
    List<Map<String, Object?>> rows,
    String? group,
  ) {
    final latest = <String, Map<String, dynamic>>{};
    for (final row in rows) {
      final event = jsonDecode(row['value']! as String) as Map<String, dynamic>;
      if (event['group_id'] != group) continue;
      latest[jsonEncode([
            event['actor'],
            event['domain'],
            event['occurrence_id'],
          ])] =
          event;
    }
    return latest.values
        .where(
          (event) =>
              event['status'] == 'pending' || event['status'] == 'rejected',
        )
        .map((event) => '${event['domain']}:${event['occurrence_id']}')
        .toSet();
  }

  Future<void> importSnapshot(Map<String, dynamic> data) async {
    final groupId = this.groupId;
    Object activityValue(Object? value) =>
        value is bool ? (value ? 1 : 0) : value ?? 1;
    final db = await database.database;
    await db.transaction((txn) async {
      // Keep the server baseline separate from the editable local roster. Read it
      // inside the same transaction as the merge, before replacing the snapshot.
      final previous = await txn.query(
        'meta',
        where: 'key = ?',
        whereArgs: ['shared_snapshot_$groupId'],
      );
      final previousMembers = <String, Map<String, dynamic>>{};
      if (previous.isNotEmpty) {
        final baseline = jsonDecode(previous.single['value']! as String) as Map;
        for (final member in baseline['members'] as List) {
          final row = Map<String, dynamic>.from(member as Map);
          previousMembers[row['id'] as String] = row;
        }
      }
      await txn.insert('teams', {
        'id': groupId,
        'name': data['name'],
        'format': '5v5',
        'created_at': DateTime.now().toIso8601String(),
      }, conflictAlgorithm: ConflictAlgorithm.ignore);
      if (data['short_name'] is String) {
        await txn.insert('meta', {
          'key': 'team_short_name_$groupId',
          'value': data['short_name'],
        }, conflictAlgorithm: ConflictAlgorithm.replace);
      }
      await txn.insert('meta', {
        'key': 'shared_snapshot_$groupId',
        'value': jsonEncode(data),
      }, conflictAlgorithm: ConflictAlgorithm.replace);
      final settings = data['financial_settings'] as Map?;
      final sportSettings = data['sport_settings'] as Map?;
      if (sportSettings != null) {
        final minimum = sportSettings['min_players_per_session'];
        if (minimum is! int || minimum < 2 || minimum > 30) {
          throw StateError('Minimum de joueurs du groupe invalide.');
        }
        await txn.insert('meta', {
          'key': 'min_players_per_session_$groupId',
          'value': '$minimum',
        }, conflictAlgorithm: ConflictAlgorithm.replace);
      }
      if (settings != null) {
        await txn.insert('meta', {
          'key': 'finance_rate_$groupId',
          'value': '${settings['contribution']}',
        }, conflictAlgorithm: ConflictAlgorithm.replace);
        await txn.insert('meta', {
          'key': 'finance_late_penalty_$groupId',
          'value': '${settings['late_penalty']}',
        }, conflictAlgorithm: ConflictAlgorithm.replace);
      }
      for (final member in data['members'] as List<dynamic>) {
        final row = Map<String, dynamic>.from(member as Map)
          ..removeWhere(
            (key, _) => !{
              'id',
              'name',
              'nickname',
              'avatar_url',
              'is_active',
              'created_at',
              'updated_at',
            }.contains(key),
          );
        row
          ..['team_id'] = groupId
          ..putIfAbsent('nickname', () => null)
          ..putIfAbsent('avatar_url', () => null)
          ..['is_active'] = activityValue(row['is_active'])
          ..putIfAbsent('created_at', () => DateTime.now().toIso8601String())
          ..putIfAbsent('updated_at', () => row['created_at']);
        final existing = await txn.query(
          'players',
          where: 'id = ?',
          whereArgs: [row['id']],
        );
        if (existing.isNotEmpty && existing.single['team_id'] != groupId) {
          throw StateError('Identifiant de membre d’un autre groupe.');
        }
        if (existing.isEmpty) {
          await txn.insert('players', row);
        } else {
          final baseline = previousMembers[row['id']];
          var hasLocalChanges = false;
          if (baseline != null) {
            for (final field in [
              'name',
              'nickname',
              'avatar_url',
              'is_active',
            ]) {
              final oldValue = field == 'is_active'
                  ? activityValue(baseline[field])
                  : baseline[field];
              final localValue = existing.single[field];
              if (localValue != oldValue && localValue != row[field]) {
                row[field] = localValue;
                hasLocalChanges = true;
              }
            }
          }
          if (hasLocalChanges) {
            row['updated_at'] = existing.single['updated_at'];
          }
          await txn.update(
            'players',
            row,
            where: 'id = ?',
            whereArgs: [row['id']],
          );
        }
      }
      final documents = data['documents'] as Map<String, dynamic>;
      for (final entry in (data['obligations'] as Map? ?? {}).entries) {
        if (documents.containsKey('finance:${entry.key}')) continue;
        final reference = entry.key as String;
        final aliases = await txn.query(
          'meta',
          where: 'key = ?',
          whereArgs: ['shared_finance_alias_${groupId}_$reference'],
        );
        final financialId = aliases.isEmpty
            ? 'remote_${groupId}_$reference'
            : aliases.single['value']! as String;
        await txn.insert('meta', {
          'key': 'shared_finance_alias_${groupId}_$reference',
          'value': financialId,
        }, conflictAlgorithm: ConflictAlgorithm.ignore);
        await txn.insert('meta', {
          'key': 'shared_occurrence_$financialId',
          'value': reference,
        }, conflictAlgorithm: ConflictAlgorithm.ignore);
        await txn.insert('meta', {
          'key': 'finance_point_${groupId}_$financialId',
          'value': jsonEncode(entry.value),
        }, conflictAlgorithm: ConflictAlgorithm.ignore);
      }
      final allOutboxRows = await txn.query(
        'meta',
        where: 'substr(key,1,7) = ?',
        whereArgs: ['outbox_'],
        orderBy: 'rowid',
      );
      final unpublishedDocs = _unpublishedDocuments(allOutboxRows, groupId);
      final outboxByDoc = <String, List<(String, Map<String, dynamic>)>>{};
      for (final row in allOutboxRows) {
        final event =
            jsonDecode(row['value']! as String) as Map<String, dynamic>;
        if (event['group_id'] != groupId) continue;
        final key = '${event['domain']}:${event['occurrence_id']}';
        (outboxByDoc[key] ??= []).add((row['key']! as String, event));
      }
      for (final raw in documents.values) {
        final document = raw as Map<String, dynamic>;
        final domain = document['domain'] as String;
        final payload = document['payload'] as Map<String, dynamic>;
        final occurrence = document['occurrence_id'] as String;
        String id;
        if (domain == 'sport') {
          id = (payload['session'] as Map)['id'] as String;
        } else {
          final alias = await txn.query(
            'meta',
            where: 'key = ?',
            whereArgs: ['shared_finance_alias_${groupId}_$occurrence'],
          );
          final matching = documents.values
              .cast<Map<String, dynamic>>()
              .where(
                (v) =>
                    v['domain'] == 'sport' && v['occurrence_id'] == occurrence,
              )
              .firstOrNull;
          id = alias.isNotEmpty
              ? alias.single['value']! as String
              : matching == null
              ? 'remote_${groupId}_$occurrence'
              : ((matching['payload'] as Map<String, dynamic>)['session']
                        as Map<String, dynamic>)['id']
                    as String;
          await txn.insert('meta', {
            'key': 'shared_finance_alias_${groupId}_$occurrence',
            'value': id,
          }, conflictAlgorithm: ConflictAlgorithm.ignore);
        }
        final docKey = '$domain:$occurrence';
        final unpublished = unpublishedDocs.contains(docKey);
        for (final entry
            in outboxByDoc[docKey] ??
                const <(String, Map<String, dynamic>)>[]) {
          final rowKey = entry.$1;
          final event = entry.$2;
          if (event['status'] == 'conflict') {
            final unresolved = (document['candidates'] as List<dynamic>? ?? [])
                .cast<Map<String, dynamic>>()
                .any((c) => c['id'] == event['operation_id']);
            // A later revision signals an explicit decision; retain the original event as history.
            if (!unresolved &&
                (document['revision'] as int) >
                    (event['base_revision'] as int) + 1) {
              event['status'] = 'resolved';
              await txn.update(
                'meta',
                {'value': jsonEncode(event)},
                where: 'key = ?',
                whereArgs: [rowKey],
              );
            }
            if (domain == 'sport' && event['local_session_id'] != id) {
              await txn.update(
                'sessions',
                {'status': 'DRAFT'},
                where: 'id = ? AND team_id = ?',
                whereArgs: [event['local_session_id'], groupId],
              );
            }
          }
        }
        if (unpublished) continue;
        if (domain == 'sport') {
          final session = Map<String, dynamic>.from(payload['session'] as Map)
            ..['team_id'] = groupId;
          final existing = await txn.query(
            'sessions',
            where: 'id = ?',
            whereArgs: [id],
          );
          if (existing.isNotEmpty && existing.single['team_id'] != groupId) {
            throw StateError('Identifiant de séance d’un autre groupe.');
          }
          if (session['status'] == 'CANCELLED') {
            await txn.delete(
              'sessions',
              where: 'id = ? AND team_id = ?',
              whereArgs: [id, groupId],
            );
          } else {
            if (existing.isEmpty) {
              await txn.insert('sessions', session);
            } else {
              await txn.update(
                'sessions',
                session,
                where: 'id = ?',
                whereArgs: [id],
              );
            }
            await txn.delete(
              'participations',
              where: 'session_id = ?',
              whereArgs: [id],
            );
            for (final part in payload['participations'] as List<dynamic>) {
              await txn.insert(
                'participations',
                Map<String, dynamic>.from(part as Map),
              );
            }
          }
        } else {
          await txn.insert('meta', {
            'key': 'finance_point_${groupId}_$id',
            'value': jsonEncode(payload),
          }, conflictAlgorithm: ConflictAlgorithm.replace);
        }
        await txn.insert('meta', {
          'key': 'shared_occurrence_$id',
          'value': occurrence,
        }, conflictAlgorithm: ConflictAlgorithm.replace);
        for (final field in ['owner', 'revision', 'generation']) {
          await txn.insert('meta', {
            'key': 'shared_${field}_${domain}_$id',
            'value': '${document[field]}',
          }, conflictAlgorithm: ConflictAlgorithm.replace);
        }
      }
      if (data.containsKey('active_session_id')) {
        final events = await txn.query(
          'meta',
          where: 'substr(key,1,7) = ?',
          whereArgs: ['outbox_'],
          orderBy: 'rowid',
        );
        final hasPendingSport = _unpublishedDocuments(
          events,
          groupId,
        ).any((key) => key.startsWith('sport:'));
        if (!hasPendingSport) {
          final active = data['active_session_id'] as String?;
          final key = 'active_session_id_$groupId';
          if (active == null) {
            await txn.delete('meta', where: 'key = ?', whereArgs: [key]);
          } else {
            final rows = await txn.query(
              'sessions',
              where: 'id = ? AND team_id = ? AND status = ?',
              whereArgs: [active, groupId, 'DRAFT'],
            );
            if (rows.isNotEmpty) {
              await txn.insert('meta', {
                'key': key,
                'value': active,
              }, conflictAlgorithm: ConflictAlgorithm.replace);
            }
          }
        }
      }
    });
    onChanged?.call();
  }
}
