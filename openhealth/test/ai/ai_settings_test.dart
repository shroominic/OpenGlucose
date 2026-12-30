import 'dart:async';
import 'dart:convert';

import 'package:cgm_core/cgm_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:openglucose/l10n/generated/app_localizations.dart';
import 'package:openglucose/src/ai/ai_controller.dart';
import 'package:openglucose/src/ai/ai_settings.dart';
import 'package:openglucose/src/ai/ai_settings_pane.dart';
import 'package:openglucose/src/ai/ai_settings_store.dart';
import 'package:openglucose/src/ai/http_transport.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _TestTransport implements HttpAiTransport {
  int calls = 0;
  String? prompt;
  String completion = '["average","spread"]';

  @override
  Future<String> call(
    AiRequest request,
    AiProviderConfig config, {
    bool Function()? isAuthorized,
  }) async {
    calls++;
    prompt = request.messages.last.content;
    return completion;
  }
}

Widget _localizedApp(Widget child, {Locale locale = const Locale('en')}) {
  return MaterialApp(
    locale: locale,
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: child,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('AiSettings serialization', () {
    test('defaults are AI-off', () {
      const settings = AiSettings();
      expect(settings.enabled, isFalse);
      expect(settings.baseUrl, contains('openai'));
    });

    test('round-trips through encode/decode and never holds a key', () {
      const settings = AiSettings(
        enabled: true,
        baseUrl: 'https://api.anthropic.com/v1',
        model: 'claude-3-5-haiku-latest',
        authScheme: AiAuthScheme.xApiKey,
      );
      final restored = AiSettings.decode(settings.encode());
      expect(restored.enabled, isTrue);
      expect(restored.model, 'claude-3-5-haiku-latest');
      expect(restored.authScheme, AiAuthScheme.xApiKey);
      // No secret leaks into the serialized form.
      expect(settings.encode(), isNot(contains('apiKey')));
    });

    test('decode falls back to defaults on corrupt input', () {
      expect(AiSettings.decode('not json').enabled, isFalse);
      expect(AiSettings.decode(null).enabled, isFalse);
    });
  });

  group('AiSettingsStore + AiController', () {
    // Mock the flutter_secure_storage method channel with an in-memory map so
    // these tests need no Keychain/Keystore.
    final secureBox = <String, String>{};
    const preferencesKey = 'openHealth.ai.settings';
    const credentialKey = 'openHealth.ai.credential.v1';
    const legacyKey = 'openHealth.ai.apiKey';
    var failAfterWrite = false;
    var failBeforeWrite = false;
    Future<void> Function()? beforeWrite;

    setUp(() {
      secureBox.clear();
      failAfterWrite = false;
      failBeforeWrite = false;
      beforeWrite = null;
      SharedPreferences.setMockInitialValues(<String, Object>{});
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
            const MethodChannel('plugins.it_nomads.com/flutter_secure_storage'),
            (call) async {
              final args =
                  (call.arguments as Map?) ?? const <Object?, Object?>{};
              final key = args['key'] as String?;
              switch (call.method) {
                case 'write':
                  if (beforeWrite != null) await beforeWrite!();
                  if (failBeforeWrite) {
                    failBeforeWrite = false;
                    throw PlatformException(code: 'test-write-failure');
                  }
                  final value = args['value'];
                  if (key != null && value is String) {
                    secureBox[key] = value;
                  }
                  if (failAfterWrite) {
                    failAfterWrite = false;
                    throw PlatformException(code: 'test-write-failure');
                  }
                  return null;
                case 'read':
                  return secureBox[key];
                case 'delete':
                  secureBox.remove(key);
                  return null;
                case 'containsKey':
                  return secureBox.containsKey(key);
                case 'readAll':
                  return Map<String, String>.from(secureBox);
                case 'deleteAll':
                  secureBox.clear();
                  return null;
                default:
                  return null;
              }
            },
          );
    });

    Future<AiSettingsStore> newStore() async {
      final prefs = await SharedPreferences.getInstance();
      return AiSettingsStore(preferences: prefs);
    }

    test('stores key in secure storage, not in preferences', () async {
      final store = await newStore();
      await store.saveSettings(
        const AiSettings(enabled: true),
        apiKey: 'sk-secret',
      );

      expect(await store.hasApiKey(), isTrue);
      expect(jsonDecode(secureBox[credentialKey]!), {
        'version': 1,
        'endpoint': 'https://api.openai.com/v1/chat/completions',
        'authScheme': 'bearer',
        'key': 'sk-secret',
      });

      final prefs = await SharedPreferences.getInstance();
      // The key must never appear in plain SharedPreferences.
      final dumped = prefs.getKeys().map(prefs.get).join();
      expect(dumped, isNot(contains('sk-secret')));
    });

    test(
      'cleared, corrupt or altered settings never rebind a retained secure item',
      () async {
        final store = await newStore();
        const custom = AiSettings(
          enabled: true,
          baseUrl: 'https://example.org:8443/other/v1/',
        );
        final preferences = await SharedPreferences.getInstance();
        for (final settings in [custom, const AiSettings(enabled: true)]) {
          await store.saveSettings(settings, apiKey: 'fixture-secret');
          final saved = secureBox[credentialKey];
          for (final invalid in <Object?>[
            null,
            'broken',
            42,
            '{}',
            '{"enabled":true}',
            jsonEncode({...settings.toJson(), 'authScheme': 'unknown'}),
            settings.copyWith(baseUrl: 'https://other.example/v1').encode(),
            settings
                .copyWith(baseUrl: '${settings.baseUrl}/different')
                .encode(),
            settings.copyWith(authScheme: AiAuthScheme.xApiKey).encode(),
          ]) {
            if (invalid == null) {
              await preferences.remove(preferencesKey);
            } else if (invalid is int) {
              await preferences.setInt(preferencesKey, invalid);
            } else {
              await preferences.setString(preferencesKey, invalid as String);
            }
            final restored = await newStore();
            expect(await restored.readApiKey(), isNull);
            expect(await restored.hasStoredCredential(), isTrue);
            final transport = _TestTransport();
            final provider = await AiController(
              store: restored,
              repository: InMemoryHealthRepository(),
              transport: transport,
            ).buildProvider();
            expect(provider, isA<NullAiProvider>());
            expect(transport.calls, 0);
            await expectLater(
              restored.saveSettings(settings),
              throwsStateError,
            );
            expect(secureBox[credentialKey], saved);
          }
        }
      },
    );

    test(
      'removal during a mobile write cannot revive the credential',
      () async {
        final writing = Completer<void>();
        final finish = Completer<void>();
        beforeWrite = () {
          writing.complete();
          return finish.future;
        };
        final store = await newStore();
        final save = store.saveSettings(
          const AiSettings(enabled: true),
          apiKey: 'temporary',
        );
        await writing.future;
        final remove = store.deleteApiKey();
        finish.complete();
        await save;
        await remove;
        expect(secureBox, isEmpty);
        expect(await store.hasApiKey(), isFalse);
      },
    );

    test('equivalent normalized endpoints retain the authorized key', () async {
      final store = await newStore();
      const settings = AiSettings(
        enabled: true,
        baseUrl: 'https://EXAMPLE.org/v1/',
      );
      await store.saveSettings(settings, apiKey: 'fixture-secret');
      final equivalent = settings.copyWith(
        baseUrl: 'https://example.org/v1/chat/completions',
      );
      await store.saveSettings(equivalent);
      expect(await store.readApiKey(forProvider: equivalent), 'fixture-secret');
      expect(await store.readApiKey(forProvider: const AiSettings()), isNull);
    });

    test(
      'unbound and malformed items stay inaccessible until explicit re-entry or removal',
      () async {
        const settings = AiSettings(enabled: true);
        final store = await newStore();
        await store.saveSettings(settings);
        for (final item in [
          (key: legacyKey, value: 'old-secret'),
          (key: credentialKey, value: 'old-secret'),
          (key: credentialKey, value: '{"version":1,"key":"old-secret"}'),
          (
            key: credentialKey,
            value:
                '{"version":2,"key":"old-secret","endpoint":"https://api.openai.com/v1/chat/completions","authScheme":"bearer"}',
          ),
        ]) {
          secureBox[item.key] = item.value;
          expect(await store.readApiKey(), isNull);
          expect(await store.hasStoredCredential(), isTrue);
          await expectLater(store.saveSettings(settings), throwsStateError);
          await store.deleteApiKey();
          expect(secureBox, isEmpty);
        }
        secureBox[legacyKey] = 'legacy-secret';
        await store.saveSettings(settings, apiKey: 'replacement');
        expect(secureBox.containsKey(legacyKey), isFalse);
        expect(await store.readApiKey(), 'replacement');
      },
    );

    for (final afterWrite in [false, true]) {
      test(
        'failed secure replacement preserves previous binding (afterWrite=$afterWrite)',
        () async {
          final store = await newStore();
          const settings = AiSettings(
            enabled: true,
            baseUrl: 'https://original.example/v1',
          );
          await store.saveSettings(settings, apiKey: 'original-secret');
          final before = secureBox[credentialKey];
          failAfterWrite = afterWrite;
          failBeforeWrite = !afterWrite;
          await expectLater(
            store.saveSettings(
              const AiSettings(enabled: true),
              apiKey: 'replacement',
            ),
            throwsA(isA<PlatformException>()),
          );
          final reopened = await newStore();
          expect(reopened.loadSettings().baseUrl, settings.baseUrl);
          expect(await reopened.readApiKey(), 'original-secret');
          expect(secureBox[credentialKey], before);
          expect(
            await reopened.readApiKey(forProvider: const AiSettings()),
            isNull,
          );
        },
      );
    }

    testWidgets(
      'a legacy key is removable without using it or registering it against defaults',
      (tester) async {
        secureBox[legacyKey] = 'legacy-secret';
        final store = await newStore();
        await tester.pumpWidget(
          _localizedApp(
            Scaffold(
              body: AiSettingsPane(store: store, recentReadings: const []),
            ),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('Custom cloud provider'));
        await tester.pumpAndSettle();
        expect(find.textContaining('Enter a new key'), findsOneWidget);
        expect(find.textContaining('legacy-secret'), findsNothing);
        expect(await store.hasApiKey(), isFalse);
        await tester.ensureVisible(find.text('Remove key'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Remove key'));
        await tester.pumpAndSettle();
        expect(secureBox, isEmpty);
        expect(find.text('Remove key'), findsNothing);
      },
    );

    test('iOS keys stay on this device and never synchronize', () {
      final options = AiSettingsStore.secureIOSOptions.toMap();

      expect(
        options['accessibility'],
        KeychainAccessibility.unlocked_this_device.name,
      );
      expect(options['synchronizable'], 'false');
    });

    test('a blank draft keeps the secure key until explicit removal', () async {
      final store = await newStore();
      await store.saveSettings(const AiSettings(), apiKey: 'sk-secret');
      await store.saveSettings(const AiSettings(), apiKey: '   ');
      expect(await store.hasApiKey(), isTrue);
      await store.deleteApiKey();
      expect(await store.hasApiKey(), isFalse);
    });

    test(
      'a stored key cannot appear in a confirmation or public settings',
      () async {
        final store = await newStore();
        const settings = AiSettings(enabled: true);
        await store.saveSettings(settings, apiKey: 'old-private-key');
        for (final draft in [
          settings.copyWith(model: 'model-old-private-key'),
          settings.copyWith(
            baseUrl: 'https://provider.example/old-private-key',
          ),
          settings.copyWith(
            baseUrl: 'https://provider.example/old%2Dprivate-key',
          ),
        ]) {
          await expectLater(
            store.validateDraft(draft, 'replacement'),
            throwsFormatException,
          );
          await expectLater(
            store.saveSettings(draft, apiKey: 'replacement'),
            throwsFormatException,
          );
        }
        expect(await store.readApiKey(), 'old-private-key');
        final prefs = await SharedPreferences.getInstance();
        expect(
          prefs.getKeys().map(prefs.get).join(),
          isNot(contains('old-private-key')),
        );
      },
    );

    testWidgets('cloud controls stay hidden until Advanced is expanded', (
      tester,
    ) async {
      await tester.pumpWidget(
        _localizedApp(
          Scaffold(
            body: AiSettingsPane(
              store: await newStore(),
              recentReadings: const <CgmReading>[],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Custom cloud provider'), findsOneWidget);
      expect(find.textContaining('Cloud AI is off by default'), findsOneWidget);
      final placeholder = RegExp(
        'On-device model|Coming soon',
        caseSensitive: false,
      );
      expect(find.textContaining(placeholder), findsNothing);
      expect(find.bySemanticsLabel(placeholder), findsNothing);
      expect(
        find.text('Advanced · sends aggregates off-device'),
        findsOneWidget,
      );
      expect(find.text('OpenAI-compatible base URL'), findsNothing);
      expect(find.text('Auth scheme'), findsNothing);
      expect(find.text('API key (stored securely)'), findsNothing);

      await tester.tap(find.text('Custom cloud provider'));
      await tester.pumpAndSettle();

      expect(find.text('OpenAI-compatible base URL'), findsOneWidget);
      expect(find.text('Auth scheme'), findsOneWidget);
      expect(find.text('API key (stored securely)'), findsOneWidget);
    });

    test(
      'secure keys cannot follow a provider or authentication edit',
      () async {
        final store = await newStore();
        const settings = AiSettings(enabled: true);
        await store.saveSettings(settings, apiKey: 'fixture-credential');
        for (final changed in [
          settings.copyWith(baseUrl: 'https://other.example/v1'),
          settings.copyWith(authScheme: AiAuthScheme.xApiKey),
        ]) {
          await expectLater(store.saveSettings(changed), throwsStateError);
          expect(store.loadSettings().baseUrl, settings.baseUrl);
          expect(store.loadSettings().authScheme, settings.authScheme);
          expect(await store.readApiKey(), 'fixture-credential');
        }
        final changed = settings.copyWith(baseUrl: 'https://other.example/v1');
        await store.saveSettings(changed, apiKey: 'other-credential');
        expect(store.loadSettings().baseUrl, changed.baseUrl);
        expect(await store.readApiKey(), 'other-credential');
      },
    );

    testWidgets('insufficient coverage does not save an unsent draft', (
      tester,
    ) async {
      await tester.pumpWidget(
        _localizedApp(
          Scaffold(
            body: AiSettingsPane(
              store: await newStore(),
              recentReadings: const <CgmReading>[],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Custom cloud provider'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Enable cloud AI'));
      await tester.enterText(
        find.byWidgetPredicate(
          (widget) =>
              widget is TextField &&
              widget.decoration?.labelText == 'API key (stored securely)',
        ),
        'sk-unsaved',
      );
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Generate summary'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Generate summary'));
      await tester.pumpAndSettle();

      final store = await newStore();
      expect(store.loadSettings().enabled, isFalse);
      expect(await store.hasApiKey(), isFalse);
      expect(secureBox, isEmpty);
      expect(find.textContaining('Nothing was sent.'), findsOneWidget);
    });

    for (final locale in AppLocalizations.supportedLocales) {
      testWidgets(
        'small-screen connection consent stays separate from health data ($locale)',
        (tester) async {
          await tester.binding.setSurfaceSize(const Size(360, 640));
          addTearDown(() => tester.binding.setSurfaceSize(null));
          tester.platformDispatcher.textScaleFactorTestValue = 1.3;
          addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
          final store = await newStore();
          await store.saveSettings(
            const AiSettings(enabled: true),
            apiKey: 'fixture-credential',
          );
          final transport = _TestTransport()..completion = 'OK';
          var opens = 0;
          await tester.pumpWidget(
            _localizedApp(
              Scaffold(
                body: AiSettingsPane(
                  store: store,
                  recentReadings: const [],
                  openRepository: () async {
                    opens++;
                    return InMemoryHealthRepository();
                  },
                  transport: transport,
                ),
              ),
              locale: locale,
            ),
          );
          await tester.pumpAndSettle();
          final l10n = AppLocalizations.of(
            tester.element(find.byType(AiSettingsPane)),
          );
          Future<void> tap(String label) async {
            await tester.ensureVisible(find.text(label));
            await tester.pumpAndSettle();
            await tester.tap(find.text(label));
            await tester.pumpAndSettle();
          }

          await tap(l10n.customCloudProvider);
          await tap(l10n.aiTestConnection);
          expect(find.text(l10n.aiTestDetails), findsOneWidget);
          expect(find.text(l10n.aiSendDetails), findsNothing);
          expect(find.text(l10n.aiTestAccept).hitTestable(), findsOneWidget);
          expect(transport.calls, 0);
          await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
          await tap(l10n.aiTestAccept);
          expect(find.text(l10n.aiTestPassed), findsOneWidget);
          expect(transport.calls, 1);
          expect(transport.prompt, 'Reply with exactly OK.');
          expect(opens, 0);
          expect(tester.takeException(), isNull);
        },
      );
    }

    for (final zh in [false, true]) {
      testWidgets(
        'secure storage confirms every request and renders local evidence (zh=$zh)',
        (tester) async {
          final store = await newStore();
          final repo = InMemoryHealthRepository();
          await repo.init();
          final transport = _TestTransport();
          var opens = 0;
          final now = DateTime.now();
          final readings = List.generate(
            25,
            (i) => CgmReading(
              recordedAt: now.subtract(Duration(minutes: 10 + 30 * i)),
              source: CgmRecordSource.vendor,
              valueMgdl: 126,
            ),
          );
          await tester.pumpWidget(
            _localizedApp(
              Scaffold(
                body: AiSettingsPane(
                  store: store,
                  recentReadings: readings,
                  unit: GlucoseUnit.mmolL,
                  bounds: const GlucoseRangeBounds(
                    lowMgdl: 86.4,
                    highMgdl: 126,
                  ),
                  openRepository: () async {
                    opens++;
                    return repo;
                  },
                  transport: transport,
                ),
              ),
              locale: Locale(zh ? 'zh' : 'en'),
            ),
          );
          await tester.pumpAndSettle();
          final l10n = AppLocalizations.of(
            tester.element(find.byType(AiSettingsPane)),
          );
          Future<void> tap(String label) async {
            await tester.ensureVisible(find.text(label));
            await tester.pumpAndSettle();
            await tester.tap(find.text(label));
            await tester.pumpAndSettle();
          }

          await tap(l10n.customCloudProvider);
          await tap(l10n.enableCloudAi);
          final keyField = find.byWidgetPredicate(
            (w) => w is TextField && w.obscureText,
          );
          await tester.enterText(keyField, 'fixture-credential');
          await tap(l10n.aiGenerateSummary);
          expect(find.text('https://api.openai.com'), findsOneWidget);
          expect(find.text('/v1/chat/completions'), findsOneWidget);
          expect(find.text(l10n.aiSessionWarning), findsNothing);
          expect(find.text(l10n.aiSendDetails), findsOneWidget);
          final range =
              '${l10n.referenceRange} · 4.8–7.0 mmol/L (86.4–126 mg/dL)';
          expect(find.text(range), findsOneWidget);
          await tap(l10n.cancel);
          expect(secureBox, isEmpty);
          expect(transport.calls, 0);
          expect(opens, 0);
          await tester.enterText(keyField, 'fixture-credential');
          await tap(l10n.aiGenerateSummary);
          await tap(l10n.aiSendAction);
          expect(await store.readApiKey(), 'fixture-credential');
          expect(transport.calls, 1);
          expect(opens, 1);
          expect(transport.prompt, contains('86.4–126 mg/dL range: 100.0%'));
          expect(find.text(range), findsOneWidget);
          expect(find.text(l10n.aiSummaryAverage), findsOneWidget);
          expect(find.text(l10n.aiSummarySpread), findsOneWidget);
          expect(find.text('7.0 mmol/L'), findsOneWidget);
          expect(find.text(l10n.aiSummaryDisclaimer), findsOneWidget);
          expect(
            (await repo.queryInsights()).single.body,
            contains('7.0 mmol/L'),
          );
          await tap(l10n.aiGenerateSummary);
          await tap(l10n.cancel);
          expect(transport.calls, 1);
          transport.completion = 'untrusted provider text';
          await tap(l10n.aiGenerateSummary);
          await tap(l10n.aiSendAction);
          expect(transport.calls, 2);
          expect(find.text(l10n.couldNotGenerateAiInsight), findsOneWidget);
          expect(find.textContaining('untrusted provider text'), findsNothing);
          expect(await repo.queryInsights(), hasLength(1));
          expect(tester.takeException(), isNull);
        },
      );
    }

    test('AiController builds NullAiProvider when disabled', () async {
      final store = await newStore();
      await store.saveSettings(
        const AiSettings(enabled: false),
        apiKey: 'sk-secret',
      );
      final controller = AiController(
        store: store,
        repository: InMemoryHealthRepository(),
      );
      final provider = await controller.buildProvider();
      expect(provider, isA<NullAiProvider>());
      expect(provider.isEnabled, isFalse);
    });

    test(
      'AiController builds NullAiProvider when enabled but no key',
      () async {
        final store = await newStore();
        await store.saveSettings(const AiSettings(enabled: true));
        final controller = AiController(
          store: store,
          repository: InMemoryHealthRepository(),
        );
        final provider = await controller.buildProvider();
        expect(provider, isA<NullAiProvider>());
      },
    );

    test(
      'AiController builds an enabled HttpChatAiProvider with key',
      () async {
        final store = await newStore();
        await store.saveSettings(
          const AiSettings(enabled: true, model: 'm-test'),
          apiKey: 'sk-secret',
        );
        final controller = AiController(
          store: store,
          repository: InMemoryHealthRepository(),
        );
        final provider = await controller.buildProvider();
        expect(provider, isA<HttpChatAiProvider>());
        expect(provider.isEnabled, isTrue);
        expect(provider.modelId, 'm-test');
      },
    );

    test('disabled controller generates nothing (no I/O)', () async {
      final store = await newStore();
      final repo = InMemoryHealthRepository();
      await repo.init();
      final controller = AiController(store: store, repository: repo);
      final result = await controller.generateRecentInsight(
        readings: <CgmReading>[
          CgmReading(
            valueMgdl: 120,
            source: CgmRecordSource.vendor,
            recordedAt: DateTime.now(),
          ),
        ],
      );
      expect(result, isNull);
      expect(await repo.queryInsights(), isEmpty);
    });

    testWidgets('renders cloud AI privacy controls in Simplified Chinese', (
      tester,
    ) async {
      await tester.pumpWidget(
        _localizedApp(
          Scaffold(
            body: AiSettingsPane(
              store: await newStore(),
              recentReadings: const <CgmReading>[],
            ),
          ),
          locale: const Locale('zh'),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('AI 洞察'), findsOneWidget);
      expect(find.textContaining('云端 AI 默认关闭'), findsOneWidget);
      expect(find.textContaining('设备端模型'), findsNothing);
      expect(find.text('高级 · 将汇总数据发送到设备外'), findsOneWidget);
      expect(find.text('自定义云端服务'), findsOneWidget);

      await tester.tap(find.text('自定义云端服务'));
      await tester.pumpAndSettle();
      expect(find.text('启用云端 AI'), findsOneWidget);
      expect(find.text('API 密钥（安全存储）'), findsOneWidget);
    });
  });
}
