# Liga SUR — app de la ANFA Caupolicán

Reemplaza el diseño rojo anterior (rama `feature/mockup-etapa1`). Referencia:
mockup aprobado de 15 pantallas, requerimiento de la asociación y
observaciones de Diego (carpeta de traspaso `datos nuevos/`, fuera de git).

Marca: amarillo `#FFC700`, negro `#111111`, Montserrat (incluida, OFL).

## Perfiles

- **Visitante**: sin cuenta, elige su club y ve lo público.
- **Suscriptor**: jugador con RUT y clave; perfil con estadísticas,
  asistencia y beneficios ($1.000).
- **Turno**: el club que descansa en la fecha; carga las papeletas.
- **Administrador**: la asociación; panel con lo que requiere acción.

## Etapas

1. **Base y tema** (hecha): tema claro/oscuro, Montserrat, datos de muestra
   y repositorio, componentes compartidos, etiqueta "Datos de ejemplo".
2. **Navegación y perfiles** (hecha): ingreso simulado, visitante que elige
   club, barra de 5 pestañas y "Más" según el perfil.
3. Pantallas públicas (en curso): **Inicio**, **Partidos**, **Detalle del
   partido**, **Clasificación**, **Equipos** y **Detalle del equipo**
   hechas.
4. Turno y papeleta.
5. Administrador.

## Datos

- **Un solo archivo** de muestra: `assets/data/sample_data.json`, generado
  por `tool/generate_sample_data.dart` (semilla fija). Las pantallas lo leen
  solo a través de `LeagueRepository` (`lib/data/league_repository.dart`):
  para los datos oficiales se cambia la implementación, no la interfaz.
- **Reales**: los 17 clubes (nombre, iniciales y color del mockup) y los
  puntos de Honor, Primera, Segunda y Senior. Todo lo demás es **dummy**
  (la sección `origen` del JSON lo detalla).
- La tabla y las estadísticas se **calculan** desde los resultados
  (`LeagueData.standings`, `playerStats`); nunca se escriben a mano.
- La etiqueta "Datos de ejemplo" se apaga con `kUsingSampleData`
  (`lib/core/config.dart`).

### Decisiones sobre los datos dummy (2026-11-09)

- **10 series** con sus nombres de la planilla: Honor, Primera, Segunda,
  Senior, S. Senior, H. Ortiz, Femenina, Juveniles, 1° Infantil y
  2° Infantil. La columna que el mockup llamaba "Super Senior" son los
  puntos de **Senior**.
- **Calendario**: ida y vuelta de 17 clubes (34 fechas). Cada fecha tiene 8
  cruces y un club en turno, que descansa en todas las series. Fechas 1–20
  validadas; la 21 está en carga (1 papeleta por validar, un cruce
  suspendido); de la 22 en adelante, programadas. Las fechas 31–34 aún no
  tienen turno asignado (para el panel de la liga).
- **Honor**: campeonato propio de 10 equipos; los 7 clubes con 0 puntos no
  tienen equipo en Honor (TODO: confirmar con la asociación). El turno
  también descansa en Honor.
- **Puntos reales**: los resultados de las fechas 1–20 se buscaron para que
  sumen exactamente los puntos reales. Primera, Segunda y Honor cuadran sin
  suspendidos. En **Senior** es imposible si se juegan todos los partidos
  (El Tigre tiene 0 y Shaub F.C. 3, y se enfrentan dos veces), así que esos
  **2 partidos quedan suspendidos**.
- Senior: El Tigre (0 puntos) juega y pierde todos sus partidos.

## Navegación y perfiles (etapa 2)

- **Ingreso simulado** con RUT y clave contra las cuentas de prueba del
  archivo de muestra (sección `usuarios`: suscriptor, jugador sin
  suscripción, turno y administrador). No hay autenticación real.
- **Visitante**: "Entrar como visitante" abre, dentro de la misma tarjeta,
  el paso "Elige tu club" (cambio pedido; sin pantalla nueva). Se puede
  entrar sin club y cambiarlo después desde Más → "Mi club".
- "Regístrate" y "¿Olvidaste tu contraseña?" muestran un aviso (el mockup no
  tiene esas pantallas). TODO.
- La sesión (perfil, club y "ver como") se guarda en el teléfono.
- **Más varía según el perfil**:
  - Visitante: Mi club, Noticias, Reglamento; botón "Iniciar sesión".
  - Jugador sin suscripción: Mi perfil, "Hazte suscriptor por $1.000",
    Noticias, Reglamento.
  - Suscriptor: Mi perfil, Suscripción (plan), Noticias, Reglamento.
  - Turno: Panel del turno, Mi perfil (si es jugador), Noticias, Reglamento.
  - Administrador: Panel de administración, Panel del turno, Noticias,
    Reglamento.
- **"Ver la app como"** (Suscriptor / Turno / Administrador) es el modo
  demostración del mockup; aparece solo con cuenta.
- Las pestañas Partidos, Tabla y Equipos y las pantallas de Más muestran un
  marcador temporal hasta su etapa.

## Inicio (etapa 3)

- Como el mockup (aprobado sin cambios). Serie de "tu equipo": la del
  jugador de la cuenta; si no hay, Primera (TODO(decisión)).
- Casos que el mockup no dibuja (TODO(decisión), texto mínimo): visitante
  sin club (aviso para elegirlo en Más), administrador (sin "tu equipo" ni
  aviso), club libre o sin partido en la próxima fecha, club sin equipo en
  la serie y "líder" en vez de "a 0 del líder".
- "Hazte suscriptor" solo para visitante y jugador sin suscripción (igual
  que Más).

## Partidos (etapa 3)

- Como el mockup: chips de serie, fecha con flechas, tarjeta "Turno de la
  fecha" y fixture con hora, cruce y cancha; el partido del club propio
  lleva la franja amarilla y el suspendido, su etiqueta.
- **Cambio pedido**: sábado y domingo se separan con una cabecera de día
  fija ("SÁBADO 14 DE NOVIEMBRE") que queda arriba mientras se desplazan
  los partidos de ese día; la del domingo empuja a la del sábado.
- Esqueleto mientras llega el fixture, error con "Reintentar" y vacío. El
  fixture se pide al repositorio (`LeagueRepository.fixture`): la
  implementación de muestra responde desde la memoria, al instante; con la
  API oficial se pedirá por fecha. Si se cambia de serie o de fecha antes de
  la respuesta, la vieja se descarta. Las flechas van a la fecha anterior o
  siguiente que exista.
- Tocar un partido abre "Detalle del partido" desde un único punto
  (`openMatchDetail`).
- TODO(decisión): fecha con que abre (la próxima, como Inicio), serie por
  defecto (la de tu equipo; si no, Primera), fecha sin turno ("Por
  asignar"), serie sin partidos en la fecha, liga sin fechas ni series
  ("Aún no hay fechas programadas."), error de carga y marcador en fechas
  ya jugadas (el mockup solo muestra la hora).

## Detalle del partido (etapa 3)

- Como el mockup (aprobado sin cambios): cabecera negra con fecha y serie,
  escudos, marcador y estado, día, hora y cancha; pestañas "Resumen" (goles
  y tarjetas por minuto, total de tarjetas, árbitro y turno de la fecha) y
  "Alineaciones" (jugadores de cada club con sus goles y tarjetas).
- Se abre **dentro de la pestaña Partidos** (navegador propio de la
  pestaña): la barra inferior sigue a la vista con Partidos activa, como el
  mockup. "Atrás" (botón o teléfono) vuelve al fixture; tocar Partidos en la
  barra también. "Ver fixture →" de Inicio cierra el detalle abierto y
  muestra el fixture; cambiar de pestaña con la barra lo conserva.
- Todo sale de la papeleta del partido en los datos (resultado, eventos,
  alineaciones, árbitro); el turno, de la fecha.
- En pantallas angostas los clubes ceden ancho al marcador y un nombre con
  una palabra que no cabe ("Ferrobadminton") se achica en vez de cortarse.
- Con letra grande del teléfono el nombre del club se achica como mucho al
  70 % (medido con la escala del usuario, así que no la anula).
- TODO(asociación): si un resultado por validar se muestra al público (hoy
  sí, con la etiqueta "POR VALIDAR").
- TODO(decisión), texto mínimo (lista en "Decisiones pendientes del
  equipo"). Sin papeleta no se muestran las tarjetas ni el árbitro.

## Clasificación (etapa 3)

- Como el mockup (aprobado sin cambios): chips de serie, tabla con #, club,
  V, E, D y PTS (encabezado negro, "PTS" en amarillo), el líder con su
  posición sobre amarillo, la fila del club propio en amarillo suave y el
  pie "V ganados · E empatados · D perdidos…". Serie por defecto: la de tu
  equipo (si no hay, Primera), igual que Inicio y Partidos.
- Todo se **calcula** desde los resultados validados (`LeagueData.standings`)
  y se pide al repositorio (`LeagueRepository.standings`): esqueleto
  mientras llega, error con "Reintentar" y, sin resultados, el aviso del
  mockup "Aún no hay tabla para esta serie".
- Con puntos iguales los clubes comparten posición y van por nombre
  (TODO(asociación): desempate). Honor muestra sus 10 equipos.
- Un club sin resultados validados va atenuado y con "–", y con igual
  puntaje queda después de los que jugaron (TODO(decisión): el mockup
  atenúa a los de 0 puntos); uno con resultados muestra sus cifras aunque
  tenga 0 puntos (El Tigre en Senior).
- En pantallas más angostas que el mockup las filas se compactan y un
  nombre con una palabra que no cabe se achica (hasta el 70 %), como en el
  detalle del partido. Con letra grande las cifras se achican para caber.
- Tocar un club abre el detalle del club desde un único punto
  (`openClubDetail`), dentro de la pestaña Equipos (ver Equipos y Detalle
  del equipo).
- "Buscar equipo" (también en Partidos) lleva al buscador de Equipos.
- TODO(decisión): error de carga ("No pudimos cargar la tabla.").
- Barra inferior: con letra grande la etiqueta sigue en una línea y la barra
  crece en alto (antes se desbordaba 9 px con letra 1,5).

## Equipos (etapa 3)

- Como el mockup (aprobado sin cambios): título con "17 clubes", buscador
  "Buscar club" y grilla de dos columnas con el escudo y el nombre de cada
  club, en orden alfabético. Las tarjetas de una fila miden lo mismo de
  alto. El mockup no destaca al club propio, así que la app tampoco.
- La búsqueda filtra mientras se escribe, sin distinguir mayúsculas ni
  tildes (también la ñ), por el nombre corto o el completo ("Bernardo"
  encuentra a "Bdo. O'Higgins"). Ignora puntos, apóstrofos y comillas
  (también los tipográficos de iOS, "O’Higgins"), trata guiones y otros
  signos como espacio y compara sin espacios: "ohiggins", "o higgins",
  "bdo o", "ul bolzhauser" y "shaub fc" encuentran su club. El total "17 clubes" no cambia al buscar.
- Los clubes ya vienen cargados (datos reales): no hay esqueleto ni error
  de carga propios.
- **El detalle del club se abre siempre dentro de la pestaña Equipos**
  (navegador propio, como Partidos), también desde la Tabla: el mockup
  "Club" tiene Equipos activa y su botón "Volver a equipos" lleva a la
  grilla. Abrir un club cierra el que hubiera abierto antes en Equipos.
  "Atrás" (botón o teléfono) y tocar Equipos en la barra vuelven a la
  grilla; cambiar de pestaña lo conserva.
- "Buscar equipo" de Partidos y Clasificación lleva a la grilla de Equipos
  con el buscador enfocado (y la búsqueda anterior, si había).
- Un nombre con una palabra que no cabe se achica (hasta el 70 %), como en
  la tabla.
- Más → "Mi club" sigue eligiendo el club (cambio de la etapa 2) y no
  abre Equipos: ni Inicio ni Más enlazan a Equipos en el mockup.
- Con el foco, el buscador conserva su borde y suma por fuera el contorno
  de 2 px del mockup.
- TODO(decisión), texto mínimo: búsqueda sin resultados y liga sin clubes
  (lista en "Decisiones pendientes del equipo").

## Detalle del equipo (etapa 3)

- Como el mockup "Club": cabecera negra con franjas, "Volver a equipos",
  escudo de 76 con anillo amarillo, nombre completo y "Club · ANFA
  Caupolicán"; chips con las series del club; tres tarjetas (Posición,
  Puntos y Del líder, esta en amarillo suave, "−13"); "Plantel · serie" con
  el total de jugadores, filas con número, nombre, insignia "Suspendido" y
  flecha, y el pie "Los nombres se cargan cuando el club inscribe su
  plantel.". Los chips usan los nombres de la planilla (Honor, Primera…),
  como el resto de la app, no los del mockup ("1ª Adulta").
- Se abre siempre dentro de la pestaña Equipos (ver Equipos), desde la
  grilla y desde la Tabla. "Volver a equipos", el atrás del teléfono y
  tocar Equipos en la barra vuelven a la grilla.
- **Cambio pedido: redes sociales opcionales por club.** Los botones
  aparecen solo si el club tiene esa red (ninguno, uno o los dos, en el
  orden Facebook, Instagram). En los datos de muestra tienen redes 5
  clubes, con URL ficticias. El proyecto no tiene `url_launcher`, así que
  tocar un botón muestra el aviso "Enlace de ejemplo: aún no se abren redes
  externas." TODO(decisión): definir si el detalle muestra redes sociales
  y abrir el enlace real (con `url_launcher`) cuando existan cuentas
  reales. Los botones se dibujan de 36 de alto como el mockup, pero se
  tocan en 44 (la franja táctil se descuenta de las separaciones, así que
  la cabecera no se mueve).
- Serie inicial: la del jugador de la cuenta si es de ese club; si no,
  Primera; si el club no tiene Primera, la primera de sus series. Los
  clubes sin equipo en Honor no tienen ese chip.
- Las tarjetas salen de la tabla **calculada** de la serie, pedida al
  repositorio (`LeagueRepository.standings`, como Clasificación): esqueleto
  en las tres tarjetas mientras llega, error con "Reintentar" ("No pudimos
  cargar la posición."). El resto de la pantalla (cabecera, chips y
  plantel) ya está en los datos cargados y se ve de inmediato.
- **Suspensión**: un jugador expulsado (roja) en el último partido
  validado de su equipo en la serie queda suspendido para la próxima fecha
  (`LeagueData.suspendedPlayerIds`). TODO(asociación): fechas de castigo
  por roja y por acumulación de amarillas (hoy, una fecha por roja).
  La fecha de castigo se da por cumplida cuando el equipo ya jugó la
  fecha siguiente, aunque esa fecha siga en carga (sin validar); la
  corrección de la regla en los datos la hace el agente datos-dummy.
- Tocar un jugador abre "Perfil de jugador" desde un único punto
  (`openPlayerProfile`, `lib/features/jugador/`); por ahora, un marcador.
- Un nombre de club con una palabra que no cabe se achica (hasta el 70 %).
  Con letra grande la insignia "Suspendido" se achica para dejar sitio al
  nombre del jugador, y las tres tarjetas mantienen el mismo alto.
- TODO(decisión), texto mínimo (lista en "Decisiones pendientes del
  equipo").

## Agentes del proyecto

`CLAUDE.md` tiene las reglas y `.claude/agents/` cuatro agentes por rol:
constructor-pantallas, revisor-fidelidad (solo lectura), datos-dummy y
revisor-calidad (lee y corre análisis y pruebas, sin editar). Se cargan al
abrir una sesión de Claude Code dentro de este repositorio. Probados con
Inicio (2026-11-26): los hallazgos se corrigieron (franjas a 135° como el
mockup, paleta oscura con más separación entre cabecera y tarjetas, estilos
y radios desde el tema) y los agentes se ajustaron.

## Preguntas abiertas con la asociación (TODO en el código)

Significado de los 0 en Honor, criterio de desempate (hoy: comparten
posición y se ordenan por nombre), fixture real, puntos de las otras
series, acceso del turno, medio de pago, escudos oficiales, si un
resultado "por validar" se muestra al público en el detalle del partido
(hoy sí, con la etiqueta "POR VALIDAR") y las fechas de suspensión por roja
y por acumulación de amarillas (hoy: una fecha por roja, en el partido
siguiente del equipo en la serie).

## Decisiones pendientes del equipo (TODO, con opción por defecto)

Redes sociales en el detalle del equipo (falta definir si los clubes
tendrán redes; hoy son opcionales por club y se muestran solo si existen,
con un aviso en vez de abrir el enlace hasta tener cuentas reales y
`url_launcher`), diferencia del perfil de jugador con y sin suscripción, y
suscripción con pago simulado (sin proveedor real).

Detalle del partido (casos que el mockup no dibuja, con texto mínimo):

- Etiquetas de estado: POR VALIDAR, PENDIENTE, SUSPENDIDO y PROGRAMADO
  (misma píldora amarilla que FINALIZADO).
- Marcador sin resultado: la hora si está programado; "–" si está
  suspendido o pendiente.
- Resumen sin papeleta: "El partido aún no se juega.", "Partido
  suspendido." o "El resultado aún no se carga.".
- Partido jugado sin goles ni tarjetas: "Sin goles ni tarjetas.".
- Club sin alineación: "Sin alineación registrada.".
- Papeleta sin árbitro: "Sin registro".
- Partido que no se encuentra: "No encontramos este partido.".

Clasificación (casos que el mockup no dibuja, con opción por defecto):

- Error de carga de la tabla: "No pudimos cargar la tabla." con
  "Reintentar".
- Fila atenuada con "–": el mockup atenúa a los clubes con 0 puntos; la app
  atenúa al que no ha jugado, para que uno que jugó y perdió todo (El Tigre
  en Senior) muestre sus cifras. Con igual puntaje, los que no han jugado
  van al final de su grupo (la posición sigue compartida).
- Lector de pantalla: la fila del club propio se anuncia con "Tu equipo".

Equipos (casos que el mockup no dibuja, con texto mínimo):

- Búsqueda sin resultados: "Sin resultados" y "Ningún club coincide con
  "…".", con el diseño del aviso vacío de la tabla.
- Liga sin clubes: "Aún no hay clubes" (sin texto de apoyo).

Detalle del equipo (casos que el mockup no dibuja, con texto mínimo):

- Serie inicial: la del jugador de la cuenta si es de ese club; si no,
  Primera; si no tiene Primera, la primera de sus series.
- Líder de la serie: "Del líder" muestra "0" (sin signo); la posición ya
  dice "1°".
- Club sin resultados validados en la serie: "–" en Posición y Del líder
  (como la fila atenuada de la tabla); Puntos muestra su puntaje.
- Plantel vacío: aviso "Aún no hay jugadores inscritos" con el diseño del
  aviso vacío, "0 jugadores" y el pie del mockup.
- Club sin series: aviso "Este club aún no tiene series", sin chips,
  tarjetas ni plantel.
- Error al cargar la tabla de la serie: "No pudimos cargar la posición."
  con "Reintentar" en lugar de las tarjetas.
- Aviso al tocar una red: "Enlace de ejemplo: aún no se abren redes
  externas.".
- "1 jugador" en singular.
