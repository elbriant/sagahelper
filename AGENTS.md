# AGENTS.md — Reglas del proyecto SagaHelper

Este archivo es la **carta magna** del proyecto. Cualquier agente (auditor, implementador o
revisor) debe leerlo antes de tocar código. Precedencia:

1. `AGENTS.md` (este archivo).
2. `AUDIT.md` (reglamento y estado de la auditoría vigente).
3. `web-implementation.md` y `responsive-ui.md` (registros históricos de decisiones; sirven
   como contexto, no como norma si contradicen a los anteriores).

Si una regla es ambigua o entra en conflicto con otra, **detente y pregunta al usuario**.
La respuesta se documenta en `AUDIT.md` para no repetir la pregunta.

---

## 1. Contexto del proyecto

- App Flutter multiplataforma (Android/iOS/desktop) y **versión web estática** desplegada en
  Vercel desde el mismo repositorio. Una sola base de código.
- Versión de referencia del entorno: **Flutter 3.41.2 / Dart 3.11.0**.
- Estado: Riverpod 3, `go_router` 17, Hive CE, SharedPreferences (solo casos justificados),
  `http` para red, `flowder` para descargas nativas.
- La web usa `dart.library.js_interop` para elegir implementaciones; el código `dart:io`
  nunca debe ejecutarse en el navegador. El layout **nunca** se decide con `kIsWeb`.
- Los documentos `web-implementation.md` y `responsive-ui.md` contienen el historial de fases
  y decisiones del usuario. Consúltalos para entender el porqué, pero no los uses para
  justificar código que viole estas reglas.

## 2. Reglas no negociables

### 2.1 Nada de hardcoding innecesario

- La app se genera y adapta: los valores deben salir de configuración, datos remotos,
  constantes con nombre o helpers de una sola fuente.
- Prohibido duplicar fórmulas, URLs base, breakpoints, rutas, tamaños de tile, rangos de
  columnas o claves de persistencia en varios archivos. Si dos sitios necesitan el mismo
  valor, se extrae a una constante/helper y se importa.
- Un literal **sí** se acepta cuando:
  - es una decisión de producto explícita del usuario y está aislada en una constante con
    nombre (p. ej., rangos de columnas por modo de `core/operator_grid.dart`),
  - lo exige una API externa (endpoint, cabecera, MIME, nombre de asset),
  - es una constante matemática o de layout estrictamente local.
- Nunca dejes números/strings mágicos repetidos "para salir del paso". Si no puedes
  eliminarlo, documéntalo en `AUDIT.md` y justifica por qué es inevitable.

### 2.2 Comentarios: solo gotchas

- El código debe explicarse por sí mismo. **No** se aceptan comentarios que narren lo que
  hace una línea, historial de fases (`Fase R..`), números de bug, "TODO" o pensamientos.
- Solo se permite un comentario cuando existe un **truco o gotcha** que un futuro agente no
  puede deducir leyendo el código (p. ej., un orden de inicialización obligatorio, una
  limitación de una API, una carrera que hay que evitar).
- Los docstrings de APIs públicas complejas son aceptables solo si describen un contrato
  no obvio; si el nombre y la firma bastan, sobran.
- El idioma del comentario debe ser coherente con el archivo; no introduzcas comentarios
  nuevos en un idioma distinto al del módulo. Los identificadores y strings de UI van en
  inglés.
- Nunca dejes código comentado ni instrumentación temporal sin una compuerta de compilación
  (`const bool.fromEnvironment`) y una justificación en `AUDIT.md`.
- **Excepción de prioridad — `lib/core/global_data.dart`**: sus comentarios son notas
  personales de seguimiento del usuario (backlog, bugs conocidos, ideas). No se editan, no se
  borran y no se les aplica la política de comentarios. Cualquier auditor debe ignorarlos.
- **Excepción de personalidad**: comentarios antiguos del usuario claramente informales o
  humorísticos (autocrítica, bromas, notas personales) pueden conservarse aunque no sean
  gotchas. No son un hallazgo de auditoría y no se eliminan por estilo. No se añaden nuevos
  comentarios de este tipo.

### 2.3 Código para futuros agentes

- Nombres explícitos, responsabilidades pequeñas y dependencias en una sola dirección.
- Sin acoplamientos ocultos (globales mutables, singletons o `ValueNotifier` solo cuando el
  ciclo de vida lo exige; documenta el motivo en el punto de uso si no es evidente).
- Todo estado asíncrono debe tener un camino de error y un camino de finalización; nunca
  dejes un `Future`, `Completer` o tarea colgada.
- Si añades una abstracción nueva, deja claro quién la posee y quién la consume; evita
  duplicar fuentes de verdad.

### 2.4 Auditoría

- El auditor **no modifica ni añade código**. Solo puede editar archivos `.md` (`AGENTS.md`,
  `AUDIT.md` y documentación). Cualquier cambio de código se delega a un agente
  implementador.
- El auditor audita de forma secuencial cada archivo que **no esté en staging**. Un archivo
  ya staged se considera auditado y no se revisa, salvo que otro cambio lo afecte.
- Cuando un archivo pasa la auditoría, se añade al staging. Si falla, se delega el arreglo,
  se re-audita y solo entonces se stagea.
- Los criterios, el estado, las decisiones y los hallazgos viven en `AUDIT.md`.

### 2.5 Ambigüedad

- Ante cualquier duda de producto, diseño, alcance o intención, **pregunta al usuario**
  antes de asumir. Registra la respuesta en `AUDIT.md`.

### 2.6 Paridad web ↔ Android (regla estricta)

- **Toda feature nueva o cambio visual se piensa, implementa y verifica para web y Android
  al mismo tiempo**; adaptar una plataforma después nunca es un paso válido. Ninguna es
  secundaria: el mismo cambio debe funcionar en la web estática (Vercel) y en el APK
  Android.
- Un cambio visual no está terminado hasta probarlo en **Firefox (web)** y en
  **dispositivo o emulador Android**: layout responsive, imágenes, navegación y deep links,
  ciclo de vida, estados vacíos y de error.
- Si una capacidad no existe en una plataforma (filesystem, notificaciones nativas, etc.),
  la feature degrada con un camino explícito, probado y documentado; nunca se rompe la
  pantalla, se deja en blanco ni se depende de APIs `dart:io` en web.
- Las diferencias de comportamiento se aíslan con imports condicionales o helpers de
  plataforma; prohibido dispersar `kIsWeb` por la UI (ver 3.2).
- Cualquier excepción a esta regla requiere decisión explícita del usuario registrada en
  `AUDIT.md`.

## 3. Invariantes técnicos

### 3.1 Responsive

- Breakpoints Material 3 por ancho lógico: `compact < 600`, `medium 600..839`,
  `expanded >= 840` (`core/responsive.dart`).
- El contenido de listas/lectura se centra y acota (`ConstrainedContent`, `centerInsetFor`,
  `kWideContentCap`); las grids usan columnas por ancho.
- Paridad compacta: los cambios de escritorio no deben alterar el layout móvil salvo
  decisión explícita del usuario.

### 3.2 Plataforma

- Usa `kIsWeb` solo para APIs de plataforma, nunca para layout.
- Para lógica sustancial usa imports condicionales (`dart.library.js_interop`), como
  `data/game_data_source.dart`, `core/user_download.dart` y `core/web_background.dart`.
- En web no hay filesystem: no invoques `path_provider`, `File`, `Directory`, `DirStat`,
  `Flowder` ni notificaciones nativas.
- En nativo no cambies el comportamiento móvil para acomodar la web.

### 3.3 Red y descargas

- Toda petición HTTP de datos pasa por `core/net.dart` (`withRetry`/`netAttempt`) con
  timeout y clasificación `NetException`. No uses `http.get` desnudo.
- Excepciones platform-native permitidas, siempre con timeout/cotas y documentadas:
  `flowder`/dio para descargar gamedata a disco, `window.fetch` para descargas de usuario
  (Blob), `HttpClient` aislado en `SanitizedNetworkImage` y `NetworkImage` en el banner de
  noticias web. No las uses para datos de la app.
- Las descargas masivas de gamedata son un perfil aparte: no las limites con el timeout de
  datos de 15 s; usa un timeout de inactividad o un perfil de descarga explícito.
- Una cancelación debe completar el `Future` con error; nunca dejes un `Completer` pendiente.
- No reintentes un `Future` que ya está en vuelo ni escribas dos veces el mismo archivo.

### 3.4 Imágenes

- Los widgets usan `StoredCustomImage`/`StoredFadeInImage` o `cachedImageProvider`; no
  `NetworkImage` directo salvo excepciones documentadas (p. ej., el banner del boletín en
  web o el visor de noticias).
- `NetImage`/`ImageFetchQueue` son la única puerta de descarga de imágenes: límite de
  concurrencia, dedup, prioridad y scope.
- Cualquier `ImageProvider` nuevo debe respetar `==`/`hashCode`, timeout y estado de error.
- Los tags de `Hero` deben ser únicos por pantalla.

### 3.5 Persistencia

- La configuración nueva va a Hive con migración/fallback; SharedPreferences solo para datos
  que por su naturaleza lo requieran (p. ej., versiones de servidor).
- Las migraciones son idempotentes y no borran los datos anteriores (rollback).
- Los datos leídos de disco/Hive se validan: un valor corrupto no debe tumbar el arranque.

### 3.6 Navegación y estado

- `go_router` con rutas top-level para pantallas que cubren el shell. Usa `fichaGoBack` para
  volver con fallback en deep links.
- No uses `ref` en `initState`/`dispose` cuando el ciclo de vida no lo garantiza; usa los
  mecanismos previstos (`ValueNotifier`, callbacks).
- Comprueba `mounted`/`context.mounted` después de cada `await` que use `BuildContext`.
- Las tareas del `Tasker` deben terminar siempre (éxito, error o watchdog).

## 4. Verificación obligatoria

Antes de declarar un cambio terminado:

1. `flutter analyze --no-pub` sin issues.
2. `flutter test` para las pruebas unitarias existentes. `test/widget_test.dart` es una
   plantilla antigua que ya fallaba en el baseline; no lo uses como excusa para ignorar
   fallos nuevos.
3. `flutter build web --release` si el cambio toca web, código compartido, UI o layout.
4. `flutter build apk --release` si el cambio toca nativo, código compartido, UI o layout.
5. Prueba manual/QA en **Firefox y Android** del flujo afectado cuando el cambio sea visual
   o de ciclo de vida (regla 2.6).

No se stagea un archivo con `analyze` roto, con un test nuevo fallando o con un build
obligatorio roto.

## 5. Entorno y convenciones

- Windows + PowerShell; la salida de compilación puede tardar minutos.
- El repo usa CRLF en algunos archivos; no mezcles finales de línea en un mismo archivo.
- Imports de paquete (`package:sagahelper/...`) para código del proyecto; relativos solo
  dentro del mismo directorio cuando el archivo ya lo hace así.
- `require_trailing_commas` y `prefer_const_constructors` están activos.
- No commitees artefactos generados (`digest.txt`, builds, logs, capturas) ni secretos.
- El commit lo prepara un agente dedicado solo cuando **todos** los archivos pendientes
  estén auditados y staged; no se hace push sin pedirlo.

## 6. Flujo de auditoría

El flujo detallado, el estado y los hallazgos están en `AUDIT.md`. Resumen:

1. `git status` y separar archivos no staged (incluye `MM`: auditar la parte no staged y su
   interacción con lo staged).
2. Auditar por dependencias (core → datos → providers → UI → rutas → plataforma).
3. Si hay fallo, delegar a un implementador con archivo, línea, regla y criterio de
   aceptación; no editar código desde el auditor.
4. Re-auditar el arreglo; repetir hasta que pase.
5. Stagear el archivo y actualizar `AUDIT.md`.
6. Al terminar todo, delegar el commit a un agente con el staging completo.
