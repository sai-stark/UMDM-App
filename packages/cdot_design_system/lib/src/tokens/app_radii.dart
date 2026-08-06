import 'package:flutter/widgets.dart';

/// Corner radii.
///
/// Tightened for the ink & paper direction. Rounder corners read as software
/// chrome; a record wants edges closer to a trimmed page. Nothing goes fully
/// square — Flutter's ink splashes and focus rings need a little relief to
/// look intentional.
abstract final class AppRadii {
  static const double small = 2;
  static const double medium = 6;
  static const double card = 10;
  static const double modal = 14;
  static const double large = 20;

  static const smallR = Radius.circular(small);
  static const mediumR = Radius.circular(medium);
  static const cardR = Radius.circular(card);
  static const modalR = Radius.circular(modal);
  static const largeR = Radius.circular(large);

  static const smallAll = BorderRadius.all(smallR);
  static const mediumAll = BorderRadius.all(mediumR);
  static const cardAll = BorderRadius.all(cardR);
  static const modalAll = BorderRadius.all(modalR);
  static const largeAll = BorderRadius.all(largeR);
}
