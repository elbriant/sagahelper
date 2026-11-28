import 'package:flutter/material.dart';

class NavigationService {
  static GlobalKey<NavigatorState> rootNavigatorKey = GlobalKey<NavigatorState>();

  /// Alias del key root: el shell no tiene navigatorKey propio y los
  /// consumidores solo lo usan para `ScaffoldMessenger`/`Theme`/`showDialog`,
  /// que en root quedan por encima de la pill y de las rutas detail.
  static GlobalKey<NavigatorState> get navigatorKey => rootNavigatorKey;
}
