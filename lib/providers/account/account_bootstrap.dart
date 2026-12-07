import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sagahelper/providers/account/account_provider.dart';

/// Pide los datos al abrir una vista de cuenta por deep link. Se pospone al
/// siguiente frame para no modificar providers durante el build.
void ensureAccountLoaded(WidgetRef ref) {
  final AccountState state = ref.read(accountProvider);
  if (state.session == null) return;
  if (state.snapshot != null) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(accountProvider.notifier).syncOnce();
    });
    return;
  }
  if (state.phase == AccountPhase.loadingData ||
      state.phase == AccountPhase.error) {
    return;
  }
  WidgetsBinding.instance.addPostFrameCallback((_) {
    final AccountState current = ref.read(accountProvider);
    if (current.session != null && current.snapshot == null) {
      ref.read(accountProvider.notifier).loadData();
    }
  });
}
