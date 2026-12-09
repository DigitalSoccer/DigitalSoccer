# Liga SUR — app de la ANFA Caupolicán

Reemplaza el diseño rojo anterior (rama `feature/mockup-etapa1`). Referencia:
mockup aprobado de 15 pantallas, requerimiento de la asociación y
observaciones de Diego (carpeta de traspaso `datos nuevos/`, fuera de git).

Marca: amarillo `#FFC700`, negro `#111111`, Montserrat (incluida, OFL).

**Tema oscuro, cabecera negra** (decisión de Diego, etapa 4): la cabecera
con franjas sigue negra (`#050505`), pero casi no se distinguía del fondo
(`#0F0F0E`, 1,06:1). Se corrigió en el tema, para todas las pantallas: en
oscuro lleva una línea inferior de 1 px (`AppColors.headerEdge`, `#6B675E`,
el gris de los bordes de las tarjetas en oscuro), dibujada por dentro, así
no cambia las medidas; en claro la línea es transparente (como el mockup).
No se aclaró el negro: el encabezado de la tabla usa el mismo color sobre
las tarjetas y perdía contraste con ellas. La prueba
(`test/theme_test.dart`) exige 3:1 entre la cabecera (relleno o línea) y el
fondo, el mínimo de WCAG 1.4.11 para el borde de un componente y el mismo
que ya cumplen las tarjetas negra, montada y de noticia en oscuro; el texto
encima (blanco, secundario y amarillo) sigue con 4,5:1 o más. El ingreso no
lleva la línea (`StripedHeader(bottomEdge: false)`): debajo sigue el mismo
negro.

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
3. Pantallas públicas (hecha): **Inicio**, **Partidos**, **Detalle del
   partido**, **Clasificación**, **Equipos**, **Detalle del equipo**,
   **Perfil de jugador**, **Noticias y anuncios**, **Reglamento** y
   **Suscripción** (pago simulado).
4. Turno y papeleta (hecha): **Papeletas de la fecha** y **Papeleta
   digital**, con envío simulado (se guarda en el teléfono; la tabla no
   cambia hasta que la asociación valide).
5. Administrador (hecha): **Panel de la liga**, con validación simulada de
   las papeletas (se guarda en el teléfono; al validar cuentan en la tabla
   y las estadísticas). Las 15 pantallas del mockup están construidas.
6. Nueva papeleta del turno (en curso, pedida por Diego el 2026-12-06):
   flujo del papel en pasos (titulares y suplentes, firmas dibujadas,
   partido, cierre), según la maqueta "nuevas pantallas del turno" y el
   "Plan de etapas: nueva papeleta del turno". Etapas 6.1 (base), 6.2
   (Partidos de la fecha), 6.3 (Titulares y suplentes), 6.4 (Firmas) y
   6.5 (Partido) y 6.6 (Cierre y envío) hechas. Queda para una etapa 7
   lo que depende de la asociación (formato oficial y PDF, envío real,
   devolución para corregir).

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
  (`lib/core/config.dart`). Va arriba al centro, en una **franja propia**
  que se suma a la zona segura superior (`MediaQuery.padding.top`): las
  cabeceras, que ya la respetan, bajan su contenido y su fondo pasa por
  detrás de la etiqueta, así no tapa títulos ni botones (antes chocaba con
  el título de las pantallas con "Volver"). El alto de la franja se mide
  con la letra del usuario. Al apagar la bandera la franja desaparece y las
  pantallas quedan con las medidas del mockup. Sus medidas vienen del tema.
- **Lector de pantalla**: las filas y botones que se anuncian con una sola
  etiqueta (`excludeSemantics`) llevan también la acción de toque en esa
  etiqueta; si no, con TalkBack o VoiceOver el doble toque no hacía nada
  (tarjetas de Equipos, filas de la Tabla, del plantel, de Partidos y del
  Reglamento, barra inferior, selector de club, redes, campana y botones
  redondos).
- **Enlaces externos**: un solo lanzador para toda la app
  (`ExternalLinks.launcher` y `openExternal`, `lib/shared/external_link.dart`),
  usado por las redes del club y los documentos del reglamento. Las pruebas
  lo reemplazan en ese único punto. Si la pantalla se cierra antes de que
  termine, no avisa.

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
- **Árbitros** (decisión de Diego, 2026-11-28): en toda la temporada, uno
  por cruce y fecha, que dirige todas las series de ese cruce (misma
  cancha, mismo día, horas distintas); cada partido de Honor lleva uno
  aparte. Nadie dirige dos partidos el mismo día a la misma hora (el
  generador lo verifica). Llevan árbitro los partidos con papeleta
  (finalizados, por validar y pendientes); los suspendidos y programados,
  no. Antes, en las fechas validadas se sorteaba por partido y había
  choques; al corregirlo solo cambiaron árbitros.

## Navegación y perfiles (etapa 2)

- **Ingreso simulado** con RUT y clave contra las cuentas de prueba del
  archivo de muestra (sección `usuarios`: suscriptor, jugador sin
  suscripción, turno y administrador). No hay autenticación real.
- **Cuentas de prueba** (las tres últimas, pedidas por Diego el
  2026-11-28). El ingreso compara el RUT sin puntos, guion ni espacios y
  sin distinguir mayúsculas (`SessionController.normalizeRut`), y la clave
  tal cual; no valida el dígito verificador (los RUT son de prueba y no
  todos lo cumplen). El generador verifica que los RUT sean únicos y con
  el formato `12.345.678-9`, y que toda cuenta de turno sea del club en
  turno de la fecha en carga.

  | RUT | Clave | Nombre | Perfil | Club (jugador) |
  |---|---|---|---|---|
  | 12.345.678-9 | `liga2026` | Matías | Suscriptor | Bdo. O'Higgins (S. Senior, `bo-s-senior-1`) |
  | 11.111.111-1 | `liga2026` | Camila | Jugador sin suscripción | A. Prat (Femenina, `ap-femenina-4`) |
  | 22.222.222-2 | `liga2026` | Delegado | Turno (jugador sin suscripción) | A. Prat (Primera, `ap-primera-1`) |
  | 9.999.999-9 | `liga2026` | Directiva ANFA | Administrador | — |
  | 15.555.555-5 | `diego` | Diego | Jugador sin suscripción | U.L. Carrera (Segunda, `uc-segunda-14` "Diego Fuentes R.") |
  | 16.666.666-6 | `cesar` | Cesar | Administrador | — |
  | 17.777.777-7 | `roberto` | Roberto | Turno (sin jugador) | A. Prat |

  El jugador de Diego es uno del plantel de Segunda de U.L. Carrera con
  partidos, goles y una amarilla (sin rojas ni suspensión), elegido y
  renombrado después del sorteo: solo cambió su nombre, no los resultados,
  goles, tarjetas ni la tabla. La cuenta suscriptora se llamaba "Diego" y
  pasó a "Matías" para no confundirlas.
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
- **"Reiniciar demostración"** (decisión de Diego, etapa 4; no está en el
  mockup): al final de Más, bajo "Cerrar sesión" / "Iniciar sesión" y
  antes del pie, para cualquier perfil y solo mientras `kUsingSampleData`
  sea `true`. Es un botón de texto con ícono en el color secundario (lo más
  sobrio: no compite con "Cerrar sesión" y no parece parte del menú). Pide
  confirmación porque borra lo cargado ("¿Reiniciar demostración?", "Se
  borran las papeletas enviadas y validadas en este teléfono y la app
  vuelve a los datos de ejemplo.", "Cancelar" / "Reiniciar"); al confirmar
  llama a `LeagueRepository.resetDemo` y descarta los borradores de
  papeleta de la sesión (`SessionController.discardDrafts`). Mientras
  reinicia queda deshabilitado con un indicador y "Reiniciando…" (sin doble
  toque); al terminar avisa "Demostración reiniciada" (si falla, "No
  pudimos reiniciar la demostración. Inténtalo de nuevo." y los borradores
  quedan). La sesión y la suscripción simulada no se tocan.
  TODO(decisión): textos.
- El Panel del turno abre "Papeletas de la fecha" (etapa 4) y el Panel de
  administración, el "Panel de la liga" (etapa 5). Ya no queda ningún
  marcador temporal (`ComingSoon` se eliminó).
- **Navegadores por pestaña** (etapa 3): Partidos, Equipos y Más tienen su
  propio navegador, así el detalle se abre con la barra a la vista y la
  pestaña activa del mockup. El detalle del club se abre siempre en
  Equipos; Noticias, Reglamento, Suscripción y Mi perfil, en Más. Tocar la
  pestaña activa vuelve a su primera pantalla y el atrás del teléfono solo
  actúa en la pestaña visible.

## Inicio (etapa 3)

- Como el mockup (aprobado sin cambios). Serie de "tu equipo": la del
  jugador de la cuenta; si no hay, Primera (TODO(decisión)).
- Casos que el mockup no dibuja (TODO(decisión), texto mínimo): visitante
  sin club (aviso para elegirlo en Más), administrador (sin "tu equipo" ni
  aviso), club libre o sin partido en la próxima fecha, club sin equipo en
  la serie y "líder" en vez de "a 0 del líder".
- "Hazte suscriptor" solo para visitante y jugador sin suscripción, igual
  que Más: decide la suscripción de la cuenta (`Session.hasSubscription`),
  no el perfil; el turno y el administrador no la ven. Lleva a Suscripción desde un único punto (`openSubscription`,
  `lib/features/suscripcion/`), el mismo de Más y del perfil de jugador
  (ver Suscripción).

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
  clubes, con URL ficticias (`example.com`). Tocar un botón abre el enlace
  fuera de la app con `url_launcher` (navegador o la app de la red,
  agregado con autorización de Diego, 2026-11-27); si no se puede abrir,
  avisa "No pudimos abrir el enlace.". Cuando existan las cuentas reales
  solo cambian los datos. TODO(decisión): definir si el detalle muestra
  redes sociales. Los botones se dibujan de 36 de alto como el mockup, pero se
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
  (`openPlayerProfile`, `lib/features/jugador/`), dentro de Equipos.
- Un nombre de club con una palabra que no cabe se achica (hasta el 70 %).
  Con letra grande la insignia "Suspendido" se achica para dejar sitio al
  nombre del jugador, y las tres tarjetas mantienen el mismo alto.
- TODO(decisión), texto mínimo (lista en "Decisiones pendientes del
  equipo").

## Perfil de jugador (etapa 3)

- Como el mockup "Jugador": cabecera negra con franjas y "Volver"; tarjeta
  montada sobre ella con el avatar genérico (el mockup no tiene foto),
  la píldora de la serie en mayúsculas ("S. SENIOR", nombre de la
  planilla), el nombre y el club con su escudo, y el aviso negro
  "Suspendido la próxima fecha" si corresponde; cuatro cifras (PARTIDOS,
  GOLES, AMARILLAS, ROJAS); "Asistencia" con el conteo ("8 de 10 fechas"),
  los cuadros por fecha y la leyenda; "Beneficios de tu suscripción" con
  sus tres filas, que llevan a Suscripción. El número del jugador no se
  muestra (no está en el mockup).
- Todo se **calcula** desde los resultados (`LeagueData.playerStats`): las
  cifras, la asistencia (alineaciones de los partidos validados de su
  equipo) y la suspensión. Los beneficios salen de los datos
  (`LeagueData.profileBenefits`, DUMMY). No hay esqueleto: los datos ya
  están cargados.
- **Asistencia**: las últimas 10 fechas que jugó el equipo (las del
  mockup: F1 a F10) y el conteo sobre esas. TODO(decisión).
- Se abre desde un único punto (`openPlayerProfile`): desde el plantel del
  detalle del equipo (dentro de Equipos) y desde Más → "Mi perfil de
  jugador". **Más tiene ahora navegador propio** (como Partidos y
  Equipos): el perfil se abre con la barra a la vista y Más activa, como
  el mockup; "Volver", el atrás del teléfono y tocar Más en la barra
  vuelven al menú. La hoja "Elige tu club" sigue sobre la barra.
- **Cambio pedido: diferencia entre suscriptor y no suscriptor**
  (TODO(decisión); solo con los bloques del mockup):
  - **Perfil propio con suscripción**: el mockup completo.
  - **Perfil propio sin suscripción** (jugador o turno que es jugador):
    cabecera, aviso de suspensión y las cuatro cifras. Asistencia y
    Beneficios van atenuados y sin datos reales (cuadros grises sin fechas
    ni conteo, con un candado; los beneficios, bajo el título "Beneficios
    de la suscripción" y sin toque), y debajo el botón "Hazte suscriptor
    por $1.000", que lleva a Suscripción (`openSubscription`).
  - **Perfil ajeno** (desde el plantel, para cualquier perfil): cabecera,
    aviso de suspensión y las cuatro cifras. Sin asistencia, sin
    beneficios y sin invitación a suscribirse.
  - El perfil es el propio cuando el jugador es el de la cuenta, también
    si se abre desde el plantel. El mockup Jugador no tiene "Ver la app
    como" ni "Cerrar sesión", así que no se muestran (siguen en Más).
  - La suscripción es de la cuenta (`UserAccount.subscribed`), no del
    perfil: un turno que es jugador puede tenerla o no.
  - **"Ver la app como"**: Suscriptor muestra el perfil completo (modo
    demostración); Turno y Administrador usan la suscripción real de la
    cuenta (`Session.hasSubscription`).
- **Más**: el subtítulo de "Mi perfil de jugador" depende de la
  suscripción ("Estadísticas, asistencia y beneficios" o "Tus partidos,
  goles y tarjetas"), igual que el de "Suscripción" ("Plan de jugador" o
  "Hazte suscriptor por $1.000").
- Pendiente: el mockup Suscripción menciona "Historial de asistencia y
  tarjetas" como beneficio; hoy las tarjetas siguen visibles sin
  suscripción.
- Con letra grande o a 320 px las cuatro cifras se achican **lo mismo**
  (lo que pida la más ancha), igual que los cuatro rótulos; las tarjetas
  mantienen el mismo alto y un nombre con una palabra que no cabe se achica
  (hasta el 70 %).
- Modo oscuro: la tarjeta del jugador (y la de "Próximo partido" de
  Inicio) lleva un borde por fuera (`AppColors.raisedBorder`,
  transparente en claro) para separarse del fondo; el aviso de suspensión
  (como toda tarjeta negra, `AppBorders.blackCard`) lleva borde solo en
  oscuro y por fuera, así el relleno es 12/14 como el mockup; en claro no
  tiene borde y mide lo del mockup. Los
  cuadros de la asistencia bloqueada usan `AppColors.lockedBox`, que se ve
  tras la atenuación.
- Escudos (`ClubShield`, todos): las iniciales nunca se parten; con letra
  grande se achican para caber. El de 16 junto al club va en 7/800.
- El botón amarillo principal mide 56 de alto en toda la app
  (`AppSizes.filledButton`, como el mockup); los de contorno, 52.
- TODO(decisión), texto mínimo (lista en "Decisiones pendientes del
  equipo").

## Noticias y anuncios (etapa 3)

- Como el mockup "Noticias" (aprobado sin cambios: "Chips variados,
  Eventos y Anuncios"): cabecera blanca con "Volver" y el título, chips
  Todo, Noticias, Anuncios y Eventos, tarjetas con el afiche (degradado
  del tono, etiqueta amarilla y título grande), el título y el resumen
  debajo, y el pie "Los afiches y avisos los publica la directiva desde su
  panel.". La captura muestra las tarjetas sin título ni resumen porque el
  HTML las encoge (cajas flexibles con `overflow: hidden`); se sigue el
  HTML, que sí los tiene.
- Se pide al repositorio por chip (`LeagueRepository.news`, como
  `fixture` y `standings`): esqueleto mientras llega, error con
  "Reintentar" y aviso vacío, en general y por chip. Si se cambia de chip
  antes de la respuesta, la vieja se descarta. De la más nueva a la más
  antigua; con la misma fecha, en el orden del archivo
  (`LeagueData.newsOf`).
- Se abre desde un único punto (`openNews`): Más → "Noticias y anuncios"
  y, en Inicio, la campana, "Ver todas" y las tarjetas (en el mockup las
  tres enlazan a "Noticias"). **Siempre dentro de la pestaña Más**, con la
  barra a la vista y Más activa, como el mockup (y como el detalle del
  club, que siempre se abre en Equipos). "Volver", el atrás del teléfono y
  tocar Más vuelven al menú de Más; abrirla desde Inicio cierra lo que
  hubiera abierto antes en Más.
- Igual para todos los perfiles.
- Con letra grande el afiche crece en vez de desbordarse.
- Modo oscuro: las tarjetas de noticia (aquí y en Inicio) llevan un borde
  más claro (`AppColors.newsCardBorder`, 3:1 contra el fondo), porque el
  afiche de tono oscuro se confundía con el fondo; en claro es el borde
  del mockup y las medidas no cambian.
- El error de carga es el mismo componente en toda la app
  (`ErrorNotice`, `lib/shared/`): carga de la liga, Partidos,
  Clasificación y Noticias, cada uno con su texto.
- TODO(decisión), texto mínimo (lista en "Decisiones pendientes del
  equipo").

## Reglamento (etapa 3)

- Como el mockup "Reglamento" (aprobado sin cambios: "Buscador,
  Descargable de reglamentos"): cabecera blanca con "Volver", el título y
  el buscador "Buscar en el reglamento"; tarjeta negra "Reglamento
  Caupolicán Chiguayante" y la lista de documentos con su ícono, el nombre,
  "Actualizado el 15 mar 2019" y la flecha de descarga (íconos de libro
  cerrado y de flecha sobre una línea, los más cercanos del mockup). La
  tarjeta negra mide 358 a 390 px y lo mismo en claro y en oscuro (en
  oscuro suma su borde por fuera).
- Muestra los 12 documentos de los datos (los 6 del mockup más una versión
  por serie), en el orden del archivo. La fecha va como el mockup ("12 sep
  2019", `dayMonthYear`); la fecha corta de Inicio sigue con "sept".
- Los documentos ya vienen cargados con la liga (sección `documentos`): no
  hay esqueleto ni error de carga propios, como en Equipos.
- **Buscador**: filtra mientras se escribe, solo por el título, sin
  distinguir mayúsculas, tildes ni puntuación (`matchesSearch`, el mismo de
  Equipos). La tarjeta negra no cambia al buscar. El campo es el mismo
  componente que el de Equipos (`SearchField`, `lib/shared/`).
- **Descarga**: tocar un documento abre su archivo fuera de la app con
  el lanzador compartido (`openExternal`: navegador o visor de PDF); la
  app no descarga ni genera nada. Una URL vacía o con solo espacios cuenta
  como sin archivo (`RuleDocument.hasFile`). Las URL son de ejemplo
  (`example.com`). Si no se puede abrir, avisa "No pudimos abrir el
  enlace.". Femenina y Valor del arbitraje no tienen archivo: la fila se
  ve igual y al tocarla avisa "Este documento aún no está disponible.".
  TODO(asociación): documentos oficiales por recibir; cuando lleguen solo
  cambian los datos.
- Se abre desde un único punto (`openRules`): Más → "Reglamento", para
  todos los perfiles, **siempre dentro de la pestaña Más** con la barra a
  la vista (como Noticias). "Volver", el atrás del teléfono y tocar Más
  vuelven al menú; cambiar de pestaña conserva la pantalla y la búsqueda.
  El panel de administración del mockup también enlaza aquí ("Subir y
  actualizar documentos"); se conecta en su etapa.
- El mockup no tiene lector ni detalle de artículos, así que no se
  implementa.
- Con letra grande las filas crecen en alto (mínimo 68, como el mockup).
- TODO(decisión), texto mínimo (lista en "Decisiones pendientes del
  equipo").

## Suscripción (etapa 3)

- Como el mockup "Suscripción" (observación de Diego: "Visualmente me
  gusta, debemos ver bien cómo gestionar el pago"): cabecera negra con
  franjas, "Volver", "SUSCRIPCIÓN" y "Juega con tu perfil completo";
  tarjeta del plan montada sobre la cabecera con "Suscripción de jugador",
  "Un pago por jugador", el precio y los 4 beneficios con su círculo
  amarillo; "MEDIO DE PAGO" con la caja punteada "[Medio de pago por
  definir]"; el botón "Suscribirme por $1.000" con "Tu aporte financia la
  plataforma de la liga."; tras pagar, la tarjeta negra "Suscripción
  activa" ("Ya puedes ver tu perfil de jugador.") y "Ver mi perfil".
- Los beneficios salen de los datos (`LeagueData.benefits`, DUMMY, la misma
  lista del perfil de jugador) y el precio de las reglas de negocio
  (`BusinessRules.playerSubscription`, no cambian). Ya están cargados: no
  hay esqueleto ni error de carga propios. Sin beneficios, la tarjeta
  queda con el nombre y el precio.
- **Cambio pedido: pago SIMULADO**, sin proveedor real, SDK, pasarela ni
  enlace, y sin dependencias nuevas. Un único punto "cobra"
  (`SubscriptionPayments`, `lib/features/suscripcion/simulated_payment.dart`):
  espera 1,2 s y responde que se completó. La app solo lo lee
  (`SubscriptionPayments.pay`); solo las pruebas lo reemplazan
  (`overrideForTesting`, `@visibleForTesting`). La caja del medio de pago
  es solo visual (no se toca, no hay campos ni se capturan datos de
  tarjeta). Debajo, el aviso **"Pago simulado: no se cobra nada."** (no
  está en el mockup; hace falta para no engañar), solo mientras se puede
  pagar (jugador sin suscripción y visitante); con la suscripción activa
  la caja queda, como el mockup, y el aviso no. TODO(asociación): medio de
  pago real.
- **Sin confirmación**: el mockup no la dibuja y el pago simulado no es
  irreversible (vive en la sesión). Al tocar el botón, este queda
  deshabilitado con un indicador y "Procesando pago…" y luego aparece
  "Suscripción activa". El texto del botón amarillo deshabilitado (en toda
  la app) usa el color secundario, con 4,5:1 o más en claro y en oscuro.
- **El pago en curso vive en la sesión** (`SessionController.subscribe` y
  `subscribing`), no en la pantalla: un segundo toque, salir y volver a
  abrir Suscripción, o "Hazte suscriptor" de Inicio (que la reemplaza por
  una nueva) muestran "Procesando pago…" y **no vuelven a cobrar**.
- El pago queda ligado a la **sesión concreta** en que empezó (una
  identidad que cambia al entrar, salir o recuperar la sesión): si
  mientras se procesa se cierra sesión, entra otra cuenta o se cierra y se
  vuelve a entrar con la misma, no marca la sesión nueva (que puede pagar
  por su cuenta).
- **El éxito solo cambia la sesión del teléfono**
  (`Session.paidSubscription`), nunca el archivo de datos: el perfil de
  jugador pasa a la vista completa, Más muestra "Plan de jugador" y
  "Estadísticas, asistencia y beneficios", e Inicio deja de mostrar
  "Hazte suscriptor". Se conserva al cambiar de club o de "Ver la app
  como" y al volver a abrir la app; se pierde al cerrar sesión (así la
  demostración se puede repetir). Si no se puede guardar en el teléfono,
  queda activa solo en memoria hasta cerrar la app, y el "procesando"
  termina igual.
- Si se sale durante el "procesando", el pago termina igual (como uno real
  ya enviado) y la sesión queda suscrita, sin tocar la pantalla cerrada ni
  avisar. Si el pago no se completa (con el simulado no pasa), avisa "No
  pudimos completar el pago. Intenta de nuevo." y el botón vuelve.
- **Qué ve cada uno** (TODO(decisión); el mockup solo dibuja al jugador
  antes y después de pagar):
  - Jugador sin suscripción (también el turno que es jugador): el mockup.
  - Cuenta ya suscrita, o "Ver la app como" Suscriptor (demostración): el
    estado final del mockup ("Suscripción activa" y "Ver mi perfil"), sin
    botón de pago.
  - Visitante: el plan y el medio de pago; el botón dice "Inicia sesión
    para suscribirte" y lleva al ingreso (como "Iniciar sesión" de Más).
  - Cuenta sin jugador (administrador): el plan, sin medio de pago, aviso
    ni botón (no hay nada que pagar), con "La suscripción es para cuentas
    de jugador."; como Suscriptor, "Suscripción activa" sin "Ver mi perfil"
    ni su línea de apoyo.
- Se abre desde un único punto (`openSubscription`): Más → "Suscripción",
  "Hazte suscriptor" de Inicio y, en el perfil de jugador, la invitación
  sin suscripción y los beneficios. **Siempre dentro de la pestaña Más**
  con la barra a la vista (como el mockup, como Noticias y Reglamento);
  abrirla cierra lo que hubiera abierto en Más (el perfil), así "Volver",
  el atrás del teléfono y tocar Más vuelven al menú. "Ver mi perfil" abre
  el perfil dentro de Más.
- Nombre del plan y precio como el `flex` del mockup (`space-between`,
  `align-items: flex-end`): si falta ancho (360, 375, 384 px…) el nombre
  se parte en dos líneas y el precio sigue a la derecha, alineado abajo.
  El precio baja bajo el nombre solo si ni así cabe (una palabra del
  nombre no entraría junto al precio, p. ej. a 320 px con letra 1,5). Con
  letra grande la caja del medio de pago crece. "Ver mi perfil" va en
  15/800 como el mockup (el contorno del tema usa 16).
- Los ticks se dibujan con el trazo grueso del mockup (`CheckMark`,
  `lib/shared/`): 3,2 en el círculo de 24 con tick de 14 (beneficios) y 3
  en el de 36 con tick de 18 ("Suscripción activa"); el ícono de Material
  es más fino.
- Modo oscuro: la tarjeta del plan lleva el borde por fuera de las
  tarjetas montadas (`AppColors.raisedBorder`) y "Suscripción activa" el
  de las tarjetas negras (`AppBorders.blackCard`).
- TODO(decisión), texto mínimo (lista en "Decisiones pendientes del
  equipo").

## Papeletas de la fecha (etapa 4)

- Como el mockup "Turno" (aprobado sin cambios): cabecera negra con
  franjas, "Volver", "PERFIL TURNO · FECHA n", "Papeletas de la fecha",
  "Club en turno: …" y "Avance de carga" con "N de M" y la barra amarilla;
  una tarjeta por partido con hora, día (SÁB/DOM), local y visita y su
  etiqueta ("Enviada" negra con texto amarillo, "Pendiente" con borde,
  "Suspendido" gris), y el aviso amarillo final.
- Se abre desde Más → "Panel del turno" con un único punto (`openTurno`,
  `lib/features/turno/turno_route.dart`), siempre dentro de la pestaña Más.
- **Cambio pedido: las 10 series** con los mismos chips de Partidos y
  Tabla, bajo la cabecera. Abre en la primera serie (orden de los chips)
  con papeletas pendientes; si no hay, la primera. El avance es el de la
  serie elegida y no cuenta los suspendidos (`scoresheetProgress`).
- Fixture desde el repositorio, como Partidos: esqueleto, error con
  "Reintentar" ("No pudimos cargar las papeletas.") y vacío ("Sin
  partidos"). Si los datos cambian (papeleta enviada) se vuelve a pedir sin
  esqueleto: la tarjeta pasa a "Enviada" y el avance sube. **Partidos**
  hace lo mismo (antes quedaba con el partido viejo).
- **Quién edita** (una sola regla, `ScoresheetAccess`,
  `lib/features/turno/turno_access.dart`, que usará también la papeleta):
  la cuenta turno actúa con su club y edita solo si está en turno en la
  fecha en carga; "Ver la app como" Turno con otra cuenta actúa como el
  club en turno (demostración); el administrador ve en solo lectura
  ("ADMINISTRACIÓN · FECHA n", TODO(decisión)). Un turno fuera de turno ve
  la lista en solo lectura con un aviso (TODO(asociación): acceso del
  turno).
- Qué abre cada tarjeta: las enviadas, para todos (solo lectura); las
  pendientes, solo quien puede llenarlas (TODO(decisión): el
  administrador no abre las pendientes); los suspendidos nunca (el lector
  de pantalla dice "No lleva papeleta"). La papeleta digital se abre con
  `openScoresheet` (ver "Papeleta digital").

## Papeleta digital (etapa 4)

- Como el mockup "Papeleta" (aprobado sin cambios): cabecera negra con
  franjas, "Volver" ("Volver a la lista del turno"), "Papeleta digital ·
  Fecha n", escudos de 48 con anillo blanco, nombres, marcador grande
  "h – a" y el día, la fecha y la hora del partido ("Sáb 7 nov · 16:00");
  "MARCADOR FINAL" con − y + por equipo (mínimo 0); ÁRBITRO (el del
  partido, "Sin registro" si no hay) y TURNO (el club en turno de la
  fecha); "Alineación y tarjetas" con "N de M presentes", una pestaña por
  equipo (el mismo `SegmentedChoice` de "Ver la app como", con los radios
  del mockup) y ASIST., GOLES, AMAR. y ROJA; el informe arbitral con su
  indicación, y abajo "Enviar papeleta" o la barra negra "Papeleta enviada
  / Queda pendiente de validación de la directiva / Volver".
- Archivos: `lib/features/papeleta/` (pantalla, partes y borrador). Se
  abre con `openScoresheet` (`lib/features/turno/turno_route.dart`) **a
  pantalla completa, sobre la barra inferior** (navegador raíz; el mockup
  no tiene barra): "Volver", el atrás del teléfono y "Volver" de la barra
  negra regresan a la lista del turno con Más activa, que ya muestra
  "Enviada" y el avance nuevo.
- **Filas**: todo el plantel del club en la serie (`roster`), por número;
  todos parten presentes (como el mockup). El ausente se atenúa (0,5) y sus
  botones de gol y tarjetas se desactivan; al marcarlo ausente se le
  borran goles y tarjetas (el envío no los acepta). Goles: uno por toque y
  vuelve a 0 después de 3. Amarilla y roja se marcan y desmarcan cada una
  (como el script del mockup). Si el nombre no cabe junto a los botones
  (pantalla angosta o letra grande), los botones bajan a una segunda línea
  en todas las filas.
- **Suspendido** (decisión de Diego, etapa 4): se puede marcar presente
  como los demás, pero su fila lleva bajo el nombre la misma insignia
  "Suspendido" del detalle del equipo (pasó a `lib/shared/suspended_badge.dart`
  sin cambiar su aspecto), para que el turno lo vea; la asociación lo
  revisa al validar. El lector de pantalla lo anuncia en la fila (también
  en solo lectura: "7, Juan Pérez A., suspendido, presente"). Con letra
  grande en pantallas angostas la insignia se achica. La marca sale de
  `LeagueData.suspendedForMatch`: los suspendidos *en ese partido*, con la
  misma regla que `suspendedPlayerIds` (que responde por la próxima fecha):
  expulsados en el último partido validado del equipo en la serie anterior
  a ese, sin otro partido jugado entre medio (el turno y un suspendido no
  cumplen la fecha). Con los datos de muestra, en la fecha 21 la llevan,
  por ejemplo, p1468, p1477, p1482, p1485, p1501 y p1503 (y p1455 y p1456,
  de un club que estuvo de turno en la 20).
- **Avisos de goles**: si los goles por jugador no suman el marcador, solo
  se avisa (`scoresheetGoalWarnings`), en el aviso amarillo sobre el botón
  y de nuevo en la confirmación; no bloquea.
- **Enviar** es la única acción con confirmación de la app (irreversible):
  diálogo con el marcador, los avisos, "Cancelar" y "Enviar". Mientras se
  envía, el botón queda deshabilitado con un indicador ("Enviando…") y los
  controles también; no hay doble envío. Si el repositorio rechaza, se
  muestra su mensaje sobre el botón y se puede reintentar; el mensaje va
  en el borrador, así se ve al volver si el envío falló estando fuera, y
  se limpia al reintentar. Si se sale y se vuelve durante el envío, la
  pantalla retoma el estado (`scoresheetSubmission`). La barra "Papeleta
  enviada" se anuncia al lector de pantalla solo cuando la papeleta pasa
  a enviada en la misma pantalla, no al abrir una ya enviada.
- **Solo lectura**: la papeleta enviada (por validar) o validada muestra
  `LeagueData.scoresheet` sin −/+ y con las filas como dibujo (el lector
  de pantalla lee cada fila con una sola etiqueta, sin botones), el
  informe en su caja y la barra negra. Validada: "Papeleta validada / La
  directiva ya la validó" (TODO(decisión)).
- **Quién llena**: solo con `ScoresheetAccess.canFill` (la misma regla de
  la lista). Administrador, turno fuera de turno y los demás perfiles ven
  las enviadas en solo lectura; una pendiente, un suspendido o un partido
  que no existe muestran un aviso corto en lugar del formulario (desde la
  lista no se llega a ellos).
- **Borrador**: en memoria por partido (`ScoresheetDraft`, guardado en la
  sesión con `SessionController.saveDraft`), con el marcador, las filas,
  el informe y la pestaña. Sobrevive a salir y volver; se borra al enviar,
  al entrar, al cerrar sesión y al cambiar de perfil en "Ver la app como".
  No se guarda en el teléfono. Salir sin enviar no pide confirmación. Si
  la sesión cambia de perfil con la papeleta abierta, toma el borrador
  nuevo; si se cierra la sesión, la papeleta se cierra.
- "Alineación y tarjetas" y "N de M presentes" van alineados por la línea
  base, como el mockup; si no caben en una línea, el conteo baja bajo el
  título. La atenuación del ausente incluye el separador de su fila.
- El aviso amarillo de "Papeletas de la fecha" pasó a `lib/shared/`
  (`InfoNotice`) y lo usan ambas pantallas.
- "Ver la app como" ahora dibuja la opción no elegida en `#3B3A37`, como
  los mockups "Más" y "Papeleta" (antes iba en el color del texto).
- Modo oscuro: la asistencia marcada usa la tarjeta negra con su borde
  (como "Enviada" de la lista), igual que la barra "Papeleta enviada".

## Panel de la liga (etapa 5)

- Como el mockup "Admin": cabecera negra con franjas, "Volver",
  "ADMINISTRACIÓN · SUPERVISIÓN DE LA ASOCIACIÓN", "Panel de la liga" y
  tres cifras (Clubes y Series con borde gris; "Por validar" en la caja
  amarilla); "Papeletas de la fecha n" en la tarjeta-lista (radio 18) con
  "Local – Visita", el marcador, la línea de apoyo y "Revisar" (contorno)
  y "Validar" (amarillo; "Validada" negro con texto amarillo); y "Gestión"
  con las 6 tarjetas del mockup en 2 columnas (íconos, títulos y
  subtítulos; "Inscripción inicial $50.000" sale de
  `formatClp(BusinessRules.clubInscription)`).
- Archivos: `lib/features/admin/` (pantalla y ruta). Se abre desde Más →
  "Panel de administración" con un único punto (`openAdmin`,
  `lib/features/admin/admin_route.dart`), dentro de la pestaña Más (como
  "Papeletas de la fecha": barra a la vista con Más activa). Solo lo ve el
  perfil Administrador (cuenta admin o "Ver la app como →
  Administrador"); visitante, jugador, suscriptor y turno no tienen la
  opción. Si se llegara sin ser administrador, la pantalla muestra la
  cabecera sin cifras y un aviso corto, sin acciones (TODO(decisión)).
- **Cifras de los datos** (decisión de Diego): Clubes (17), Series (10,
  aunque el mockup dice 8) y "Por validar" (`pendingValidationCount`, de
  toda la temporada).
- **Cambio pedido: información accionable**, en este orden:
  - **Papeletas de la fecha en carga** (`scoresheetsForReview`): las
    enviadas (por validar o ya validadas) de todas las series. Con 10
    series, la línea de apoyo empieza por la serie: "Primera · Enviada por
    el turno · Dom 8 nov · 16:30" (TODO(decisión)). "Revisar" abre la
    papeleta en solo lectura (`openScoresheet`), con "Papeleta enviada" o,
    ya validada, "Papeleta validada / La directiva ya la validó".
    "Validar" valida **sin confirmación** (`validateScoresheet`, simulado,
    0,8 s); mientras tanto queda deshabilitado con un indicador y
    "Validando…" (también si se sale y se vuelve: `validatingScoresheets`);
    después muestra "Validada", que ya no se toca y sigue en la lista en
    su lugar. Solo lo deshace Más → "Reiniciar demostración". Si el
    repositorio rechaza, su mensaje va bajo los botones de esa papeleta y
    se puede reintentar. Sin papeletas: aviso vacío "Sin papeletas" / "No
    hay papeletas enviadas en la fecha n." (TODO(decisión)).
  - **Inscripciones pendientes** (no está en el mockup):
    `clubsWithPendingInscription`, con el escudo (38, el tamaño de los
    círculos de Gestión), el nombre e "Inscripción inicial $50.000
    pendiente" (TODO(decisión)). Solo informativo.
  - **Fechas sin turno** (no está en el mockup): `roundsWithoutTurno`, con
    "Fecha n" y su fin de semana ("Sáb 16 ene · Dom 17 ene",
    TODO(decisión)). Solo informativo.
  - Las dos secciones nuevas usan la tarjeta-lista del mockup (superficie,
    borde, radio 18, filas de 14×16 con separador) y el título 16/800. Si
    no hay nada que mostrar, la sección **no aparece** (son informativas:
    una sección vacía solo agrega ruido; la de papeletas sí queda, con su
    aviso, porque es la acción principal).
  - **Gestión**: las tarjetas no tienen pantalla; al tocarlas avisan
    "Próximamente" (TODO(decisión)). No se crearon pantallas nuevas.
- **Al validar** (`LeagueRepository.latest` avisa y `LeagueScope` se
  reconstruye): el partido pasa a finalizado; la tabla (Clasificación y
  las tarjetas del detalle del equipo), las estadísticas y las
  suspensiones lo cuentan; el detalle del partido dice FINALIZADO; la
  lista del turno lo sigue mostrando como "Enviada". Con los datos de
  muestra, validar p1441 (Leinenweber 0–3 Jackson) lleva a Jackson de 30 a
  33 puntos en Primera.
- **Tabla y detalle del equipo se actualizan solos** (corrección de esta
  etapa): pedían la tabla al repositorio una sola vez y seguían con la
  vieja después de validar (en la etapa 4 no pasaba: enviar no cambia la
  tabla). Ahora, como Partidos y "Papeletas de la fecha", la vuelven a
  pedir cuando cambian los datos, sin pasar por el esqueleto.
- Los datos ya están en memoria (`LeagueScope`): el panel no tiene
  esqueleto ni error de carga.
- Tokens nuevos en el tema (`AppSpacing.panel*`, `AppSizes.panel*`,
  `AppRadius.panel*`, `AppText.panel*`); los colores son los existentes
  (`headerLine` para el borde de las cifras, `blackCard` y su borde en
  oscuro para "Validada").

## Nueva papeleta: base (etapa 6.1)

- Solo datos y reglas, sin pantallas: la Papeleta digital de la etapa 4
  sigue igual hasta que las etapas 6.2 a 6.6 la reemplacen.
- Modelo `MatchSheet` (`lib/data/models/match_sheet.dart`), inmutable: cada
  operación devuelve una papeleta nueva o lanza `ScoresheetRejected` con un
  mensaje para mostrar tal cual.
  - **Alineación**: titular o suplente por jugador (máximo 11 titulares,
    "Ya hay 11 titulares. Pasa uno a suplente primero."), número de
    camiseta del día (1 a 99, sin repetir en el equipo) y firma. Antes del
    pitazo se cambia libremente; después solo se agrega un suplente
    (atrasado) y se usa Cambio. No se saca a un jugador que ya firmó sin
    anular su firma.
  - **Firma**: el trazo dibujado (`Signature`), en una grilla de 0 a 1000,
    con la hora del teléfono; mínimo 8 puntos ("Falta la firma."). La que
    se hace con el partido empezado queda "atrasada". Se puede anular y
    firmar de nuevo.
  - **Partido como lista de hechos** (`MatchFact`): gol, gol en contra
    (suma al rival y no es gol del jugador), gol sin identificar (se asigna
    después), amarilla, roja y cambio. El marcador, las tarjetas y quién
    está en cancha se CALCULAN desde la lista: "Cambiar jugador" y "Quitar"
    corrigen todo solo, y "Deshacer" quita el último hecho. La segunda
    amarilla expulsa sola (no se anota una roja aparte; quitar una amarilla
    lo devuelve a la cancha). No se anotan hechos a un expulsado ni a quien
    salió; en un cambio entra solo un suplente firmado que no haya entrado.
    Si al corregir un hecho queda alguno de un jugador que no estaba en
    cancha (p. ej. se quitó su cambio), sale en `factsToReview`.
  - **Estados**: borrador, en juego, cerrada, enviada, devuelta y validada.
    Se edita hasta enviar; después solo si la asociación la devuelve.
  - **Historial**: cada cambio queda con su hora (lo verá la asociación al
    validar).
  - `toScoresheet()` la convierte a la `Scoresheet` de la etapa 4 para
    enviar y validar como hoy: presentes son los titulares y los suplentes
    que entraron.
- `MatchSheetStore` (`lib/data/match_sheet_store.dart`) la guarda en el
  teléfono (SharedPreferences, `ligasur.papeletasNuevas`) a cada cambio y
  la recupera al abrir la app. A diferencia de los borradores de la etapa
  4, no se borra al cerrar sesión ni al cambiar de perfil; sí al enviarla
  o al reiniciar la demostración (conectado en la etapa 6.2).
- Aviso conocido: un gol en contra hace que `scoresheetGoalWarnings` avise
  que los goles de los jugadores no suman el marcador (no bloquea).
- Pruebas: `test/papeleta_nueva_test.dart`.

## Nueva papeleta: Partidos de la fecha (etapa 6.2)

- Sobre la lista "Papeletas de la fecha" de la etapa 4 (mismo título,
  cabecera, avance y chips), según la pantalla "Partidos de la fecha" de la
  maqueta. Para quien puede llenar (turno en turno):
  - Bajo los chips, el aviso **"Lista para usar sin señal"** ("Los partidos
    y planteles de la fecha ya están en este teléfono."): con los datos de
    muestra todo está en el teléfono desde el inicio. TODO(asociación): con
    la API real, "Preparar la fecha" la descarga antes y el aviso muestra la
    hora de la descarga.
  - Cada partido **pendiente** muestra bajo los clubes en qué paso va, en
    palabras (`TurnoPage.stepLabel`): "Sin empezar", "Paso 1 de 4: faltan
    titulares", "Paso 2 de 4: faltan 4 firmas" (o "falta 1 firma", "firmas
    listas"), "Paso 3 de 4: partido en juego", "Paso 4 de 4: falta enviar" y
    "Devuelta para corregir". Lleva un botón amarillo a lo ancho (56 de
    alto): "Empezar papeleta" o, si ya hay una papeleta nueva empezada,
    "Continuar"; esa tarjeta lleva además el borde amarillo. El lector de
    pantalla anuncia también el paso.
  - Las enviadas y suspendidas, el administrador y el turno fuera de turno
    se ven como en la etapa 4. La etiqueta "Pendiente" se mantiene.
- Mientras no estén los pasos 6.3 a 6.5, "Empezar papeleta" y "Continuar"
  abren la Papeleta digital de la etapa 4 (que no crea papeletas nuevas):
  por eso con el uso normal todos los pendientes dicen "Sin empezar".
- `MatchSheetStore` ahora avisa al cambiar (`ChangeNotifier`) y la app lo
  entrega con `MatchSheetScope` (en `main.dart`; lo carga al abrir). Sin
  almacén (pantallas armadas solas en pruebas) se trata como sin papeletas.
- "Reiniciar demostración" también borra las papeletas nuevas a medio
  llenar.
- Tokens nuevos: `AppText.turnoStep`, `AppText.turnoReadyTitle`,
  `AppText.turnoReadyBody` y `AppSizes.turnoActiveBorder`.
- Pruebas: `test/turno_pasos_test.dart`.

## Nueva papeleta: Titulares y suplentes (etapa 6.3)

- Paso 1 de 4 de la maqueta (`TitularesPage`, `turno/titulares_page.dart`).
  Desde la etapa 6.3, el botón **"Empezar papeleta" / "Continuar"** de un
  pendiente abre esta pantalla (`openLineup`) mientras la papeleta nueva
  está sin empezar o en borrador. **Tocar la tarjeta** sigue abriendo la
  Papeleta digital de la etapa 4, para poder cargar el resultado hasta que
  lleguen los pasos Partido y Cierre (6.5 y 6.6).
- Pantalla completa, sin barra inferior: cabecera negra con "Partidos"
  (volver), "PASO 1 DE 4 · LOCAL – VISITA", el título y la barra de 4
  pasos; la indicación "Con los carnets en la mano, …"; pestañas por equipo
  (cada una muestra solo el plantel de ese club, así no se marca en el otro
  equipo); contadores "Titulares N de 11" (verde con 11) y "Suplentes N";
  buscador por nombre o número; una fila por jugador con su número,
  nombre y los botones grandes "Titular" y "Suplente" (48 de alto).
  Abajo, "Siguiente: Firmas" (amarillo, 60 de alto).
- Tocar el botón marcado deja al jugador sin marcar ("marcó a quien no
  vino"); tocar el otro lo cambia de rol. Cada toque se guarda al instante
  en el teléfono. Las reglas son las de `MatchSheet.setRole` y los avisos
  salen en frase completa (SnackBar): "Ya hay 11 titulares. Pasa uno a
  suplente primero." y "Ese jugador ya firmó: anula su firma primero."
- Con menos de 11 titulares, bajo los contadores: "Faltan 3 titulares en
  A. Prat. Puedes seguir igual." (con menos de 7: "… el partido no se puede
  jugar."). Deja seguir. TODO(asociación): mínimo del reglamento y
  "Partido no jugado" (no está en la maqueta; queda para la etapa 7).
- Suspendidos (`LeagueData.suspendedForMatch`): fila con borde rojo y
  "Suspendido en esta fecha". Se pueden marcar igual. TODO(asociación): si
  se bloquea o se pide un motivo.
- "Siguiente: Firmas" abre Firmas (etapa 6.4).
- En pantallas angostas (o con letra grande) los botones Titular/Suplente
  bajan a una segunda línea bajo el nombre.
- Tokens nuevos: colores `ok`/`okSoft` (verde de "listo"), `AppText.
  titulares*` y `AppSizes.lineup*`.
- Pruebas: `test/titulares_test.dart`.

## Nueva papeleta: Firmas (etapa 6.4)

- Paso 2 de 4 de la maqueta (`FirmasPage`, `turno/firmas_page.dart`). Se
  abre con "Siguiente: Firmas" y, desde Partidos de la fecha, "Continuar"
  lo abre directo (sobre Titulares, así "‹ Titulares" vuelve) si ya hay
  firmas o ambos equipos tienen sus 11 titulares.
- Pestañas por equipo con la cuenta ("A. Prat · 13 de 15", el texto se
  achica si no cabe), avance "18 de 22 jugadores firmaron" con barra
  verde. Arriba los que faltan (borde amarillo, "Titular · falta firmar" y
  el botón "Firmar"); abajo los que firmaron, del último al primero, con
  su número de camiseta, "Firmó 15:38" ("Firmó atrasado …" si firmó con el
  partido en juego) y la miniatura de la firma.
- Tocar a quien firmó muestra su firma en grande con "Anular firma" y
  "Cerrar". Anular no pide confirmación (no es irreversible: vuelve a
  firmar) y queda en el historial.
- Abajo, el aviso "Faltan 4 firmas. Puedes seguir y hacer firmar a los
  atrasados hasta el entretiempo." y "Siguiente: Partido", que por ahora
  vuelve a Partidos de la fecha. Desde la etapa 6.5 abre Partido.
  TODO(asociación): hasta cuándo firma un atrasado y qué firmas son
  obligatorias.
- Pantalla para firmar (`FirmarPage`, maqueta "Firmar"): fondo negro,
  pide al teléfono ponerse de lado y lo devuelve al salir. Izquierda:
  "Cancelar", "CLUB · TITULAR", el nombre, "Número de camiseta" (trae el
  de su inscripción o el que tenía; se cambia) y la indicación. Derecha:
  recuadro blanco con la línea punteada y "Firme aquí", "Borrar" y "Listo,
  firmé". Si la pantalla queda vertical, el recuadro va debajo.
- La firma se guarda como trazo (`Signature`, grilla de 0 a 1000) y se
  dibuja con `SignaturePainter` (`turno/signature_view.dart`). El recuadro
  gana el gesto al primer toque, así la pantalla no se mueve al firmar.
- Reglas de `MatchSheet.sign`: sin número ("Escribe el número de
  camiseta."), número repetido en el equipo ("El 10 ya lo tiene otro
  jugador de este equipo.") o sin trazo suficiente ("Falta la firma.") no
  deja firmar. Cancelar no guarda nada.
- Piezas comunes de los pasos en `turno/turno_steps.dart` (`StepHeader`,
  `StepFooter`); rutas en `turno_route.dart` (`openSignatures`,
  `openSign`, `closeSheetSteps`).
- Tokens nuevos: colores `signPaper`, `signInk`, `signThumbInk`;
  `AppText.firmas*`, `AppText.firmar*`, `AppText.stepFooterNotice`;
  `AppSizes` de firmas. `SegmentedChoice` suma `scaleDown`.
- Pruebas: `test/firmas_test.dart` (también de lado, 844×390).

## Nueva papeleta: Partido (etapa 6.5)

- Paso 3 de 4 de la maqueta (`PartidoPage`, `turno/partido_page.dart`).
  "Siguiente: Partido" en Firmas empieza el partido (la papeleta pasa a
  "en juego") y abre esta pantalla. Con el partido en juego, "Continuar"
  en Partidos de la fecha la abre directo, sobre Titulares y Firmas, así
  "‹ Firmas" sigue sirviendo para hacer firmar a un atrasado.
- Cabecera con el marcador grande ("U.L. Carrera 1 – 0 Chiguayante Sur").
  Los nombres cortan entre palabras; si una palabra no cabe, la letra se
  achica.
- Pestañas por equipo y los números de camiseta de los que están en
  cancha, 4 por fila, con la marca amarilla y "+1" por gol. Tocar un
  número lo elige ("N° 9 · Rodrigo Ortiz R.") y muestra Gol, Amarilla,
  Roja, Cambio y Gol en contra. Sin número elegido, el botón "Gol de
  U.L. Carrera sin saber quién".
- Cambio: elige quién entra entre los suplentes que no han jugado; si no
  hay, lo dice. Segunda amarilla y roja sacan al jugador de la cancha.
- Tras anotar, un aviso grande ("Gol del N° 9 anotado") con **Deshacer**,
  que quita ese hecho. No hay confirmaciones: todo se corrige después.
- "Registro del partido (N)" abre `RegistroPage`: la lista de hechos, del
  último al primero. Tocar uno deja **Cambiar jugador** (no en cambios)
  o **Quitar** (sin confirmación, según CLAUDE.md; el plan proponía una
  breve). Los hechos que quedaron imposibles tras una corrección se marcan
  "Revisar: no estaba en cancha" y el botón lo cuenta ("· 1 por revisar").
- "Terminó el partido: cerrar" cierra el partido y abre Cierre (etapa 6.6).
- Sin minuto en los hechos: TODO(decisión). Reingreso de un jugador que
  salió: TODO(asociación).
- Rutas en `turno_route.dart` (`openMatch`, `openFactLog`). `StepHeader`
  acepta `titleWidget`.
- Tokens nuevos: `AppText.partido*`; `AppSizes` `numberButton*`,
  `bookingMark*`, `actionButton`, `undoButton`, `toastIcon`.
- Pruebas: `test/partido_nuevo_test.dart`.

## Nueva papeleta: Cierre y envío (etapa 6.6)

- Paso 4 de 4 de la maqueta (`CierrePage`, `turno/cierre_page.dart`).
  "Terminó el partido: cerrar" cierra el partido (`MatchSheet.close`) y lo
  abre; con la papeleta cerrada, "Continuar" lo abre directo (sobre los
  otros pasos). "‹ Partido" vuelve al partido para corregir
  (`MatchSheet.reopen`); al volver a cerrar, el resumen se actualiza.
- "RESULTADO FINAL" con el marcador y el resumen ("Goles: N° 9 Rodrigo
  Ortiz R. (2) · N° 10 …", "Tarjetas: 1 amarilla, sin rojas", "Firmaron:
  22 de 24 jugadores"). Los goles en contra no cuentan como del jugador;
  los sin jugador salen como "Sin saber quién (1)".
- "Informe del partido": se guarda a cada letra (`withReport`).
- "Firmas de cierre": turno ("Turno · nombre de la cuenta") y árbitro,
  con la misma pantalla de firmar de lado (`FirmarPage.closing`, sin
  número de camiseta). Tocar una firma deja anularla. Se guardan en
  `MatchSheet.closingSignatures` (`signClosing`, `clearClosing`).
  TODO(asociación): qué firmas son obligatorias y si firman los
  delegados (la maqueta muestra turno y árbitro).
- Sobre "Enviar papeleta", el aviso de lo que falta ("Faltan 2 firmas de
  jugadores y la firma del árbitro. Puedes enviar igual."); no bloquea.
- "Enviar papeleta" pide confirmar en el mismo pie (maqueta): "¿Enviar la
  papeleta a la asociación? Después ya no se puede cambiar.", con
  "Revisar" y "Sí, enviar". Es la única confirmación de la papeleta (la
  acción irreversible, CLAUDE.md).
- Al enviar: se revisa con `checkScoresheet`, queda en el teléfono como
  enviada y en solo lectura (`markSent`) y se manda con el envío de la
  etapa 4 (`submitScoresheet` con `toScoresheet`): llega al Panel de la
  liga "por validar" como hoy. El pie muestra "Enviando…", "Papeleta
  enviada" o, si el envío no salió, "Papeleta guardada. Sin señal: se
  enviará sola cuando vuelva." y "Volver" (a Partidos de la fecha).
- Cola sin señal (simulada): Partidos de la fecha manda solas las
  papeletas enviadas en el teléfono cuyo partido sigue pendiente
  (`sendQueuedSheets`); mientras tanto la tarjeta dice "Se enviará cuando
  haya señal".
- "Ver como papel" (`PapelPage`): la papeleta como hoja, con un formato
  provisional propio (jugadores con número, T/S, goles, tarjetas y firma;
  informe; firmas de cierre). TODO(asociación): formato oficial y PDF en
  la etapa 7.
- `TeamName` (en `turno_steps.dart`): nombre de equipo junto al
  marcador, que corta entre palabras (Partido y Cierre).
- Tokens nuevos: `AppText.cierre*`, `AppText.papel*`; `AppSizes`
  `sendButton`, `confirmButton`, `reportField`.
- Tocar la tarjeta de un pendiente sigue abriendo la Papeleta digital de
  la etapa 4: por ahora conviven. TODO(decisión): si la nueva la
  reemplaza.
- Pruebas: `test/cierre_test.dart`.

## Agentes del proyecto

`CLAUDE.md` tiene las reglas y `.claude/agents/` cuatro agentes por rol:
constructor-pantallas, revisor-fidelidad (solo lectura), datos-dummy y
revisor-calidad (lee y corre análisis y pruebas, sin editar). Se cargan al
abrir una sesión de Claude Code dentro de este repositorio. Probados con
Inicio (2026-11-26): los hallazgos se corrigieron (franjas a 135° como el
mockup, paleta oscura con más separación entre cabecera y tarjetas, estilos
y radios desde el tema) y los agentes se ajustaron.

Etapa 3 (2026-11-27): cada pantalla pasó por constructor-pantallas (y
datos-dummy cuando faltaban datos), revisor-fidelidad y revisor-calidad;
se corrigieron los hallazgos de gravedad alta y media, y casi todos los de
gravedad baja, antes de un commit por pantalla. Quedan anotados sin
corregir: en modo oscuro la cabecera negra se distingue poco del fondo
(solo la marcan sus franjas; corregido en la etapa 4, ver "Tema oscuro,
cabecera negra"), "Ver tabla completa" abre la serie elegida
por última vez en la Tabla y no la de Inicio, y "Ver la app como" no tiene
forma de volver a "Jugador" sin cerrar sesión.

Para abrir enlaces se agregó `url_launcher` (autorizado por Diego). En
Windows, compilar con plugins pide activar el Modo de desarrollador
(enlaces simbólicos). Los registrantes de plugins de Windows, Linux y macOS
ya incluyen `url_launcher` (commit aparte al empezar la etapa 4).

Etapa 4 (2026-11-27): mismo flujo. Antes de construir, Diego aprobó:
chips de serie en "Papeletas de la fecha" con "N de M" sin suspendidos;
goles por jugador que no suman el marcador solo se avisan (no bloquean);
solo edita el club en turno de la fecha en carga ("Ver la app como →
Turno" actúa como ese club; administrador y turno fuera de turno, solo
lectura); plantel completo con todos presentes al abrir; árbitro asignado
por el generador; borrador solo en memoria. Un commit para la capa de datos
y uno por pantalla. Hallazgos medios corregidos: una carrera entre dos
envíos simultáneos, un tamaño de letra escrito a mano y pruebas que
faltaban. Quedan anotados sin corregir: con una API real la barra de
avance podría adelantarse a la lista tras un envío, falta una prueba de
recarga lenta en la lista, y las papeletas enviadas quedan en el teléfono
aunque se cierre sesión (la demostración del envío no se podía repetir en
el mismo navegador; ahora se repite con Más → "Reiniciar demostración").
Cambio visible en otra pantalla: en "Ver la app como" la opción no elegida
pasó al gris #3B3A37 del mockup de Más.

Etapa 5 (2026-11-28): primero, las decisiones de Diego sobre la etapa 4
(commit aparte): "Reiniciar demostración" en Más; marca "Suspendido" en la
papeleta (`suspendedForMatch`); un árbitro por cruce y fecha sin choques
de hora en toda la temporada (solo cambiaron árbitros; la tabla sigue
cuadrando con los puntos reales); línea inferior de la cabecera en modo
oscuro (contraste 3,4:1, con prueba). Después, la validación simulada y
el Panel de la liga (un commit). Sin hallazgos altos ni medios en las
revisiones del panel; se corrigieron: insignia "Suspendido" 2 px más
grande en claro, reinicio que avisaba éxito sin borrar el teléfono, cifra
"Por validar" que no calzaba con la lista, etiqueta del lector durante
"Validando…" y error que podía quedar junto a "Validada". Para que se vea
la validación, Tabla y el detalle del equipo ahora vuelven a pedir la
tabla cuando cambian los datos. Quedan anotados sin corregir (bajos):
- Panel: el separador bajo la última fila del mockup no se dibuja; en
  oscuro, el botón deshabilitado ("Validando…", "Procesando pago…") se
  distingue poco de la tarjeta (estilo compartido del tema); si se sale
  del panel durante una validación que falla, al volver no hay aviso.
- Datos: una validación o papeleta guardada que ya no calza se descarta
  en memoria pero sigue en el teléfono hasta el próximo guardado.
- Reinicio: si se baja la lista de Más mientras reinicia, el botón puede
  volver a activarse (no daña datos); faltan pruebas del borrador abierto
  en otra pestaña al reiniciar y de una falla al borrar el teléfono.
- Insignia "Suspendido": ícono de 13 px (SVG de 12 en el mockup).
- "Cerrar sesión" usa 16/800 (el mockup de Más dice 15/800).
- De la etapa 3: "Ver tabla completa" abre la última serie elegida en la
  Tabla; "Ver la app como" no vuelve a "Jugador" sin cerrar sesión.

## Preguntas abiertas con la asociación (TODO en el código)

- Significado de los 0 en Honor (hoy: esos 7 clubes no tienen equipo en
  Honor).
- Criterio de desempate (hoy: comparten posición y se ordenan por nombre).
- Fixture real, puntos de las otras series y escudos oficiales.
- Acceso del turno: hoy es el club que descansa; quién más puede cargar.
- Fechas de suspensión por roja y por acumulación de amarillas (hoy: una
  fecha por roja, en el partido siguiente del equipo en la serie).
- Si un resultado "por validar" se muestra al público en el detalle del
  partido (hoy sí, con la etiqueta "POR VALIDAR").
- Envío y validación reales de las papeletas con la API oficial (hoy
  simulados y guardados en el teléfono).
- Medio de pago real de la suscripción (hoy pago simulado, sin proveedor).
- Documentos oficiales del reglamento (hoy URL de ejemplo).
- Inscripciones de los clubes: estado real (hoy dato de ejemplo).
- Nueva papeleta (etapa 6): mínimo de jugadores para jugar (hoy 7),
  reingreso (hoy no), hasta cuándo firma un atrasado, si un suspendido se
  bloquea, qué firmas son obligatorias para enviar y cómo se devuelve una
  papeleta para corregir.

## Decisiones pendientes del equipo (TODO, con opción por defecto)

- Redes sociales en el detalle del equipo: si los clubes tendrán redes
  (hoy opcionales por club, URL de ejemplo).
- Diferencia del perfil de jugador con y sin suscripción.
- Panel de la liga: las 6 tarjetas de Gestión muestran "Próximamente"
  (no hay pantallas en el mockup); qué hacen las inscripciones pendientes
  y las fechas sin turno más allá de informar; serie al inicio de la línea
  de cada papeleta; textos de "Validando…", errores y avisos vacíos.
- Papeleta: textos de la confirmación de envío y del estado "Enviando…";
  demora simulada de envío y validación (800 ms; el mockup cambia al
  instante).
- "Reiniciar demostración": textos del botón, la confirmación y los
  avisos.
- Casos que el mockup no dibuja (textos mínimos por pantalla): ver las
  listas siguientes.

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
- Aviso si una red no se puede abrir: "No pudimos abrir el enlace.".
- "1 jugador" en singular.

Perfil de jugador (diferencia con y sin suscripción y casos que el mockup
no dibuja, con opción por defecto):

- Qué ve cada uno: suscriptor, el mockup completo; jugador o turno sin
  suscripción, cabecera y cifras con asistencia y beneficios atenuados y
  "Hazte suscriptor por $1.000"; perfil ajeno, cabecera, suspensión y
  cifras.
- Lo bloqueado: misma atenuación que la fila de la tabla sin resultados
  (0,55), cuadros grises sin fechas, candado en vez del conteo y "Beneficios
  de la suscripción" en vez de "de tu suscripción". El lector de pantalla
  anuncia "Disponible con la suscripción".
- Tarjetas sin suscripción: visibles (el mockup Suscripción menciona
  "Historial de asistencia y tarjetas").
- "Ver la app como" Suscriptor: perfil completo aunque la cuenta no esté
  suscrita (demostración).
- Asistencia: las últimas 10 fechas jugadas por el equipo; "1 de 1 fecha"
  en singular; sin fechas jugadas, "Aún no hay fechas jugadas." sin
  cuadros ni leyenda.
- Jugador que no existe: "No encontramos a este jugador." con el aviso
  vacío.
- Subtítulo de "Mi perfil de jugador" en Más sin suscripción: "Tus
  partidos, goles y tarjetas".
- Beneficios: catálogo DUMMY por confirmar (los del perfil y los de
  Suscripción salen de la misma lista).

Noticias y anuncios (casos que el mockup no dibuja, con opción por
defecto):

- Detalle de una noticia: el mockup no lo dibuja (la tarjeta enlaza a
  "#"), así que tocar una tarjeta no hace nada.
- Desde Inicio se abre en Más (como el mockup) y "Volver" lleva al menú de
  Más, no a Inicio.
- Aviso vacío: "Aún no hay noticias ni anuncios" (Todo), "Aún no hay
  noticias", "Aún no hay anuncios" y "Aún no hay eventos", con el diseño
  del aviso vacío y el pie del mockup debajo.
- Error de carga: "No pudimos cargar las noticias." con "Reintentar".
- Etiqueta "NOTICIA" para el tipo noticia (el mockup solo muestra EVENTO
  y ANUNCIO).
- Tono amarillo (no está en el mockup): la etiqueta va invertida, negra
  con texto amarillo, para que se vea sobre el afiche.

Reglamento (casos que el mockup no dibuja, con opción por defecto):

- Búsqueda solo por el título. Para buscar por tema ("tarjeta roja" →
  "Campeonato") harían falta palabras clave por documento en los datos.
- Documento sin archivo: la fila se ve igual (con la flecha) y al tocarla
  avisa "Este documento aún no está disponible."; el lector de pantalla
  anuncia "Aún no disponible" en vez de "Descargar".
- Archivo que no se puede abrir: "No pudimos abrir el enlace." (como las
  redes del club).
- Búsqueda sin resultados: "Sin resultados" y "Ningún documento coincide
  con "…".", con el diseño del aviso vacío, bajo la tarjeta negra.
- Sin documentos: "Aún no hay documentos" y "Aquí aparecerán los
  reglamentos de la liga.", bajo la tarjeta negra.

Suscripción (pago simulado y casos que el mockup no dibuja, con opción por
defecto):

- Aviso de la simulación: "Pago simulado: no se cobra nada.", bajo la caja
  del medio de pago, con un ícono de información, solo mientras se puede
  pagar.
- Sin confirmación previa (el pago simulado no es irreversible).
- "Procesando": el botón deshabilitado con un indicador y "Procesando
  pago…", durante 1,2 s.
- Pago que no se completa: "No pudimos completar el pago. Intenta de
  nuevo.".
- Salir durante el "procesando": el pago termina y la sesión queda
  suscrita; una pantalla abierta de nuevo muestra "Procesando pago…" sin
  volver a cobrar.
- Cerrar sesión (o entrar de nuevo) durante el "procesando": el pago no
  marca la sesión nueva.
- La suscripción simulada vive en la sesión del teléfono y se pierde al
  cerrar sesión; si no se puede guardar, queda en memoria.
- Cuenta ya suscrita: el estado final del mockup ("Suscripción activa"),
  con la caja del medio de pago y sin el aviso de la simulación.
- Visitante: "Inicia sesión para suscribirte", que lleva al ingreso.
- Cuenta sin jugador: "La suscripción es para cuentas de jugador.", sin
  medio de pago, aviso ni botón.

Papeleta digital (casos que el mockup no dibuja, con texto mínimo):

- Confirmación: "¿Enviar papeleta?", el marcador ("A 2 – 1 B"), los
  avisos de goles y "Una vez enviada no se puede modificar. Queda
  pendiente de validación de la directiva.", con "Cancelar" y "Enviar".
- Envío en curso: "Enviando…" con un indicador (0,8 s simulados).
- Envío que falla sin mensaje del repositorio: "No pudimos enviar la
  papeleta. Inténtalo de nuevo.".
- Papeleta validada: "Papeleta validada / La directiva ya la validó".
- Papeleta enviada sin informe: "Sin informe".
- Club sin jugadores en la serie: "Sin jugadores inscritos".
- Fecha sin turno asignado: "Por asignar" en TURNO.
- Avisos en lugar del formulario: "El partido está suspendido: no lleva
  papeleta.", "Este partido aún no se juega.", "La papeleta de este
  partido aún no se envía." (pendiente para quien no la llena) y "No
  encontramos este partido.".
- Lector de pantalla en solo lectura: "7, Juan Pérez A., presente, 1 gol,
  tarjeta amarilla".
- Un jugador suspendido aparece presente como los demás y su fila lleva la
  insignia "Suspendido" del detalle del equipo (el mockup no marca
  suspendidos; la asociación lo revisa al validar).

Más (casos que el mockup no dibuja, con texto mínimo):

- "Reiniciar demostración": "Reiniciando…" mientras reinicia, "Demostración
  reiniciada" al terminar y "No pudimos reiniciar la demostración.
  Inténtalo de nuevo." si falla; la confirmación, con los textos que
  propuso Diego (ver "Navegación y perfiles").

Panel de la liga (casos que el mockup no dibuja, con texto mínimo):

- Serie al comienzo de la línea de apoyo de cada papeleta ("Primera ·
  Enviada por el turno · Dom 8 nov · 16:30").
- Validación en curso: "Validando…" con un indicador (0,8 s simulados).
- Validación que falla sin mensaje del repositorio: "No pudimos validar la
  papeleta. Inténtalo de nuevo.".
- Sin papeletas enviadas en la fecha: "Sin papeletas" / "No hay papeletas
  enviadas en la fecha n.".
- Inscripciones pendientes: "Inscripción inicial $50.000 pendiente".
- Fechas sin turno: "Fecha n" y "Sáb 16 ene · Dom 17 ene".
- Tarjetas de Gestión sin pantalla: aviso "Próximamente".
- Llegar sin ser administrador: "Esta pantalla es solo para la
  administración de la liga.", sin cifras ni acciones.
