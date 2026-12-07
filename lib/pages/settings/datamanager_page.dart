import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/foundation.dart' show debugPrint, kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_slidable/flutter_slidable.dart';
import 'package:sagahelper/components/traslucent_ui.dart';
import 'package:sagahelper/core/responsive.dart';
import 'package:sagahelper/core/snack_bar_service.dart';
import 'package:sagahelper/models/config/config_manager.dart';
import 'package:sagahelper/models/server_state.dart';
import 'package:sagahelper/providers/cache_provider.dart';
import 'package:sagahelper/providers/config_provider.dart';
import 'package:sagahelper/providers/connectivity_provider.dart';
import 'package:sagahelper/providers/gamedata_recovery.dart';
import 'package:sagahelper/providers/operator_news_provider.dart';
import 'package:sagahelper/providers/server_provider.dart';
import 'package:sagahelper/utils/misc.dart';
import 'package:sagahelper/providers/style_provider.dart';

/// On web gamedata lives only in memory, so selecting a server whose data is
/// not loaded downloads it automatically; web has no manual download button.
void _loadServerDataIfMissing(WidgetRef ref, Server server) async {
  final notifier = ref.read(serverProvider(server).notifier);
  final serverState = ref.read(serverProvider(server));
  final connected = ref.read(effectiveIsConnectedProvider);

  if (!connected || serverState.state == DataState.downloading) return;
  if (await notifier.existFiles()) return;

  notifier.downloadLastest();
}

class DataSettings extends ConsumerStatefulWidget {
  const DataSettings({super.key});

  @override
  ConsumerState<DataSettings> createState() => _DataSettingsState();
}

class _DataSettingsState extends ConsumerState<DataSettings> {
  @override
  void initState() {
    super.initState();

    Future(() {
      refreshServers();
    });
  }

  void refreshServers() async {
    for (Server server in Server.values) {
      ref.read(serverProvider(server).notifier).refresh();
    }
  }

  @override
  Widget build(BuildContext context) {
    final translucent =
        ref.watch(configProvider.select((p) => p.useTranslucentUi));

    return Scaffold(
      extendBodyBehindAppBar: true,
      extendBody: true,
      bottomNavigationBar: const SystemNavBar(),
      appBar: AppBar(
        flexibleSpace: ConditionalTranslucentWidget(
          conditional: translucent,
          child: Container(
            color: translucent ? Colors.transparent : null,
          ),
        ),
        backgroundColor: Theme.of(context)
            .colorScheme
            .surfaceContainer
            .withValues(alpha: translucent ? 0.5 : 1),
        title: const Text('Server & Data'),
        leading: IconButton(
          onPressed: () => goBackOr(context, '/more'),
          icon: const Icon(Icons.arrow_back),
        ),
      ),
      body: Padding(
        padding: const EdgeInsets.all(8.0),
        child: Builder(
          // Padding must be read inside the body: Scaffold inflates paddingOf.top
          // with the AppBar height there. In the build context it is only the system
          // inset, so the first title would sit under the AppBar.
          builder: (context) => ListView(
            padding: EdgeInsets.fromLTRB(
              context.centerInsetFor(800),
              MediaQuery.paddingOf(context).top + 8.0,
              context.centerInsetFor(800),
              24.0,
            ),
            children: [
              const ServerTile(server: Server.en),
              const Divider(),
              const ServerTile(server: Server.cn),
              const Divider(),
              const ServerTile(server: Server.jp),
              const Divider(),
              const ServerTile(server: Server.kr),
              const Divider(),
              const ServerTile(server: Server.tw),
              if (!kIsWeb) ...[
                const SizedBox(height: 20),
                Text(
                  'Drag to left to delete server data, drag to right to force fetch last data',
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.outline,
                    fontSize: 12,
                  ),
                  textAlign: TextAlign.center,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class ServerTile extends ConsumerWidget {
  const ServerTile({super.key, required this.server});
  final Server server;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final serverState = ref.watch(serverProvider(server));
    final currentServer =
        ref.watch(configProvider.select((p) => p.currentServer));
    final staticColors = ref.watch(styleProvider).colors;

    final String version = serverState.version ?? 'No version';
    final DataState state = serverState.state;
    final String? folderSize = serverState.folderSize;

    void changeServer(Server server) {
      ref
          .read(configProvider.notifier)
          .updateSettings(ConfigKeys.currentServer, server);

      /// lobotomize the cacheProvider
      ref.invalidate(cacheProvider);

      if (kIsWeb) _loadServerDataIfMissing(ref, server);
    }

    void getUpdate(Server server, DataState state) {
      switch (state) {
        case DataState.unknown:
          SnackBarService.showSnackBar('Try to force a fetch');
          if (serverState.version != null) changeServer(server);
        case DataState.fetching:
          SnackBarService.showSnackBar('Checking lastest version');
          if (serverState.version != null) changeServer(server);
        case DataState.hasUpdate:
          if (kIsWeb) {
            // Web has no manual download: changing server here triggers the
            // automatic load. It must run even when version is null, or a fresh
            // server would be unreachable from web.
            SnackBarService.showSnackBar(
              currentServer == server
                  ? 'New gamedata available, restart the app to update'
                  : 'Loading gamedata...',
            );
            changeServer(server);
          } else {
            SnackBarService.showSnackBar('starting to download last version');
            ref.read(serverProvider(server).notifier).downloadLastest();
          }
        case DataState.upToDate:
          changeServer(server);
        case DataState.error:
          SnackBarService.showSnackBar(
            'Something went wrong, try fetching later',
            type: SnackBarType.failure,
          );
          if (serverState.version != null) changeServer(server);
        case DataState.downloading:
          SnackBarService.showSnackBar('Downloading server files');
      }
    }

    void deleteServer() async {
      if (state == DataState.downloading) return;
      try {
        await ref.read(serverProvider(server).notifier).deleteServer();
        forgetGamedataRecoveryRequest(server);

        /// lobotomize the cacheProvider
        ref.invalidate(cacheProvider);

        await ref.read(operatorNewsProvider.notifier).forget(server);
      } catch (error) {
        debugPrint('deleteServer failed: $error');
        SnackBarService.showSnackBar(
          'Could not delete server data',
          type: SnackBarType.failure,
        );
      }
    }

    void forceFetch() async {
      ref.read(serverProvider(server).notifier).refresh();
    }

    return Slidable(
      startActionPane: kIsWeb
          ? null
          : ActionPane(
              motion: const StretchMotion(),
              children: [
                SlidableAction(
                  onPressed: (_) => forceFetch(),
                  backgroundColor: staticColors.blue,
                  foregroundColor: Colors.white,
                  icon: Icons.restart_alt,
                  label: 'Fetch',
                ),
              ],
            ),
      endActionPane: kIsWeb
          ? null
          : ActionPane(
              motion: const StretchMotion(),
              children: [
                SlidableAction(
                  onPressed: (_) => deleteServer(),
                  backgroundColor: staticColors.red,
                  foregroundColor: Colors.white,
                  icon: Icons.delete_forever,
                  label: 'Delete',
                ),
              ],
            ),
      child: ListTile(
        title: Text(
          '${server.folderLabel.toUpperCase()} · $version '
          '${folderSize != null && !kIsWeb ? '· $folderSize' : ''}',
        ),
        subtitle: currentServer == server
            ? Text(
                'Selected',
                style: TextStyle(
                  color: Theme.of(context).colorScheme.primary,
                ),
              )
            : null,
        trailing: switch (state) {
          DataState.hasUpdate => const Icon(Icons.update),
          DataState.upToDate => const Icon(Icons.done),
          DataState.error => const Icon(Icons.error),
          DataState.downloading => const Icon(Icons.downloading),
          DataState.unknown => const Icon(Icons.question_mark),
          DataState.fetching => const Icon(Icons.sync),
        },
        onTap: () {
          getUpdate(server, state);
        },
      ),
    );
  }
}
