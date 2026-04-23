import 'package:flutter/widgets.dart';

abstract final class AppRadii {
  static const double small = 4;
  static const double medium = 8;
  static const double card = 12;
  static const double modal = 16;
  static const double large = 24;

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
