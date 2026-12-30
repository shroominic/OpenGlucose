import 'dart:async';

import 'package:cgm_core/cgm_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:openglucose/l10n/generated/app_localizations.dart';
import 'package:openglucose/src/ai/ai_controller.dart';
import 'package:openglucose/src/ai/ai_settings.dart';
import 'package:openglucose/src/ai/ai_settings_pane.dart';
import 'package:openglucose/src/ai/ai_settings_store.dart';
import 'package:openglucose/src/ai/http_transport.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _key = 'temporary-test-credential';
const _provider = AiSettings(
  enabled: true,
  baseUrl: 'https://provider.example:8443/v1',
);

class _OfflineTransport implements HttpAiTransport {
  final calls = <({AiRequest request, AiProviderConfig config})>[];
  String reply = '["average","range"]';

  @override
  Future<String> call(
    AiRequest request,
    AiProviderConfig config, {
    bool Function()? isAuthorized,
  }) async {
    calls.add((request: request, config: config));
    return reply;
  }
}

List<CgmReading> _readings() {
  final now = DateTime.now();
  return List.generate(
    25,
    (index) => CgmReading(
      recordedAt: now.subtract(Duration(minutes: 10 + 30 * index)),
      source: CgmRecordSource.vendor,
      valueMgdl: 110,
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('plugins.it_nomads.com/flutter_secure_storage');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  late SharedPreferences prefs;
  late AiSettingsStore store;
  late _OfflineTransport transport;
  late InMemoryHealthRepository repo;
  late int secureCalls;
  late int opens;

  setUp(() async {
    secureCalls = 0;
    opens = 0;
    messenger.setMockMethodCallHandler(channel, (call) async {
      secureCalls++;
      throw PlatformException(code: 'unexpected-keychain-call');
    });
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    store = AiSettingsStore.session(preferences: prefs);
    transport = _OfflineTransport();
    repo = InMemoryHealthRepository();
    await repo.init();
  });

  tearDown(() {
    store.dispose();
    messenger.setMockMethodCallHandler(channel, null);
    expect(secureCalls, 0);
    expect(prefs.getKeys().map(prefs.get).join(), isNot(contains(_key)));
  });

  test(
    'only public settings survive a new app session and AI starts off',
    () async {
      await store.saveSettings(_provider, apiKey: _key);
      expect(await store.readApiKey(), _key);
      expect(store.loadSettings().enabled, isTrue);
      final next = AiSettingsStore.session(preferences: prefs);
      expect(next.loadSettings().baseUrl, _provider.baseUrl);
      expect(next.loadSettings().enabled, isFalse);
      expect(await next.hasApiKey(), isFalse);
      next.dispose();
      store.dispose();
      expect(await store.hasApiKey(), isFalse);
      expect(store.loadSettings().enabled, isFalse);
      await expectLater(
        store.saveSettings(_provider, apiKey: _key),
        throwsStateError,
      );
    },
  );

  test('reuse is limited to the same URL and authentication method', () async {
    await store.saveSettings(_provider, apiKey: _key);
    await store.saveSettings(_provider.copyWith(model: 'other-model'));
    expect(await store.readApiKey(), _key);
    for (final settings in [
      _provider.copyWith(baseUrl: 'https://other.example/v1'),
      _provider.copyWith(baseUrl: 'https://provider.example:8443/other'),
      _provider.copyWith(authScheme: AiAuthScheme.xApiKey),
    ]) {
      await expectLater(store.saveSettings(settings), throwsStateError);
      expect(store.loadSettings().baseUrl, _provider.baseUrl);
    }
    await store.saveSettings(_provider.copyWith(enabled: false));
    expect(await store.hasApiKey(), isFalse);
  });

  test('rejects insecure URLs and secrets embedded in preferences', () async {
    for (final url in [
      'http://provider.example/v1',
      'https://user:password@provider.example/v1',
      'https://provider.example/v1?key=private',
      'https://provider.example/v1#fragment',
    ]) {
      await expectLater(
        store.saveSettings(_provider.copyWith(baseUrl: url), apiKey: _key),
        throwsA(isA<AiGenerationException>()),
      );
    }
    await expectLater(
      store.saveSettings(_provider.copyWith(model: _key), apiKey: _key),
      throwsFormatException,
    );
    expect(prefs.getKeys(), isEmpty);
    await store.saveSettings(_provider, apiKey: _key);
    await expectLater(
      store.saveSettings(
        _provider.copyWith(baseUrl: 'https://provider.example/$_key'),
        apiKey: 'replacement',
      ),
      throwsFormatException,
    );
    expect(await store.readApiKey(), _key);
  });

  for (final operation in ['remove', 'dispose', 'replace']) {
    test('pending save cannot restore a key after $operation', () async {
      final pending = expectLater(
        store.saveSettings(_provider, apiKey: _key),
        throwsStateError,
      );
      switch (operation) {
        case 'remove':
          await store.deleteApiKey();
        case 'dispose':
          store.dispose();
        case 'replace':
          await store.saveSettings(_provider, apiKey: 'updated');
      }
      await pending;
      expect(
        await store.readApiKey(),
        operation == 'replace' ? 'updated' : null,
      );
      expect(store.loadSettings().enabled, operation == 'replace');
    });
  }

  test(
    'revocation stops a previously built provider before transport',
    () async {
      await store.saveSettings(_provider, apiKey: _key);
      final provider = await AiController(
        store: store,
        repository: repo,
        transport: transport,
      ).buildProvider();
      await store.deleteApiKey();
      await expectLater(
        provider.generate(const AiRequest(messages: [])),
        throwsA(isA<AiGenerationException>()),
      );
      expect(transport.calls, isEmpty);
    },
  );

  final keyField = find.byWidgetPredicate(
    (w) => w is TextField && w.obscureText,
  );
  Future<void> reveal(WidgetTester tester, Finder target) async {
    if (target.evaluate().isEmpty) {
      await tester.scrollUntilVisible(
        target,
        120,
        scrollable: find.byType(Scrollable).first,
      );
    }
    await tester.ensureVisible(target);
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, String label) async {
    final target = find.text(label);
    await reveal(tester, target);
    await tester.tap(target);
    await tester.pumpAndSettle();
  }

  Future<void> showPane(
    WidgetTester tester, {
    bool zh = false,
    List<CgmReading>? readings,
    Future<HealthRepository> Function()? openRepository,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        locale: Locale(zh ? 'zh' : 'en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: AiSettingsPane(
            store: store,
            recentReadings: readings ?? _readings(),
            openRepository:
                openRepository ??
                () async {
                  opens++;
                  return repo;
                },
            transport: transport,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(TextField), findsNothing);
    await tap(tester, zh ? '启用云端 AI' : 'Enable cloud AI');
    await tester.enterText(find.byType(TextField).first, _provider.baseUrl);
    await reveal(tester, keyField);
    await tester.enterText(keyField, _key);
    await tester.pumpAndSettle();
  }

  for (final zh in [false, true]) {
    testWidgets(
      'large text warning and cancellation in ${zh ? "Chinese" : "English"}',
      (tester) async {
        tester.platformDispatcher.textScaleFactorTestValue = 1.5;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        await showPane(tester, zh: zh);
        await tap(tester, zh ? '保存服务设置' : 'Save provider');
        final dialog = find.byType(AlertDialog);
        expect(
          find.descendant(
            of: dialog,
            matching: find.textContaining(zh ? '钥匙串' : 'Keychain'),
          ),
          findsOneWidget,
        );
        expect(find.text('https://provider.example:8443'), findsOneWidget);
        expect(
          find.text(zh ? '仅本次使用' : 'Use for this session').hitTestable(),
          findsOneWidget,
        );
        await tap(tester, zh ? '取消' : 'Cancel');
        expect(tester.widget<TextField>(keyField).controller!.text, isEmpty);
        expect(prefs.getKeys(), isEmpty);
        expect(await store.hasApiKey(), isFalse);
        expect(transport.calls, isEmpty);
        expect(opens, 0);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets(
    'turning off revokes a key saved after this pane loaded',
    (tester) async {
      await showPane(tester);
      expect(find.text('Remove key'), findsNothing);
      await store.saveSettings(_provider, apiKey: 'late-key');
      await tap(tester, 'Enable cloud AI');
      expect(store.loadSettings().enabled, isFalse);
      expect(await store.hasApiKey(), isFalse);
      expect(transport.calls, isEmpty);
    },
  );

  testWidgets(
    'Command-Z cannot restore a cancelled key draft',
    (tester) async {
      await showPane(tester);
      await tester.pump(const Duration(seconds: 1));
      final editable = find.descendant(
        of: keyField,
        matching: find.byType(EditableText),
      );
      final oldInput = tester.state<EditableTextState>(editable);
      await tap(tester, 'Save provider');
      await tap(tester, 'Cancel');
      await reveal(tester, keyField);
      await tester.tap(keyField);
      await tester.pumpAndSettle();
      await tester.sendKeyDownEvent(LogicalKeyboardKey.metaLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyZ);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.metaLeft);
      await tester.pumpAndSettle();
      expect(tester.widget<TextField>(keyField).controller!.text, isEmpty);
      expect(oldInput.mounted, isFalse);
      expect(await store.hasApiKey(), isFalse);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.macOS),
  );

  for (final action in ['Remove key', 'Enable cloud AI']) {
    testWidgets('save is local and $action clears active and draft keys', (
      tester,
    ) async {
      await showPane(tester);
      await tap(tester, 'Save provider');
      expect(find.text('Saving the provider sends nothing.'), findsOneWidget);
      expect(await store.hasApiKey(), isFalse);
      await tap(tester, 'Use for this session');
      expect(await store.readApiKey(), _key);
      expect(tester.widget<TextField>(keyField).controller!.text, isEmpty);
      await tester.enterText(keyField, 'draft');
      await tap(tester, action);
      expect(await store.hasApiKey(), isFalse);
      expect(store.loadSettings().enabled, isFalse);
      await tap(tester, 'Enable cloud AI');
      expect(tester.widget<TextField>(keyField).controller!.text, isEmpty);
      expect(opens, 0);
      expect(transport.calls, isEmpty);
    });
  }

  testWidgets('testing a connection needs consent and sends no health data', (
    tester,
  ) async {
    transport.reply = 'OK';
    await showPane(tester, readings: const []);
    await tap(tester, 'Test connection');
    expect(find.textContaining('No health data is sent.'), findsOneWidget);
    expect(find.text('https://provider.example:8443'), findsOneWidget);
    expect(find.textContaining('Reference range'), findsNothing);
    await tap(tester, 'Cancel');
    expect(transport.calls, isEmpty);
    expect(await store.hasApiKey(), isFalse);
    await tester.enterText(keyField, _key);
    await tap(tester, 'Test connection');
    await tap(tester, 'Save and test');
    final call = transport.calls.single;
    expect(call.config.baseUrl, _provider.baseUrl);
    expect(call.request.model, _provider.model);
    expect(call.request.messages.single.toJson(), {
      'role': 'user',
      'content': 'Reply with exactly OK.',
    });
    expect(find.text('Connection verified.'), findsOneWidget);
    await tester.enterText(find.byType(TextField).at(1), 'another-model');
    await tester.pumpAndSettle();
    expect(find.text('Connection verified.'), findsNothing);
    transport.reply = 'OK. Untrusted provider text';
    await tap(tester, 'Test connection');
    expect(transport.calls, hasLength(1));
    await tap(tester, 'Save and test');
    expect(transport.calls, hasLength(2));
    expect(
      find.textContaining('Couldn’t verify the connection'),
      findsOneWidget,
    );
    expect(find.textContaining('Untrusted provider text'), findsNothing);
    expect(opens, 0);
    expect(await repo.queryInsights(), isEmpty);
  });

  test('a disabled or dismissed connection check cannot dispatch', () async {
    Future<bool> check({required bool active}) => AiController.testConnection(
      store: store,
      isActive: () => active,
      transport: transport,
    );
    expect(await check(active: true), isFalse);
    await store.saveSettings(_provider, apiKey: _key);
    expect(await check(active: false), isFalse);
    expect(transport.calls, isEmpty);
  });

  testWidgets('insufficient history never saves, opens a repository or sends', (
    tester,
  ) async {
    final sparse = _readings()..removeRange(1, 5);
    await showPane(tester, readings: [...sparse, ...sparse]);
    await tap(tester, 'Generate summary');
    expect(find.textContaining('Nothing was sent.'), findsOneWidget);
    expect(find.byType(AlertDialog), findsNothing);
    expect(await store.hasApiKey(), isFalse);
    expect(opens, 0);
    expect(transport.calls, isEmpty);
  });

  testWidgets('a single confirmation covers a new key and one summary only', (
    tester,
  ) async {
    await showPane(tester);
    await tap(tester, 'Generate summary');
    expect(find.text('https://provider.example:8443'), findsOneWidget);
    expect(find.textContaining('Keychain is unavailable.'), findsOneWidget);
    expect(find.textContaining('glucose statistics'), findsOneWidget);
    expect(find.text('Reference range · 70–120 mg/dL'), findsOneWidget);
    expect(transport.calls, isEmpty);
    await tap(tester, 'Cancel');
    expect(opens, 0);
    expect(await store.hasApiKey(), isFalse);
    await tester.enterText(keyField, _key);
    await tap(tester, 'Generate summary');
    await tap(tester, 'Send summary');
    expect(opens, 1);
    final call = transport.calls.single;
    expect(call.config.apiKey, _key);
    expect(call.config.baseUrl, _provider.baseUrl);
    final prompt = call.request.messages.last.content;
    expect(prompt, contains('about 24 hours, 25 readings'));
    expect(prompt, contains('70–120 mg/dL range: 100.0%'));
    expect(prompt, isNot(contains('70–180')));
    expect(prompt, isNot(contains(_key)));
    expect(
      (await repo.queryInsights()).single.body,
      contains('Average glucose: 110 mg/dL'),
    );
    await reveal(tester, find.text('Average glucose'));
    expect(find.text('110 mg/dL'), findsOneWidget);
    expect(find.text('110–110 mg/dL'), findsOneWidget);
    expect(find.text('25 readings'), findsOneWidget);
    expect(find.text('Reference range · 70–120 mg/dL'), findsOneWidget);
    expect(find.textContaining('The provider selected'), findsOneWidget);
    await tap(tester, 'Generate summary');
    expect(find.text('Send summary'), findsOneWidget);
    await tap(tester, 'Cancel');
    expect(await store.hasApiKey(), isTrue);
    expect(transport.calls, hasLength(1));
    await tester.enterText(
      find.byType(TextField).first,
      'https://other.example',
    );
    await tap(tester, 'Generate summary');
    expect(find.textContaining('Enter a new key'), findsOneWidget);
    expect(transport.calls, hasLength(1));
  });

  testWidgets(
    'a confirmation cannot reuse a key replaced while the dialog was open',
    (tester) async {
      await showPane(tester);
      await tap(tester, 'Save provider');
      await tap(tester, 'Use for this session');
      await tap(tester, 'Generate summary');
      await store.saveSettings(_provider, apiKey: 'replacement-key');
      await tap(tester, 'Send summary');
      expect(find.textContaining('Enter a new key'), findsOneWidget);
      expect(opens, 0);
      expect(transport.calls, isEmpty);
    },
  );

  testWidgets(
    'a change while opening the repository cancels the approved request',
    (tester) async {
      final pending = Completer<HealthRepository>();
      await showPane(tester, openRepository: () => pending.future);
      await tap(tester, 'Generate summary');
      await tap(tester, 'Send summary');
      await store.saveSettings(
        _provider.copyWith(baseUrl: 'https://other.example'),
        apiKey: 'replacement-key',
      );
      pending.complete(repo);
      await tester.pumpAndSettle();
      expect(transport.calls, isEmpty);
      expect(await repo.queryInsights(), isEmpty);
    },
  );
}
