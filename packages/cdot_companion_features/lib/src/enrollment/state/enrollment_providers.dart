import 'package:cdot_core/cdot_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Currently selected enrollment method (QR vs URL). Drives copy on the
/// enrollment method picker.
final selectedEnrollmentMethodProvider =
    StateProvider<EnrollmentType?>((ref) => null);

/// Raw enrollment payload captured from the source the user chose — the
/// decoded text of a scanned QR code, or the URL typed in manually. Consumed
/// by the handoff flow that launches Android Device Policy.
final enrollmentPayloadProvider = StateProvider<String?>((ref) => null);
