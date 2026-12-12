import 'package:flutter/material.dart';

/// The two status colours from the approved Board mock-ups that aren't in
/// theme.dart (ON AIR red and booked / in-use yellow). Everything else comes
/// from HopperColors, so theme.dart stays exactly as Hopper's.
class BoardColors {
  BoardColors._();

  /// ON AIR tiles and the ON AIR door screen.
  static const onAir = Color(0xFFE5372B);

  /// White text on the red ON AIR and green FREE door screens (as in the mock-ups).
  static const white = Color(0xFFFFFFFF);

  /// See-through dark panel on a coloured tile or door screen (rgba 0,0,0,.2).
  static const shade = Color(0x33000000);

  /// Dark at night: true black, so the TV gives off as little light as it can.
  static const night = Color(0xFF000000);

  /// In use / booked (yellow).
  static const yellow = Color(0xFFE0A100);
}
