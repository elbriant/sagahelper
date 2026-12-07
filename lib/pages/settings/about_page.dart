import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:package_info_plus/package_info_plus.dart';

import 'package:flutter/material.dart';
import 'package:sagahelper/components/traslucent_ui.dart';
import 'package:sagahelper/core/global_data.dart';
import 'package:sagahelper/core/responsive.dart';
import 'package:sagahelper/core/snack_bar_service.dart';
import 'package:sagahelper/providers/config_provider.dart';
import 'package:sagahelper/providers/connectivity_provider.dart';
import 'package:sagahelper/utils/misc.dart';

final Future<PackageInfo> _packageInfo = PackageInfo.fromPlatform();

class AboutSettings extends ConsumerWidget {
  const AboutSettings({super.key});

  void checkUpdates(WidgetRef ref) async {
    final hasConnection = ref.read(effectiveIsConnectedProvider);
    final status = await fetchUpdateAndAlert(
      hasConnection: hasConnection,
      onError: (e) {
        SnackBarService.showSnackBar(
          "Couldn't check updates",
        );
      },
    );

    if (status == UpdateStatus.upToDate) {
      SnackBarService.showSnackBar("Already have lastest version");
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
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
        title: const Text('About'),
        leading: IconButton(
          onPressed: () => goBackOr(context, '/more'),
          icon: const Icon(Icons.arrow_back),
        ),
      ),
      // El Builder evalúa el padding DENTRO del body: solo ahí Scaffold infla
      // paddingOf.top con la altura de la appbar; en el contexto de build ese
      // valor es el inset del sistema (0 en web) y el primer título quedaría
      // bajo la appbar.
      body: Builder(
        builder: (context) => ListView(
          padding: EdgeInsets.fromLTRB(
            context.centerInsetFor(800),
            // Bajo la appbar (ya inflada); en compact sin el +8 el gif queda
            // pegado a la parte superior.
            MediaQuery.paddingOf(context).top + (context.isCompact ? 0.0 : 8.0),
            context.centerInsetFor(800),
            24.0,
          ),
          children: [
            // Compact: sin DrawerHeader ni alto fijo; el gif se aplasta ~15 %
            // y queda pegado arriba. No-compact conserva el bloque original.
            if (context.isCompact)
              LayoutBuilder(
                builder: (context, constraints) {
                  final height =
                      (constraints.maxWidth / 1.15).clamp(200.0, 300.0);
                  return SizedBox(
                    height: height,
                    child: Image.asset(
                      'assets/gif/saga_about.gif',
                      alignment: Alignment.center,
                      fit: BoxFit.fill,
                    ),
                  );
                },
              )
            else
              SizedBox(
                height: 220,
                child: DrawerHeader(
                  child: Image.asset(
                    'assets/gif/saga_about.gif',
                    alignment: Alignment.center,
                    fit: BoxFit.cover,
                  ),
                ),
              ),
            ListTile(
              title: const Text('Version'),
              subtitle: FutureBuilder<PackageInfo>(
                future: _packageInfo,
                builder: (
                  BuildContext context,
                  AsyncSnapshot<PackageInfo> snapshot,
                ) {
                  final String? version = snapshot.data?.version;
                  return Text(version == null ? appVersion : 'Beta $version');
                },
              ),
            ),
            ListTile(
              title: const Text('Check updates'),
              subtitle: const Text('tap to check for updates'),
              onTap: () => checkUpdates(ref),
            ),
            ListTile(
              title: const Text('Credits'),
              textColor: Theme.of(context).colorScheme.primary,
            ),
            const _Credits(),
            const SizedBox(height: 16),
            Center(
              child: Text(
                'Made with love for Saga ❤️',
                style: TextStyle(
                  color: Theme.of(context).colorScheme.primary,
                  fontSize: 18,
                ),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                IconButton(
                  onPressed: () =>
                      openUrl('https://github.com/elbriant/sagahelper'),
                  icon: Icon(
                    Icons.code,
                    size: 42,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _Credits extends StatelessWidget {
  const _Credits();

  @override
  Widget build(BuildContext context) {
    final creditsEntries = credits.entries.toList();

    return Column(
      children: List.generate(creditsEntries.length, (index) {
        return ListTile(
          title: Text(creditsEntries[index].key),
          subtitle: Text(creditsEntries[index].value["assets"]),
          onTap: () => openUrl(creditsEntries[index].value["link"]),
        );
      }),
    );
  }
}
