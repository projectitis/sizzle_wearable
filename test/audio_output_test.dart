import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sizzle_wearable/sizzle_wearable.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const MethodChannel methods = MethodChannel('test/methods');
  const EventChannel events = EventChannel('test/audio_output');
  final TestDefaultBinaryMessenger messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  tearDown(() {
    messenger.setMockMethodCallHandler(methods, null);
    messenger.setMockStreamHandler(events, null);
  });

  test('refresh reads the platform answer', () async {
    messenger.setMockMethodCallHandler(methods, (MethodCall call) async {
      expect(call.method, 'headsetConnected');
      return true;
    });
    final AudioOutput output = AudioOutput(methods, events);
    await output.refresh();
    expect(output.isSupported, isTrue);
    expect(output.headset, isTrue);
  });

  test('is unsupported and headset-less where the plugin is missing', () async {
    final AudioOutput output = AudioOutput(methods, events);
    await output.refresh();
    expect(output.isSupported, isFalse);
    expect(output.headset, isFalse);
  });

  test('is unsupported when the platform throws', () async {
    messenger.setMockMethodCallHandler(
      methods,
      (_) async => throw PlatformException(code: 'boom'),
    );
    final AudioOutput output = AudioOutput(methods, events);
    await output.refresh();
    expect(output.isSupported, isFalse);
    expect(output.headset, isFalse);
  });

  test('listen reports each change once', () async {
    messenger.setMockStreamHandler(
      events,
      MockStreamHandler.inline(
        onListen: (Object? _, MockStreamHandlerEventSink sink) {
          sink.success(true);
          sink.success(true);
          sink.success(false);
        },
      ),
    );
    final AudioOutput output = AudioOutput(methods, events);
    final List<bool> seen = <bool>[];
    output.listen(onChanged: seen.add);
    await pumpEventQueue();
    expect(seen, <bool>[true, false]);
    expect(output.headset, isFalse);
    output.cancel();
  });
}
