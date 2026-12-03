import 'package:flutter_test/flutter_test.dart';
import 'package:sagahelper/core/image_fetch_queue.dart';
import 'package:sagahelper/providers/image_fetch_registry.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final ImageFetchRegistry registry = ImageFetchRegistry.instance;
  final List<Object> tokens = <Object>[];

  Object register({
    required Object routeScope,
    required int index,
    required String url,
  }) {
    final Object token = Object();
    tokens.add(token);
    registry.registerTile(
      token,
      index: index,
      urls: <String>[url],
      routeScope: routeScope,
    );
    return token;
  }

  tearDown(() {
    for (final Object token in tokens) {
      registry.unregisterTile(token);
    }
    tokens.clear();
  });

  test('applyRange no mezcla tiles de otra ruta', () {
    final Object routeA = Object();
    final Object routeB = Object();
    register(routeScope: routeA, index: 0, url: 'a');
    register(routeScope: routeB, index: 0, url: 'b');

    final Map<String, ImageFetchPriority> priorities =
        registry.prioritiesForRange(
      routeScope: routeA,
      isVisible: (_) => true,
    );

    expect(priorities, <String, ImageFetchPriority>{
      'a': ImageFetchPriority.visible,
    });
  });

  test('applyRange separa visible de prefetch dentro de la ruta', () {
    final Object route = Object();
    register(routeScope: route, index: 1, url: 'visible');
    register(routeScope: route, index: 8, url: 'prefetch');

    final Map<String, ImageFetchPriority> priorities =
        registry.prioritiesForRange(
      routeScope: route,
      isVisible: (int index) => index < 4,
    );

    expect(priorities['visible'], ImageFetchPriority.visible);
    expect(priorities['prefetch'], ImageFetchPriority.prefetch);
  });

  test('pushRoute/popRoute mantienen la pila y notifican a los listeners', () {
    final List<Object> routes = <Object>[];
    int notifications = 0;
    void listener() => notifications++;

    registry.addScopeListener(listener);
    addTearDown(() {
      registry.removeScopeListener(listener);
      for (final Object route in routes.reversed) {
        registry.popRoute(route);
      }
    });

    final Object routeA = Object();
    final Object routeB = Object();

    registry.pushRoute(routeA);
    routes.add(routeA);
    expect(registry.currentRoute, same(routeA));
    expect(notifications, 1);

    registry.pushRoute(routeB);
    routes.add(routeB);
    expect(registry.currentRoute, same(routeB));
    expect(notifications, 2);

    registry.popRoute(routeB);
    routes.removeLast();
    expect(registry.currentRoute, same(routeA));
    expect(notifications, 3);

    registry.popRoute(routeA);
    routes.removeLast();
    expect(registry.currentRoute, isNull);
    expect(notifications, 4);
  });
}
