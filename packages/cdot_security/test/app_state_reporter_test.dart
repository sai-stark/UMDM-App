import 'package:cdot_security/cdot_security.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel(AppStateReporter.channelName);
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  late AppStateReporter reporter;
  late List<MethodCall> calls;
  late Object? Function(MethodCall) responder;

  setUp(() {
    calls = <MethodCall>[];
    reporter = AppStateReporter(channel: channel);
    responder = (_) => 1;
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      return responder(call);
    });
  });

  tearDown(() {
    messenger.setMockMethodCallHandler(channel, null);
  });

  test('publishAgentUuid sends a single INFO state with canonical key',
      () async {
    final ok = await reporter.publishAgentUuid('agent-789');

    expect(ok, isTrue);
    expect(calls, hasLength(1));
    final call = calls.single;
    expect(call.method, 'publishStates');
    final args = call.arguments as Map<Object?, Object?>;
    expect(args['immediate'], isTrue);
    final states =
        (args['states']! as List).cast<Map<Object?, Object?>>();
    expect(states, hasLength(1));
    final entry = states.single;
    expect(entry['key'], AppStateReporter.agentUuidKey);
    expect(entry['data'], 'agent-789');
    expect(entry['severity'], AppStateSeverity.info.wireValue);
    expect(entry['message'], isNotNull);
  });

  test('publishStates forwards multiple entries and respects immediate=false',
      () async {
    responder = (_) => 2;
    await reporter.publishStates(
      const [
        KeyedAppStateEntry(key: 'a', data: '1'),
        KeyedAppStateEntry(
          key: 'b',
          data: '2',
          severity: AppStateSeverity.error,
          message: 'boom',
        ),
      ],
      immediate: false,
    );

    final call = calls.single;
    final args = call.arguments as Map<Object?, Object?>;
    expect(args['immediate'], isFalse);
    final states =
        (args['states']! as List).cast<Map<Object?, Object?>>();
    expect(states, hasLength(2));
    expect(states[0]['key'], 'a');
    expect(states[0].containsKey('message'), isFalse);
    expect(states[1]['severity'], AppStateSeverity.error.wireValue);
    expect(states[1]['message'], 'boom');
  });

  test('publishStates rejects an empty list before touching the channel',
      () async {
    expect(
      () => reporter.publishStates(const []),
      throwsArgumentError,
    );
    expect(calls, isEmpty);
  });

  test('publishAgentUuid returns false if the platform reports 0 entries',
      () async {
    responder = (_) => 0;
    final ok = await reporter.publishAgentUuid('agent-789');
    expect(ok, isFalse);
  });
}
