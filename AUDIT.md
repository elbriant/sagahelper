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
