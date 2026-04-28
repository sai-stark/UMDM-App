import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:talker_flutter/talker_flutter.dart';

final talkerProvider = Provider<Talker>((ref) {
  final talker = TalkerFlutter.init();

  // Intercept standard debugPrint
  final originalDebugPrint = debugPrint;
  debugPrint = (String? message, {int? wrapWidth}) {
    if (message != null) {
      talker.debug(message);
    }
    originalDebugPrint(message, wrapWidth: wrapWidth);
  };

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
