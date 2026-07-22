import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:talker_flutter/talker_flutter.dart';

/// Guards against the interception below being installed twice (hot reload,
/// a second [ProviderContainer]), which would chain `debugPrint` wrappers.
bool _debugPrintIntercepted = false;

final talkerProvider = Provider<Talker>((ref) {
  // Console output is done by our own `debugPrint` wrapper below, so Talker's
  // internal console logger stays off — otherwise every intercepted message
  // would be routed back into `debugPrint` and each line printed twice (or
  // swallowed by the re-entrancy guard needed to break that loop).
  final talker = TalkerFlutter.init(
    settings: TalkerSettings(useConsoleLogs: false),
  );

  // Intercept standard debugPrint so every log in the app also lands in the
  // in-app log screen. The message is always forwarded to the real console
  // sink first, so `flutter run` / logcat keep showing everything.
  if (!_debugPrintIntercepted) {
    _debugPrintIntercepted = true;
    final originalDebugPrint = debugPrint;
    debugPrint = (String? message, {int? wrapWidth}) {
      originalDebugPrint(message, wrapWidth: wrapWidth);
      if (message != null) talker.debug(message);
    };
  }

  // Intercept Flutter errors
  final originalOnError = FlutterError.onError;
  FlutterError.onError = (FlutterErrorDetails details) {
    talker.handle(details.exception, details.stack);
    originalOnError?.call(details);
  };

  // Intercept async unhandled errors
  final originalPlatformOnError = PlatformDispatcher.instance.onError;
  PlatformDispatcher.instance.onError = (error, stack) {
    talker.handle(error, stack);
    return originalPlatformOnError?.call(error, stack) ?? false;
  };

  return talker;
});
