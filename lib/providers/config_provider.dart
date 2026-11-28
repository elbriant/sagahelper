import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_ce/hive.dart';
import 'package:sagahelper/models/config/config_manager.dart';
import 'package:sagahelper/models/config/persistent_settings.dart';
import 'package:shared_preferences/shared_preferences.dart';

final sharedPreferencesProvider = Provider<SharedPreferencesWithCache>((ref) {
  throw UnimplementedError('Override with ProviderScope');
});

/// Box Hive `config` con las claves de [ConfigKeys]. Se abre y se migra desde
/// SharedPreferences en `main.dart` ANTES de crear el `ProviderContainer` (así
/// `ConfigManager` no depende del orden con Favorites). SharedPreferences sigue
/// vivo para las claves `*Version` de `server_provider.dart`.
final configBoxProvider = Provider<Box<dynamic>>((ref) {
  throw UnimplementedError('Override with ProviderScope');
});

final configManagerProvider = Provider<ConfigManager>((ref) {
  final box = ref.watch(configBoxProvider);
  return ConfigManager(box);
});

final configProvider = NotifierProvider<ConfigNotifier, PersistentSettings>(
  ConfigNotifier.new,
);

class ConfigNotifier extends Notifier<PersistentSettings> {
  @override
  PersistentSettings build() {
    final manager = ref.read(configManagerProvider);
    return manager.loadSettings();
  }

  Future<void> updateSettings(ConfigKeys config, Object value) async {
    final manager = ref.read(configManagerProvider);
    await manager.saveSetting(config, value);
    state = manager.loadSettings();
  }
}
