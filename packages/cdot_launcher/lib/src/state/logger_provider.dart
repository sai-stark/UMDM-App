import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:talker_flutter/talker_flutter.dart';

final talkerProvider = Provider<Talker>((ref) {
  final talker = TalkerFlutter.init();

  // Intercept standard debugPrint. Talker's default output itself calls
  // debugPrint, so we guard against re-entry to avoid an infinite loop.
  final originalDebugPrint = debugPrint;
  var inDebugPrint = false;
  debugPrint = (String? message, {int? wrapWidth}) {
    if (inDebugPrint) {
      originalDebugPrint(message, wrapWidth: wrapWidth);
      return;
    }
    inDebugPrint = true;
    try {
      if (message != null) {
        talker.debug(message);
      } else {
        originalDebugPrint(message, wrapWidth: wrapWidth);
      }
    } finally {
      inDebugPrint = false;
    }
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
