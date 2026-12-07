# AUDIT.md — Auditoría de implementación de SagaHelper

> **Rol de este documento**: reglamento operativo del auditor y registro vivo del estado,
> hallazgos y decisiones. Está subordinado a `AGENTS.md`.
>
> **Fecha de apertura**: 2026-11-28.
> **Alcance**: todos los archivos que **no** están en el índice de Git (modificados en el
> working tree, `MM` en su parte no staged y archivos sin trackear). Los archivos ya staged
> se consideran auditados y no se revisan, salvo que un cambio posterior los afecte.

---

## 1. Decisiones del usuario (2026-11-28)

| Tema | Decisión |
|---|---|
| `AGENTS.md` | No existía. Se crea una base con las reglas del usuario + convenciones del proyecto. `AGENTS.md` tiene prioridad sobre `AUDIT.md`. |
| `digest.txt` | Es un dump generado del repo (1,1 MB). Se elimina del working tree y se añade a `.gitignore`; no se commitea. |
| Política de comentarios | Estricta con matices: fuera narración, historial de fases (`Fase R..`), números de bug, TODOs y comentarios obvios. Se conservan solo **gotchas/invariantes no deducibles** y docstrings de contratos públicos complejos. |
| Excepción `global_data.dart` | **Prioridad del usuario (2026-11-28)**: los comentarios de `lib/core/global_data.dart` son notas personales de seguimiento; no se editan ni se borran, y quedan exentos de la política de comentarios. |
| Comentarios con personalidad | **Preferencia del usuario (2026-11-28)**: comentarios antiguos claramente informales/humorísticos del usuario pueden conservarse aunque no sean gotchas; no se eliminan por estilo ni se reportan como hallazgo. |
| Archivos staged | Ya auditados; no se re-auditan salvo interacción con un cambio nuevo. |
| Flujo | Auditar → delegar arreglo → re-auditar → stagear. Al final, delegar el commit con todo el staging. |

### Decisiones del usuario (2026-12-01, implementación F0–F6A)

| Tema | Decisión |
|---|---|
| Notas de `lib/core/global_data.dart` | **El diff no staged de las notas es del usuario** (TODOs y lista de retratos 404 incluidos). Se conservan tal cual; el auditor no las toca. La excepción de `AGENTS.md` sigue vigente. |
| Q6: plan de la calculadora | Persistir en Hive con **varios planes con nombre**. Botón en el AppBar de Material Calculator con **Save / Load / Delete all**; cada plan se guarda bajo el servidor actual. Cargar reemplaza el plan en memoria; guardar con un nombre existente lo sobrescribe; borrado individual y "Delete all" de los planes del servidor actual. |
| Rendimiento de imágenes (2026-12-02) | Reducir el fade de las imágenes en las grids de Entities/Items (~150 ms) y conservar `AnimatedScale`/`AnimatedOpacity` del icono de reserva (el usuario considera que quitarlo se ve mal). El detalle conserva el fade/animación largos. |

### Decisiones del usuario (2026-12-05, Stories + cuenta + TW)

| Tema | Decisión |
|---|---|
| Catálogo Stories | Catálogo curado (`story_review_table`) + catálogo extra con el resto de `story_table`, separado del curado. |
| Lector | Vertical y horizontal paginado; el lector desbloquea landscape temporalmente en Android y restaura portrait al salir. |
| Assets AVG | `sagapi-assets` ya publica `avg/characters`, `avg/backgrounds` y `avg/images`; URLs de muestra verificadas (200). La capa visual queda activa por defecto; `--dart-define=STORY_VISUALS=false` la apaga. Queda QA física de un fragmento real. |
| ArkPRTS | URL configurable, por defecto `https://arkprts.ashlen.top`; login EN/JP/KR por código de email. |
| Sesión | Persistir token en Hive; refrescar al abrir el panel; logout borra la sesión. |
| Alcance de cuenta | Perfil, roster, inventario y búsqueda pública de otros jugadores. Sin caché offline completa. |
| Mismatch de servidor | Avisar y ofrecer cambiar al servidor de la cuenta; si se rechaza, la cuenta queda bloqueada por mismatch. |
| Ficha de cuenta | Reutilizar la ficha de operador con baseline real y comparar materiales con el inventario. |
| TW | Añadir el servidor TW y corregir su hora a UTC+8. TW no se incluye en el login de cuenta (Yostar/Gryphline). |

La capa visual AVG está activa: se verificaron `char_220_grani_5.png`, `bg_med.png`, `ac1_0.png` y sprites `avg_...$1` contra `sagapi-assets`. Queda la QA física de GT-1 en Firefox/Android; `STORY_VISUALS=false` permite volver al lector de texto si hiciera falta.

### Preguntas pendientes

- Ninguna por ahora.

---

## 2. Reglas de auditoría (resumen operativo)

1. **Hardcoding**: buscar literales repetidos, fórmulas duplicadas, URLs/claves/rangos
   dispersos. Un literal solo se acepta si es una decisión de producto aislada en una
   constante con nombre, una exigencia de API externa o una constante local inevitable.
2. **Comentarios**: solo gotchas. Un comentario que se puede deducir del código es un fallo.
3. **Futuro agente**: nombres claros, una sola fuente de verdad, dependencias en una
   dirección, sin estado huérfano ni `Future`/`Completer` colgados.
4. **`AGENTS.md` manda**; después este documento; después los planes históricos.
5. **El auditor no edita código**: delega en un implementador y re-audita.
6. **Si hay ambigüedad, se pregunta al usuario** y se registra aquí.

Checklist por archivo:

- [ ] ¿Respeta `AGENTS.md` y los invariantes de `AGENTS.md §3`?
- [ ] ¿Tiene hardcoding innecesario o duplicado?
- [ ] ¿Los comentarios son solo gotchas?
- [ ] ¿Maneja errores, timeouts y cancelaciones sin colgar nada?
- [ ] ¿Comprueba `mounted`/`context.mounted` tras `await`?
- [ ] ¿Libera controllers, listeners, timers y scopes?
- [ ] ¿Web y nativo conservan su contrato (sin `dart:io` en runtime web)?
- [ ] ¿Las claves de caché/persistencia son únicas y estables?
- [ ] ¿El layout respeta los breakpoints y la paridad compacta?
- [ ] ¿Hay tests o verificación reproducible del cambio?
- [ ] ¿El archivo está formateado y sin artefactos/secretos?

---

## 3. Estado de la auditoría

Leyenda: `PENDIENTE` · `AUDITANDO` · `FIX_DELEGADO` · `RE-AUDITANDO` · `STAGED` ·
`EXCLUIDO` (artefacto).

### 3.1 Core / plataforma

| Archivo | Estado |
|---|---|
| `lib/core/net.dart` | PENDIENTE (A-001, A-012) |
| `lib/core/cached_image_provider.dart` | PENDIENTE (A-004) |
| `lib/core/image_fetch_queue.dart` | PENDIENTE (A-004) |
| `lib/providers/image_fetch_registry.dart` | PENDIENTE (A-004) |
| `lib/core/png_sanitizer.dart` | STAGED |
| `lib/core/sanitized_network_image.dart` | PENDIENTE (A-002) |
| `lib/core/responsive.dart` | STAGED |
| `lib/core/operator_grid.dart` | STAGED |
| `lib/core/freeze_probe.dart` | STAGED |
| `lib/core/web_background.dart` / `_web.dart` / `_stub.dart` | STAGED |
| `lib/core/user_download.dart` / `_io.dart` / `_web.dart` | STAGED |
| `lib/components/skeleton/chrome_metrics.dart` | STAGED |
| `lib/components/skeleton/chrome_state.dart` | STAGED |
| `lib/components/subprofession_icon.dart` | PENDIENTE (A-009) |

### 3.2 Datos / red / persistencia

| Archivo | Estado |
|---|---|
| `lib/data/game_data_source.dart` | STAGED |
| `lib/data/game_data_source_io.dart` | PENDIENTE (A-001) |
| `lib/data/game_data_source_web.dart` | PENDIENTE (A-005) |
| `lib/main.dart` | STAGED |
| `lib/models/config/config_manager.dart` | PENDIENTE (A-008) |
| `lib/models/config/persistent_settings.dart` | STAGED |
| `lib/models/config/types.dart` | STAGED |
| `lib/models/favorites/favorites_manager.dart` | STAGED |

### 3.3 Providers

| Archivo | Estado |
|---|---|
| `lib/providers/bulletin_provider.dart` | STAGED |
| `lib/providers/cache_provider.dart` | STAGED |
| `lib/providers/config_provider.dart` | STAGED |
| `lib/providers/connectivity_provider.dart` | STAGED |
| `lib/providers/operator_list_provider.dart` | STAGED |
| `lib/providers/operator_color_provider.dart` | PENDIENTE (A-003) |
| `lib/providers/server_provider.dart` | STAGED |

### 3.4 UI / componentes

| Archivo | Estado |
|---|---|
| `lib/app.dart` | PENDIENTE (A-006) |
| `lib/components/skeleton/global_notifier.dart` | PENDIENTE (A-006) |
| `lib/components/skeleton/global_offline_notifier.dart` | PENDIENTE (A-006) |
| `lib/components/skeleton/gamedata_bootstrap.dart` | STAGED |
| `lib/components/stored_image.dart` | STAGED |
| `lib/components/operator_info_page/operator_container.dart` | PENDIENTE (A-003) |
| `lib/components/operator_info_page/operator_lil_card.dart` | PENDIENTE (A-009) |
| `lib/components/operator_info_page/opinfo_archive_header.dart` | PENDIENTE (A-003) |
| `lib/components/operator_route/op_route_filters_appareance.dart` | STAGED |
| `lib/components/home/home_announcements.dart` | STAGED |
| `lib/components/home/home_main_widget.dart` | STAGED |
| `lib/components/home/home_orundum.dart` | STAGED |
| `lib/components/home/home_unlocked_today.dart` | STAGED |
| `lib/pages/operator/art_page.dart` | PENDIENTE (A-002, A-010, A-011) |
| `lib/pages/settings/about_page.dart` | STAGED |

### 3.5 Rutas

| Archivo | Estado |
|---|---|
| `lib/routes/home_route.dart` | STAGED |
| `lib/routes/operator_info_route.dart` | STAGED |
| `lib/routes/operators_route.dart` | STAGED |
| `lib/routes/settings_route.dart` | STAGED |

### 3.6 Plataforma / web / tests

| Archivo | Estado |
|---|---|
| `android/app/build.gradle.kts` | STAGED |
| `android/app/src/main/AndroidManifest.xml` | STAGED |
| `web/index.html` | STAGED |
| `.github/workflows/deploy-web.yml` | STAGED |
| `test/png_sanitizer_test.dart` | STAGED |
| `digest.txt` | EXCLUIDO — borrar + `.gitignore` (aprobado) |

### 3.7 Archivos ya staged (referencia)

Los archivos que ya estaban en el índice se consideran auditados y no se re-auditan. Tras la
primera limpieza se hizo un **pase global** (2026-11-28) sobre todo el código tracked para
quitar referencias de fase, TODOs y narración de los archivos staged-only que aún las tenían.
Ese pase respeta dos excepciones: los comentarios personales de `lib/core/global_data.dart`
(intocables) y los comentarios antiguos informales/humorísticos del usuario (se conservan como
personalidad). El `widget_test.dart` obsoleto se eliminó para que el suite completo pase.

Todos los archivos pendientes listados en §3.1–§3.6 quedaron **STAGED** el 2026-11-28. El
primer commit tiene 94 archivos; la limpieza global se commiteará aparte. No hay artefactos
generados (`digest.txt` está borrado e ignorado).

### 3.8 Implementación F0–F6A (2026-12-01)

> **Estado**: A-015…A-040 superaron la re-auditoría del 2026-12-01. La QA física Android
> del 2026-12-02 abrió A-041 (placeholders offline), A-042 (Retry de gamedata en
> Items/Entities), A-043 (jank de imágenes) y A-044…A-047 (feedback de Retry, prioridad por
> scroll, cacheExtent y cambio de pestañas); corregidos, re-auditados y staged el
> 2026-12-02. **QA física del usuario OK el 2026-12-03**: commit delegado. Los estados por
> fila reflejan solo la fase de corrección (histórico).

Auditada por dependencias. `global_data.dart` solo se revisa en sus constantes nuevas: las notas
son del usuario (§1) y están exentas. Archivos añadidos por las correcciones:
`lib/models/materials/material_plan.dart`, `material_plan_store.dart`,
`lib/components/materials/material_plans_sheet.dart`, `lib/providers/provider_retry.dart`,
`test/fixtures/gamedata/fixtures.dart`, `test/provider_retry_test.dart`.

**Núcleo / modelos nuevos**

| Archivo | Estado |
|---|---|
| `lib/core/app_sheet.dart` | PENDIENTE |
| `lib/core/friendly_error.dart` | FIX_DELEGADO (A-024) |
| `lib/core/gamedata_env.dart` | PENDIENTE |
| `lib/core/entities/character_kinds.dart` | PENDIENTE |
| `lib/core/entities/catalog_builder.dart` | FIX_DELEGADO (A-037) |
| `lib/core/entities/class_letters.dart` | PENDIENTE |
| `lib/core/entities/enemy_stats_parser.dart` | PENDIENTE |
| `lib/core/materials/exp_cards.dart` | FIX_DELEGADO (A-023) |
| `lib/core/materials/material_costs.dart` | PENDIENTE |
| `lib/models/entities/catalog_entry.dart` | PENDIENTE |
| `lib/models/entities/catalog_options.dart` | FIX_DELEGADO (A-019) |
| `lib/models/entities/enemy_handbook.dart` | PENDIENTE |
| `lib/models/entities/enemy_stats.dart` | PENDIENTE |
| `lib/models/items/game_item.dart` | PENDIENTE |
| `lib/models/materials/material_bag.dart` | PENDIENTE |
| `lib/models/materials/material_baseline.dart` | PENDIENTE |
| `lib/models/materials/material_step.dart` | PENDIENTE |
| `lib/models/materials/operator_plan_entry.dart` | FIX_DELEGADO (A-029) |
| `lib/models/news/operator_news_record.dart` | PENDIENTE |
| `lib/models/news/operator_news_store.dart` | FIX_DELEGADO (A-036) |
| `lib/models/errors.dart` | PENDIENTE |

**Providers**

| Archivo | Estado |
|---|---|
| `lib/providers/enemy_stats_provider.dart` | FIX_DELEGADO (A-020) |
| `lib/providers/entity_catalog_provider.dart` | FIX_DELEGADO (A-019, A-020, A-032) |
| `lib/providers/gamedata_recovery.dart` | PENDIENTE |
| `lib/providers/item_table_provider.dart` | FIX_DELEGADO (A-020) |
| `lib/providers/material_plan_provider.dart` | FIX_DELEGADO (A-025) |
| `lib/providers/material_totals_provider.dart` | FIX_DELEGADO (A-029, A-038) |
| `lib/providers/operator_material_provider.dart` | PENDIENTE |
| `lib/providers/operator_news_provider.dart` | FIX_DELEGADO (A-018, A-022) |
| `lib/providers/operator_list_provider.dart` | FIX_DELEGADO (A-018) |
| `lib/providers/server_provider.dart` | FIX_DELEGADO (A-016, A-033, A-034) |

**Componentes nuevos**

| Archivo | Estado |
|---|---|
| `lib/components/entities/entity_tile.dart` | FIX_DELEGADO (A-037) |
| `lib/components/entities/entity_detail_view.dart` | FIX_DELEGADO (A-022) |
| `lib/components/entities/entity_filters_popup.dart` | PENDIENTE |
| `lib/components/extra/extra_card.dart` | FIX_DELEGADO (A-038) |
| `lib/components/items/game_item_tile.dart` | FIX_DELEGADO (A-021) |
| `lib/components/items/game_item_sheet.dart` | FIX_DELEGADO (A-021, A-022) |
| `lib/components/materials/material_chip.dart` | FIX_DELEGADO (A-021) |
| `lib/components/materials/material_cost_button.dart` | PENDIENTE |
| `lib/components/materials/material_cost_list.dart` | FIX_DELEGADO (A-021) |
| `lib/components/materials/material_cost_sheet.dart` | PENDIENTE |
| `lib/components/materials/operator_picker_sheet.dart` | PENDIENTE |
| `lib/components/materials/plan_operator_card.dart` | FIX_DELEGADO (A-030) |
| `lib/components/operator_info_page/new_operator_badge.dart` | FIX_DELEGADO (A-021) |
| `lib/components/saga_busy.dart` | PENDIENTE |
| `lib/components/skeleton/grid_skeleton.dart` | PENDIENTE |
| `lib/components/gamedata_status.dart` | PENDIENTE |

**Componentes / páginas modificados**

| Archivo | Estado |
|---|---|
| `lib/components/operator_info_page/operator_container.dart` | PENDIENTE |
| `lib/components/operator_info_page/operator_modules.dart` | PENDIENTE |
| `lib/components/operator_info_page/operator_skill.dart` | PENDIENTE |
| `lib/components/operator_info_page/operator_stats.dart` | FIX_DELEGADO (A-037) |
| `lib/components/operator_route/op_route_filters_appareance.dart` | PENDIENTE |
| `lib/components/operator_route/op_route_loading.dart` | ELIMINADO — sin referencias |
| `lib/components/popup_dialog.dart` | PENDIENTE |
| `lib/components/recruitment/rarity_pie_chart.dart` | PENDIENTE |
| `lib/components/saga_error.dart` | FIX_DELEGADO (A-024) |
| `lib/components/stored_image.dart` | PENDIENTE |
| `lib/pages/operator/art_page.dart` | PENDIENTE |
| `lib/pages/settings/datamanager_page.dart` | FIX_DELEGADO (A-018, A-022, A-035) |
| `lib/pages/tools/recruitment_page.dart` | PENDIENTE |

**Rutas / arranque**

| Archivo | Estado |
|---|---|
| `lib/routes/entities_route.dart` | FIX_DELEGADO (A-017) |
| `lib/routes/entity_info_route.dart` | FIX_DELEGADO (A-015, A-031, A-035) |
| `lib/routes/items_route.dart` | FIX_DELEGADO (A-021) |
| `lib/routes/materials_route.dart` | FIX_DELEGADO (A-025, A-029, A-035) |
| `lib/routes/info_route.dart` | PENDIENTE |
| `lib/routes/operators_route.dart` | PENDIENTE |
| `lib/routes/tools_route.dart` | PENDIENTE |
| `lib/app.dart` | PENDIENTE |
| `lib/main.dart` | FIX_DELEGADO (A-025) |

**Core / config modificados**

| Archivo | Estado |
|---|---|
| `lib/core/global_data.dart` | FIX_DELEGADO (A-021; notas del usuario exentas) |
| `lib/core/operator_grid.dart` | PENDIENTE |
| `lib/core/responsive.dart` | PENDIENTE |
| `lib/models/config/config_manager.dart` | PENDIENTE |
| `lib/models/config/local_data_manager.dart` | PENDIENTE |
| `lib/models/config/persistent_settings.dart` | PENDIENTE |

**Plataforma / assets / tests**

| Archivo | Estado |
|---|---|
| `lib/data/game_data_source_io.dart` | REABIERTO por A-016/A-034 (cancelación de cores; ya estaba STAGED) |
| `lib/data/game_data_source_web.dart` | REABIERTO por A-028 (ya estaba STAGED; la ficha de descarga web cambia) |
| `lib/core/net.dart` | REABIERTO por A-028 (nuevo perfil de descarga) |
| `android/app/build.gradle.kts` | PENDIENTE |
| `android/app/src/debug/AndroidManifest.xml` | PENDIENTE |
| `pubspec.yaml` | PENDIENTE |
| `assets/extra/enemies/*.png` (5) | PENDIENTE |
| `assets/extra/items/*.png` (4) | PENDIENTE |
| `test/enemy_stats_test.dart` | PENDIENTE |
| `test/entity_catalog_test.dart` | PENDIENTE |
| `test/game_file_groups_test.dart` | PENDIENTE |
| `test/game_item_test.dart` | PENDIENTE |
| `test/load_states_test.dart` | PENDIENTE |
| `test/material_costs_test.dart` | PENDIENTE |
| `test/material_plan_test.dart` | PENDIENTE |
| `test/new_operator_badge_test.dart` | PENDIENTE |
| `test/operator_news_test.dart` | PENDIENTE |
| `test/fixtures/gamedata/*.json` (6) | PENDIENTE |

Los archivos nuevos de A-025/A-036 ya están registrados en el encabezado de esta sección y en las tablas.

### Re-auditoría final (2026-12-01)

- `flutter analyze --no-pub`: **0 issues** (118,0 s, ejecutado por el auditor tras A-039/A-040).
- `flutter test`: **142/142**.
- `flutter build web --release`: **OK** (87,5 s; `build/web` 10:25).
- `flutter build apk --release`: **OK** (171,5 s; `app-release.apk` 82.844.069 B = 79,0 MiB, 10:29).
- `git diff --check`: solo el trailing whitespace preexistente de las notas del usuario en
  `lib/core/global_data.dart:7`; no se toca.
- QA física pendiente antes del commit: Firefox y Android del flujo de primera instalación
  (A-016), throttling Slow 4G del detalle de enemigo (A-028), planes guardados/cargados
  (A-025) y deep link a entidad filtrada (A-031). Los builds y el suite están verdes, pero
  `AGENTS.md §2.6/§4` exige la prueba en dispositivo; no se declara el cierre hasta hacerla.

### Re-auditoría QA Android (2026-12-02)

La QA física abrió A-041…A-043. Correcciones verificadas:

- **A-041**: rama offline de `StoredCustomImage` honra `placeholderOnError`; offline sin
  caché/error ⇒ transparente o fallback del tile, nunca `avatar.png`; el header de operador
  ya no usa el avatar genérico. La rama offline con archivo cacheado usa transparente como
  placeholder cuando `placeholderOnError == false`.
- **A-042**: `retryGamedata` + `shouldDownloadGamedata` + `invalidateWhenGamedataSettles`
  con flujos `items`/`entities`. El Retry relanza la descarga completa si el servidor quedó
  en `error`/`hasUpdate` o falta gamedata; si solo falló un extra, invalida sus providers.
- **A-043**: P0 (sin rebuild del provider de imagen, `ScrollAwareImageProvider`,
  `FilterQuality.low` en grids, cliente HTTP compartido) + P1 aprobado por el usuario
  (fade 150 ms en grids; `AnimatedScale`/`AnimatedOpacity` del icono se conservan; detalle
  con defaults). Queda como residual P2 el sistema de scope/prioridad del grid de
  operadores y el `existsSync` por build; solo si la QA sigue notando jank.

Verificación del auditor: `flutter analyze --no-pub` **0 issues** (6,6 s), `flutter test`
**152/152**, `flutter build web --release` OK (109,2 s), `flutter build apk --release` OK
(354,7 s; 79,0 MB), instalado y lanzado en el S22 sin `FATAL`/`E/flutter` en logcat.
QA física de los tres fixes pendiente por el usuario.

### Segunda ronda QA Android (2026-12-02)

A-044/A-045/A-046:

- **A-044**: `retryGamedata` es asíncrono y espera descarga + provider del flujo;
  `GamedataRetryState` mantiene `retryingGamedata` y lo suma a `downloading`, así el saga
  aparece en el mismo tap. Reset en `finally` con `mounted`.
- **A-045**: nuevo `ImageFetchGridView` compartido por Entities/Items (tokens por índice,
  rango visible, `holdDispatch`, `EagerImageLoadPhysics`, `cacheExtent` 160) y registry con
  `routeScope` para no mezclar grids vivas; `EntityTile`/`GameItemTile` registran/liberan sus
  URLs. `EntityInfoRoute` monta host para degradar el grid al abrir detalle. Test de registry.
- **A-046**: `kCardsGridCacheExtent = 160.0`.

**A-047**: `ImageFetchScopeHost` usa `TickerMode.valuesOf` para push/pop al activar/desactivar
la rama del `IndexedStack`; `pushRoute` notifica a los scope listeners y `popRoute` no libera
el token si la rama se reactivó antes del frame. Test de push/pop/notificación.

Verificación del auditor final: `flutter analyze --no-pub` **0 issues** (12,0 s), `flutter test`
**155/155**, `flutter build web --release` OK (222,4 s), `flutter build apk --release` OK
(851,6 s; 79,0 MB), instalado y lanzado en el S22 sin `FATAL`/`E/flutter` en logcat.
Residual P2-11 (`existsSync` por build) si el scroll aún no convence. **QA física del usuario
OK el 2026-12-03** para A-041…A-047; commit delegado.

### 3.9 Implementación v0.7 (2026-12-07)

> **Estado**: cerrada el 2026-12-07. Auditoría retroactiva del working tree `0.7.0+4`
> (Stories, cuenta ArkPRTS, servidor TW y ajustes de materiales/operadores). Cambios: 47
> archivos modificados, 88 archivos Dart nuevos, 8 assets locales y 32 archivos
> test/fixtures nuevos. La tabla siguiente es el estado **inicial** de la ronda; el cierre está en §4
> (A-048…A-067) y en la bitácora. Verificación final: `flutter analyze --no-pub` **0
> issues**, `flutter test` **303/303**, `flutter build web --release` OK (89,0 s) y
> `flutter build apk --release` OK (81,4 MB). Los archivos staged no se re-auditan salvo
> interacción; las notas de `lib/core/global_data.dart` siguen exentas. Queda la QA física
> Firefox/Android y la QA con cuenta real.

**Núcleo/modelos nuevos**

| Archivo | Estado |
|---|---|
| `lib/core/account/account_api.dart`, `account_parser.dart`, `account_snapshot_codec.dart`, `account_url.dart`, `account_module_labels.dart`, `account_supported_servers.dart`, `skin_ownership.dart` | PENDIENTE (A-050) |
| `lib/core/stories/story_asset_source.dart`, `story_catalog_parser.dart`, `story_cover_parser.dart`, `story_path_resolver.dart`, `story_routes.dart`, `story_script_parser.dart`, `story_text_sanitizer.dart` | PENDIENTE (A-060, A-061) |
| `lib/core/materials/material_shortfall.dart`, `lib/core/operators/operator_resolver.dart`, `operator_hero_tags.dart`, `lib/core/server_time.dart` | PENDIENTE |
| `lib/models/account/*` (8), `lib/models/stories/*` (5), `lib/models/items/item_sort.dart` | PENDIENTE (A-050) |

**Providers**

| Archivo | Estado |
|---|---|
| `lib/providers/account/account_bootstrap.dart`, `account_provider.dart`, `account_selectors.dart` | PENDIENTE (A-050) |
| `lib/providers/stories/story_catalog_provider.dart`, `story_cover_provider.dart`, `story_progress_provider.dart`, `story_raw_provider.dart`, `story_script_provider.dart` | PENDIENTE (A-060) |
| `lib/providers/operator_info_route_provider.dart` | PENDIENTE |

**Componentes/páginas**

| Archivo | Estado |
|---|---|
| `lib/components/account/*` (6), `lib/components/stories/*` (9) | PENDIENTE (A-055–A-057, A-063) |
| `lib/pages/account/*` (5), `lib/pages/stories/*` (5) | PENDIENTE (A-051, A-053, A-055, A-061) |
| `lib/components/operator_info_page/opinfo_archive_header.dart`, `operator_talents.dart` | PENDIENTE (A-056, A-059) |
| `lib/components/operator_info_page/operator_stats.dart`, `operator_skill.dart`, `operator_modules.dart`, `opinfo_archive_lore.dart`, `opinfo_archive_skill.dart`, `operator_container.dart`, `lib/components/potentials_tile.dart`, `lib/components/slider_selector.dart`, `lib/pages/operator/archive_page.dart`, `art_page.dart`, `skeleton.dart` | PENDIENTE |
| `lib/components/materials/material_cost_list.dart`, `material_cost_sheet.dart`, `material_chip.dart`, `material_cost_button.dart`, `operator_picker_sheet.dart`, `plan_operator_card.dart` | PENDIENTE (A-054) |
| `lib/components/items/game_item_tile.dart`, `lib/components/extra/extra_card.dart` | PENDIENTE (A-062) |

**Rutas/arranque/plataforma**

| Archivo | Estado |
|---|---|
| `lib/app.dart`, `lib/main.dart`, `lib/routes/home_route.dart`, `info_route.dart`, `items_route.dart`, `operator_info_route.dart` | PENDIENTE (A-061) |
| `lib/models/config/config_manager.dart`, `local_data_manager.dart`, `persistent_settings.dart` | PENDIENTE |
| `lib/data/game_data_source_io.dart`, `lib/data/game_data_source_web.dart`, `lib/providers/server_provider.dart` | PENDIENTE (A-048, A-049) |
| `modded_packages/flowder-0.2.0/lib/src/flowder.dart`, `pubspec.yaml`, `android/app/build.gradle.kts`, `assets/extra/stories/*` | PENDIENTE (A-064) |

**Tests/fixtures**

| Archivo | Estado |
|---|---|
| `test/account_api_test.dart`, `account_parser_test.dart`, `account_snapshot_codec_test.dart`, `account_operator_test.dart`, `account_operator_banner_test.dart`, `account_module_labels_test.dart`, `skin_ownership_test.dart` | PENDIENTE |
| `test/story_asset_source_test.dart`, `story_catalog_parser_test.dart`, `story_cover_parser_test.dart`, `story_path_resolver_test.dart`, `story_progress_test.dart`, `story_script_parser_test.dart`, `story_text_sanitizer_test.dart` | PENDIENTE |
| `test/material_shortfall_test.dart`, `operator_talents_test.dart`, `server_time_test.dart`, `game_data_source_io_test.dart`, `test/fixtures/account/*`, `test/fixtures/story/*` | PENDIENTE |

**Modificados con auditoría pendiente**

`lib/components/operator_info_page/operator_talents.dart`, `opinfo_archive_lore.dart`,
`opinfo_archive_skill.dart`, `lib/pages/operator/art_page.dart`, `lib/pages/settings/about_page.dart`,
`settings_page.dart`, `datamanager_page.dart`, `lib/core/global_data.dart` (solo constantes),
`lib/core/materials/material_costs.dart`, `lib/models/materials/material_baseline.dart`,
`material_step.dart`, `lib/routes/*`, `test/game_file_groups_test.dart`,
`test/material_costs_test.dart`. Los cambios de formato sin lógica se aceptan como parte del
lote; no se reformatea nada más.

Hallazgos A-048…A-063 abiertos en §4. Ningún archivo del lote se stagea hasta corregir y
re-auditar; la QA física de Firefox/Android sigue pendiente (§2.6).

---

## 4. Hallazgos

| ID | Severidad | Archivo(s) | Hallazgo | Estado |
|---|---|---|---|---|
| A-001 | Alta | `lib/data/game_data_source_io.dart`, `lib/core/net.dart` | El `Future.wait(downloadTasks)` de la descarga nativa se envuelve en el perfil de datos (15 s × 3 reintentos). Un gamedata de hasta ~73 MB en red lenta tarda más de 45 s: la descarga se marca como fallida aunque siga avanzando. Además, reintentar un `Future.wait` de futuros ya en vuelo no reinicia nada. | PASS — `kNetDownloadIdleTimeout` por archivo, cancelación del `DownloaderCore` y errores de cabecera propagados. |
| A-002 | Alta | `lib/pages/operator/art_page.dart`, `lib/core/sanitized_network_image.dart` | Mojibake UTF-8/Latin-1: 59 líneas de comentarios corruptos en `art_page.dart` y comentarios/diagnósticos corruptos (`Máx.`, `tamaño`, `función`…) en `sanitized_network_image.dart`. | PASS — UTF-8 limpio; sin secuencias de mojibake; comentarios de fase eliminados. |
| A-003 | Alta | `lib/components/operator_info_page/opinfo_archive_header.dart`, `lib/providers/operator_color_provider.dart`, `lib/components/operator_info_page/operator_container.dart` | Colisión de clave de caché `{id}_dl0.png`: la cabecera/paleta piden el avatar sin sufijo `_2` y el grid lo pide con `_2` para `opIdMustHaveE2avatar`; el archivo en disco se reutiliza con la URL equivocada (avatar/tema incorrectos). | PASS — helpers `operatorAvatarUrl`/`operatorAvatarCacheFilename`; sufijo `_2` y `OperatorDisplayMode.avatar.index`; lista duplicada de recruitment eliminada. |
| A-004 | Media | `lib/core/cached_image_provider.dart`, `lib/core/image_fetch_queue.dart`, `lib/providers/image_fetch_registry.dart` | `NetImage` cae a `ImageFetchScope.current` cuando el scope es `null`. Una página sin host (recruitment, settings, etc.) puede heredar el token del grid/ficha y ser cancelada al morir esa ruta. Además, una entrada pedida sin scope y luego registrada por un tile se vuelve cancelable (`everScoped`), aunque el consumidor sin scope siga esperando. | PASS — sin fallback global; `everUnscoped` impide cancelar entradas sin scope; token compartido vía `InheritedWidget`. |
| A-005 | Media | `lib/data/game_data_source_web.dart` | `deleteServer()` limpia la caché en memoria pero no `_inFlight`: una petición antigua en vuelo puede repoblar la caché después de borrar/cambiar de versión y dejar datos obsoletos que `existFiles()` dará por buenos. | PASS — generación por servidor, poda selectiva de `_inFlight`, `whenComplete` con comprobación de identidad. |
| A-006 | Media | `lib/app.dart`, `lib/components/skeleton/global_notifier.dart`, `lib/components/skeleton/global_offline_notifier.dart` | Si el banner offline y el de tareas están visibles a la vez, ambos suman `MediaQuery.padding.top` a su altura: el notch se cuenta dos veces y el contenido queda más abajo de lo previsto. | PASS — el primer banner incluye el inset; el segundo lo omite (`includeStatusBarInset`). |
| A-007 | Media | Varios nuevos/modificados | Comentarios de narración, historial de fases (`Fase R..`), `Bug C`, `pre-deploy`, TODOs y explicaciones obvias; incumplen `AGENTS.md §2.2`. Requiere limpieza conservando solo gotchas. | PASS — limpieza en todos los archivos pendientes; `flutter analyze` limpio. |
| A-008 | Baja | `lib/models/config/config_manager.dart`, `lib/providers/server_provider.dart` | Los índices leídos de Hive/prefs se usan directamente (`Server.values[...]`, `OperatorDisplayMode.values[...]`, `ThemeMode.values[...]`, `allCustomThemes[...]`). Un valor corrupto/fuera de rango tumba el arranque con `RangeError`. | PASS — `_atIndex` con fallback, JSON corrupto re-sembrado y `Server.fromJson` acotado. |
| A-009 | Baja | `lib/components/operator_info_page/operator_lil_card.dart`, `lib/components/subprofession_icon.dart` | El icono remoto de subprofesión en las cards relacionadas usa `Image` sin `errorBuilder`; un 404/red deja el hueco sin degradar limpiamente (el widget del chip sí tiene `errorBuilder`). | PASS — `errorBuilder` añadido en `_DecoratedClassImage`. |
| A-010 | Baja | `lib/pages/operator/art_page.dart` | `downloadArt()` hace `Navigator.pop(context)` desde el `State` de la página apoyándose en que la hoja modal es la ruta superior; si se reutiliza desde otro contexto, cierra la pantalla equivocada. | PASS — el caller cierra la hoja con `sheetContext`; `downloadArt` ya no hace pop. |
| A-011 | Baja | `lib/pages/operator/art_page.dart` | `FullscreenArtsPage.dispose()` fija `portraitUp` incondicionalmente; en tabletas (que R0 permite rotar) la salida del visor deja la app bloqueada en vertical. | PASS — restaura `portraitUp` solo en compact; en tablet/desktop limpia la restricción. |
| A-012 | Baja | `lib/core/net.dart` | Carácter chino suelto (`引入`) en un comentario; además hay narración de fases que cae en A-007. | PASS — texto corregido. |
| A-013 | Higiene | `digest.txt`, `.gitignore` | Dump generado de 1,1 MB sin trackear; no debe entrar al repo. | PASS — borrado y añadido a `.gitignore`. |
| A-014 | Media | `lib/data/game_data_source_io.dart` | Si todos los archivos fallaban en la fase de cabeceras, `downloadFiles` podía retornar sin lanzar; el contrato de error solo se cumplía para fallos en caliente. | PASS — `firstError` recoge cabeceras y `Future.wait`, y se lanza al final. |
| A-015 | **Alta** | `lib/routes/entity_info_route.dart` (`_EntityLoading`, ~L72-90) | `ShimmerLoadingMask` exige un ancestro `Shimmer`; su `build` hace `Shimmer.of(context)!` y aquí no hay ninguno. Cualquier carga del detalle de entidad (F5/deep link `/extra/entities/:id`, id inexistente) lanza `Null check operator used on a null value` antes de pintar. Además la caja usa `Colors.black`, no el color de superficie. | PASS |
| A-016 | **Alta** | `lib/providers/server_provider.dart` (`_ensureExtraFile`/`_downloadExtraFile` ~L235-296 vs `downloadLastest` ~L441-519, `deleteServer` ~L521) | Carrera de escritores sobre el mismo archivo: `downloadLastest` descarga `kFiles` (incluye `enemyHandbook` e `itemTable`) y `ensureExtraFiles` puede lanzar a la vez otro `DownloaderCore` de flowder sobre la misma ruta si el usuario abre Items/Entities durante la descarga completa. `_extraDownloads` solo deduplica extra-vs-extra; no espera a la descarga completa ni re-comprueba `existFiles` tras esperar la sonda de conexión. El archivo puede quedar truncado/corrupto y `verifyDownloadedLastest` no lo detecta (solo mira el núcleo). `deleteServer` tampoco invalida descargas extra en vuelo. | PASS |
| A-017 | Media | `lib/routes/entities_route.dart` (retry ~L110-114 y refresh ~L200-204) | El botón Retry/refresh solo invalida `entityCatalogProvider`, pero este espera a `enemyHandbookProvider.future` y `operatorListProvider.future`; si cualquiera quedó en error, el future cacheado vuelve a fallar y el botón no recupera nada. Tampoco reintenta la descarga del handbook ni limpia el guard `_requestedServers` de `gamedata_recovery`. | PASS |
| A-018 | Media | `lib/providers/operator_list_provider.dart` (~L139-143), `lib/providers/operator_news_provider.dart` (~L39-65), `lib/pages/settings/datamanager_page.dart` (~L173-182) | El registro de NEW está acoplado al camino crítico: `reconcile` se espera dentro de `operatorListProvider` y un fallo de escritura de Hive tumba toda la lista de operadores. En datamanager, `deleteServer()` es `async void` y el nuevo `await forget(...)` no captura errores (excepción asíncrona no controlada). | PASS |
| A-019 | Media | `lib/models/entities/catalog_options.dart`, `lib/providers/entity_catalog_provider.dart` (~L69-73) | `CatalogOptions` no implementa `==`/`hashCode` y `entityCatalogProvider` lo usa como dependencia: cada `updateSettings` (que recarga todos los ajustes creando una instancia nueva) o el mero cambio de `columns` (layout) reconstruye el catálogo completo, recorriendo el `character_table` de ~14 MB. | PASS |
| A-020 | Media | `lib/providers/item_table_provider.dart`, `entity_catalog_provider.dart`, `enemy_stats_provider.dart` | No declaran `retry`; Riverpod 3.1.0 aplica `ProviderContainer.defaultRetry` (10 reintentos con backoff hasta 6,4 s) a los `FutureProvider`. Un `FormatException` de gamedata ausente o un JSON corrupto se reintenta 10 veces (re-parseo de 1,7/14 MB y descargas extra repetidas), en contra del perfil de red explícito del proyecto. | PASS |
| A-021 | Baja | `lib/routes/items_route.dart` (~L134/L218), `lib/components/items/game_item_tile.dart`, `game_item_sheet.dart`, `material_chip.dart`, `material_cost_list.dart`, `new_operator_badge.dart` | Duplicación que incumple `AGENTS.md §2.1`: minTile de items `118/160` repetido; URL `'$kItemIconRepo/$iconId.png'` repetida en 4 archivos (y `GOLD`/`sprite_exp_card_t1` en la lista); color `0xFF00E676` repetido en el badge. Extraer `itemIconUrl(iconId)`, un helper/const de ancho de tile y una constante de color. | PASS |
| A-022 | Baja | `lib/providers/operator_news_provider.dart` (~L17), `lib/pages/settings/datamanager_page.dart` (~L180), `lib/components/entities/entity_detail_view.dart` (~L29), `lib/components/items/game_item_sheet.dart` | Comentarios que incumplen `AGENTS.md §2.2`: "que marked como nuevos" (error), `///` narrando una sentencia, "Variantes de este enemigo..." y docstrings triviales del sheet de items. Corregir/eliminar sin añadir narración. | PASS |
| A-023 | Baja | `lib/core/materials/exp_cards.dart` (~L25-28) | Si una tarjeta de EXP llega con valor 0 (tabla corrupta), `(missing / 0).ceil()` lanza `UnsupportedError`; filtrar valores `<= 0` al construir `cardValues` o antes de dividir. | PASS |
| A-024 | Baja | `lib/core/friendly_error.dart` (~L26-29), `lib/components/saga_error.dart` (~L66-70) | `FormatException.message` es `dynamic`; se devuelve como `String` sin convertir. Un mensaje no-String produce `TypeError` en la UI. Usar `.toString()`/validar. | PASS |
| A-025 | Media (feature pedida) | `lib/providers/material_plan_provider.dart`, `lib/routes/materials_route.dart`, `lib/main.dart` | El plan de la calculadora no se persiste (Q6). Decisión del usuario: varios planes con nombre en Hive, botón en el AppBar de Material Calculator con Save / Load / Delete all, por servidor actual; cargar reemplaza el plan, guardar con nombre existente sobrescribe. Implementar con validación tolerante, tests y paridad web/Android. | PASS |
| A-026 | Media | `test/game_file_groups_test.dart` (~L10-38), `test/material_costs_test.dart` (~L113-118), `test/material_plan_test.dart` (~L41-114) | Tests débiles/tautológicos: las longitudes de `kCoreFiles`/`kFiles` se comparan con la misma fórmula que las define (no detectan un archivo mal clasificado) y `kFiles` ya es `Set`; el tramo parcial de niveles solo comprueba `< full` sin golden; `MaterialPlanNotifier.add/remove/update/clear` y la agregación de `MaterialTotals` no se prueban. | PASS |
| A-027 | Baja | `test/*_test.dart`, `test/fixtures` | Higiene de tests: helper `_fixture` y ruta `test/fixtures/gamedata` repetidos; `final dynamic bag` en material_plan_test; el parser de stats no ejercita la selección `level: 0` ni el fallback a la primera entrada; `moduleSteps` solo se prueba con una etapa; el test del badge es solo un smoke; comentarios de test que no son gotchas. | PASS |
| A-028 | Media | `lib/data/game_data_source_web.dart` (~L39-47), `lib/core/net.dart` (~L46-48), `lib/providers/enemy_stats_provider.dart` (~L17) | Web: los extras (y el gamedata completo) usan el perfil de datos de 15 s × 3 reintentos. `enemy_database.json` (11–16 MB) no cabe en un intento por debajo de ~6 Mbps; cada reintento empieza de cero, el detalle se queda sin stats y se incumple `AGENTS.md §3.3` (perfil aparte para descargas masivas). Nativo ya usa 60 s de inactividad. | PASS |
| A-029 | Media | `lib/models/materials/operator_plan_entry.dart` (~L94-98), `lib/providers/material_totals_provider.dart` (~L36-44), `lib/routes/materials_route.dart` (~L32), `lib/core/materials/material_costs.dart` (~L51-56, 67-70) | Un plan guardado con valores fuera de rango (`fromElite > toElite`, `toElite` mayor que las fases, `toLevel` enorme) se acepta y al cargarlo `MaterialTotals`/`progressCost` lanza `ArgumentError` en el build de la página (pantalla roja) o recorre hasta `toLevel` en el hilo principal. El JSON tolerante de A-025 no normaliza contra el operador actual. | PASS |
| A-030 | Baja | `lib/components/materials/plan_operator_card.dart` (~L173-177) | El bucle recorre `operator.skills.length` y hace `entry.skillLevels[index]` sin comprobar longitud; un plan guardado con menos niveles pinta `RangeError` solo en la card (los totales sí se protegen). | PASS |
| A-031 | Media-Baja | `lib/routes/entity_info_route.dart` (~L27-45), `lib/providers/entity_catalog_provider.dart` (~L69-78) | El detalle resuelve el `:id` contra el catálogo filtrado. Un deep link válido a una trampa, un enemigo `hideInHandbook` o una variante oculta (defaults de `CatalogOptions`) rebota a la lista; igual al navegar por “Related enemies”/“Variant of”. Los filtros deben aplicarse a la lista, no impedir abrir un detalle por id. | PASS |
| A-032 | Media-Baja | `lib/providers/entity_catalog_provider.dart` (~L64-78) | Observa todo `CacheData`; cualquier escritura (`cachedStageTable` al volver a Home, invalidación de gamedata) rehace el catálogo recorriendo el `character_table` de ~14 MB en el hilo principal. Observar solo `cachedCharTable` (identidad estable) o usar `ref.read` tras `operatorListProvider.future`. | PASS |
| A-033 | Media-Baja | `lib/providers/server_provider.dart` (`downloadLastest` ~L482-515) | El guard `state == downloading` no cubre la ventana del `await deleteServer()`; dos llamadas (bootstrap/Home/notificación) pueden pasar el guard y lanzar dos descargas completas sobre las mismas rutas. Guardar un `Future` de descarga síncrono antes del primer `await` y devolverlo en reentradas. | PASS |
| A-034 | Baja | `lib/providers/server_provider.dart` (~L243-272, ~L584-585) | TOCTOU residual de A-016: un extra que pasa el `settle` y se registra justo antes de que `downloadLastest` publique la descarga completa sigue escribiendo mientras se borra/rehace la carpeta; `_extraDownloads.clear()` no cancela el core de flowder. Hacer atómica la comprobación+registro o cancelar los cores extra al borrar. | PASS |
| A-035 | Baja | `lib/routes/materials_route.dart` (~L130-134), `lib/routes/entity_info_route.dart` (~L44), `lib/pages/settings/datamanager_page.dart` | Material Calculator y el detalle de entidad no recuperan tras un fallo de gamedata: el primero solo invalida `operatorListProvider` (el guard `_requestedServers` sigue puesto); el detalle no tiene Retry. Borrar datos no limpia el guard de recuperación. | PASS |
| A-036 | Baja | `lib/main.dart` (~L162-168), `lib/models/news/operator_news_store.dart` (~L12-14), `lib/models/materials/material_plan_store.dart` (~L13-15) | Las boxes Hive nuevas se abren fail-fast antes de `runApp`: un box corrupto o IndexedDB no disponible impide arrancar aunque news/planes sean auxiliares. Abrir con try/catch y fallback en memoria/no-op (y avisar en la UI de planes si no está disponible). | PASS |
| A-037 | Baja | `lib/core/entities/catalog_builder.dart` (~L125-127), `lib/components/entities/entity_tile.dart` (~L23), `lib/components/operator_info_page/operator_stats.dart` (~L241-255, 269-270) | Valores derivados sin clamp: rareza de `character_table` puede salir de `rarityColors` (RangeError en el grid); `MaterialBaseline` superior al objetivo hace lanzar `progressCost` desde el botón; `phases.last` sin guarda de lista vacía. Acotar como ya hace `GameItem`. | PASS |
| A-038 | Baja | `lib/providers/material_totals_provider.dart` (~L14-27), `lib/components/extra/extra_card.dart` (~L51-55) | `MaterialTotals` sin `==`/`hashCode` notifica rebuilds aunque los totales sean idénticos; el `Timer.periodic` del `ExtraCard` sigue animando con la pestaña inactiva. Implementar igualdad y pausar el timer si hay una señal de visibilidad limpia; si no, documentar el residual. | PASS |
| A-039 | Media | `lib/models/materials/operator_plan_entry.dart` (~L74-107), `lib/models/materials/material_baseline.dart` (~L12-26), `test/material_costs_test.dart` (~L369-388), `test/material_plan_test.dart` (~L163-185) | **Re-auditoría**: `normalizedFor` y `clampedBaseline` fuerzan `level=1` cuando `fromElite < toElite`. El nivel de partida pertenece a `fromElite` (`progressCost`/`levelCost` lo aplican así): baseline E0 Lv40 → E2 Lv80 se calcula desde E0 Lv1 (sobrecoste) en vez de E0 Lv40. Los tests actuales codifican el comportamiento erróneo ("una promoción intermedia reinicia el nivel a 1"). No afecta a la UI v1 (siempre 0/1) pero rompe el contrato del baseline futuro. | PASS |
| A-040 | Baja | `lib/components/materials/plan_operator_card.dart` (~L181-188) | **Re-auditoría**: el `onChanged` del slider de skill hace `levels[index] = value` sin comprobar la longitud. Un plan guardado con `skillLevels` más corto que `operator.skills` (gamedata nuevo/caja editada) pinta la card y lanza `RangeError` al tocar el slider; la visualización sí está protegida. | PASS |
| A-041 | **Alta** | `lib/components/stored_image.dart` (~L171-221) | **QA Android offline**: con la caché local vacía, `StoredCustomImage` devuelve el `placeholder` sin mirar `placeholderOnError`; todos los tiles (operadores, items, entidades, moneda) muestran el avatar genérico `assets/placeholders/avatar.png` en vez de transparente/icono de reserva. Ocurre solo offline porque el camino online respeta `placeholderOnError` y el error se pinta con `kTransparentImage`. Los headers de `opinfo_archive_header` también usan el avatar por defecto. | PASS |
| A-042 | Media | `lib/routes/items_route.dart` (~L115-119), `lib/routes/entities_route.dart` (~L110-125, L77-85), `lib/providers/gamedata_recovery.dart` (~L24-69) | **QA Android**: tras fallar una actualización de gamedata, el Retry de Items y Entities no recupera; en Operators sí. Entidades no registra `invalidateWhenGamedataSettles` y su retry solo invalida providers extra/handbook; si el fallo no es exactamente `isMissingGamedataError` no se relanza `downloadLastest`. Items solo invalida `itemTableProvider`, sin tocar el download provider ni el estado de gamedata. | PASS |
| A-043 | Media | `lib/components/entities/entity_tile.dart`, `lib/components/items/game_item_tile.dart`, `lib/routes/entities_route.dart`, `lib/routes/items_route.dart`, `lib/core/cached_image_provider.dart`, `lib/components/stored_image.dart` | **QA Android**: jank al cargar/cachear imágenes por primera vez y al scrollear Entities (más que Items); desaparece cuando las imágenes ya están cargadas. Sospechosos: `existsSync`/creación de provider síncronos por build y por tile, doble animación por imagen (`AnimatedScale` + `AnimatedOpacity` + fade de `FadeInImage`), `setState` post-frame por cada imagen y decodificaciones/fades concurrentes. Perfilado y P0/P1 aplicados. | PASS |
| A-044 | Media | `lib/routes/entities_route.dart`, `lib/routes/items_route.dart`, `lib/providers/gamedata_recovery.dart` | **QA Android**: al pulsar Retry en Extra → Enemies el download se relanza pero la UI no pasa a saga/shimmer; se queda en el error hasta terminar. `_retrying` no existe: la vista depende de `DataState.downloading`, que no se refleja mientras `downloadLastest` borra/prepara, y la invalidación de providers deja el error visible. Reproducir en Items y Entities; la UI debe dar feedback inmediato y volver a datos/error al asentar. | PASS |
| A-045 | Media | `lib/routes/entities_route.dart`, `lib/routes/items_route.dart`, `lib/components/entities/entity_tile.dart`, `lib/components/items/game_item_tile.dart`, `lib/components/stored_image.dart` | **QA Android**: Entities/Items descargan imágenes en orden FIFO, no por scroll; al scrollear lejos hay que esperar las imágenes anteriores. No usan `ImageFetchScopeHost`, token por tile, `ImageFetchRegistry.registerTile/applyRange`, `holdDispatch` ni la física eager del grid de operadores. Portar el approach de Operators (prioridad visible/cacheExtent, cancelación de pendientes fuera de viewport) sin duplicar la lógica; extraer lo reutilizable. | PASS |
| A-046 | Baja | `lib/routes/entities_route.dart`, `lib/routes/items_route.dart` | **QA Android**: Entities sigue algo lento con muchos tiles; reducir `cacheExtent` de forma controlada (constante con nombre) para bajar descargas/fades concurrentes fuera del viewport, aceptando recargar al volver a scrollear. Medir antes/después; no aplicar a Operators sin decisión. | PASS |
| A-047 | Media | `lib/providers/image_fetch_registry.dart` (~L95-123), `lib/providers/image_fetch_registry.dart` (`ImageFetchScopeHost` ~L146-177) | **Riesgo del approach A-045**: `ImageFetchScopeHost` solo hace `pushRoute` en `initState` y `popRoute` en `dispose`. Las ramas del `StatefulShellRoute` viven en `IndexedStack`; al cambiar de pestaña la rama vieja sigue montada y la nueva no vuelve a empujar su token, así que `ImageFetchRegistry.currentRoute` puede quedar obsoleto y la grid visible no promueve sus imágenes (todo `prefetch`/FIFO). `pushRoute` tampoco avisa a los scope listeners al reactivarse una rama. Usar `TickerMode`/estado activo del host (go_router desactiva tickers de ramas inactivas) para push/pop y notificar; cubrir volver de Operators/Items a Entities. | PASS |
| A-048 | **Alta** | `lib/data/game_data_source_io.dart` (~L197-232) | Si el `Timer` de inactividad completa el `Completer` mientras `Flowder.download` aún está resolviendo cabeceras, al volver el `core` se ejecuta `if (completer.isCompleted) continue;` sin cancelar ese `DownloaderCore` y sin fijar `firstError`: el core sigue escribiendo el target (race con el siguiente intento/borrado) y `downloadFiles` puede retornar sin lanzar aunque el archivo no quedó. | PASS — el timer fija `firstError`; al volver el core se cancela/espera, se descarta el parcial y se completa con error de timeout/cancelación. Sin test inyectable (Flowder estático); verificado por revisión y suite. |
| A-049 | Media | `lib/providers/server_provider.dart` (~L272-281) | `forceDownloadFiles` borra y descarga sin pasar por `_extraDownloads`/`_downloadInFlight`/`_settleServerTransitions`. Un Retry de Stories mientras el provider automático (o `ensureExtraFiles`) está en vuelo puede abrir dos escritores sobre el mismo guion; el segundo borrado/descarga también puede coincidir con una descarga completa. | PASS — `_forceDownloads` por archivo + generación; espera extras/transiciones, registra el futuro antes del primer await y `_ensureExtraFile` lo comparte. Sin test directo por depender de `GameDataSource`; revisado. |
| A-050 | Media | `lib/models/account/account_operator.dart` (~L92-96), `lib/core/account/account_parser.dart` (~L170-193), `lib/providers/account/account_selectors.dart` (~L14-25), `lib/components/operator_info_page/operator_skill.dart` (~L31-42) | `AccountOperatorSkill.unlock` se parsea y persiste pero nunca se usa: una skill bloqueada (`unlock=false`) aporta `mainSkillLvl`/mastery al baseline, al mínimo del slider y al banner como si estuviera disponible. En una cuenta real una skill aún no desbloqueada puede quedar con coste 0 y nivel alto. | PASS — `skillLevels`, baseline y `accountSkillLevelIndex` ignoran skills bloqueadas; `_initialSkillLevel` usa la primera desbloqueada; tests de parser/slider/banner. |
| A-051 | Media | `lib/pages/account/account_roster_page.dart` (~L222-226), `lib/routes/operators_route.dart` (~L372-376) | El roster de cuenta duplica el `childAspectRatio` del grid de operadores con valores distintos: portrait `0.46` vs `0.54`, splash `0.62` vs `0.75`, avatar `0.84` vs `1.0`. Viola §2.1 y deforma/recorta las `OperatorContainer` en la vista de cuenta; debe existir una única fuente en `core/operator_grid.dart`. | PASS — `operatorTileAspectRatio` compartido (0.54/1.0/3:4) y usado por ambos grids; test. |
| A-052 | Media | `lib/core/global_data.dart` (~L120-135) | `kSagapiAssetsBase` repite la URL base que ya está incrustada en `kSubProfessionIconRepo`, `kSkinBrandLogoRepo`, `kEnemyImgRepo` y `kItemIconRepo`; además el comentario dice que `avg/*` aún no está publicado, cuando las URLs de `sagapi-assets` están verificadas y la capa visual está activa. | PASS — todas las repos se componen de `kSagapiAssetsBase` con URLs idénticas; comentario obsoleto eliminado; test de composición. |
| A-053 | Media | `lib/pages/account/account_roster_page.dart` (~L97-102), `lib/pages/account/account_inventory_page.dart` (~L73-78), `lib/pages/account/account_operator_info_route.dart` (~L72-79) | El Retry de las páginas de cuenta solo invalida su provider. Si el fallo vino de gamedata ausente/actualización rota, el future cacheado vuelve a fallar: mismo patrón ya corregido en A-017/A-035/A-042. El usuario no puede recuperar Desde la propia página. | PASS — `retryGamedata`/`GamedataRetryState` con flows operators/items, saga inmediato mientras dura y `invalidateWhenGamedataSettles` conservado. QA de widget en dispositivo pendiente. |
| A-054 | Baja | `lib/core/materials/material_costs.dart` (~L195-266) | `progressSteps` sustituye `baseline` ausente por `fromElite/fromLevel` y aun así marca como completado el tramo inicial cuando `fromLevel > 1`. Hoy el llamador usa `fromLevel: 1` (no se ve), pero el contrato del nuevo parámetro es incorrecto para cualquier baseline nulo o con élite inferior a `fromElite`. | PASS — `hasBaseline` exige baseline comparable; sin baseline los pasos son normales (`completed=false`); tests con `fromLevel: 35` y élite anterior. |
| A-055 | Baja | `lib/pages/stories/story_reader_page.dart` (~L436-459) | El aviso «Resume at line N» usa `widget.currentLine`, que cambia con cada scroll: al pasar de la línea 0 a la 1 inserta/retira una card al inicio de la lista y el texto pasa a mostrar la línea actual, no la guardada. Provoca salto de offset y pierde el sentido de reanudar. | PASS — `_resumeLine` se captura al abrir y la card/Go lo usan; Start over lo limpia. QA visual pendiente. |
| A-056 | Baja | `lib/components/operator_info_page/opinfo_archive_header.dart` (~L250-360) | En modo cuenta, los `ActionChip` de profesión/subprofesión/posición/tags hacen `Navigator.pop(FilterTag(...))`; el roster de cuenta no consume ese `FilterTag`, así que el chip cierra la ficha y no filtra nada. Acción muerta y salida inesperada. | PASS — cabecera `ConsumerStatefulWidget`; en modo cuenta los chips tienen `onPressed: null`; el modo normal conserva el FilterTag. QA de widget pendiente. |
| A-057 | Baja | `lib/components/account/account_sidebar.dart` (~L87-89) | `_openRoute` hace `GoRouter.push` sin cerrar el `Drawer`; al volver de My Operators/Inventory/Search el drawer sigue abierto encima de Home. | PASS — captura el router, cierra el drawer y navega. QA de ciclo de vida pendiente. |
| A-058 | Baja | `lib/pages/settings/settings_page.dart` (~L56-70) | El `TextEditingController` del diálogo de URL se crea fuera de `showDialog` y se destruye justo al completarse el `Future`, mientras la ruta del diálogo aún puede estar animando su salida y reconstruyendo el `TextField`; riesgo de «used after being disposed». | PASS — `_AccountServerDialog` stateful posee y libera su controller. |
| A-059 | Baja | `lib/components/operator_info_page/operator_talents.dart` (~L17-25, ~L60-72, ~L176-190) | El nuevo filtro admite talentos con candidatos sin `unlockCondition.phase` válido o sin `requiredPotentialRank`, pero el constructor sigue usando `int.parse`/casts directos. Un gamedata corrupto puede tumbar la ficha en vez de ocultar/completar el talento. | PASS — `talentCandidates`/`talentCandidateElite`/`talentCandidatePotential` tolerantes y `_hasRangeOverride`; test de candidatos nulos/string/fase y potencial inválidos. |
| A-060 | Baja | `lib/providers/stories/story_catalog_provider.dart` (~L15), `lib/components/stories/story_asset_image.dart` (~L9-10) | Comentarios que incumplen §2.2: «Fase de red del catálogo…» es narración de fase, y el docstring de `StoryAssetImage` afirma que los assets AVG «aún pueden no existir» cuando ya están publicados y verificados. | PASS — narración eliminada y docstring corregido. |
| A-061 | Baja | `lib/app.dart`, `lib/pages/stories/*`, `lib/pages/account/*`, `lib/components/account/account_sidebar.dart`, `lib/routes/info_route.dart` | Rutas nuevas duplicadas como literales (`/extra/stories`, `/account/operators`, `/account/inventory`, `/account/players`, `.../group/...`, `.../other?folder=`), contra §2.1. Los helpers `storyReaderRoute` ya existen, pero no cubren el resto. | PASS — `story_routes`/`account_routes` centralizan y codifican; app/páginas/sidebar/info los usan; test. Residual aceptado: `/home`, `/extra`, `/more` y `/operators` antiguas siguen literales. |
| A-062 | Baja (residual P2) | `lib/components/items/game_item_tile.dart` (~L74-184) | El nuevo `_ItemIcon` reintroduce un `setState` post-frame por imagen (`onImageLoaded`) para ocultar el icono de reserva. A-043 ya había señalado el rebuild por imagen como sospechoso de jank; el fallback local es pequeño, pero conviene medirlo en la QA de Items/Inventory antes de aceptarlo. | ACEPTADO COMO RESIDUAL P2 — medir en la QA física de Items/Inventory; si aparece jank, pasar a actualización local (`ValueListenableBuilder`) o dejar el icono bajo la imagen. |
| A-063 | Baja | `lib/components/stories/story_asset_image.dart` (~L51-95) | Offline sin caché, `cachedImageProvider` devuelve un `MemoryImage` transparente en vez de lanzar error; `StoryAssetImage` no incrementa ni usa su `fallback`, así que el fondo/sprite queda transparente en vez del fallback neutro. Además, si solo un candidato posterior está cacheado, no se prueba. | PASS — offline web devuelve fallback; IO busca desde `_index` el primer archivo de `CacheType.storyImage`, y si no hay ninguno devuelve fallback. Test offline sin caché; candidato cacheado queda para QA. |
| A-064 | Baja (residual) | `modded_packages/flowder-0.2.0/lib/src/flowder.dart` (~L68-81) | El mod cierra el `sink` antes de `onError`, pero no cierra el `Dio` interno cuando `options.client == null`; en `onDone` solo lo cierra si el caller pasó cliente (condición invertida). Es un leak de conexión del paquete modded, no del orquestador. | ACEPTADO — dependencia upstream/modded; si se toca, cerrar el cliente propio en éxito y error, nunca el del caller. |
| A-065 | Baja | `lib/core/account/account_supported_servers.dart`, `lib/components/account/account_sidebar.dart`, `lib/pages/account/account_player_search_page.dart` | `kAccountSupportedServers` existe pero no se usa: ambos desplegables repiten `AccountServer.values`. Es una fuente de verdad muerta y el día que se excluya/ordene otro servidor solo cambiaría un sitio. | PASS — lista explícita EN/JP/KR usada por ambos desplegables; test de orden/contenido. |
| A-066 | Baja | `lib/routes/home_route.dart` (~L48-130, `home_main_widget.dart` ~L18-25) | `resetTime` se calcula una sola vez (y al cambiar de servidor) pero el reloj sigue corriendo: si la app queda abierta más de un reset, `getTimeUntilReset` solo suma un día y el contador/local reset quedan obsoletos o negativos. La refactorización a `serverResetTime` no actualizó el valor periódicamente. | PASS — `resetTime` se recalcula en cada tick de `_getServerTime` junto con `serverCurrentDatetime`; listener sin setState duplicado; test de avance de día. |
| A-067 | Baja | `lib/core/account/account_routes.dart`, `lib/components/operator_info_page/operator_container.dart`, `lib/pages/account/account_roster_page.dart`, `lib/components/operator_info_page/opinfo_archive_header.dart` | **Re-auditoría**: `accountOperatorRoute` se creó pero no se usaba (el roster concatenaba prefijo + id) y el comentario «El chip vive en un StatefulWidget sin ref» quedó obsoleto al convertir la cabecera en `ConsumerStatefulWidget`. Código/comentario muerto que incumple §2.3/§2.2. | PASS — `OperatorContainer.detailRouteBuilder` usa `accountOperatorRoute`; comentario obsoleto eliminado. |
| A-068 | Media | `lib/components/operator_info_page/opinfo_archive_header.dart` | **QA física profile 0.7 (imagen 1)**: en modo cuenta los chips de profesión/subprofesión/posición/tags se pintan con `ActionChip(onPressed: null)`. El estilo disabled deja los dos primeros prácticamente ilegibles y el resto con aspecto de botón apagado; el usuario pide que se vean como etiquetas legibles. | PASS — helper `_filterChip`: `Chip` no interactivo en modo cuenta (mismos label/avatar/side/colores) y `ActionChip` con `FilterTag` en modo normal. Analyze y test 303/303 verdes. |
| A-069 | Media (externo) | `sagapi-assets` (`assets/items`), `lib/core/global_data.dart`, `lib/models/items/game_item.dart` | **QA física profile 0.7 (imágenes 2–5)**: `item_table.json` EN declaraba 1339 `iconId` únicos y `sagapi-assets/assets/items` solo tenía 1041 PNG: faltaban 335. No era un fallo del parser: `GameItem.fromJson` leía bien `iconId` y el 404 disparaba el fallback de categoría. 267 tenían asset real; los otros 68 son medallas/relics/skins/evento sin icono jugable y deben conservar el fallback. | PASS — el agente de `sagapi-assets` regeneró la rama `assets` con el pipeline oficial: `assets/items` tiene ahora 1460 PNG y los 14 ejemplos devuelven 200 (incluidos `MTL_SL_YHT`, `MTL_SL_DJ4`, `voucher_recruitR6_pick7201`, `main16_*`). Quedan exactamente los 68 sin icono real. La app sigue usando solo `sagapi-assets`; no hay mirror. |

### Criterios de aceptación del lote A-015…A-025

1. **A-015**: ningún `ShimmerLoadingMask` sin `Shimmer` ancestro; el loading del detalle usa shimmer con color de superficie (o un estado de carga equivalente) y un F5 real de `/extra/entities/<id>` en Firefox no lanza excepción.
2. **A-016**: no puede haber dos escritores sobre la misma ruta de `serverLocalPath`; abrir Items/Entities durante `DataState.downloading` no inicia un segundo download del archivo que la descarga completa ya está bajando; se re-comprueba `existFiles` tras esperar la sonda; `deleteServer` no deja un extra en vuelo escribiendo en la carpeta nueva. Probar en Android (flujo de primera instalación) y en Firefox.
3. **A-017**: Retry y refresh de Entidades invalidan/recuperan `enemyHandbookProvider` y `operatorListProvider` (y el guard de recuperación) de forma que un fallo previo de descarga o de gamedata se puede reintentar desde la propia página.
4. **A-018**: un fallo de Hive en `reconcile`/`forget` no rompe `operatorListProvider` ni genera excepciones asíncronas no controladas; la UI de operadores sigue funcionando y el error se registra/ignora de forma explícita.
5. **A-019**: cambiar solo `columns` o un ajuste ajeno al visor no reconstruye el catálogo; `CatalogOptions` tiene igualdad por valor (conjunto de kinds incluido) o el provider selecciona solo los campos de filtrado. Añadir test de igualdad/round-trip.
6. **A-020**: los providers de datos nuevos no reintentan `FormatException` de gamedata ausente y no aplican 10 reintentos silenciosos; usan el perfil de datos existente o `retry: null` explícito. Justificar la elección en el punto de uso si no es obvia.
7. **A-021**: sin literales de minTile ni de URL de icono de item repetidos; color del badge en una constante con nombre.
8. **A-022**: sin comentarios de narración nuevos ni errores gramaticales; no tocar comentarios exentos de `global_data.dart` ni los de personalidad.
9. **A-023/A-024**: guardas que evitan el crash con datos corruptos; sin cambios de comportamiento en datos válidos.
10. **A-025**: box Hive propia (`material_plans`) abierta en `main.dart` y override del provider; JSON tolerante (un valor corrupto no tumba el arranque); nombres recortados y no vacíos; Save/Load/Delete all en el AppBar; carga reemplaza el plan; sobrescritura por nombre; planes acotados al servidor actual; tests de serialización/store/notifier; `flutter analyze` limpio; `flutter test` en verde; compila web y APK; QA Firefox y Android.
11. **A-026**: `game_file_groups_test` compara conjuntos exactos de rutas core/extra y comprueba unicidad con `GameFile.values.map((f) => f.path).toList()`, no con la fórmula de producción; `material_costs_test` fija el golden exacto del tramo parcial (no solo `< full`); hay tests de `MaterialPlanNotifier` (add con dedupe, remove, update, clear) y de la agregación de `MaterialTotals` (aunque sea con overrides mínimos).
12. **A-027**: un único helper de fixtures/ruta; `MaterialBag` en lugar de `dynamic`; el parser de stats cubre `level != 0` y el fallback sin `level: 0`; `moduleSteps` cubre varias etapas y su suma; comentarios de test solo gotchas. Los tests del badge/shimmer pueden seguir siendo smoke si no hay una API pública razonable que probar.
13. **A-028**: la descarga de extras y gamedata en web usa un perfil de descarga explícito (timeout de descarga/inactividad y reintentos propios; no `kNetDataTimeout` de 15 s). Bajo throttling Slow 4G, el detalle de enemigo termina mostrando stats o falla con un mensaje claro; no se hacen 4 descargas completas de 11 MB. Nativo conserva su perfil.
14. **A-029/A-030**: todo `OperatorPlanEntry` cargado se normaliza contra el `Operator` actual (cotas de élite/nivel, from ≤ to, longitud de `skillLevels`, etapas de módulo) antes de calcular; una entrada corrupta se descarta o acota y no tumba `/tools/materials` ni la card. Test con JSON fuera de rango.
15. **A-031**: un deep link válido a una entidad filtrada (trampa, oculta o variante oculta) muestra su detalle con los defaults; los filtros solo afectan a la lista y a los chips de navegación. Si el id no existe de verdad, se avisa/redirige sin crash. Sin re-parsear 14 MB por cada navegación normal.
16. **A-032**: escribir `cachedStageTable` o invalidar `cacheProvider` mientras hay un detalle/lista de entidades abierto no reconstruye el catálogo si `cachedCharTable` no cambió.
17. **A-033/A-034**: dos llamadas concurrentes a `downloadLastest` comparten la misma descarga desde el primer instante (incluida la ventana de `deleteServer`); no hay dos escritores para la misma ruta. Un extra en vuelo no escribe en la carpeta nueva tras borrar; si no se puede cancelar, se espera y se re-comprueba antes de continuar.
18. **A-035**: el Retry de Material Calculator y del detalle de entidad puede recuperar un fallo previo de gamedata; el borrado de datos limpia el guard de recuperación del servidor. Sin bucles de descarga.
19. **A-036**: un `operator_news`/`material_plans` corrupto o un IndexedDB no disponible no impide arrancar; la app funciona y, si la persistencia no está disponible, la UI de planes lo indica (o usa un fallback en memoria) sin perder el plan actual.
20. **A-037**: rareza de entidad acotada (1–6) antes de indexar `rarityColors`; baseline acotado al objetivo antes de `progressCost`; `phases.empty` no lanza. Tests de los tres casos.
21. **A-038**: `MaterialTotals` con igualdad por valor (sin rebuilds redundantes); si el timer del `ExtraCard` no se puede pausar con una señal limpia, se documenta como residual aceptado en `AUDIT.md §4` y no se inventa un hack de visibilidad.
22. **A-039**: `clampedBaseline`/`normalizedFor` conservan el nivel de partida de `fromElite` (acotado a su máximo) aunque haya promociones; si `fromElite == toElite`, además no supera `toLevel`. Tests: E0 Lv40→E2 Lv80 conserva 40; E1 Lv70→E2 Lv80 conserva 70; E2 Lv80→E2 Lv50 baja a 50; `progressCost` no cuenta niveles ya hechos. Corregir el test que afirma lo contrario.
23. **A-040**: subir una skill en un plan cargado con `skillLevels` corto no lanza; se rellena a la longitud de `operator.skills` (1 por defecto) antes de escribir.
24. **A-041**: offline con caché vacía, ningún tile/hoja muestra `assets/placeholders/avatar.png`; se ve transparente o el icono de reserva del tipo (entidad/item/operador). Con archivo cacheado se sigue mostrando la imagen; online no cambia. Incluye los headers que hoy usan el avatar como placeholder.
25. **A-042**: tras un fallo de actualización de gamedata, el Retry de Items y Entities relanza la actualización (o el extra que falte) y la página se recupera al terminar; mismo comportamiento que Operators, sin descargas duplicadas ni bucles. `invalidateWhenGamedataSettles` cubre también los providers de items/entidades.
26. **A-043**: primera carga y scroll de Entities/Items sin tirones perceptibles en el S22; medir con `flutter run --profile`/DevTools si es posible. Reducir trabajo por build (`existsSync`/provider), animaciones simultáneas y `setState` por imagen; mantener fallback y caché. QA física antes/después.
27. **A-044**: al pulsar Retry en Items/Entities se muestra inmediatamente el saga (o shimmer si solo se reparsa) y, al terminar, datos o error; nunca se queda un error estático mientras la descarga avanza. Funciona tanto si relanza la descarga completa como si solo reintenta un extra.
28. **A-045**: Entities/Items cargan primero las imágenes visibles y difieren/cancelan las de cacheExtent; al scrollear lejos no esperan la cola FIFO de imágenes anteriores. Se reutiliza la lógica de Operators (host de scope, token estable por índice, registry, `holdDispatch`, física eager) sin duplicarla entre las dos grids; el detalle conserva sus imágenes. `applyRange` debe filtrar por la ruta/vista actual: las grids de Operators/Entities/Items pueden vivir a la vez en el `IndexedStack` y no deben promoverse entre sí.
29. **A-046**: `cacheExtent` de Entities/Items es una constante con nombre y menor que el default; medir impacto en primera carga/scroll y confirmar que no se degrada la experiencia de volver atrás. No cambiar Operators.
30. **A-047**: al cambiar de pestaña del shell, la rama activa vuelve a empujar su token y las grids visibles recuperan prioridad visible; las ramas inactivas no promueven imágenes. Funciona al volver de Operators/Items a Entities y al abrir/cerrar detalle. Sin dobles push/pop ni tokens huérfanos.
31. Todos: no tocar archivos staged ajenos, no reformatear en masa, no añadir dependencias, no ejecutar builds pesados en paralelo con otros agentes. Reportar diff, comandos y resultados.

### Notas de auditoría (no bloqueantes)

- `test/widget_test.dart` es la plantilla antigua y ya fallaba en el baseline; no se usa como
  gate. Los tests relevantes son `test/net_test.dart` y `test/png_sanitizer_test.dart`
  (14/14 en verde el 2026-11-28).
- `flutter analyze --no-pub` en el estado inicial: **0 issues** (199,6 s). Re-ejecutado tras
  los arreglos y la limpieza: **0 issues** (6,6 s). Re-ejecutado tras el pase global de
  comentarios: **0 issues** (236,6 s).
- `flutter test` completo tras eliminar el `widget_test.dart` obsoleto: **14/14**.
- `flutter build web --release`: **OK** (164,9 s) tras los arreglos.
- `flutter build apk --release`: **OK** (440,0 s; `app-release.apk` 77,8 MB) tras los arreglos.
- La caché de imágenes de web es solo memoria; un F5 profundo dispara la descarga automática
  (`GamedataBootstrap`). Es el comportamiento decidido, no un bug.
- El modo splash usa 3:4 por decisión explícita del usuario, incluida la excepción a la
  paridad compacta.
- Los documentos `web-implementation.md` y `responsive-ui.md` describen fases ya cerradas;
  se consultan como contexto, no se editan desde la auditoría.
- La limpieza de comentarios se aplicó a los archivos **pendientes**. Los archivos que ya
  estaban solo en el índice (p. ej. `tasker_provider.dart`, `opinfo_archive_skill.dart`,
  `bottom_nav_bar.dart`, las subpáginas de settings) conservan referencias de fase porque ya
  se consideraban auditados; una limpieza global sería un pase aparte.
- Residual aceptado (A-001): si la fase de cabeceras de flowder supera los 15 s, el
  `DownloaderCore` aún no existe y no puede cancelarse; el timeout de cabecera sigue
  acotando el cuelgue. Es una limitación de la API de flowder, no del orquestador.
- Residual aceptado (A-008): `operatorSearchDelegate` es una preferencia numérica legacy sin
  UI; no se acota porque Hive es de la app y el valor por defecto es válido. Si se quiere
  blindar, se hará en un cambio aparte.
- Residual aceptado (A-005): una respuesta web vieja aún se entrega al caller que la pidió
  antes de `deleteServer`, pero ya no puede repoblar la caché. Es el contrato esperado.
- Known upstream (no es bug de la app): 21 retratos actuales y 28 ids futuros de
  `charportraits` devuelven 404 porque el pipeline de `sagapi-assets` está congelado; la app
  los deja transparentes en online (decisión R25). Ver `responsive-ui.md` §R25.
- `lib/core/global_data.dart`: el diff de notas es del usuario (decisión §1). El trailing
  whitespace de esas notas no se corrige; la política de comentarios no aplica.
- Riverpod 3.1.0 (`pubspec.lock`) aplica `ProviderContainer.defaultRetry` (10 intentos) a los
  providers sin `retry`; verificado en el fuente del paquete. De ahí A-020.
- `dart format` no está implantado como gate: 127/201 archivos cambiarían en el baseline. El
  gate real es `flutter analyze --no-pub`; no se delega un reformateo masivo.
- En web, `compute` no crea un isolate real: el parseo de `enemy_database.json` (11,5 MB) al
  abrir el primer detalle bloquea el hilo principal. Es un riesgo de rendimiento residual,
  no un fallo funcional; QA lo midió sin cuelgues visibles.
- QA del implementador: Android v1→v2→v3 del badge NEW correcto; Firefox 1440×900 y 411×891
  sin excepciones de página. La deuda de QA Android general de F7 sigue abierta hasta el
  re-test tras los arreglos.
- Residual aceptado (A-016/A-034): si `deleteServer` invalida la generación mientras un
  `Flowder.download` de un archivo aún está resolviendo su cabecera, `downloadFiles` puede
  retornar sin lanzar (el core recién devuelto se cancela, pero no se fija `firstError`). Los
  consumidores re-comprueban `existFiles`/el núcleo, así que no se da por bueno un archivo
  ausente; es una limitación de la cancelación best-effort de flowder.
- Residual aceptado (A-025/A-029): un plan cargado conserva sus entradas crudas en la lista
  visible; la normalización se aplica al calcular totales y la card acota la visualización.
  Si en el futuro la UI necesita mostrar el plan ya normalizado, se normalizará al cargar
  contra el `Operator` actual.
- A-038 verificado en el fuente de go_router 17.1.0: `StatefulShellRoute.indexedStack` envuelve
  cada rama en `Offstage` + `TickerMode(enabled: isActive)`, así que el timer del `ExtraCard`
  se pausa de verdad al cambiar de pestaña.
- Residual aceptado (A-036): `OperatorNewsStore.read` asume que la caja ya abierta es legible;
  un fallo de lectura de Hive no está capturado en el provider de NEW. El fallo de apertura
  (el caso que impedía arrancar) sí está cubierto. No se ha observado en QA.
- v0.7 — `StoryGroupCard` pide el guion completo de la primera parte de cada grupo para
  extraer la portada y `storyRawProvider` cachea el texto entero por familia. En catálogos
  grandes puede sumar descargas/memoria; medir en la QA de Stories y, si molesta, extraer la
  portada de una cabecera/caché aparte.
- v0.7 — Account roster/inventory usan `ImageFetchScopeHost` pero no `ImageFetchGridView`
  (prioridad por rango visible/cancelación de fuera de viewport de A-045). Funcionan; valorar
  portarlo si la QA de cuentas con muchos operadores nota jank.
- v0.7 — `AccountStore.readSnapshot` lanza un `unawaited(box.delete(snapshotKey))` al caducar
  la caché; un fallo de Hive en ese borrado quedaría como error async no controlado. No se ha
  observado; si se toca Hive, envolverlo en try/catch.
- v0.7 — `ensureAccountLoaded` programa un post-frame con `ref` sin comprobar que el widget
  siga montado; una navegación muy rápida antes del frame podría usar un `WidgetRef` muerto.
  Es una ventana estrecha; QA de deep links de cuenta.
- v0.7 — `normalizeAccountBaseUrl` acepta query/fragment (`https://host?x=1`) y los concatena
  a `/api/...`; el formulario de Ajustes no lo valida. Un host autoconsultado con query es un
  caso raro; documentado como residual de robustez.
- v0.7 — `parseAccountSnapshot`/`parseAccountPlayerList` devuelven vacío si el JSON supera
  20 MB, sin error de UI; una cuenta real no debería llegar ahí. Revisar si se sube el límite.
- v0.7 — `AccountInventory.availableExp` mapea 5001 (`EXP` de cuenta) a inventario de EXP;
  `MaterialCostList` ya pasa `expAvailable` real desde `item_table.expItems`, pero el fallback
  por defecto de `missingMaterialBag` no sirve para calcular niveles de operador.
- v0.7 — Los guiones descargados a caché no se invalidan al cambiar la versión de gamedata
  (las historias suelen ser inmutables; `forceDownloadFiles` solo se usa al fallar el parseo).
  Residual aceptado hasta que haya una actualización de historia que lo requiera.
- v0.7 — `AccountSidebar._openUrl` no captura errores de `launchUrl`; el botón externo podría
  producir un error async si no hay handler. El resto de acciones del sidebar sí capturan.
- v0.7 — `AccountPlayerSearchPage` no bloquea `onSubmitted` mientras `_searching`; dos envíos
  rápidos pueden dejar que una respuesta vieja pise a la nueva. La UI deshabilita el botón,
  pero no el teclado.
- v0.7 — `StoryGroupCard` mantiene un `AnimationController.repeat` por card visible. La
  pestaña Extra pausa por `TickerMode`; aquí conviene confirmar en QA que no anima detrás del
  lector ni consume CPU al scrollear una lista larga.
- v0.7 — `Flowder` modded (A-064): leak de cliente en error; se acepta como residual de la
  dependencia. No se cambia en este lote.

---

## 5. Protocolo de delegación

Cada arreglo se delega a un agente implementador con:

1. **Archivos exactos** y líneas afectadas.
2. **Regla incumplida** (`AGENTS.md`/`AUDIT.md`) y evidencia.
3. **Criterio de aceptación** verificable.
4. **Restricciones**: no tocar archivos staged ajenos, no reformatear masivamente, no
   introducir comentarios nuevos, no cambiar comportamiento no relacionado.
5. **Verificación mínima**: `dart analyze` limpio; pruebas indicadas; reportar diff y
   resultados. No ejecutar builds pesados en paralelo con otros agentes.
6. El auditor revisa el diff completo, no solo el informe del agente.

Después de cada arreglo: re-auditar el archivo, comprobar interacciones con los ya staged y
solo entonces `git add`.

## 6. Protocolo de commit

- Solo cuando **todos** los archivos pendientes estén auditados y staged.
- El agente de commit debe:
  - revisar `git status` y `git diff --cached`;
  - excluir `digest.txt` y cualquier artefacto;
  - escribir un mensaje Conventional Commits con cuerpo en español que resuma el alcance
    (web estática, responsive, red, imágenes, persistencia Hive, etc.);
  - no hacer push ni deploy salvo instrucción explícita;
  - reportar el hash y el resumen del commit.
- Antes del commit: `flutter analyze --no-pub` limpio y tests unitarios relevantes en verde.

## 7. Bitácora

- **2026-11-28**: apertura; `AGENTS.md` creado; `digest.txt` marcado para exclusión; primer
  `flutter analyze` limpio; auditoría de core/datos/providers/UI/rutas en curso.
- **2026-11-28 (cierre)**: hallazgos A-001…A-014 corregidos y re-auditados; commit
  `4861686` con la implementación. Después, pase global de comentarios sobre todo el código
  tracked, excepción `global_data.dart` y comentarios de personalidad; `widget_test.dart`
  obsoleto eliminado; `flutter analyze` limpio y suite completo 14/14. A partir de aquí los
  futuros auditores solo necesitan revisar archivos **unstaged**.
- **2026-12-01**: apertura de la auditoría F0–F6A (102 entradas unstaged). `flutter analyze
  --no-pub` limpio (454,8 s) y `flutter test` 106/106. Hallazgos A-015…A-025 registrados;
  A-015 (crash del detalle de entidad) y A-016 (carrera de escritores de gamedata) son
  bloqueantes. Decisiones del usuario: notas de `global_data.dart` propias; Q6 = varios
  planes con nombre en Hive con botón Save/Load/Delete all en el AppBar. Lote delegado a un
  implementador; pendiente re-auditar y ejecutar builds.
- **2026-12-01 (read-only paralelo)**: auditoría de tests/plataforma: PASS con reservas
  (A-026 tests tautológicos/débiles, A-027 higiene); fixtures 6/6, PNG 9/9, Android y
  `pubspec` sin riesgos nuevos. Auditoría de riesgos runtime: A-028…A-038 (perfil de
  descarga web, validación de planes Hive, resolución de deep links filtrados, rebuild del
  catálogo por `CacheData`, idempotencia de `downloadLastest`, recuperación, boxes fail-fast,
  clamps y equality). Delegados al mismo implementador; pendiente de re-auditar el diff
  completo y ejecutar analyze/test/builds.
- **2026-12-01 (re-auditoría y staging)**: el implementador cerró A-015…A-038; la
  re-auditoría detectó A-039 (pérdida del nivel de partida en `clampedBaseline`/`normalizedFor`
  cuando hay promociones) y A-040 (`RangeError` en el slider de skills con planes cortos),
  corregidos con tests. Verificación final del auditor: analyze **0 issues** (118,0 s),
  test **142/142**, builds web/APK OK (10:25/10:29). Todos los archivos auditados se stagean;
  queda la QA física Firefox/Android antes del commit (§4, notas).
- **2026-12-02 (QA Android y fixes)**: la QA física reportó A-041 (placeholders offline con
  avatar genérico), A-042 (Retry de gamedata sin efecto en Items/Entities) y A-043 (jank de
  imágenes en Entities/Items). Corregidos: placeholder offline, `retryGamedata` por flujo,
  ValueNotifier sin rebuild del provider, `ScrollAwareImageProvider`, `FilterQuality.low`,
  cliente HTTP compartido y fade 150 ms en grids. Analyze **0 issues**, test **152/152**,
  builds web/APK OK; APK instalado y lanzado en el S22.
- **2026-12-02 (segunda ronda QA)**: A-044 (saga inmediato en Retry), A-045 (prioridad por
  scroll en Entities/Items con `ImageFetchGridView`/registry por ruta) y A-046
  (`cacheExtent` 160) corregidos y re-auditados. Analyze **0 issues**, test **154/154**,
  builds web/APK OK; APK instalado y lanzado.
- **2026-12-02 (A-047 y cierre de ronda)**: `ImageFetchScopeHost` sigue `TickerMode` para
  push/pop de ramas del shell y `pushRoute` notifica a los scope listeners; test de registry.
  Analyze **0 issues**, test **155/155**, web/APK rebuild OK e instalados en el S22. Pendiente
  QA física del usuario (Retry con saga, scroll con prioridad, cambio de pestañas) y
  re-stage final.
- **2026-12-05 (Stories, cuenta ArkPRTS y TW)**: implementados catálogo curado + extras,
  lector vertical/horizontal con log/progreso, integración de registros de operador, login
  ArkPRTS EN/JP/KR, sidebar de cuenta, roster/inventario/búsqueda, ficha de cuenta con
  baseline y comparación de materiales, y servidor TW con hora UTC+8. Analyze **0 issues**,
  test **260/260**, builds web/APK OK. Assets AVG publicados en `sagapi-assets`: URLs
  verificadas y capa visual activa por defecto (`char_...`, `avg_...$1`, fondos y CG);
  `STORY_VISUALS=false` sigue disponible. Pendiente: QA física de GT-1 en Firefox/Android
  y QA con una cuenta real (login, refresh, 403, CORS web).
- **2026-12-07 (auditoría retroactiva 0.7)**: auditoría del working tree `0.7.0+4`
  (44 modificados + 82 Dart nuevos + 8 assets). Analyze **0 issues**, test **288/288**,
  web/APK OK (81,4 MB). Se abren A-048…A-064: carrera del core tras idle timeout,
  `forceDownloadFiles` sin serialización, skills bloqueadas en baseline, aspect ratios
  divergentes del roster, URL base AVG duplicada, Retry de cuenta sin recuperación de
  gamedata, baseline nulo en `progressSteps`, card de reanudación, chips de cuenta,
  drawer, controller del diálogo de URL, talentos malformados y comentarios/rutas.
  Lote delegado a un implementador; pendiente re-auditar, rebuild y QA física.
- **2026-12-07 (cierre 0.7)**: el implementador corrigió A-048…A-067 (incluida la
  re-auditoría A-067: `accountOperatorRoute` usado vía `detailRouteBuilder` y comentario
  obsoleto eliminado). Verificación final: `flutter analyze --no-pub` **0 issues** (7,2 s),
  `flutter test` **303/303**, `flutter build web --release` OK (89,0 s) y `flutter build
  apk --release` OK (81,4 MB). Residuales aceptados: A-062 (setState de `_ItemIcon` a
  medir en QA), A-064 (cliente Dio de flowder modded) y las rutas antiguas `/home`,
  `/extra`, `/more` y `/operators`. Todo el lote queda auditado y staged; la QA física de
  Firefox/Android y la QA con cuenta real siguen pendientes antes del commit final.
- **2026-12-07 (QA profile 0.7)**: el usuario probó el APK profile en el S901U1. La app
  arranca y se ve fluida; abrió dos defectos: A-068 (chips disabled ilegibles en modo
  cuenta) y A-069 (iconos de items nuevos con 404 real en `sagapi-assets`, no un fallo del
  parser). A-068 corregido con `_filterChip` (`Chip` en cuenta, `ActionChip` normal);
  A-069 queda **bloqueado externo**: el repo `sagapi-assets` debe regenerar/añadir 267 PNG
  con su pipeline oficial (no se acepta mirror en runtime) y los 68 restantes son
  medallas/relics/skins/evento sin icono. Analyze y test 303/303 verdes tras el arreglo de
  chips. Perfil reconstruido e instalado en el S901U1 con `com.senzee.sagahelper.profile`;
  analyze 0 y test 303/303 tras el arreglo.
- **2026-12-07 (cierre A-069)**: el agente de `sagapi-assets` regeneró la rama `assets`
  con el pipeline oficial. `assets/items` pasó de 1041 a **1460 PNG**; los 14 iconos
  reportados y una muestra de iconos existentes devuelven 200 desde raw. `item_table` EN
  declara 1339 iconIds; los **68** que siguen sin PNG son medallas/relics/skins/evento sin
  icono jugable y conservan el fallback. No hay ningún mirror ni URL alternativa en
  SagaHelper. Perfil reinstalado y relanzado sin `FATAL`/`E/flutter`; queda la comprobación
  visual del usuario en Inventory y, después, commit y release.
