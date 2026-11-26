# Liga SUR — reglas del proyecto

App móvil Flutter de la Asociación de Fútbol Caupolicán (ANFA, Chiguayante),
marca **Liga SUR**. Detalle de decisiones y etapas: `docs/LIGASUR.md`.

## Referencia visual

- Mockup aprobado de 15 pantallas: `datos nuevos/traspaso-ligasur/traspaso_ligasur/`
  (`mockup/*.dc.html` = estructura, estilos y textos; `capturas/*.png` = cómo
  se ve; `referencia/` = requerimiento y observaciones de Diego). Carpeta fuera
  de git.
- Se reproduce con fidelidad (colores, espaciados, tipografía, jerarquía). No
  se rediseña por cuenta propia ni se agregan pantallas o funciones que no
  estén en el mockup.

## Marca y tema

- Amarillo `#FFC700`, negro `#111111`, tipografía **Montserrat** (incluida en
  `assets/fonts/montserrat/`, licencia OFL).
- Modo claro y oscuro. Todos los colores, tamaños y estilos de texto viven en
  `lib/core/theme.dart` (`context.colors`, `AppText`, `AppSpacing`,
  `AppRadius`). Ningún color ni tamaño escrito a mano en las pantallas.
- Escudos: iniciales sobre el color del club (`ClubShield`) hasta tener los
  oficiales.

## Perfiles

- **Visitante**: sin cuenta; elige su club y ve lo público.
- **Suscriptor**: jugador con RUT y clave; perfil con estadísticas,
  asistencia y beneficios. (Jugador sin suscripción: ve lo básico y se le
  ofrece suscribirse.)
- **Turno**: el club que descansa en la fecha; carga las papeletas.
- **Administrador**: la asociación; supervisa y valida.

El ingreso es **simulado** (cuentas de prueba en los datos de muestra);
"Ver la app como" es un modo demostración.

## Datos

- **Reales**: los 17 clubes (nombre, iniciales y color del mockup) y los
  puntos de **Honor, Primera, Segunda y Senior**.
- **Dummy**: todo lo demás (fixture, resultados, jugadores, noticias,
  documentos, usuarios…), creíble y coherente: la tabla cuadra con los
  resultados, un club no juega dos veces en la misma fecha y el club en turno
  descansa. 10 series con los nombres de la planilla.
- Todo vive en **un solo archivo**, `assets/data/sample_data.json`, generado
  por `tool/generate_sample_data.dart`. Nunca se edita el JSON a mano.
- Las pantallas leen solo a través de `LeagueRepository` / `LeagueData`
  (`lib/data/`). La tabla y las estadísticas se calculan desde los
  resultados, no se escriben a mano.
- Marcar en el código qué es dato real y qué es dummy.
- La etiqueta visible **"Datos de ejemplo"** se controla con una sola bandera:
  `kUsingSampleData` en `lib/core/config.dart`.

## No se hace sin preguntar

- Pagos reales o integrar un proveedor de pago (la suscripción usa un pago
  simulado).
- Backend real, autenticación real o conexión directa a una base de datos.
- Cambiar las reglas de negocio de solvencia (`lib/core/business_rules.dart`:
  $50.000 por club, $1.000 por jugador, publicidad).
- Agregar pantallas o funciones que no estén en el mockup.
- Inventar respuestas a preguntas abiertas con la asociación: se dejan como
  `TODO(asociación)` con una opción por defecto (lista en `docs/LIGASUR.md`).
- Confirmación de usuario solo en acciones irreversibles (enviar papeleta).

## Trabajo

- Flutter en `C:\flutter\bin\flutter.bat` (no está en el PATH). Antes de
  terminar: `flutter analyze` sin problemas y `flutter test` en verde.
- Pruebas para lo nuevo; sin desbordes a 320 px ni a 1280 px.
- Git: commits pequeños por etapa. Sin push, merge ni despliegue sin
  autorización explícita; nunca a `main` ni `Release`. No incluir
  `pubspec.lock`, `analysis_options.yaml` ni `docs/PLAN_DESARROLLO.md`.
- Textos de la app y documentación en español de Chile.
