import 'package:flutter/material.dart';

class NavigationService {
  static GlobalKey<NavigatorState> rootNavigatorKey = GlobalKey<NavigatorState>();

  /// Históricamente el key del navigator del shell. Con el deep linking
  /// (responsive-ui.md Fase R9) el shell ya no tiene navigatorKey propio, así
  /// que alias al root: los consumidores (`snack_bar_service`, `popup_dialog`,
  /// `misc.fetchUpdateAndAlert`, `opinfo_archive_lore`) solo usan este contexto
  /// para `ScaffoldMessenger`/`Theme`/`showDialog`, y en root los diálogos
  /// quedan por encima de la pill y de las rutas detail (igual o mejor que
  /// cuando el shell alojaba ficha/recruitment).
  static GlobalKey<NavigatorState> get navigatorKey => rootNavigatorKey;
}
