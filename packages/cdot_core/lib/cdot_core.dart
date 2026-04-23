/// CDOT UMDM domain core — pure Dart models, enums, constants, and failures.
///
/// This package has zero Flutter dependencies so it can be reused from
/// pure-Dart isolates, CLI tooling, and server-side code later.
library cdot_core;

export 'src/constants/feature_flags.dart';
export 'src/constants/route_names.dart';
export 'src/enums/compliance_state.dart';
export 'src/enums/device_mode.dart';
export 'src/enums/enrollment_type.dart';
export 'src/enums/managed_app_state.dart';
export 'src/enums/message_priority.dart';
export 'src/failures/failure.dart';
export 'src/models/compliance_check.dart';
export 'src/models/device.dart';
export 'src/models/kiosk_config.dart';
export 'src/models/managed_app.dart';
export 'src/models/message.dart';
export 'src/models/policy.dart';
export 'src/models/user.dart';
