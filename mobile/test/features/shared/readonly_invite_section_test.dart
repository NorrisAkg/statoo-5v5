import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:statoo/core/data/app_database.dart';
import 'package:statoo/core/data/shared_http_error.dart';
import 'package:statoo/core/theme/app_theme.dart';
import 'package:statoo/features/shared/data/shared_service.dart';
import 'package:statoo/features/shared/presentation/readonly_invite_section.dart';

class _FakeInviteService extends SharedService {
  _FakeInviteService({bool initialEnabled = false, this.errorToThrow})
    : _enabled = initialEnabled,
      super(AppDatabase.instance) {
    identity = {
      'group_id': '#13120987',
      'expires_at': DateTime.now()
          .add(const Duration(days: 1))
          .toIso8601String(),
      'account': {
        'id': 'admin',
        'username': 'admin',
        'shared': false,
        'roles': ['ADMIN', 'MEMBER'],
      },
    };
    snapshot = {
      'name': 'Les Potos 5v5',
      'readonly_invite': {
        'enabled': _enabled,
        'created_at': _enabled ? '2026-11-22T18:00:00Z' : null,
      },
    };
  }

  bool _enabled;
  final Exception? errorToThrow;
  int rotateCount = 0;
  int revokeCount = 0;

  @override
  Future<Map<String, dynamic>> rotateReadonlyInvite() async {
    if (errorToThrow != null) throw errorToThrow!;
    rotateCount++;
    _enabled = true;
    final code = 'INV$rotateCount-CODE';
    snapshot = {
      ...?snapshot,
      'readonly_invite': {
        'enabled': true,
        'created_at': '2026-11-22T18:00:00Z',
      },
    };
    return {'enabled': true, 'invite_code': code};
  }

  @override
  Future<Map<String, dynamic>> revokeReadonlyInvite() async {
    if (errorToThrow != null) throw errorToThrow!;
    revokeCount++;
    _enabled = false;
    snapshot = {
      ...?snapshot,
      'readonly_invite': {'enabled': false, 'created_at': null},
    };
    return {'enabled': false};
  }
}

void main() {
  String? clipboardText;

  setUpAll(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
          if (call.method == 'Clipboard.setData') {
            clipboardText = (call.arguments as Map)['text'] as String?;
            return null;
          }
          return null;
        });
  });

  testWidgets(
    'Admin active, copie, régénère puis révoque le code d’invitation lecture seule',
    (tester) async {
      clipboardText = null;
      final service = _FakeInviteService();
      addTearDown(service.dispose);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.darkTheme,
          home: Scaffold(
            body: SingleChildScrollView(
              child: ReadonlyInviteSection(
                service: service,
                groupName: 'Les Potos 5v5',
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Désactivé'), findsOneWidget);
      expect(find.text('Activer et générer un code'), findsOneWidget);

      await tester.tap(find.text('Activer et générer un code'));
      await tester.pumpAndSettle();

      expect(service.rotateCount, 1);
      expect(find.text('Actif'), findsOneWidget);
      expect(find.text('INV1-CODE'), findsOneWidget);
      expect(find.text('Copier le code'), findsOneWidget);

      await tester.tap(find.text('Copier le code'));
      await tester.pumpAndSettle();
      expect(clipboardText, contains('Les Potos 5v5'));
      expect(clipboardText, contains('#13120987'));
      expect(clipboardText, contains('INV1-CODE'));
      expect(find.text('Code copié'), findsOneWidget);

      await tester.tap(find.text('Régénérer un code'));
      await tester.pumpAndSettle();
      expect(service.rotateCount, 2);
      expect(find.text('INV2-CODE'), findsOneWidget);

      await tester.tap(find.text("Révoquer l'accès"));
      await tester.pumpAndSettle();
      expect(find.text('Confirmer la révocation'), findsOneWidget);
      await tester.tap(find.text('Confirmer la révocation'));
      await tester.pumpAndSettle();

      expect(service.revokeCount, 1);
      expect(find.text('Désactivé'), findsOneWidget);
      expect(find.text('INV2-CODE'), findsNothing);
    },
  );

  testWidgets(
    'ReadonlyInviteSection supporte 320 dp et texte 200 % sans débordement',
    (tester) async {
      final service = _FakeInviteService(initialEnabled: true);
      addTearDown(service.dispose);
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(
            size: Size(320, 640),
            textScaler: TextScaler.linear(2),
          ),
          child: MaterialApp(
            theme: AppTheme.lightTheme,
            home: Scaffold(
              body: SingleChildScrollView(
                child: ReadonlyInviteSection(
                  service: service,
                  groupName: 'Les Potos 5v5',
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.text('Actif'), findsOneWidget);
      expect(find.text('Régénérer un code'), findsOneWidget);
      expect(find.text("Révoquer l'accès"), findsOneWidget);
    },
  );

  testWidgets(
    'ReadonlyInviteSection affiche une erreur API en ligne sans crash',
    (tester) async {
      final service = _FakeInviteService(
        errorToThrow: const SharedApiException(403, 'Droit insuffisant'),
      );
      addTearDown(service.dispose);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: Scaffold(
            body: SingleChildScrollView(
              child: ReadonlyInviteSection(
                service: service,
                groupName: 'Les Potos 5v5',
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Activer et générer un code'));
      await tester.pumpAndSettle();

      expect(find.text('Droit insuffisant'), findsOneWidget);
      expect(find.text('Désactivé'), findsOneWidget);
    },
  );
  Future<void> mountInvite(
    WidgetTester tester,
    _FakeInviteService service,
  ) async {
    addTearDown(service.dispose);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: Scaffold(
          body: SingleChildScrollView(
            child: ReadonlyInviteSection(
              service: service,
              groupName: 'Les Potos',
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets(
    'V2 invitation : refus copie récupérable sans exception ou faux succès',
    (tester) async {
      final service = _FakeInviteService();
      await mountInvite(tester, service);
      await tester.tap(find.text('Activer et générer un code'));
      await tester.pumpAndSettle();
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, (call) async {
            if (call.method == 'Clipboard.setData') {
              throw PlatformException(code: 'denied', message: 'SECRET');
            }
            return null;
          });
      await tester.tap(find.text('Copier le code'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(
        find.text('Impossible de copier l’invitation. Réessayez.'),
        findsOneWidget,
      );
      expect(find.text('Code copié'), findsNothing);
      expect(find.textContaining('SECRET'), findsNothing);
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, (_) async => null);
      await tester.tap(find.text('Copier le code'));
      await tester.pumpAndSettle();
      expect(find.text('Code copié'), findsOneWidget);
    },
  );
  for (final change in [
    'same',
    'group',
    'account',
    'server',
    'roles',
    'expiry',
    'logout',
  ]) {
    testWidgets('V2 invitation : copie différée et contexte $change', (
      tester,
    ) async {
      final service = _FakeInviteService();
      await mountInvite(tester, service);
      await tester.tap(find.text('Activer et générer un code'));
      await tester.pumpAndSettle();
      final gate = Completer<void>();
      var calls = 0;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, (call) async {
            if (call.method == 'Clipboard.setData') {
              calls++;
              await gate.future;
            }
            return null;
          });
      await tester.tap(find.text('Copier le code'));
      await tester.pump();
      await tester.tap(find.text('Copier le code'));
      await tester.pump();
      expect(calls, 1);
      switch (change) {
        case 'group':
          service.identity!['group_id'] = 'other';
        case 'account':
          (service.identity!['account'] as Map)['id'] = 'other';
        case 'server':
          service.baseUrl = 'https://other.test';
        case 'roles':
          (service.identity!['account'] as Map)['roles'] = ['MEMBER'];
        case 'expiry':
          service.identity!['expires_at'] = DateTime(2000).toIso8601String();
        case 'logout':
          service.identity = null;
      }
      gate.complete();
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(
        find.text('Code copié'),
        change == 'same' ? findsOneWidget : findsNothing,
      );
      if (change != 'same') expect(find.text('INV1-CODE'), findsNothing);
    });
  }
  for (final denied in ['member', 'shared', 'expired', 'logout']) {
    testWidgets('V2 invitation : aucune commande avec accès $denied', (
      tester,
    ) async {
      final service = _FakeInviteService();
      switch (denied) {
        case 'member':
          (service.identity!['account'] as Map)['roles'] = ['MEMBER'];
        case 'shared':
          (service.identity!['account'] as Map)['shared'] = true;
        case 'expired':
          service.identity!['expires_at'] = DateTime(2000).toIso8601String();
        case 'logout':
          service.identity = null;
      }
      await mountInvite(tester, service);
      expect(find.text('Activer et générer un code'), findsNothing);
      expect(service.rotateCount, 0);
    });
  }
}
