import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:last_launcher/shared/data/app_channel.dart';

const _channel = MethodChannel('nl.bw20.last_launcher/apps');

void _answer(Object? Function(MethodCall call) handler) {
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(_channel, (call) async => handler(call));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  tearDown(
    () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_channel, null),
  );

  test('reads the accent tones as colours', () async {
    _answer(
      (call) => {
        'onDark': 0xFFB0F2B0,
        'onLight': 0xFF1B5E20,
        'tint': 0xFF4CAF50,
      },
    );
    final accent = await AppChannel().getAccentColors();
    expect(accent?.onDark, const Color(0xFFB0F2B0));
    expect(accent?.onLight, const Color(0xFF1B5E20));
    expect(accent?.tint, const Color(0xFF4CAF50));
  });

  test('no accent before Android 12', () async {
    _answer((call) => null);
    expect(await AppChannel().getAccentColors(), isNull);
  });

  test('the same accent read twice compares equal', () async {
    _answer((call) => {'onDark': 1, 'onLight': 2, 'tint': 3});
    final channel = AppChannel();
    expect(await channel.getAccentColors(), await channel.getAccentColors());
  });

  test('a failed call or no answer falls back, and nothing throws', () async {
    final channel = AppChannel();
    _answer((call) => throw PlatformException(code: 'FAILED'));
    expect(await channel.openLink('https://example.org'), isFalse);
    expect(await channel.getInstalledApps(), isEmpty);
    await channel.launchApp('org.example');

    _answer((call) => null);
    expect(await channel.lockScreen(), isFalse);
    expect(await channel.taskApps(), isEmpty);
    expect(
      await channel.requestTaskPermission('org.tasks'),
      TaskPermission.denied,
    );
  });

  test('everyone listening hears an event from Android', () async {
    final channel = AppChannel()..initialize();
    var first = 0;
    var second = 0;
    void heardFirst() => first++;
    channel.goHome.addListener(heardFirst);
    channel.goHome.addListener(() => second++);

    Future<void> send(String method) => TestDefaultBinaryMessengerBinding
        .instance
        .defaultBinaryMessenger
        .handlePlatformMessage(
          _channel.name,
          const StandardMethodCodec().encodeMethodCall(MethodCall(method)),
          (_) {},
        );

    await send('goHome');
    expect((first, second), (1, 1));

    // One leaving doesn't take the other with it, and other events are
    // for others.
    channel.goHome.removeListener(heardFirst);
    await send('goHome');
    await send('tasksChanged');
    expect((first, second), (1, 2));
  });

  test('awaiting a file picker is flagged until it answers', () async {
    final answer = Completer<Object?>();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_channel, (call) => answer.future);
    final channel = AppChannel();

    final opening = channel.openBackup();
    expect(channel.awaitingResult, isTrue);
    answer.complete('{}');
    await opening;
    expect(channel.awaitingResult, isFalse);
  });
}
