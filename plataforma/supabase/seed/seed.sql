-- =============================================================================
-- seed.sql — Contenido inicial de CiberFamilias (basado en docs/03-modulos.md)
-- Cursos: ruta-estudiantes (E0–E8) y ruta-padres (P0–P9).
-- La Ruta Estudiantes usa el material del Semillero Spyware en Google Classroom
-- (presentaciones, formularios y actividades de Educaplay): ver docs/contenido-classroom/.
-- No crea usuarios (lo hace infra con supabase/scripts/seed-users.sh vía GoTrue).
-- Se ejecuta sobre una BD recién migrada, en una sola transacción.
-- =============================================================================

begin;

-- -----------------------------------------------------------------------------
-- Ayudante temporal: crea una actividad con sus preguntas y opciones.
-- p_preguntas = [{"enunciado","explicacion","concepto","opciones":["A","B",...],"correcta":<1-based>}]
--   o, para verdadero/falso, [{"enunciado","explicacion","concepto","respuesta":true|false}]
-- -----------------------------------------------------------------------------
create function pg_temp.sembrar_actividad(
  p_curso          text,
  p_leccion        text,
  p_tipo           public.tipo_actividad,
  p_titulo         text,
  p_instrucciones  text,
  p_configuracion  jsonb,
  p_preguntas      jsonb,
  p_aprobacion     int default 60
) returns void
language plpgsql
as $$
declare
  v_leccion_id    uuid;
  v_actividad_id  uuid;
  v_pregunta_id   uuid;
  v_pregunta      jsonb;
  v_pos_pregunta  int := 0;
  v_opcion        text;
  v_pos_opcion    int;
begin
  select l.id into strict v_leccion_id
  from public.lecciones l
  join public.modulos m on m.id = l.modulo_id
  join public.cursos c on c.id = m.curso_id
  where c.slug = p_curso and l.slug = p_leccion;

  insert into public.actividades (leccion_id, tipo, titulo, instrucciones, configuracion, puntaje_aprobacion, posicion)
  values (v_leccion_id, p_tipo, p_titulo, p_instrucciones, coalesce(p_configuracion, '{}'::jsonb), p_aprobacion, 1)
  returning id into v_actividad_id;

  for v_pregunta in select value from jsonb_array_elements(coalesce(p_preguntas, '[]'::jsonb)) loop
    v_pos_pregunta := v_pos_pregunta + 1;
    insert into public.preguntas (actividad_id, posicion, enunciado, explicacion, concepto)
    values (v_actividad_id, v_pos_pregunta, v_pregunta ->> 'enunciado', v_pregunta ->> 'explicacion', v_pregunta ->> 'concepto')
    returning id into v_pregunta_id;

    if p_tipo = 'verdadero_falso' then
      insert into public.opciones_pregunta (pregunta_id, posicion, texto, es_correcta) values
        (v_pregunta_id, 1, 'Verdadero', (v_pregunta ->> 'respuesta')::boolean),
        (v_pregunta_id, 2, 'Falso', not (v_pregunta ->> 'respuesta')::boolean);
    else
      v_pos_opcion := 0;
      for v_opcion in select value from jsonb_array_elements_text(v_pregunta -> 'opciones') loop
        v_pos_opcion := v_pos_opcion + 1;
        insert into public.opciones_pregunta (pregunta_id, posicion, texto, es_correcta)
        values (v_pregunta_id, v_pos_opcion, v_opcion, v_pos_opcion = (v_pregunta ->> 'correcta')::int);
      end loop;
    end if;
  end loop;
end;
$$;

-- -----------------------------------------------------------------------------
-- Cursos
-- -----------------------------------------------------------------------------
insert into public.cursos (slug, titulo, resumen, descripcion, audiencia, posicion, publicado) values
(
  'ruta-estudiantes',
  'Ruta Estudiantes',
  'Ciberseguridad práctica para estudiantes de grado 10.° y 11.°: huella digital, contraseñas, phishing, malware, biometría, nube y firewall.',
  'Nueve módulos cortos para aprender a cuidar tu identidad y tus datos en internet. Cada módulo combina una micro-lección con un juego evaluable: trivias, verdadero o falso y sopas de letras. Al final podrás reconocer engaños, crear claves fuertes y configurar tus cuentas con criterio.',
  'estudiantes',
  1,
  true
),
(
  'ruta-padres',
  'Ruta Padres y Cuidadores',
  'Herramientas para acompañar a tus hijos en internet: navegador, noticias falsas, identidad digital, delitos informáticos, redes sociales y control parental.',
  'Diez módulos pensados para madres, padres y cuidadores que quieren entender el mundo digital de sus hijos. Sin tecnicismos: explicamos cómo funcionan las amenazas más comunes, cómo configurar el control parental y a dónde acudir si algo sale mal.',
  'acudientes',
  2,
  true
);

-- -----------------------------------------------------------------------------
-- Módulos
-- -----------------------------------------------------------------------------
insert into public.modulos (curso_id, posicion, titulo, resumen)
select c.id, v.posicion, v.titulo, v.resumen
from public.cursos c
cross join (values
  (1, 'Introducción', 'Qué es la protección digital, qué vas a aprender en la ruta y cómo funcionan los juegos.'),
  (2, 'Huella digital', 'Todo lo que haces en internet deja rastro: conoce tu huella y tu identidad digital y cuídalas.'),
  (3, 'Protección digital', 'Seguridad informática de red, software y hardware, y los ciberataques más comunes y sus motivos.'),
  (4, 'Control y seguridad de redes sociales', 'Cuida tus redes sociales y reconoce delitos informáticos: sexting, grooming, phishing y ciberacoso.'),
  (5, 'Malware', 'Los 8 tipos de malware, las señales de infección y los hábitos para proteger tus dispositivos.'),
  (6, 'Seguridad biométrica', 'Rostro, huella, ojos y voz como llave: cómo funcionan, sus riesgos y cómo usarlos con cuidado.'),
  (7, 'Seguridad en la nube', 'Qué protege la seguridad en la nube, sus riesgos, los tipos de nube y los servicios SaaS, PaaS e IaaS.'),
  (8, 'Firewall', 'El portero de la red: qué es un firewall, cómo decide qué pasa y qué tipos existen.'),
  (9, 'Cierre y formulario', 'Repaso final de la ruta y tu opinión para mejorarla.')
) as v(posicion, titulo, resumen)
where c.slug = 'ruta-estudiantes';

insert into public.modulos (curso_id, posicion, titulo, resumen)
select c.id, v.posicion, v.titulo, v.resumen
from public.cursos c
cross join (values
  (1,  'Introducción del curso', 'Cómo está organizada la ruta y por qué importa acompañar a los hijos en internet.'),
  (2,  '¿Qué es un navegador y su uso?', 'Las partes del navegador y los hábitos para navegar con seguridad.'),
  (3,  'Noticias falsas (Fake News)', 'Cómo reconocer y frenar la desinformación.'),
  (4,  '¿Qué es una identidad digital?', 'La imagen que construimos en internet y cómo protegerla en familia.'),
  (5,  'Cómo identificar delitos informáticos', 'Fraudes, suplantación y acoso en línea: cómo reconocerlos y denunciarlos.'),
  (6,  'Control y seguridad en redes sociales', 'Configuraciones de privacidad y acuerdos familiares para usar redes.'),
  (7,  'Control parental', 'Qué es, qué permite y cómo configurarlo paso a paso.'),
  (8,  'Aplicaciones de seguridad', 'Antivirus, gestores de contraseñas, autenticadores y copias de seguridad.'),
  (9,  'Ataques cibernéticos', 'Phishing, ransomware y otros ataques frecuentes en los hogares.'),
  (10, 'Dudas e inquietudes', 'Resolvemos preguntas frecuentes y recogemos tu opinión.')
) as v(posicion, titulo, resumen)
where c.slug = 'ruta-padres';

-- -----------------------------------------------------------------------------
-- Lecciones — Ruta Estudiantes
-- -----------------------------------------------------------------------------
insert into public.lecciones (modulo_id, posicion, slug, titulo, minutos_estimados, contenido_md)
select m.id, v.pos_leccion, v.slug, v.titulo, v.minutos, v.contenido_md
from (values
(1, 1, 'bienvenida', 'Bienvenida a la Ruta Estudiantes', 6, $md$
## ¿Por qué aprender ciberseguridad?

Pasas buena parte del día conectado: clases, redes sociales, juegos y mensajería. Cada una de esas actividades maneja **datos personales** que alguien podría querer robar o usar en tu contra.

## ¿Qué es la protección digital?

La **protección digital** es la práctica de proteger tu información en tus dispositivos y en tus cuentas. Eso incluye:

- tu **información personal** (nombre, dirección, colegio, número de celular);
- tus **cuentas** de redes sociales, correo y juegos;
- tus **archivos y fotos**;
- e incluso **el dinero** de tu familia, si alguien logra entrar a una cuenta bancaria o de compras.

## Lo que vas a aprender

La ruta tiene **9 módulos** preparados por el Semillero Spyware:

1. Introducción
2. Huella digital e identidad digital
3. Protección digital y ataques cibernéticos
4. Control y seguridad de redes sociales y delitos informáticos
5. Malware
6. Seguridad biométrica
7. Seguridad en la nube
8. Firewall
9. Cierre y tu opinión sobre la ruta

## Cómo funciona

Cada módulo incluye una o dos lecciones cortas y un juego evaluable por lección: trivia, verdadero o falso o sopa de letras. Al responder recibes **retroalimentación inmediata** que explica cada respuesta.

## Cómo se aprueba

Cada juego se aprueba con **60 % o más**. Puedes repetirlo las veces que quieras: se guarda tu mejor puntaje. Al terminar, califica el juego de 1 a 5 estrellas para ayudarnos a mejorarlo.

## Un acuerdo antes de empezar

Lo que aprendas aquí sirve para ti y para tu familia. Comparte en casa lo que descubras: muchas estafas llegan primero a los adultos.
$md$),
(2, 1, 'que-es-la-huella-digital', '¿Qué es la huella digital?', 9, $md$
## Todo lo que haces en internet deja rastro

La **huella digital** es el rastro que dejas al navegar en internet. Cada vez que haces clic, das un «me gusta», compartes o comentas fotos y videos en redes sociales, envías un correo o usas una aplicación desde el celular, el computador o cualquier dispositivo conectado, dejas **información personal**.

Piensa en las huellas que dejas al caminar sobre arena mojada: tú sigues tu camino, pero el rastro se queda ahí para quien quiera verlo.

## ¿Por qué es importante?

- **Es permanente.** Una vez que tus datos son públicos, tienes poco control sobre cómo los usarán los demás. Borrar una publicación no garantiza que nadie le haya tomado una captura.
- **Se puede malinterpretar.** Las palabras y fotos que publicas pueden sacarse de contexto o modificarse, y terminar ofendiendo a alguien sin que esa fuera tu intención.
- **Te revisan.** Las empresas pueden mirar la huella digital de quienes aspiran a un empleo, sobre todo sus redes sociales. Los colegios y universidades también pueden revisar la de sus estudiantes.
- **Los ciberdelincuentes la aprovechan.** Con tus datos pueden preparar un **phishing** para entrar a tus cuentas o crear identidades falsas a tu nombre.
- **Construye tu reputación digital**, que hoy es casi tan importante como tu reputación fuera de internet.

## Dos tipos de huella: activa y pasiva

- **Huella activa:** la información que compartes **a propósito**. Todo lo que publicas después de iniciar sesión con tu usuario o perfil hace parte de ella. También llenar un formulario en línea (por ejemplo, suscribirte a un boletín) o aceptar las cookies en tu navegador.
- **Huella pasiva:** la información que se recoge **sin que te des cuenta**. Por ejemplo, los sitios web registran cuántas veces los visitas, desde dónde llegas y cuál es tu **dirección IP**. Es un proceso oculto: mucha gente ni sabe que está pasando.

Ojo: aceptar las cookies es una decisión tuya, pero lo que esas cookies registran después mientras navegas se va acumulando en segundo plano.

## Ejemplos del día a día

Tu huella crece cuando:

- Compras en tiendas en línea o descargas aplicaciones de compras.
- Te registras para recibir cupones o creas una cuenta.
- Visitas sitios web.
- Usas la banca en línea o abres una tarjeta de crédito.
- Usas redes sociales en el computador o el celular.
- Permites cookies.
- Registras tu correo en un gimnasio.
- Tienes el GPS activado en el celular.

## Control de tus datos personales

Revisa de vez en cuando qué datos tuyos circulan y quién puede verlos:

- **Permisos de las apps:** en los ajustes del celular mira qué aplicaciones usan tu ubicación, cámara, micrófono o contactos, y quita los permisos que no necesitan. Una linterna no tiene por qué saber dónde estás.
- **Configuración de privacidad:** en cada red social decide quién ve tus publicaciones, quién puede etiquetarte y quién puede escribirte.
- **Búscate en internet:** escribe tu nombre completo en un buscador y mira qué aparece. Si encuentras algo que no te gusta, bórralo o pide que lo retiren.

## Tips para reducir tu huella digital

- Limita la cantidad de datos que compartes.
- Evita compartir demasiado en redes sociales.
- **Piensa antes de publicar:** ¿te sentirías bien si esto lo viera tu rector o tu futuro jefe?
- Usa una **VPN**, que cifra tu conexión y oculta tu dirección IP a los sitios que visitas.
- No escribas datos privados (contraseñas, datos del banco) cuando estés en una red Wi-Fi pública.
- Evita los sitios web inseguros, como los que el navegador marca como «no seguro».
$md$),
(2, 2, 'identidad-digital', 'Identidad digital y presencia responsable', 8, $md$
## ¿Qué es la identidad digital?

Es el conjunto de **datos personales, actividades y huella digital** que una persona deja en internet. Incluye tus nombres de usuario, tus perfiles en redes sociales, tu historial de búsqueda, tus publicaciones y cualquier otro rastro que generes al interactuar en línea.

Dicho fácil: la huella digital es cada rastro suelto; la identidad digital es la **imagen de ti** que se arma al juntar todos esos rastros. Es lo que alguien puede saber de ti sin conocerte en persona.

## ¿Qué constituye la identidad digital?

La información que forma tu identidad digital se divide en dos grandes categorías:

- **Atributos digitales:** información de identificación personal guardada en registros en línea a los que acceden organizaciones públicas y privadas y servicios del Gobierno. Por ejemplo, tu nombre, tu número de documento o tu fecha de nacimiento.
- **Actividades digitales:** tus patrones de comportamiento en línea, como tu historial de búsqueda, tu actividad en redes sociales y el uso de tu celular, además de otros datos que rastrea tu dispositivo, como tu **ubicación**.

## Repaso: las palabras clave de tu huella

- **Huella:** el rastro que dejas con cada clic, búsqueda o publicación.
- **Perfil:** tu cuenta en una red social. Lo que publicas desde él dice mucho de ti.
- **Cookies:** pequeños archivos que los sitios web guardan en tu navegador para recordar tus visitas y preferencias.
- **Historial:** el registro de las páginas que visitas y de lo que buscas.
- **Ubicación:** el GPS del celular y algunas fotos pueden revelar dónde estás o dónde vives.
- **Etiqueta:** cuando alguien te etiqueta en una foto o publicación, eso también suma a tu identidad digital, aunque no lo hayas publicado tú.
- **Privacidad:** la configuración que decide quién puede ver tu información.

## ¿Cómo usar la tecnología de manera responsable?

- Limita tu tiempo en línea y dedica tiempo a actividades en el mundo real.
- No participes en conductas agresivas o abusivas en línea, y **reporta** cualquier comportamiento inapropiado.
- Sé amable y respetuoso: trata a los demás como te gustaría que te trataran.
- **Verifica** la información antes de compartirla y evita difundir rumores o noticias falsas.
- Usa contraseñas seguras, mantén privada tu información personal y sé consciente de los riesgos de compartir en línea.

## Las 4 claves para una presencia digital responsable

1. **Controla lo que publicas.** Antes de subir algo, piensa quién lo puede ver hoy y dentro de cinco años.
2. **Cuida tu privacidad.** Revisa la configuración de tus cuentas y decide quién te puede seguir, escribir o etiquetar.
3. **Haz un buen uso de las redes sociales.** Úsalas para aportar y conectar, no para atacar ni para exponer a otros.
4. **Protege tus datos personales.** Tu dirección, tu documento, tus contraseñas y tu ubicación no se comparten con desconocidos.

## Para llevar

Tu identidad digital la construyes tú, publicación a publicación. Cuídala hoy: es la carta de presentación que verán mañana tus profesores, tus amigos y tus futuros jefes.
$md$),
(3, 1, 'seguridad-informatica', 'Seguridad informática y sus tipos', 8, $md$
## ¿Qué es la seguridad informática?

La **seguridad informática** es el conjunto de herramientas, protocolos, métodos de gestión de riesgos, acciones, formación, buenas prácticas, seguros y tecnologías que sirven para proteger la **infraestructura**, los **datos** y a los propios **usuarios** de una red.

Fíjate en que no es solo un programa: también son hábitos y conocimientos. Tú, cuando cuidas tu celular, también haces seguridad informática.

## Los tres tipos de seguridad informática

- **Seguridad de red**
- **Seguridad de software**
- **Seguridad de hardware**

Cada una protege una parte distinta de tu mundo digital. Veámoslas una por una.

## Seguridad de red

La **seguridad de red** reúne todas las acciones que protegen el **acceso, el uso, la integridad y la seguridad de la red** y de los datos que viajan por ella.

Una idea clave: **no existe una única medida que proteja contra todas las amenazas**. Por eso se colocan **varios niveles de protección**, como las capas de una cebolla. Algunas herramientas son:

- **Antivirus:** detecta y elimina programas maliciosos.
- **Cortafuegos o firewall:** decide qué tráfico entra y sale de la red.
- **Red privada virtual (VPN):** crea una conexión cifrada para acceder de forma segura, útil sobre todo en wifi públicas.
- **Sistemas de prevención de intrusos (IPS):** vigilan la red y bloquean actividad sospechosa.

## Seguridad de software

El **software** son las aplicaciones y programas instalados en tus dispositivos. Pueden recibir ataques que van desde dañar su funcionamiento hasta **robar tu información**.

Un programa puede tener defectos en su diseño, fallas en el manejo de errores o **desbordamientos de búfer** (cuando un programa recibe más datos de los que puede guardar y un atacante aprovecha ese hueco). Como los intrusos buscan esas fallas todo el tiempo, los fabricantes publican **actualizaciones** que corrigen los errores sobre la marcha.

Un ejemplo de amenaza: el **troyano de puerta trasera**, un malware que se esconde en un programa aparentemente normal y abre una «puerta trasera» en el sistema para que el atacante obtenga **control remoto casi total** del equipo.

**Consejo práctico:** cuando tu celular o computador te pida actualizar, no lo pospongas. Esa actualización puede estar cerrando la puerta por la que entraría un atacante.

## Seguridad de hardware

El **hardware** es la parte física: el computador, el celular, el router. Según la presentación del semillero, la seguridad de hardware es la que aporta el **mayor nivel de protección** contra ciberataques.

Para reforzarla se evalúan los **puntos débiles que traen los dispositivos desde su fabricación** y cómo podrían ser atacados. Entre sus herramientas están los **firewalls de hardware** y los **servidores proxy**, que se usan para **controlar el tráfico** de la red.

## Extra: tu contraseña también es una capa

Ninguna herramienta sirve si tu clave es «123456». Usa contraseñas **largas** (mínimo 12 caracteres), **distintas en cada cuenta** y activa la **verificación en dos pasos** cuando la app lo permita. Así sumas otra capa de protección.
$md$),
(3, 2, 'ataques-ciberneticos', 'Ataques cibernéticos', 10, $md$
## ¿Qué es un ciberataque?

Un **ciberataque** es cualquier esfuerzo **intencional** para **robar, exponer, alterar, deshabilitar o destruir** datos, aplicaciones u otros activos, mediante el **acceso no autorizado** a una red, un sistema informático o un dispositivo digital.

La palabra clave es *intencional*: detrás de cada ataque hay alguien con un motivo.

## ¿Por qué atacan? Tres motivos

- **Personal:** empleados actuales o exempleados descontentos que buscan **desquitarse** por un menosprecio que sintieron. Pueden tomar dinero, robar datos confidenciales o alterar los sistemas de la empresa. Ejemplo: un extécnico de sistemas que sabotea los servidores de su antigua empresa.
- **Político:** se asocia con la **guerra cibernética**, el **terrorismo cibernético** o el **hacktivismo** (atacar para defender una causa). En la guerra cibernética, los Estados suelen atacar agencias de gobierno o **infraestructura crítica** de sus enemigos, como el sistema de salud o el eléctrico de un país rival.
- **Delincuente:** buscan **beneficio económico**: robar dinero o datos, o interrumpir la actividad de un negocio para cobrar por ello.

## Los 7 ciberataques más importantes

### 1. Troyano de puerta trasera

Crea una **puerta trasera** en el sistema de la víctima que le da al atacante **control remoto casi total**. Suele usarse para unir muchos equipos infectados a una **botnet** (red de bots) y cometer otros delitos desde ellos.

### 2. Secuencias de comandos entre sitios (XSS)

El atacante **inserta código malicioso** en un sitio o aplicación web legítimo para robar información de quien lo visita. Lo más común es usar **JavaScript**, aunque también se han usado VBScript, ActiveX y Adobe Flash (este último ya fue retirado).

### 3. Denegación de servicio (DoS y DDoS)

**Inunda** un sistema con tantas solicitudes que lo **satura** y deja de responder a los usuarios reales. En el DDoS (distribuido) el tráfico llega desde muchos equipos a la vez. A menudo sirve como **distracción o preparación** para otro ataque.

### 4. Tunelización de DNS

El **DNS** es como la guía telefónica de internet: traduce nombres como «ejemplo.com» en direcciones. En la tunelización, los delincuentes **esconden datos dentro de consultas DNS** para sacar información en silencio o comunicarse con un servidor de **comando y control (C&C)** sin levantar sospechas.

### 5. Malware

Es **software malicioso** que puede dejar un sistema inutilizable. Muchas variantes **destruyen datos**, borrando archivos críticos para que el sistema operativo funcione.

### 6. Phishing

Estafas que buscan robar **credenciales** o datos confidenciales, como números de tarjetas. Usan **enlaces falsos** en correos o mensajes de texto diseñados para parecer de **fuentes legítimas**, como tu banco o una red social.

### 7. Ransomware

Malware sofisticado que aprovecha debilidades del sistema y usa **cifrado** para **secuestrar** tus datos. Luego el delincuente **exige un pago** para devolverlos. La tendencia más reciente es la **doble extorsión**: además de cifrar, amenazan con **publicar** los datos robados.

## Para llevar

Detrás de cada ataque hay un motivo y una técnica. Si conoces ambos, reconoces antes las señales de alerta.

*Fuente citada en la presentación: [IBM](https://www.ibm.com/mx-es/topics/cyber-attack).*
$md$),
(4, 1, 'control-y-seguridad-en-redes', 'Control y seguridad en redes sociales', 8, $md$
## ¿Qué es una red social?

Las **redes sociales** son plataformas digitales formadas por comunidades de personas con intereses, actividades o relaciones en común, como la amistad, el parentesco o el trabajo. Sirven para **contactar** a otras personas, **comunicarte** e **intercambiar información**.

Instagram, TikTok, WhatsApp o Facebook son ejemplos. Son útiles y divertidas, pero todo lo que compartes ahí son **datos** que otros pueden ver, copiar o usar.

## Tips para crear tu cuenta

- **Da la información mínima.** Llena solo lo necesario o lo que de verdad estés dispuesto a mostrar.
- **Preguntas de seguridad con respuestas que nadie adivine.** No uses datos reales: el nombre de tu mascota o de tu colegio se encuentran fácil. Si usas un administrador de contraseñas, guarda ahí respuestas inventadas para recuperar la cuenta cuando lo necesites.
- **Una contraseña segura y distinta** a la de tus otros sitios web. Lo ideal es que un **administrador de contraseñas** la genere y la guarde por ti.
- **Lee la Política de Privacidad y los Términos de Servicio.** Ahí dice qué datos recoge la red y qué hace con ellos. Ojo: muchas redes **guardan parte de tus datos incluso después de que cierras tu cuenta**.

## Consejos para una red social segura

- Elige una contraseña segura y **cámbiala** cada cierto tiempo, y de inmediato si sospechas que alguien la conoce.
- Fíjate en cualquier **señal de fallo de seguridad**: avisos de inicio de sesión que no hiciste, o publicaciones y mensajes que no enviaste.
- **Activa la autenticación en dos pasos.** Es sencilla y agrega una capa extra de protección. Eso sí: reduce mucho el riesgo, pero **no lo elimina del todo**; ninguna medida garantiza al 100 % que no te hackeen.
- **Desconfía de los enlaces sospechosos.** Un enlace **acortado** (como los de bit.ly) oculta a dónde lleva y puede esconder malware o phishing.
- **Mantén al día tus datos de contacto** (correo y celular) para poder recuperar tu cuenta.
- **Cierra sesión** en los dispositivos compartidos y activa las **alertas de inicio de sesión**.

## Precauciones

- **Revisa tu privacidad desde el primer día.** La configuración que trae la red por defecto suele mostrar más de lo necesario. Pon tu perfil en **privado** y decide quién ve tus publicaciones y quién te escribe.
- **No aceptes a desconocidos**, aunque tengan amigos en común contigo: las cuentas falsas agregan a mucha gente justo para parecer confiables.
- **No compartas tu ubicación en tiempo real.** Aunque tu cuenta sea privada, tus seguidores, o alguien que entre a la cuenta de uno de ellos, pueden saber dónde estás.
- **Cuidado con el wifi público.** En una red abierta y sin cifrado, otras personas podrían capturar tus credenciales. Si debes usarla, verifica que la página use **https** o mejor usa tus datos móviles.
- **Revisa las apps conectadas.** Juegos, test y apps de terceros a los que diste acceso a tu cuenta pueden ser una amenaza; quita las que no uses.
- **Piensa antes de publicar.** Borrar una publicación no la hace desaparecer de internet: alguien pudo haber tomado una **captura**, descargado o compartido el contenido.

## Para recordar

> «La desconfianza es la madre de la seguridad». — Aristófanes

Desconfiar no es ser paranoico: es detenerte un segundo antes de aceptar, abrir o publicar.
$md$),
(4, 2, 'delitos-informaticos', 'Delitos informáticos', 10, $md$
## ¿Qué es un delito informático?

Un **delito informático** (o cibernético) es cualquier actividad ilegal que se comete usando tecnología y redes digitales. Puede afectar a personas, empresas o gobiernos, y suele incluir el acceso sin permiso a sistemas, el robo de datos, el fraude en línea y otros ataques digitales.

En Colombia, la **Ley 1273 de 2009** tipifica varios de estos delitos y establece sanciones para quienes los cometen. No son «bromas de internet»: son conductas que la ley castiga.

Aquí veremos cinco: **sexting, grooming, phishing, ransomware y ciberacoso**.

## Sexting

Es enviar, desde el celular u otro dispositivo con cámara, **fotos o videos propios con contenido sexual**. El riesgo: una vez enviados, **pierdes el control** sobre ellos y otros pueden usarlos para hacer daño, por ejemplo difundirlos o chantajear.

Según un estudio de la **Universidad de Medellín (2022)**, los adolescentes de 14 y 15 años son quienes más participan del sexting. En Colombia, «el 15 % de estos han enviado o reenviado fotos o videos con contenido sexual; el 24,8 % ha recibido este tipo de contenidos y el 29,4 % exhibió conductas de sexting» (Morillo Puente et al., 2022).

Si alguien difunde una imagen tuya, **la culpa es de quien la difunde**, no tuya. Y reenviar imágenes íntimas de otra persona le causa un daño enorme; si es menor de edad, además es un delito grave.

## Grooming

Es cuando un **adulto** contacta a un niño, niña o adolescente y se gana su confianza **poco a poco** para luego involucrarle en una actividad sexual. Muchas veces finge tener tu edad, te da regalos o mucha atención y te pide guardar «el secreto».

Tiene distintos niveles de interacción y peligro: desde hablar de sexo y conseguir material íntimo hasta buscar un encuentro en persona. Nunca aceptes verte a solas con alguien que solo conoces por internet.

## Phishing

Un ciberdelincuente envía un correo o mensaje **haciéndose pasar por una entidad legítima** (una red social, un banco, una institución pública) para robar tu información privada, cobrarte dinero o infectar tu dispositivo. Para eso adjunta archivos infectados o enlaces a páginas falsas.

Señales: urgencia («tu cuenta se cerrará hoy»), enlaces raros y peticiones de contraseñas o códigos. Ninguna entidad seria te pide tu contraseña por mensaje. Si dudas, no abras el enlace: entra tú mismo a la app o a la página oficial.

## Ransomware

Es un **malware** que te impide acceder a tus archivos: los **cifra** y exige un **rescate** a cambio de la clave para descifrarlos. Los atacantes buscan que pagar parezca la salida más fácil, pero pagar **no garantiza** recuperar nada y financia a los delincuentes. Tu mejor defensa: copias de seguridad, actualizaciones y no abrir adjuntos sospechosos.

## Ciberacoso

También llamado **cyberbullying**, es acosar a otras personas por medio de redes sociales o medios digitales. Quienes lo hacen muchas veces ocultan su identidad, y puede causar **graves efectos psicológicos** en las víctimas.

Según el informe **Bullying sin Fronteras (2023)**, Colombia ocupa el **puesto 9 de 30** países, con **41.500 casos graves** de bullying y ciberbullying en el último año: más de cuatro veces los 8.981 casos del informe anterior.

## ¿Qué hacer si te pasa?

1. **No respondas** ni sigas el juego. No pagues ni envíes nada.
2. **Guarda evidencia:** capturas de los mensajes y del perfil, enlaces, nombres de usuario y fechas. Si circulan imágenes íntimas de otra persona, no las reenvíes ni las guardes: anota dónde aparecieron.
3. **Bloquea y reporta** la cuenta en la red social.
4. **Cuéntale a un adulto de confianza:** tu familia, un docente o el orientador del colegio. Pedir ayuda no es exagerar.
5. **Denuncia.** En Colombia puedes acudir al **CAI Virtual de la Policía Nacional** o llamar gratis a la **Línea 141 del ICBF**.

Nada de esto es culpa tuya: **la responsabilidad es de quien comete el delito**.
$md$),
(5, 1, 'tipos-de-malware', 'Qué es el malware y sus tipos', 9, $md$
## Qué es el malware

**Malware** viene del inglés *malicious software*, «software malicioso». Es cualquier programa diseñado para **dañar o explotar** un dispositivo, un servicio o una red: tu celular, tu computador, la consola o el wifi de tu casa.

## Para qué lo usan

Los delincuentes cibernéticos generalmente usan el malware para **extraer datos** de sus víctimas y luego usarlos como **chantaje** para sacar dinero. Tus fotos, chats, contraseñas o trabajos del colegio tienen valor para ellos.

> **Ojo:** el **phishing** no es un tipo de malware. Es una técnica de engaño (ingeniería social): mensajes falsos que buscan que entregues datos o hagas clic. A veces se usa para colar malware, pero en sí no es un programa.

## Los 8 tipos de malware

1. **Virus:** se esconde dentro de un archivo (su «huésped») y suele llegar como **archivo adjunto en un correo**. Cuando la víctima abre ese archivo, el dispositivo se infecta. Por eso, no abras adjuntos ni enlaces de remitentes desconocidos o que no esperabas.
2. **Ransomware:** se instala en el equipo, **cifra tus archivos** (los vuelve imposibles de leer) y luego pide un **rescate**, normalmente en criptomonedas como Bitcoin, para devolvértelos.
3. **Scareware:** te hace creer que tu computador o celular está infectado para que **compres una app falsa**. Mientras navegas aparece un mensaje alarmante como «Advertencia: ¡Tu computadora está infectada!» o «¡Tienes un virus!». Juega con tu miedo y con publicidad poco ética.
4. **Gusanos:** se **reproducen solos de máquina en máquina**, aprovechando alguna debilidad de seguridad de un programa o del sistema operativo. A diferencia del virus, **no necesitan un archivo huésped ni que tú hagas nada** para propagarse.
5. **Spyware:** se instala casi siempre sin que lo sepas, **captura tu información personal y lo que haces en internet** y se lo envía a quien lo controla. Puede vigilar todas las formas de comunicación del dispositivo: mensajes, llamadas y correos.
6. **Troyanos:** se **disfrazan de aplicaciones inofensivas** (un juego, un editor de fotos «gratis») para que los descargues y los uses. Cuando empiezan a funcionar pueden robar tus datos, bloquear el dispositivo, espiar lo que haces o incluso lanzar un ataque. Su nombre viene del caballo de Troya.
7. **Adware:** te llena de **anuncios no deseados**, como ventanas emergentes o anuncios parpadeantes cuando haces algo. Quien lo crea **gana dinero con esa publicidad**. Muchas veces se instala «a cambio» de otro servicio, por ejemplo, usar un programa sin pagar por él.
8. **Malware sin archivo:** usa **programas legítimos** que ya están en el computador para infectarlo. No deja archivos maliciosos para escanear ni procesos extraños para detectar, así que es **muy difícil de detectar y eliminar**.

## Para recordar

- Te **asusta** para que compres algo → scareware.
- **Secuestra** tus archivos y pide pago → ransomware.
- Se **disfraza** de app útil → troyano.
- Se **copia solo** de equipo en equipo → gusano.
- Viaja **dentro de un archivo** que abres → virus.
- Te **vigila** en silencio → spyware.
- Te **llena de anuncios** → adware.
- Se **esconde en programas legítimos** → malware sin archivo.

## Ejemplo cotidiano

Un compañero comparte en el grupo un enlace para descargar un juego de pago «gratis». Lo instalas, funciona… pero desde ese día tu celular muestra publicidad a cada rato y tus redes publican cosas que tú no escribiste. Ese «regalo» probablemente era un **troyano** con adware o spyware adentro. Lo gratis de fuentes desconocidas puede salir muy caro.
$md$),
(5, 2, 'protegerse-del-malware', 'Señales de infección y cómo protegerte', 8, $md$
## ¿Cómo sé si mi equipo tiene malware?

Estas son las señales más comunes de que un computador o celular puede estar infectado:

- Está **mucho más lento** de lo normal.
- Tiene **problemas para apagarse o encenderse**.
- El navegador te **redirige a sitios** que no querías visitar.
- Aparecen **anuncios emergentes** con frecuencia.
- Ves **advertencias de infección** que te invitan a **comprar algo** para «solucionarlo» (¡eso es scareware!).
- Tu antivirus **se desactiva solo** o encuentras apps que no recuerdas haber instalado.

Una señal sola no confirma nada, pero si ves varias, actúa: desconéctate de internet, pasa un análisis con tu antivirus y pide ayuda a un adulto o a tu docente.

## Tres hábitos para protegerte

1. Ten cuidado en línea.
2. Haz comprobaciones regulares.
3. Protege tus dispositivos.

## Ten cuidado en línea

- **Sé selectivo con los sitios que visitas:** entra solo a sitios conocidos y confiables, y activa la búsqueda segura o la navegación segura de tu navegador.
- **Fíjate bien en lo que descargas** y en cualquier compra de programas.
- **Desconfía de los correos que piden información personal.**
- **No abras un adjunto si no sabes qué es**, aunque venga de un amigo o de alguien que conoces: su cuenta pudo haber sido robada.
- Si necesitas un programa de seguridad, consíguelo solo de una **empresa de buena reputación**, en su sitio web oficial o en una tienda reconocida.
- Descarga apps **solo de tiendas oficiales** (Google Play, App Store).

## Haz comprobaciones regulares

- **Analiza tu equipo con el antivirus** de vez en cuando (por ejemplo, una vez al mes) y no lo desactives. Windows ya trae uno incorporado: Microsoft Defender.
- **Revisa tus apps y sus permisos.** ¿Por qué una app de linterna necesitaría tus contactos o tu micrófono? Si algo no cuadra, quítale el permiso o desinstálala.
- **Haz copias de seguridad** de tus archivos importantes, en la nube o en un disco externo. Si un ransomware cifra tus archivos, podrás recuperarlos sin depender del rescate.

## Protege tus dispositivos

- **Mantén actualizados el sistema operativo y las apps.** Los delincuentes buscan fallas en programas antiguos u obsoletos, así que instala las actualizaciones apenas estén disponibles.
- **Limita el número de apps.** Instala solo las que necesitas y usas con regularidad; si ya no usas una, desinstálala.
- **Nunca hagas clic en un enlace de una ventana emergente.** Ciérrala con la «X» de la esquina y sal del sitio que la abrió. Si no se deja cerrar, cierra la pestaña o el navegador.

## Ejemplo cotidiano

Estás viendo una serie en una página y salta: «¡Tu celular tiene 3 virus! Descarga este limpiador YA». No toques nada dentro del mensaje: cierra la pestaña. Si te quedó la duda, abre **tu** antivirus de confianza y haz un análisis. Así no caes en el scareware.
$md$),
(6, 1, 'seguridad-biometrica', '¿Qué es la autenticación biométrica?', 9, $md$
## Tu cuerpo como contraseña

Cada vez que desbloqueas el celular con la cara o con el dedo estás usando **biometría**: la identificación de una persona a partir de rasgos de su cuerpo o de su comportamiento, como la huella, el rostro, los ojos o la voz.

## ¿Qué es la autenticación biométrica?

La **autenticación biométrica** es un concepto de la seguridad de datos. Funciona en dos pasos:

1. **Registro:** el sistema toma tus datos biométricos (por ejemplo, tu huella) y crea un **modelo digital** que te representa. No guarda «una foto de tu dedo», sino datos calculados a partir de él.
2. **Verificación:** cuando quieres entrar, el sistema vuelve a leer tu rasgo y lo **compara** con el modelo guardado. Si coinciden, te da acceso a la app, al dispositivo o a otros recursos de la red.

## Los 4 tipos de métodos

1. Reconocimiento **facial**
2. Reconocimiento de **huellas dactilares**
3. Reconocimiento **ocular** (iris y retina)
4. Reconocimiento de **voz**

## Reconocimiento facial

El software analiza la **geometría de tu cara**: la distancia entre los ojos, la distancia entre la barbilla y la nariz, entre otras medidas. Con eso crea un **modelo digital cifrado** de tu rostro. Al autenticarte, escanea tu cara **en tiempo real** y la compara con el modelo almacenado.

- **Pros:** es cómodo, rápido y no necesitas tocar nada.
- **Contras:** la poca luz, un cambio fuerte de apariencia o el ángulo pueden fallar; y los sistemas más básicos se han llegado a engañar con una foto.

## Reconocimiento de huellas dactilares

Un **escáner** lee tu dedo y un software con un **algoritmo matemático** extrae las características físicas y únicas de la huella: **crestas**, interrupciones, **bifurcaciones**, desviaciones, etc.

- **Pros:** se usa en muchas industrias y es una de las modalidades más extendidas (celulares, portátiles, control de entrada en empresas).
- **Contras:** el rendimiento baja con huellas de mala calidad o en malas condiciones, como **dedos mojados o sucios**.

## Reconocimiento ocular: iris y retina

Puede usar la **retina** o el **iris**:

- En un escaneo de **retina**, el equipo ilumina brevemente el ojo para resaltar el **patrón único de vasos sanguíneos** del fondo del ojo y lo compara con el original.
- El escaneo de **iris** funciona parecido, pero analiza los **anillos de colores** del iris.

Lo bueno y lo malo:

- **Pros:** en algunas implementaciones puede ser tan rápido y preciso como el reconocimiento facial (aunque menos fácil de usar).
- **Contras:** bajo la **luz del sol** es difícil tomar una buena muestra porque **las pupilas se contraen**; y, según el sistema, puede requerir **hardware especializado**.

## Reconocimiento de voz

El sistema analiza características de tu voz como el **tono**, el **timbre** y el **ritmo** al hablar. Con ellas crea una **huella vocal** y, cuando hablas, la compara con la que tiene guardada. Se usa, por ejemplo, en algunas líneas de atención telefónica y asistentes de voz.

- **Pros:** basta con hablar, no necesita contacto y funciona por teléfono.
- **Contras:** el **ruido** de fondo o un **resfriado** pueden hacer que falle; y hay riesgo de que lo engañen con **grabaciones** o con **voces clonadas con inteligencia artificial**.

## Para recordar

Ningún método es perfecto: cada uno tiene situaciones en las que falla. Por eso, en la siguiente lección verás cómo usar la biometría de forma segura.
$md$),
(6, 2, 'biometria-ventajas-y-riesgos', 'Biometría: ventajas, riesgos y buenos hábitos', 7, $md$
## ¿Por qué todo el mundo la usa?

La biometría se volvió popular porque es **cómoda**:

- **No tienes que recordar nada:** tu huella o tu cara siempre van contigo.
- Es **rápida:** desbloqueas el celular en menos de un segundo.
- Nadie puede «verla por encima del hombro», como pasa cuando escribes un PIN en el bus o en el salón.

Comparada con una contraseña corta o repetida, la biometría puede ser una mejora real. Pero tiene un punto débil muy importante.

## El gran riesgo: no puedes cambiar tu cara

Si te roban una contraseña, la cambias y listo. Pero **un rasgo biométrico no se puede cambiar**: si los datos de tu huella, tu rostro o tu voz se filtran, no puedes pedir «una huella nueva». Esa información te acompaña toda la vida.

Por eso importa **dónde** se guardan tus datos biométricos y **quién** tiene acceso a ellos.

## Otros riesgos que debes conocer

- Algunos sistemas faciales **básicos** se han engañado con una foto.
- Alguien podría usar **tu dedo o tu cara mientras duermes** para desbloquear tu celular.
- Hoy existen herramientas de inteligencia artificial que pueden **clonar voces** a partir de audios publicados en redes.

## Buen hábito 1: combínala con un PIN o un segundo factor

La biometría funciona mejor como **una parte** de la seguridad, no como la única. Recuerda los tres tipos de factores:

- **Algo que sabes:** una contraseña o un PIN.
- **Algo que tienes:** tu celular o una llave de seguridad.
- **Algo que eres:** tu huella o tu rostro.

Usa siempre un **PIN o contraseña de respaldo fuerte** (no tu fecha de nacimiento) y activa la **verificación en dos pasos** en tus cuentas importantes. Así, aunque alguien engañe al lector de huella, todavía le falta otro factor.

## Buen hábito 2: cuida qué apps acceden a tu rostro o tu huella

- Revisa en los **ajustes de permisos** qué apps usan tu cámara y tu micrófono, y quítale el permiso a las que no lo necesitan.
- Desconfía de apps o páginas de filtros, «¿a qué famoso te pareces?» o que calculan tu edad y piden **selfies** o audios de tu voz: podrías estar entregando tu rostro o tu voz sin saber para qué.
- Cuando una app confiable usa el desbloqueo del celular (por ejemplo, la del banco), normalmente solo recibe un «sí» o un «no» del sistema, no tu huella. Prefiere esas opciones oficiales.

## Buen hábito 3: no desbloquees el celular de otros

- **No registres tu huella o tu cara** en el celular de un amigo o de tu pareja, ni pidas que registren la suya en el tuyo: quien esté registrado puede entrar cuando quiera.
- Desbloquear el celular de otra persona **sin su permiso**, por ejemplo con su dedo mientras duerme, es invadir su privacidad.
- Si alguna vez registraste a otra persona en tu celular, **bórrala** de los ajustes de seguridad.

## Lista rápida

- Usa biometría por comodidad, pero con un **PIN fuerte** de respaldo.
- Activa la **verificación en dos pasos**.
- Revisa los **permisos** de cámara y micrófono.
- Solo **tus** huellas y **tu** cara en **tu** celular.
$md$),
(7, 1, 'seguridad-en-la-nube', '¿Qué es la seguridad en la nube?', 9, $md$
## La nube y su seguridad

Cuando guardas fotos en tu cuenta de almacenamiento, haces una tarea en un documento en línea o ves una serie por streaming, estás usando **la nube**: servidores de empresas a los que te conectas por internet.

La **seguridad en la nube** es toda la **tecnología**, los **protocolos** y las **buenas prácticas** que protegen tres cosas:

- los **entornos informáticos** en la nube,
- las **aplicaciones** que se ejecutan allí,
- y los **datos** almacenados en ella.

Todo empieza con una pregunta: **¿qué estoy asegurando exactamente y qué partes del sistema me toca administrar?** Sin esa respuesta, nadie sabe quién cuida qué.

## Sus cinco categorías

1. **Seguridad de los datos:** que la información no se pierda, no se filtre y no la modifique quien no debe.
2. **Gestión de identidades y accesos (IAM):** quién eres y a qué puedes entrar. Aquí entran las contraseñas, los permisos y la verificación en dos pasos.
3. **Gobernanza:** políticas para **prevenir, detectar y mitigar** amenazas.
4. **Retención de datos, recuperación ante desastres (DR) y continuidad del negocio (BC):** planes para que, si algo falla —un incendio, un ataque o un apagón—, los datos se recuperen y el servicio siga funcionando.
5. **Cumplimiento legal:** respetar las leyes de protección de datos. En Colombia, por ejemplo, la **Ley 1581 de 2012** protege tus datos personales.

## ¿Qué protege? Las 8 capas

La seguridad en la nube está diseñada para proteger todo lo siguiente, sin importar quién sea el responsable de cada parte:

1. **Redes físicas:** enrutadores, energía eléctrica, cableado y controles de clima.
2. **Almacenamiento de datos:** discos duros y otros medios donde se guardan los archivos.
3. **Servidores de datos:** el hardware y el software de la red central.
4. **Plataformas de virtualización:** software de máquinas virtuales, máquinas anfitrionas y máquinas invitadas. Una máquina virtual es como un «computador dentro de otro computador».
5. **Sistemas operativos (SO):** el software que soporta todas las funciones del equipo.
6. **Middleware:** el software «intermedio» que conecta unas aplicaciones con otras; incluye la gestión de las **API** (interfaces de programación de aplicaciones).
7. **Aplicaciones:** servicios de software como el correo electrónico, los programas de impuestos o los paquetes de productividad.
8. **Hardware de usuario final:** computadores, celulares y dispositivos de **internet de las cosas (IoT)**, como relojes inteligentes o cámaras wifi.

Fíjate en la última capa: **tu celular también hace parte de la nube**. Si está desprotegido, es una puerta de entrada a tus cuentas.

## Riesgos de seguridad en la nube

- **Riesgos de infraestructura:** plataformas antiguas (heredadas) que no son compatibles con las nuevas, o **caídas** del servicio de almacenamiento de un tercero. Si el proveedor falla, no puedes abrir tus archivos.
- **Amenazas internas:** errores humanos, como **configurar mal los permisos** de acceso. Ejemplo: una carpeta compartida como «cualquier persona con el enlace».
- **Amenazas externas:** causadas casi siempre por atacantes, con **malware**, **phishing** o ataques **DDoS** (saturan un servicio con tráfico falso hasta tumbarlo).

## Consejos para ti

- **Piensa antes de subir:** no guardes sin protección fotos de tu documento de identidad, tus contraseñas ni imágenes íntimas.
- **Comparte enlaces con cuidado:** invita a personas concretas en lugar de usar «cualquier persona con el enlace», y quita el acceso cuando ya no lo necesiten.
- Activa la **verificación en dos pasos** en tu cuenta de la nube.
- **Cierra sesión** en computadores prestados o de la sala de sistemas.
- Revisa de vez en cuando qué apps tienen acceso a tu cuenta.
$md$),
(7, 2, 'modelos-de-nube', 'Entornos y servicios en la nube', 10, $md$
## Repaso rápido

La seguridad en la nube es el conjunto de **tecnologías, protocolos y buenas prácticas** que protegen los entornos, las aplicaciones y los datos en la nube. Lo primero es comprender **qué se está asegurando exactamente y qué aspectos del sistema se deben administrar**. Para saberlo hay que conocer dos cosas: **dónde** está la nube (el entorno) y **qué servicio** se usa.

## Entornos de nube

### Nube pública

Varios clientes **comparten los servidores** de un mismo proveedor y acceden a ellos a través de internet. Es como un **edificio de oficinas**: cada empresa tiene su oficina con llave, pero el edificio, los ascensores y la luz son compartidos.

### Nube privada

Un solo cliente tiene **uso exclusivo** de su propia nube. Normalmente es propiedad de un **proveedor externo**, que la administra y la opera fuera de las instalaciones del cliente. Es como alquilar una casa entera solo para ti.

### Nube híbrida

Combina una **nube privada** (de un tercero o un centro de datos propio, in situ) con **una o más nubes públicas**. Por ejemplo, un colegio guarda las notas en sus propios servidores y usa un servicio público para el correo.

## Otros entornos que debes conocer

- **Nube privada interna:** es una nube privada que la organización opera **desde su propio centro de datos**, con su propio personal. Tiene el máximo control, pero también toda la responsabilidad.
- **Multinube (multi-cloud):** usar servicios en la nube de **distintos proveedores**, públicos o privados, al mismo tiempo. Por ejemplo, una empresa guarda archivos con un proveedor y usa el correo de otro. La clave: la híbrida mezcla lo **privado con lo público**; la multinube mezcla **proveedores**.

## Tipos de servicios en la nube

Los proveedores externos ofrecen servicios como **módulos** para armar el entorno de la nube. Según el tipo de servicio, el cliente gestiona más o menos componentes.

### El núcleo: siempre lo maneja el proveedor

En cualquier servicio de nube de terceros, el proveedor administra la **red física**, el **almacenamiento de datos**, los **servidores** y las **plataformas de virtualización**. El servicio vive en sus servidores y llega a ti por su red para que lo uses a distancia. Este núcleo es **común a SaaS, PaaS e IaaS**.

### Software como servicio (SaaS)

Usas **aplicaciones completas** que se alojan y se ejecutan en los servidores del proveedor. El proveedor administra las aplicaciones, los datos, el tiempo de ejecución, el middleware y el sistema operativo. Tú **solo obtienes y usas la aplicación**. Ejemplos: el correo web, los documentos en línea o una plataforma de streaming. Aun así, **tu contraseña, lo que subes y con quién lo compartes** siguen dependiendo de ti.

### Plataforma como servicio (PaaS)

El proveedor te da un espacio para **desarrollar tus propias aplicaciones**, que corren en tu propio espacio aislado (*sandbox*) dentro de sus servidores. El proveedor administra el tiempo de ejecución, el middleware y el sistema operativo. Tú gestionas **tus aplicaciones, tus datos**, el acceso de usuarios, los dispositivos y las redes de usuario final.

### Infraestructura como servicio (IaaS)

El proveedor solo pone **el núcleo**. El cliente gestiona **desde el sistema operativo hacia arriba**: middleware, tiempo de ejecución, aplicaciones y datos. Es como alquilar servidores virtuales vacíos. Es el modelo que da **más control** al cliente, y también más responsabilidad.

## En resumen

- **SaaS:** el proveedor hace casi todo; tú usas la aplicación.
- **PaaS:** tú pones tus aplicaciones y datos; el proveedor, el sistema operativo y el middleware.
- **IaaS:** el proveedor pone el núcleo; tú, todo lo demás.
$md$),
(8, 1, 'que-es-un-firewall', '¿Qué es un firewall y cómo funciona?', 8, $md$
## Una pared contra el fuego

La palabra **firewall** (en español, **cortafuegos**) viene de las paredes físicas que se construyen en los edificios para **frenar la propagación del fuego** mientras llegan los bomberos.

En redes pasa algo parecido: un firewall es una **frontera o puerta** que administra el tráfico web que se **permite** o se **prohíbe** en una red privada, como la de tu casa o la de tu colegio. Su meta es **frenar la propagación de las amenazas** que llegan desde internet.

Piénsalo como el **portero** de un edificio: revisa a cada quien que quiere entrar o salir y, según unas reglas, le abre la puerta o no.

## ¿Para qué sirve?

Un firewall sirve para **interrumpir las conexiones no autorizadas o sospechosas** entre tu computador e internet. Así logra dos cosas:

- **Corta la comunicación remota** entre personas malintencionadas (hackers) y tu equipo.
- **Aísla al malware** que se haya instalado a escondidas: si un programa dañino intenta «llamar a casa» para enviar tus datos o recibir órdenes, el firewall le corta la línea y le impide completar el ataque.

## ¿Cómo funciona?

El firewall distingue entre conexiones **permitidas** y conexiones **peligrosas o sospechosas** usando varios procedimientos:

1. Políticas de firewall
2. Filtrado de contenido
3. Servicios de antimalware
4. Servicios de DPI

### 1. Políticas de firewall

Usando las **direcciones IP** y otros datos de identificación, el firewall **suspende cualquier petición de comunicación** que no venga de la red interna o del propio sistema.

Las políticas permiten **agrupar varias reglas** para actualizarlas todas **a la vez**. Cada regla dice, de forma explícita, si una conexión se **permite** o se **rechaza**. En servicios de nube, quién puede cambiar esas políticas se controla con **roles de acceso** (IAM, *Identity and Access Management*), y las reglas funcionan igual que las de una **nube privada virtual** (VPC).

### 2. Filtrado de contenido

El firewall usa **reglas de exclusión** para separar los contenidos **problemáticos, sospechosos o inseguros** de los que quedan a criterio del usuario, que puede tener la **última palabra**. Así se puede **bloquear el acceso a páginas web o a servidores enteros** como precaución.

**Ejemplo:** el filtro del wifi del colegio que no te deja abrir ciertas páginas es un filtrado de contenido.

### 3. Servicios de antimalware

Muchos firewalls traen incorporadas **definiciones de virus y malware** que aportan distintos programas de defensa. Con ellas ayudan a **contener la expansión** de esos programas dañinos.

### 4. Servicios de DPI

**DPI** significa **Deep Packet Inspection** (Inspección Profunda de Paquetes, IPP). Toda la información viaja por internet partida en **paquetes**. La DPI añade una **segunda capa de seguridad**: no se queda en mirar de dónde viene el paquete, sino que **revisa su contenido** a fondo.

## Para recordar

- El firewall **no acelera** tu internet ni guarda tus contraseñas: **filtra conexiones**.
- **No lo apagues** para que «funcione un juego». Si confías en el programa, crea una **excepción** solo para él.
- El firewall no reemplaza tu **criterio**: un mensaje de phishing que te convence de dar tu contraseña engaña a la persona, no a la red.
$md$),
(8, 2, 'tipos-de-firewall', 'Tipos de firewall y el firewall de Windows', 9, $md$
## No todos los firewalls son iguales

Según **dónde** trabajan y **qué** revisan, hay varios tipos de firewall. Estos son cinco de los más conocidos.

### 1. Firewall de nivel de aplicación de pasarela

Se aplica solo a **aplicaciones específicas** que se consideran riesgosas, como los **servidores FTP** (para transferir archivos) o los programas **P2P**, donde los usuarios intercambian archivos libremente entre sí.

### 2. Firewall de circuito a nivel de pasarela

Vigila cómo se **establecen las conexiones TCP o UDP** (las «reglas de conversación» que usan los equipos en internet) por medio de **sesiones de seguridad**. Revisa que la conexión sea legítima desde el inicio.

### 3. Cortafuegos de capa de red

Trabaja revisando las **direcciones IP** y el intercambio de **paquetes IP**. Para decidir, también puede usar otros datos, como la **dirección MAC** (el identificador físico de la tarjeta de red de cada equipo).

### 4. Cortafuegos de capa de aplicación

Trabaja con base en las **aplicaciones**: controla **cómo cada programa llega a internet**, por ejemplo por medio de un **proxy**, un intermediario que hace las peticiones en nombre del equipo y revisa lo que entra y sale.

### 5. Cortafuegos personal

Es un **software instalado en tu propio equipo** (computador o portátil). Controla **qué programas pueden conectarse** a internet y **qué conexiones entran o salen** de ese dispositivo. Protege a ese equipo en particular, estés en la casa, en el colegio o en un wifi público. El firewall de Windows es un ejemplo.

## El firewall de Windows

Windows, el sistema operativo de Microsoft, incluye su propio cortafuegos entre sus defensas automáticas. Llegó al **Centro de Seguridad** con **Windows XP Service Pack 2**, para dar a los usuarios más control y proteger la estabilidad del sistema.

Dos datos clave:

- **Se actualiza junto con Windows**, para estar al día frente a nuevas ciberamenazas. Por eso conviene no aplazar las actualizaciones.
- **Se activa automáticamente**, a menos que otro antivirus o firewall instalado tome el control de la conexión. En ese caso el firewall de Windows queda **desactivado** y el otro programa hace el trabajo.

## Comprueba que tu firewall está activo

En un computador con Windows 10 u 11:

1. Abre el menú **Inicio** y busca **Seguridad de Windows**.
2. Entra en **Firewall y protección de red**.
3. Revisa las tres redes (**dominio**, **privada** y **pública**): cada una debe decir que el firewall **está activado**.
4. Si alguna aparece desactivada y no tienes otro firewall instalado, pulsa **Activar** o pide ayuda a un adulto o al docente.

Si una app que no reconoces pide permiso para conectarse a la red, **niégalo**.
$md$),
(9, 1, 'cierre-de-la-ruta', 'Cierre de la ruta', 6, $md$
## ¡Lo lograste!

Recorriste la huella y la identidad digital, la protección digital y los ciberataques, las redes sociales y los delitos informáticos, el malware, la biometría, la nube y el firewall. Ahora tienes herramientas para **pensar antes de hacer clic**.

## Tus hábitos clave

- **Piensa antes de publicar:** lo que subes es casi permanente y forma tu reputación digital.
- **Comparte lo mínimo** en tus perfiles y usa preguntas de seguridad que nadie pueda adivinar.
- **Contraseñas seguras y distintas** en cada cuenta, con **verificación en dos pasos**.
- **Desconfía** de los enlaces sospechosos, de la urgencia y de los adjuntos inesperados.
- **Mantén actualizados** tu sistema y tus apps, e instala solo desde tiendas oficiales.
- **No envíes contenido íntimo** y pide ayuda a un adulto de confianza si alguien te presiona o acosa en línea. En Colombia, la **Ley 1273 de 2009** sanciona los delitos informáticos.

## Cuéntanos tu opinión

Tu opinión ayuda al Semillero Spyware y a tu docente a mejorar la ruta. Al terminar el repaso, **califica los juegos** con estrellas y piensa en estas preguntas para comentarlas en clase:

- ¿Qué tema te llamó más la atención?
- ¿Qué le mejorarías a la ruta?
- ¿De qué tema te gustaría saber más?

## Repaso final

Responde el repaso para comprobar lo que aprendiste. Necesitas 60 % para aprobar y puedes repetirlo las veces que quieras.
$md$)
) as v(pos_modulo, pos_leccion, slug, titulo, minutos, contenido_md)
join public.modulos m on m.posicion = v.pos_modulo
join public.cursos c on c.id = m.curso_id and c.slug = 'ruta-estudiantes';

-- -----------------------------------------------------------------------------
-- Lecciones — Ruta Padres
-- -----------------------------------------------------------------------------
insert into public.lecciones (modulo_id, posicion, slug, titulo, minutos_estimados, contenido_md)
select m.id, v.pos_leccion, v.slug, v.titulo, v.minutos, v.contenido_md
from (values
(1, 1, 'bienvenida-ruta-padres', 'Bienvenida a la Ruta Padres y Cuidadores', 5, $md$
## Acompañar también es proteger

Sus hijos crecieron con internet, pero eso no significa que conozcan todos sus riesgos. Usted no necesita ser experto en tecnología para **guiarlos**: necesita entender lo básico y mantener la conversación abierta.

## Cómo está organizada la ruta

- **10 módulos** cortos, de 5 a 10 minutos cada uno.
- Juegos sencillos para repasar: trivias, verdadero o falso y sopas de letras.
- Puede avanzar a su ritmo y repetir los juegos cuantas veces quiera.

## Lo que se llevará

Sabrá reconocer noticias falsas y fraudes, configurar el **control parental**, elegir aplicaciones de seguridad y saber **a dónde denunciar** un delito informático.

## Un consejo para empezar

Más que prohibir, **acuerde reglas** con sus hijos y explíqueles el porqué. La confianza hace que acudan a usted cuando algo salga mal.
$md$),
(2, 1, 'el-navegador-y-su-uso', 'El navegador y su uso', 8, $md$
## ¿Qué es un navegador?

El **navegador** es el programa que usamos para entrar a páginas web: Chrome, Firefox, Edge o Safari, entre otros.

## Sus partes principales

- **Barra de direcciones:** muestra la dirección (URL) de la página.
- **Candado:** indica que la conexión es cifrada (HTTPS). Ojo: el candado **no garantiza** que el sitio sea honesto.
- **Pestañas:** permiten abrir varias páginas a la vez.
- **Marcadores:** guardan sus páginas favoritas.
- **Historial y descargas:** registran lo visitado y lo descargado.
- **Extensiones:** pequeños programas que añaden funciones.

## Hábitos seguros

- Escriba usted mismo la dirección de su banco en lugar de usar enlaces.
- Instale **solo extensiones conocidas** y revise sus permisos.
- Mantenga el navegador **actualizado**.
- Use el modo incógnito sabiendo que **no lo hace invisible**: solo evita guardar el historial en ese equipo.
$md$),
(3, 1, 'como-detectar-noticias-falsas', 'Cómo detectar noticias falsas', 8, $md$
## ¿Qué son las fake news?

Las **noticias falsas** son contenidos inventados o manipulados que se presentan como noticias reales para confundir, generar miedo o ganar dinero con los clics.

## Por qué se difunden tan rápido

Apelan a las **emociones**: indignación, miedo o alegría. Cuando algo nos conmueve, lo compartimos sin verificar, sobre todo en grupos de mensajería familiares.

## Cinco preguntas antes de compartir

- **¿Quién lo publica?** Busque el medio o el autor.
- **¿Cuándo?** Muchas noticias viejas circulan como nuevas.
- **¿Otros medios lo confirman?**
- **¿El titular coincide con el contenido?**
- **¿La imagen es real?** Una búsqueda inversa de imágenes revela fotos sacadas de contexto.

## Enséñelo con el ejemplo

Si recibe una cadena dudosa, **no la reenvíe** y explique en el grupo por qué es falsa. Sus hijos aprenden de lo que usted hace.
$md$),
(4, 1, 'identidad-digital-familiar', 'Identidad digital en familia', 7, $md$
## ¿Qué es la identidad digital?

Es la **imagen que los demás se forman de nosotros** a partir de lo que hay en internet: perfiles, fotos, comentarios y lo que otros publican sobre nosotros.

## Los padres también la construyen

Cada foto que publicamos de nuestros hijos forma parte de **su** identidad digital, incluso antes de que tengan redes. A esto se le llama *sharenting*.

## Riesgos de publicar de más

- Fotos con uniforme, nombre del colegio o la fachada de la casa.
- Rutinas y ubicación en tiempo real.
- Datos que sirven para **suplantar** identidades o responder preguntas de seguridad.

## Recomendaciones

- Pregunte a sus hijos **antes de publicar** fotos suyas.
- Revise la privacidad de sus propias cuentas.
- Busque periódicamente el nombre de su familia en internet.
- Recuerde que lo que se publica es muy difícil de borrar por completo.
$md$),
(5, 1, 'delitos-informaticos-y-denuncia', 'Delitos informáticos y cómo denunciarlos', 9, $md$
## ¿Qué es un delito informático?

Es una conducta ilegal que usa medios digitales. En Colombia están tipificados en la **Ley 1273 de 2009**, que protege la información y los datos.

## Los más frecuentes en las familias

- **Suplantación de identidad:** crear perfiles falsos o usar cuentas ajenas.
- **Fraude o hurto por medios informáticos:** robo de dinero con datos bancarios obtenidos con engaños.
- **Acceso abusivo:** entrar sin permiso a una cuenta o dispositivo.
- **Acoso y extorsión en línea:** amenazas para obtener dinero o imágenes.

## Señales en sus hijos

Cambios bruscos de ánimo después de usar el celular, secretismo extremo o regalos y «amigos» en línea que usted no conoce pueden indicar que algo pasa.

## Qué hacer

- **No borre las pruebas:** guarde capturas de pantalla, enlaces y fechas.
- No pague extorsiones ni responda amenazas.
- Denuncie ante la Policía Nacional (**CAI Virtual**) o la Fiscalía.
- Si involucra a menores, también puede reportar en **Te Protejo** o en la Línea 141 del ICBF.
$md$),
(6, 1, 'redes-sociales-seguras', 'Redes sociales seguras', 8, $md$
## Las redes no son el enemigo

Las redes sociales permiten aprender, crear y mantener amistades. El reto es usarlas **con reglas claras**.

## Configuraciones que sí o sí deben revisar

- Perfil **privado** y aprobación de seguidores.
- Quién puede **enviar mensajes** directos y comentar.
- Etiquetas y **ubicación** desactivadas.
- **Verificación en dos pasos** activada.

## Edad mínima

La mayoría de redes exige al menos **13 años**. Mentir sobre la edad quita protecciones pensadas para menores.

## Acuerdos familiares

- Horarios sin pantallas, por ejemplo en la mesa y antes de dormir.
- No aceptar a desconocidos ni encontrarse con ellos.
- Contar a un adulto si algo les incomoda, **sin miedo a castigos**.
$md$),
(7, 1, 'que-es-el-control-parental', '¿Qué es el control parental?', 7, $md$
## Una herramienta, no un sustituto

El **control parental** son funciones y aplicaciones que permiten a los adultos limitar y supervisar el uso de dispositivos por parte de los menores.

## Qué permite hacer

- **Filtrar contenido** inapropiado para la edad.
- Limitar el **tiempo de pantalla** y fijar horarios.
- Aprobar las **descargas** de apps y las compras.
- Ver reportes de uso y, en algunos casos, la ubicación.

## Dónde se configura

- En el sistema del celular (Android con Family Link, iPhone con Tiempo en pantalla).
- En consolas de videojuegos y plataformas de video.
- En el **router** de la casa, para toda la red.

## El equilibrio

Ajuste el nivel de control a la edad y explíquele a su hijo **qué se supervisa y por qué**. Con los años, el control debe dar paso a la autonomía y la confianza.
$md$),
(7, 2, 'configurar-control-parental-paso-a-paso', 'Configurar el control parental paso a paso', 8, $md$
## Antes de empezar

Siéntese con su hijo y **conversen** sobre las reglas. Si participa en la decisión, será más fácil que las respete.

## Pasos generales

- **1. Cree una cuenta infantil** o un perfil supervisado para el menor.
- **2. Vincule** esa cuenta con la suya desde la app de control parental.
- **3. Defina filtros** de contenido según la edad.
- **4. Fije límites** de tiempo diario y horarios de descanso.
- **5. Active la aprobación** de descargas y compras.
- **6. Proteja la configuración** con un PIN que solo usted conozca.

## Revise periódicamente

Cada mes revise los reportes de uso y ajuste las reglas. Los niños crecen y sus necesidades cambian.

## Recuerde

Ningún filtro es perfecto. La mejor protección sigue siendo la **comunicación**: que su hijo sepa que puede contarle cualquier cosa.
$md$),
(8, 1, 'aplicaciones-de-seguridad', 'Aplicaciones de seguridad', 7, $md$
## Su caja de herramientas digital

Algunas aplicaciones gratuitas o de bajo costo elevan mucho la seguridad del hogar.

## Las esenciales

- **Antivirus:** detecta y bloquea programas maliciosos.
- **Gestor de contraseñas:** crea y recuerda claves fuertes por usted.
- **App autenticadora:** genera los códigos de la verificación en dos pasos.
- **Copias de seguridad (respaldo):** guardan fotos y documentos por si el equipo falla o es secuestrado.
- **Bloqueo y localización:** permiten bloquear o borrar un celular perdido.

## ¿Y las VPN?

Una **VPN** cifra la conexión, útil en redes Wi-Fi públicas. No hace a nadie anónimo ni reemplaza las demás medidas.

## Cómo elegir

Descargue solo desde **tiendas oficiales**, revise opiniones y permisos, y desconfíe de las apps que prometen «limpiar» o «acelerar» el celular. **Actualizar** el sistema es, por sí mismo, una de las mejores defensas.
$md$),
(9, 1, 'ataques-ciberneticos-comunes', 'Ataques cibernéticos comunes', 8, $md$
## Los ataques llegan a casa

Los delincuentes no solo atacan empresas: buscan a personas comunes porque suelen estar **menos protegidas**.

## Los más frecuentes

- **Phishing:** correos, SMS o mensajes que suplantan a un banco o entidad para robar datos.
- **Vishing:** llamadas en las que se hacen pasar por el banco y piden claves o códigos.
- **Ransomware:** secuestra los archivos y pide un rescate.
- **Robo de cuentas de mensajería:** piden un código de verificación para quedarse con su WhatsApp.

## Señales de alerta

- Urgencia y amenazas.
- Solicitudes de claves, códigos o transferencias.
- Remitentes y enlaces con nombres ligeramente distintos a los reales.

## Cómo responder

- **Cuelgue** y llame usted al número oficial de la entidad.
- Nunca comparta códigos de verificación.
- Mantenga copias de seguridad y equipos actualizados.
- Si cayó en un engaño, cambie las claves, avise a su banco y **denuncie**.
$md$),
(10, 1, 'dudas-e-inquietudes', 'Dudas e inquietudes', 5, $md$
## Preguntas frecuentes

- **¿Debo revisar el celular de mi hijo a escondidas?** Es mejor acordar reglas claras y supervisar de forma transparente.
- **¿A qué edad un celular propio?** No hay una edad única; depende de la madurez y de los acuerdos familiares.
- **¿El modo incógnito protege a mis hijos?** No: solo evita guardar el historial en ese equipo.

## Lo más importante

La herramienta más poderosa es la **confianza**. Si su hijo sabe que puede contarle un problema sin recibir un castigo inmediato, acudirá a usted a tiempo.

## Cuéntenos qué piensa

Su opinión ayuda a mejorar la ruta. Califique los juegos que jugó y comparta con el docente las dudas que le queden.
$md$)
) as v(pos_modulo, pos_leccion, slug, titulo, minutos, contenido_md)
join public.modulos m on m.posicion = v.pos_modulo
join public.cursos c on c.id = m.curso_id and c.slug = 'ruta-padres';

-- -----------------------------------------------------------------------------
-- Actividades — Ruta Estudiantes
-- -----------------------------------------------------------------------------

-- Módulo 1
select pg_temp.sembrar_actividad('ruta-estudiantes', 'bienvenida', 'cuestionario',
  'Trivia rápida de bienvenida',
  'Responde estas preguntas para ver qué tanto sabes antes de empezar. Elige una opción por pregunta.',
  '{}', $json$[
  {"enunciado": "¿Cuál de estos datos es información personal que conviene proteger?",
   "opciones": ["El clima de tu ciudad", "Tu dirección de residencia", "El nombre de tu canción favorita del año pasado", "La capital de Colombia"],
   "correcta": 2, "concepto": "privacidad",
   "explicacion": "La dirección permite ubicarte físicamente; es un dato personal que no debe publicarse."},
  {"enunciado": "Un amigo te pide por chat el código que te llegó por SMS. ¿Qué haces?",
   "opciones": ["Se lo envío, es mi amigo", "Se lo envío solo si es urgente", "No lo comparto y le confirmo por otro medio si de verdad es él", "Lo publico en mi estado"],
   "correcta": 3, "concepto": "phishing",
   "explicacion": "Es una táctica común para robar cuentas: los códigos de verificación nunca se comparten."},
  {"enunciado": "¿Qué protege la protección digital?",
   "opciones": ["Solo el computador del colegio", "Tu información personal, tus cuentas, tus archivos y fotos, e incluso el dinero", "Únicamente las contraseñas", "Solo los videojuegos en línea"],
   "correcta": 2, "concepto": "proteccion-digital",
   "explicacion": "La protección digital cubre toda tu información en dispositivos y cuentas, incluido el dinero al que se accede en línea."}
]$json$::jsonb);

-- Módulo 2
select pg_temp.sembrar_actividad('ruta-estudiantes', 'que-es-la-huella-digital', 'cuestionario',
  'Test: huella digital',
  'Responde cada pregunta con lo que aprendiste en la lección. Elige una opción por pregunta.',
  '{}', $json$[
  {"enunciado": "¿Qué es la huella digital?",
   "opciones": ["Un sistema para desbloquear el celular con el dedo", "El rastro de información que dejas al usar internet", "Un programa antivirus", "La contraseña de tu correo"],
   "correcta": 2, "concepto": "huella-digital",
   "explicacion": "Cada clic, «me gusta», comentario, correo o app que usas deja información personal en internet: eso es tu huella digital."},
  {"enunciado": "Llenas un formulario en línea para suscribirte a un boletín. ¿Qué tipo de huella generas?",
   "opciones": ["Huella activa", "Huella pasiva", "Ninguna, los formularios no dejan rastro", "Huella biométrica"],
   "correcta": 1, "concepto": "huella-activa",
   "explicacion": "Es activa porque compartes la información a propósito, igual que cuando publicas desde tu perfil."},
  {"enunciado": "Un sitio web registra cuántas veces lo visitas, desde dónde llegas y tu dirección IP, sin que lo notes. ¿Qué tipo de huella es?",
   "opciones": ["Huella activa", "Huella física", "Huella pasiva", "No es huella digital"],
   "correcta": 3, "concepto": "huella-pasiva",
   "explicacion": "La huella pasiva se recoge en un proceso oculto, sin que el usuario sea consciente de que está ocurriendo."},
  {"enunciado": "¿Por qué se dice que la huella digital es permanente?",
   "opciones": ["Porque internet se borra cada año", "Porque solo tú puedes ver tus datos", "Porque las redes sociales no permiten borrar nada", "Porque, una vez públicos, tienes poco control sobre cómo otros usan tus datos"],
   "correcta": 4, "concepto": "huella-digital",
   "explicacion": "Aunque borres una publicación, alguien pudo copiarla o guardarla; por eso conviene pensar antes de publicar."},
  {"enunciado": "¿Quiénes pueden revisar tu huella digital antes de admitirte o contratarte?",
   "opciones": ["Nadie, eso es ilegal", "Empresas, colegios y universidades", "Solo tus amigos cercanos", "Solo la policía"],
   "correcta": 2, "concepto": "reputacion-digital",
   "explicacion": "Empleadores e instituciones educativas pueden mirar las redes sociales de los aspirantes; tu reputación digital pesa casi tanto como la de fuera de internet."},
  {"enunciado": "¿Cómo pueden aprovechar tu huella digital los ciberdelincuentes?",
   "opciones": ["Para mejorar la velocidad de tu internet", "Para enviarte cupones de descuento reales", "Para preparar phishing o crear identidades falsas con tus datos", "No pueden hacer nada con ella"],
   "correcta": 3, "concepto": "phishing",
   "explicacion": "Con los datos que publicas, un atacante puede armar un engaño creíble para robar tus cuentas o hacerse pasar por ti."},
  {"enunciado": "¿Cuál de estas acciones es un ejemplo de huella digital?",
   "opciones": ["Tener el GPS activado en el celular", "Leer un libro impreso", "Conversar en persona con un amigo", "Guardar monedas en una alcancía"],
   "correcta": 1, "concepto": "huella-digital",
   "explicacion": "El GPS activado permite registrar tu ubicación; también suman las compras en línea, la banca en línea y aceptar cookies."},
  {"enunciado": "¿Cuál de estos hábitos ayuda a reducir tu huella digital?",
   "opciones": ["Publicar tu ubicación en tiempo real", "Aceptar todos los permisos que piden las apps", "Compartir todo lo que haces en redes sociales", "No escribir datos privados cuando estás en una red Wi-Fi pública"],
   "correcta": 4, "concepto": "privacidad",
   "explicacion": "En una Wi-Fi pública otros pueden espiar la conexión; limita lo que compartes y usa una VPN si la necesitas."}
]$json$::jsonb);

select pg_temp.sembrar_actividad('ruta-estudiantes', 'identidad-digital', 'sopa_letras',
  'Sopa de letras: huella digital',
  'Encuentra en la cuadrícula las palabras clave de tu huella e identidad digital. Pueden estar en horizontal, vertical o diagonal.',
  '{"palabras": ["HUELLA", "PERFIL", "COOKIES", "PRIVACIDAD", "ETIQUETA", "UBICACION", "HISTORIAL"], "tamano_cuadricula": 12}', '[]');

-- Módulo 3
select pg_temp.sembrar_actividad('ruta-estudiantes', 'seguridad-informatica', 'cuestionario',
  'Trivia: protección digital',
  'Responde cada pregunta sobre seguridad informática y sus tipos. Elige la opción correcta.',
  '{}', $json$[
  {"enunciado": "¿Qué es la seguridad informática?",
   "opciones": ["Un sistema operativo especializado en proteger contraseñas", "Un conjunto de técnicas para desarrollar software más rápido", "El conjunto de herramientas, métodos, prácticas y tecnologías que protegen la infraestructura, los datos y los usuarios de la red", "Un protocolo de red que transmite datos más rápido"],
   "correcta": 3, "concepto": "seguridad-informatica",
   "explicacion": "La seguridad informática no es un solo programa: combina herramientas, prácticas, formación y tecnologías para proteger infraestructura, datos y personas."},
  {"enunciado": "¿Cuáles son los tres tipos de seguridad informática que vimos?",
   "opciones": ["De red, de software y de hardware", "De correo, de redes sociales y de juegos", "Física, emocional y económica", "De wifi, de bluetooth y de datos móviles"],
   "correcta": 1, "concepto": "seguridad-informatica",
   "explicacion": "Cada tipo protege una parte distinta: la red y sus datos, los programas instalados y los equipos físicos."},
  {"enunciado": "¿Qué es la seguridad de red?",
   "opciones": ["Un software para aumentar la velocidad de internet", "Las acciones que protegen el acceso, uso, integridad y seguridad de la red y de sus datos", "Una técnica para instalar redes inalámbricas más potentes", "Un cableado especial que evita pérdidas de datos"],
   "correcta": 2, "concepto": "seguridad-de-red",
   "explicacion": "La seguridad de red protege tanto la red como los datos que viajan por ella; no se trata de velocidad ni de cables."},
  {"enunciado": "¿Por qué una red debe tener varios niveles de protección?",
   "opciones": ["Porque así internet funciona más rápido", "Porque no existe una única medida capaz de proteger contra todas las amenazas", "Porque la ley obliga a tener tres antivirus", "Porque un solo nivel gasta mucha batería"],
   "correcta": 2, "concepto": "seguridad-de-red",
   "explicacion": "Ninguna herramienta lo detiene todo; por eso se combinan antivirus, firewall, VPN e IPS como capas."},
  {"enunciado": "¿Qué es la seguridad de software?",
   "opciones": ["El proceso de instalar aplicaciones en los dispositivos", "La protección del hardware contra fallas eléctricas", "La protección de aplicaciones y programas ante ataques que pueden afectar su funcionamiento o robar información", "La capacidad de los programas para abrirse más rápido"],
   "correcta": 3, "concepto": "seguridad-de-software",
   "explicacion": "Los programas pueden tener fallas que los atacantes aprovechan para dañarlos o robar datos; la seguridad de software los protege."},
  {"enunciado": "¿Para qué sirven principalmente las actualizaciones de software?",
   "opciones": ["Para cambiar los colores de la aplicación", "Para corregir errores y fallas que los intrusos podrían aprovechar", "Para borrar tus archivos antiguos", "Para que el equipo consuma más datos"],
   "correcta": 2, "concepto": "actualizaciones",
   "explicacion": "Los fabricantes publican actualizaciones para cerrar fallas de seguridad; posponerlas deja la puerta abierta."},
  {"enunciado": "¿Qué herramientas se usan en la seguridad de hardware para controlar el tráfico de la red?",
   "opciones": ["Firewalls de hardware y servidores proxy", "Fondos de pantalla y temas", "Limpiadores de almacenamiento", "Cargadores rápidos"],
   "correcta": 1, "concepto": "seguridad-de-hardware",
   "explicacion": "Los firewalls de hardware y los servidores proxy son equipos que filtran y controlan el tráfico que entra y sale de la red."},
  {"enunciado": "¿Qué es un troyano de puerta trasera?",
   "opciones": ["Un antivirus que protege contra accesos no autorizados", "Un programa que recupera contraseñas perdidas", "Un malware que crea una vulnerabilidad en el sistema para que un atacante tenga control remoto casi total", "Un firewall que bloquea conexiones sospechosas"],
   "correcta": 3, "concepto": "troyano",
   "explicacion": "El troyano se disfraza de programa normal y abre una puerta trasera por la que el atacante controla el equipo a distancia."}
]$json$::jsonb);

select pg_temp.sembrar_actividad('ruta-estudiantes', 'ataques-ciberneticos', 'verdadero_falso',
  'Verdadero o falso: ataques cibernéticos',
  'Lee cada afirmación sobre los motivos y tipos de ataque y decide si es verdadera o falsa.',
  '{}', $json$[
  {"enunciado": "Un ciberataque es un esfuerzo intencional para robar, exponer, alterar, deshabilitar o destruir datos mediante acceso no autorizado.",
   "respuesta": true, "concepto": "ciberataque",
   "explicacion": "Esa es la definición: lo que distingue a un ciberataque es la intención y el acceso no autorizado."},
  {"enunciado": "Un atacante con motivación delictiva busca, sobre todo, vengarse de su antiguo jefe.",
   "respuesta": false, "concepto": "motivos-ataque",
   "explicacion": "La venganza es un motivo personal; el atacante delincuente busca beneficio económico."},
  {"enunciado": "Un atacante con motivación personal suele ser un actor estatal con entrenamiento militar.",
   "respuesta": false, "concepto": "motivos-ataque",
   "explicacion": "Los actores estatales se asocian con la motivación política; el motivo personal nace de resentimientos hacia una organización."},
  {"enunciado": "Un extécnico de sistemas que sabotea los servidores de su antigua empresa es un ejemplo de motivación personal.",
   "respuesta": true, "concepto": "motivos-ataque",
   "explicacion": "Es un exempleado descontento que busca desquitarse, justo el perfil del atacante con motivo personal."},
  {"enunciado": "Interrumpir el sistema de salud de un país rival durante un conflicto es típico de una motivación política.",
   "respuesta": true, "concepto": "motivos-ataque",
   "explicacion": "En la guerra cibernética, los Estados atacan la infraestructura crítica de sus enemigos."},
  {"enunciado": "Un ataque de denegación de servicio (DoS) inunda un sistema con solicitudes hasta que deja de responder.",
   "respuesta": true, "concepto": "dos",
   "explicacion": "El DoS satura los recursos del sistema; en su versión distribuida (DDoS) el tráfico llega desde muchos equipos."},
  {"enunciado": "El ransomware borra tus archivos sin pedir nada a cambio.",
   "respuesta": false, "concepto": "ransomware",
   "explicacion": "El ransomware cifra tus datos para secuestrarlos y exige un pago para devolverlos."},
  {"enunciado": "En el phishing, los estafadores envían enlaces falsos en mensajes que imitan a fuentes legítimas para robar credenciales.",
   "respuesta": true, "concepto": "phishing",
   "explicacion": "El phishing se disfraza de tu banco, una red social o una marca para que entregues contraseñas o datos de tarjetas."}
]$json$::jsonb);

-- Módulo 4
select pg_temp.sembrar_actividad('ruta-estudiantes', 'control-y-seguridad-en-redes', 'verdadero_falso',
  'Sí o no: redes sociales',
  'Lee cada afirmación sobre el uso de redes sociales y decide si es verdadera o falsa.',
  '{}', $json$[
  {"enunciado": "Las redes sociales son plataformas digitales formadas por comunidades de personas con intereses, actividades o relaciones en común, como la amistad, el parentesco o el trabajo.",
   "respuesta": true, "concepto": "red-social",
   "explicacion": "Esa es la definición: comunidades en línea que permiten el contacto entre personas y el intercambio de información."},
  {"enunciado": "Un buen tip es usar una contraseña segura y distinta a la de tus otros sitios web, idealmente generada y guardada en un administrador de contraseñas.",
   "respuesta": true, "concepto": "contrasenas",
   "explicacion": "Si repites la contraseña, una sola filtración abre todas tus cuentas; un administrador de contraseñas te ayuda a tener una distinta para cada sitio."},
  {"enunciado": "Usar autenticación en dos pasos garantiza completamente que tu cuenta no será hackeada.",
   "respuesta": false, "concepto": "doble-factor",
   "explicacion": "La autenticación en dos pasos reduce mucho el riesgo, pero ninguna medida es infalible: aún debes cuidar tus contraseñas y desconfiar de enlaces sospechosos."},
  {"enunciado": "Publicar tu ubicación en tiempo real no representa ningún riesgo si tu cuenta es privada.",
   "respuesta": false, "concepto": "ubicacion",
   "explicacion": "Tus seguidores, o alguien que entre a la cuenta de uno de ellos, pueden saber dónde estás en ese momento; es mejor no compartirla."},
  {"enunciado": "Cambiar tu contraseña cada cierto tiempo ayuda a reducir el riesgo de accesos no autorizados.",
   "respuesta": true, "concepto": "contrasenas",
   "explicacion": "Si tu contraseña se filtró sin que lo supieras, cambiarla corta el acceso del intruso; hazlo siempre de inmediato si sospechas algo."},
  {"enunciado": "Aceptar solicitudes de amistad de personas que tienen amigos en común contigo siempre es seguro.",
   "respuesta": false, "concepto": "perfiles-falsos",
   "explicacion": "Las cuentas falsas agregan a mucha gente para tener amigos en común y parecer confiables; si no conoces a la persona, no la aceptes."},
  {"enunciado": "Usar redes wifi públicas puede exponer tus credenciales de redes sociales si la conexión no está cifrada.",
   "respuesta": true, "concepto": "wifi-publico",
   "explicacion": "En una red abierta y sin cifrado otras personas pueden capturar lo que envías; verifica que la página use https o usa tus datos móviles."},
  {"enunciado": "Si eliminas una publicación comprometida, desaparece de internet de forma permanente.",
   "respuesta": false, "concepto": "huella-digital",
   "explicacion": "Antes de que la borres, alguien pudo tomar una captura, descargarla o compartirla; por eso hay que pensar antes de publicar."},
  {"enunciado": "Las aplicaciones de terceros con acceso a tu cuenta pueden representar una amenaza de seguridad.",
   "respuesta": true, "concepto": "apps-terceros",
   "explicacion": "Juegos, test y apps conectadas pueden leer tus datos o publicar en tu nombre; revisa los permisos y quita las que no uses."},
  {"enunciado": "Las redes sociales nunca almacenan tus datos después de que cierras tu cuenta.",
   "respuesta": false, "concepto": "privacidad",
   "explicacion": "Muchas redes conservan parte de tus datos aun después de cerrar la cuenta; la Política de Privacidad explica qué guardan y por cuánto tiempo."},
  {"enunciado": "Un enlace acortado en una publicación puede esconder malware o phishing.",
   "respuesta": true, "concepto": "phishing",
   "explicacion": "Los enlaces acortados ocultan su destino real, así que pueden llevarte a una página falsa o a una descarga maliciosa."},
  {"enunciado": "La configuración de privacidad que traen por defecto la mayoría de las redes sociales protege adecuadamente tu información.",
   "respuesta": false, "concepto": "privacidad",
   "explicacion": "La configuración por defecto suele mostrar más de lo necesario; revísala y pon tu perfil en privado desde el primer día."}
]$json$::jsonb);

select pg_temp.sembrar_actividad('ruta-estudiantes', 'delitos-informaticos', 'cuestionario',
  'Cazador de phishing',
  'Lee cada situación y elige lo que harías para protegerte a ti o a otras personas.',
  '{}', $json$[
  {"enunciado": "Te llega un correo con el logo de tu banco: «Detectamos un problema, ingresa tus datos aquí en los próximos 30 minutos». ¿Qué haces?",
   "opciones": ["Ingreso mis datos rápido para no perder la cuenta", "Respondo el correo con mi contraseña para verificar", "No abro el enlace y reviso directamente en la app o página oficial del banco", "Reenvío el correo a mis contactos para avisarles"],
   "correcta": 3, "concepto": "phishing",
   "explicacion": "La urgencia y el enlace para «ingresar tus datos» son señales de phishing; entrar por la app o la página oficial evita las páginas falsas."},
  {"enunciado": "Alguien que conociste en un juego en línea dice tener tu edad, te regala cosas en el juego, te pide fotos y que no le cuentes a nadie. ¿Qué haces?",
   "opciones": ["Le envío las fotos porque ya es mi amigo", "Guardo el secreto para no meterlo en problemas", "Acepto verme a solas con esa persona para conocerla", "Dejo de responder, guardo evidencia, la bloqueo y le cuento a un adulto de confianza"],
   "correcta": 4, "concepto": "grooming",
   "explicacion": "Ganarse tu confianza con regalos, pedir fotos y exigir secreto son señales de grooming; cortar el contacto y pedir ayuda a un adulto te protege."},
  {"enunciado": "En un grupo de chat empieza a circular una foto íntima de un compañero. ¿Qué es lo correcto?",
   "opciones": ["Reenviarla a otro grupo", "No reenviarla ni guardarla, apoyar a mi compañero y avisar a un adulto de confianza", "Comentar burlas en el grupo", "Guardarla en mi celular por si acaso"],
   "correcta": 2, "concepto": "sexting",
   "explicacion": "Difundir imágenes íntimas causa un daño enorme y, si la persona es menor de edad, es un delito; la culpa es de quien difunde, no de la víctima."},
  {"enunciado": "Una cuenta anónima publica memes ofensivos sobre ti todos los días. ¿Cuál es el mejor primer paso?",
   "opciones": ["Responder con insultos más fuertes", "Borrar todo sin guardar nada", "Guardar capturas, bloquear y reportar la cuenta y contarle a un adulto de confianza", "Cerrar todas mis redes y no contarle a nadie"],
   "correcta": 3, "concepto": "ciberacoso",
   "explicacion": "No responder, guardar evidencia, bloquear, reportar y pedir ayuda son los pasos frente al ciberacoso; con la evidencia también puedes denunciar."}
]$json$::jsonb);

-- Módulo 5
select pg_temp.sembrar_actividad('ruta-estudiantes', 'tipos-de-malware', 'cuestionario',
  'Test: malware',
  'Responde las 10 preguntas sobre qué es el malware y sus tipos. Elige una opción en cada una.',
  '{}', $json$[
  {"enunciado": "¿Qué es un malware?",
   "opciones": ["Un programa diseñado exclusivamente para proteger la información de un sistema", "Un software malicioso creado para dañar, explotar o interrumpir dispositivos y sistemas", "Cualquier programa que instala actualizaciones automáticas", "Un tipo de hardware especializado en seguridad digital"],
   "correcta": 2, "concepto": "malware",
   "explicacion": "Malware significa «software malicioso»: cualquier programa hecho para dañar o explotar un dispositivo, servicio o red."},
  {"enunciado": "¿Cuál de los siguientes NO es un tipo de malware?",
   "opciones": ["Ransomware", "Spyware", "Gusano", "Phishing"],
   "correcta": 4, "concepto": "phishing",
   "explicacion": "El phishing es una técnica de engaño (ingeniería social), no un programa; puede usarse para colar malware, pero no es malware en sí."},
  {"enunciado": "¿Qué hace un ransomware?",
   "opciones": ["Cifra tus archivos y exige un rescate para devolverlos", "Copia tus archivos sin que te des cuenta", "Borra archivos del sistema automáticamente", "Controla a distancia el mouse del usuario"],
   "correcta": 1, "concepto": "ransomware",
   "explicacion": "El ransomware secuestra tu información cifrándola y pide un pago, normalmente en criptomonedas como Bitcoin."},
  {"enunciado": "¿Cuál es la principal función del spyware?",
   "opciones": ["Eliminar datos innecesarios para acelerar el equipo", "Proteger tus contraseñas en la red", "Espiarte y recolectar tu información sin tu consentimiento", "Infectar memorias USB para causar apagones eléctricos"],
   "correcta": 3, "concepto": "spyware",
   "explicacion": "El spyware se instala sin que lo sepas, captura tus datos y lo que haces en internet y se los envía a quien lo controla."},
  {"enunciado": "¿Qué diferencia a un gusano de un virus informático?",
   "opciones": ["El gusano necesita un archivo huésped y el virus no", "El gusano se reproduce solo de equipo en equipo, sin archivo huésped ni ayuda del usuario", "El virus se propaga sin que nadie tenga que abrir nada", "No hay ninguna diferencia entre los dos"],
   "correcta": 2, "concepto": "gusano",
   "explicacion": "El virus viaja dentro de un archivo y necesita que lo abras; el gusano se copia solo aprovechando fallas de seguridad."},
  {"enunciado": "¿Qué tipo de malware se disfraza de aplicación inofensiva para que lo descargues?",
   "opciones": ["Gusano", "Adware", "Ransomware", "Troyano"],
   "correcta": 4, "concepto": "troyano",
   "explicacion": "Como el caballo de Troya, el troyano parece un regalo útil (un juego, una app gratis) y por dentro roba datos o espía."},
  {"enunciado": "Mientras navegas aparece: «¡Advertencia! Tu computadora está infectada. Compra este limpiador ya». ¿Qué tipo de malware es?",
   "opciones": ["Scareware", "Gusano", "Malware sin archivo", "Spyware"],
   "correcta": 1, "concepto": "scareware",
   "explicacion": "El scareware usa el miedo con alertas falsas de infección para que compres o instales una app falsa."},
  {"enunciado": "¿Por qué el malware sin archivo es tan difícil de detectar?",
   "opciones": ["Porque solo ataca celulares apagados", "Porque usa programas legítimos del equipo y no deja archivos maliciosos para escanear", "Porque siempre llega en una memoria USB", "Porque los antivirus lo dejan pasar a propósito"],
   "correcta": 2, "concepto": "malware-sin-archivo",
   "explicacion": "Al apoyarse en programas legítimos, no deja archivos ni procesos extraños que el antivirus pueda encontrar."},
  {"enunciado": "¿Cuál es el objetivo principal del adware?",
   "opciones": ["Eliminar todos los anuncios del sistema", "Robar contraseñas bancarias con correos falsos", "Mostrar anuncios no deseados para que su creador gane dinero", "Reemplazar el sistema operativo por uno modificado"],
   "correcta": 3, "concepto": "adware",
   "explicacion": "El adware te llena de ventanas emergentes y anuncios; quien lo crea gana dinero con esa publicidad."},
  {"enunciado": "¿Para qué suelen usar el malware los delincuentes cibernéticos?",
   "opciones": ["Para mejorar el rendimiento de los equipos de sus víctimas", "Para hacer copias de seguridad gratis", "Para enseñar programación", "Para extraer datos y usarlos como chantaje para obtener dinero"],
   "correcta": 4, "concepto": "malware",
   "explicacion": "El objetivo suele ser económico: roban información y la usan para chantajear a la víctima."}
]$json$::jsonb);

select pg_temp.sembrar_actividad('ruta-estudiantes', 'protegerse-del-malware', 'verdadero_falso',
  'Verdadero o falso: protégete del malware',
  'Decide si cada afirmación sobre cómo detectar el malware y protegerte es verdadera o falsa.',
  '{}', $json$[
  {"enunciado": "Si tu computador se pone muy lento o el navegador te lleva a páginas que no querías visitar, puede ser una señal de malware.",
   "respuesta": true, "concepto": "senales-infeccion",
   "explicacion": "La lentitud y las redirecciones del navegador están entre las señales más comunes de infección."},
  {"enunciado": "Si un archivo adjunto viene de un amigo, puedes abrirlo sin pensarlo.",
   "respuesta": false, "concepto": "adjuntos",
   "explicacion": "La cuenta de tu amigo pudo ser robada; no abras un adjunto si no sabes qué es, venga de quien venga."},
  {"enunciado": "Si una ventana emergente dice que tienes un virus, lo mejor es hacer clic en su enlace para limpiar el equipo.",
   "respuesta": false, "concepto": "scareware",
   "explicacion": "Nunca hagas clic en enlaces de ventanas emergentes: ciérrala con la «X» y sal del sitio; suele ser scareware."},
  {"enunciado": "Instalar las actualizaciones apenas salen ayuda a cerrar las fallas que aprovechan los delincuentes.",
   "respuesta": true, "concepto": "actualizaciones",
   "explicacion": "Los atacantes buscan vulnerabilidades en programas antiguos u obsoletos; actualizar las corrige."},
  {"enunciado": "Entre más apps tengas instaladas, más protegido está tu celular.",
   "respuesta": false, "concepto": "apps",
   "explicacion": "Cada app es una posible puerta de entrada; instala solo las que necesitas y borra las que ya no usas."},
  {"enunciado": "Hacer copias de seguridad te permite recuperar tus archivos sin pagar si un ransomware los cifra.",
   "respuesta": true, "concepto": "copias-seguridad",
   "explicacion": "Con una copia en la nube o en un disco externo no dependes del rescate que exige el ransomware."},
  {"enunciado": "Es seguro descargar apps de cualquier página siempre que sean gratis.",
   "respuesta": false, "concepto": "tiendas-oficiales",
   "explicacion": "Lo gratis de fuentes desconocidas suele traer troyanos o adware; descarga solo de tiendas oficiales."},
  {"enunciado": "Revisar de vez en cuando los permisos de tus apps hace parte de las comprobaciones regulares.",
   "respuesta": true, "concepto": "permisos",
   "explicacion": "Si una app pide acceso a datos que no necesita, como tus contactos o tu micrófono, quítale el permiso o desinstálala."}
]$json$::jsonb);

-- Módulo 6
select pg_temp.sembrar_actividad('ruta-estudiantes', 'seguridad-biometrica', 'cuestionario',
  'Froggy Jumps: biometría',
  'Ayuda a la rana a saltar a la respuesta correcta sobre los métodos de autenticación biométrica.',
  '{}', $json$[
  {"enunciado": "¿Cuál es la función principal de la autenticación biométrica en la seguridad de datos?",
   "opciones": ["Proteger redes utilizando contraseñas complejas y cifrado.", "Utilizar información genética para eliminar accesos no autorizados.", "Generar un modelo basado en datos biométricos de la persona para autenticar el acceso a sistemas."],
   "correcta": 3, "concepto": "autenticacion-biometrica",
   "explicacion": "La autenticación biométrica crea un modelo digital con tus rasgos y lo compara cada vez que intentas entrar; no usa tu ADN ni depende de contraseñas."},
  {"enunciado": "¿Qué analiza el software de reconocimiento facial para crear el modelo digital de tu rostro?",
   "opciones": ["La geometría de la cara, como la distancia entre los ojos y entre la barbilla y la nariz.", "La temperatura corporal, comparada con un patrón estándar.", "Las huellas dactilares, convertidas en datos geométricos faciales."],
   "correcta": 1, "concepto": "reconocimiento-facial",
   "explicacion": "El reconocimiento facial mide la geometría del rostro y con esas medidas crea un modelo digital cifrado."},
  {"enunciado": "¿Qué proceso se utiliza para reconocer huellas dactilares en los sistemas biométricos?",
   "opciones": ["Comparación visual manual por parte de un operador especializado.", "Uso de un escáner junto con un algoritmo matemático que extrae características únicas.", "Detección de la temperatura y la humedad del dedo para validar la identidad."],
   "correcta": 2, "concepto": "huella-dactilar",
   "explicacion": "Un escáner lee el dedo y un algoritmo extrae rasgos únicos como crestas, interrupciones y bifurcaciones."},
  {"enunciado": "¿Cuál es una desventaja del uso de huellas dactilares para la autenticación biométrica?",
   "opciones": ["Requiere conexión permanente a internet.", "Su precisión disminuye con huellas húmedas, sucias o de mala calidad.", "Solo se puede usar en dispositivos móviles."],
   "correcta": 2, "concepto": "huella-dactilar",
   "explicacion": "Los dedos mojados o sucios y las huellas de mala calidad dificultan la lectura; además, las huellas se usan en muchos equipos, no solo en celulares."},
  {"enunciado": "¿Cuál de las siguientes afirmaciones describe correctamente cómo funciona el reconocimiento ocular?",
   "opciones": ["Analiza la forma de la pupila bajo luz ultravioleta para verificar la identidad.", "Mide la presión dentro del ojo para detectar usuarios no autorizados.", "Utiliza el patrón de vasos sanguíneos de la retina o los anillos de colores del iris para identificar al usuario."],
   "correcta": 3, "concepto": "reconocimiento-ocular",
   "explicacion": "El escaneo de retina mapea sus vasos sanguíneos y el de iris analiza sus anillos de colores; ambos patrones son únicos de cada persona."},
  {"enunciado": "¿Cuál es una posible desventaja del reconocimiento ocular?",
   "opciones": ["Puede requerir hardware especializado y le cuesta funcionar bajo luz solar intensa.", "Siempre es menos preciso que el reconocimiento facial.", "Solo funciona en personas con ojos de colores claros."],
   "correcta": 1, "concepto": "reconocimiento-ocular",
   "explicacion": "Con la luz del sol las pupilas se contraen y es difícil tomar la muestra; además, algunos sistemas necesitan equipos especiales."},
  {"enunciado": "¿Cómo funciona el software de reconocimiento facial al momento de autenticar a un usuario?",
   "opciones": ["Detecta emociones en el rostro y verifica la identidad por las expresiones.", "Compara en tiempo real la imagen del rostro con un modelo digital almacenado previamente.", "Exige que el usuario diga una contraseña mientras mira a la cámara."],
   "correcta": 2, "concepto": "reconocimiento-facial",
   "explicacion": "Al autenticarte, el sistema escanea tu cara en ese momento y la compara con el modelo que guardó cuando te registraste."}
]$json$::jsonb);

select pg_temp.sembrar_actividad('ruta-estudiantes', 'biometria-ventajas-y-riesgos', 'verdadero_falso',
  'Verdadero o falso: biometría',
  'Decide si cada afirmación sobre las ventajas, los riesgos y los buenos hábitos con la biometría es verdadera o falsa.',
  '{}', $json$[
  {"enunciado": "Si los datos de tu huella dactilar o de tu rostro se filtran, puedes cambiarlos como una contraseña.",
   "respuesta": false, "concepto": "biometria",
   "explicacion": "Los rasgos biométricos te acompañan toda la vida y no se pueden cambiar; por eso conviene combinarlos con un PIN o contraseña."},
  {"enunciado": "Combinar la biometría con un PIN fuerte o con un segundo factor hace más segura tu cuenta o tu celular.",
   "respuesta": true, "concepto": "verificacion-dos-pasos",
   "explicacion": "La biometría es «algo que eres»; sumarle «algo que sabes» o «algo que tienes» obliga al atacante a superar más de una barrera."},
  {"enunciado": "Registrar tu huella en el celular de un amigo es buena idea para ayudarle a desbloquearlo más rápido.",
   "respuesta": false, "concepto": "privacidad",
   "explicacion": "Quien tiene su huella registrada puede entrar cuando quiera; cada persona debe registrar solo sus propios rasgos en su propio celular."}
]$json$::jsonb);

-- Módulo 7
select pg_temp.sembrar_actividad('ruta-estudiantes', 'seguridad-en-la-nube', 'sopa_letras',
  'Sopa de letras: la nube',
  'Encuentra en la cuadrícula las palabras clave sobre seguridad en la nube. Pueden estar en horizontal, vertical o diagonal.',
  '{"palabras": ["NUBE", "DATOS", "SERVIDOR", "MIDDLEWARE", "PROTOCOLOS", "GOBERNANZA", "MALWARE", "PHISHING"], "tamano_cuadricula": 12}',
  '[]');

select pg_temp.sembrar_actividad('ruta-estudiantes', 'modelos-de-nube', 'cuestionario',
  'Trivia: modelos de nube',
  'Responde sobre los entornos y los tipos de servicios en la nube. Elige una opción por pregunta.',
  '{}', $json$[
  {"enunciado": "¿Cuál de las siguientes opciones describe mejor la seguridad en la nube?",
   "opciones": ["Una tecnología que impide la conexión a redes externas desde servidores locales.", "Un software que cifra exclusivamente archivos almacenados en discos duros físicos.", "Una técnica para acelerar el acceso a servidores en la nube mediante caché local.", "Un conjunto de tecnologías, protocolos y prácticas que protegen entornos, aplicaciones y datos en la nube."],
   "correcta": 4, "concepto": "seguridad-nube",
   "explicacion": "La seguridad en la nube no es una sola herramienta: reúne tecnologías, protocolos y buenas prácticas para proteger entornos, aplicaciones y datos."},
  {"enunciado": "¿Qué se debe comprender primero para implementar una buena seguridad en la nube?",
   "opciones": ["El precio de los servicios de almacenamiento utilizados.", "Qué se está asegurando exactamente y qué aspectos del sistema se deben administrar.", "Las ubicaciones físicas de los servidores de respaldo.", "Qué lenguaje de programación usa la aplicación en la nube."],
   "correcta": 2, "concepto": "seguridad-nube",
   "explicacion": "Si no sabes qué proteges ni qué parte te toca administrar, nadie tiene claro quién cuida qué."},
  {"enunciado": "¿Cuál de las siguientes características corresponde a un entorno de nube pública?",
   "opciones": ["Permite compartir recursos del servidor entre múltiples clientes a través de la web.", "Proporciona acceso exclusivo a un solo cliente mediante infraestructura propia.", "Se encuentra alojado dentro del centro de datos del cliente y es totalmente autogestionado.", "Utiliza múltiples servicios de distintos proveedores para mayor redundancia."],
   "correcta": 1, "concepto": "nube-publica",
   "explicacion": "En la nube pública varios clientes comparten los servidores de un proveedor, como las empresas de un edificio de oficinas."},
  {"enunciado": "¿Cuál es la principal diferencia entre una nube híbrida y una nube pública?",
   "opciones": ["La nube pública siempre está dentro de un centro de datos privado.", "La nube híbrida está destinada solo a gobiernos, mientras que la pública es para empresas.", "La nube híbrida combina recursos locales o privados con servicios en la nube pública.", "En la nube híbrida, los clientes siempre comparten infraestructura con otros."],
   "correcta": 3, "concepto": "nube-hibrida",
   "explicacion": "La híbrida mezcla una nube privada (de un tercero o un centro de datos propio) con una o más nubes públicas."},
  {"enunciado": "¿Qué distingue a un entorno de nube privada interna de otros tipos?",
   "opciones": ["Es gestionado por un proveedor externo en instalaciones compartidas.", "Combina servicios públicos y privados en un único entorno.", "Es operado desde el propio centro de datos de la empresa.", "Permite a varios usuarios compartir recursos de manera segura."],
   "correcta": 3, "concepto": "nube-privada",
   "explicacion": "La nube privada interna la opera la propia organización en su centro de datos: máximo control y toda la responsabilidad."},
  {"enunciado": "¿Qué define a un entorno de varias nubes (multinube)?",
   "opciones": ["El uso de múltiples servicios de un mismo proveedor en ubicaciones distintas.", "La integración de servicios locales con servicios en la nube pública.", "La combinación de servicios en la nube pública y privada del mismo proveedor.", "El uso de servicios en la nube de distintos proveedores, públicos o privados."],
   "correcta": 4, "concepto": "multinube",
   "explicacion": "Multinube significa usar varios proveedores distintos; mezclar lo local o privado con lo público es, en cambio, una nube híbrida."},
  {"enunciado": "¿Qué elemento es común en todos los tipos de servicios en la nube (SaaS, PaaS e IaaS)?",
   "opciones": ["El proveedor gestiona la red física, el almacenamiento de datos y la virtualización.", "El cliente siempre debe mantener el sistema operativo y las redes físicas.", "Solo en SaaS el proveedor ofrece acceso remoto a las aplicaciones.", "Todos los modelos permiten el acceso exclusivo mediante dispositivos del proveedor."],
   "correcta": 1, "concepto": "servicios-nube",
   "explicacion": "Ese es el núcleo de cualquier servicio de nube de terceros: la red física, el almacenamiento, los servidores y la virtualización siempre los administra el proveedor."},
  {"enunciado": "¿Cuál de las siguientes afirmaciones describe mejor el modelo SaaS?",
   "opciones": ["Los clientes desarrollan sus propias aplicaciones en servidores locales y el proveedor solo gestiona la red.", "El proveedor administra la infraestructura física, pero los clientes gestionan el sistema operativo y las aplicaciones.", "Los clientes alojan sus propios servidores y redes virtualizadas para ejecutar aplicaciones personalizadas.", "El proveedor ofrece acceso a aplicaciones completas y el cliente solo se encarga de usarlas."],
   "correcta": 4, "concepto": "saas",
   "explicacion": "En SaaS el proveedor administra la aplicación, el middleware y el sistema operativo; tú solo la obtienes y la usas, como el correo web."},
  {"enunciado": "¿Qué responsabilidades tiene el cliente en el modelo PaaS?",
   "opciones": ["Solo acceder y usar aplicaciones preinstaladas por el proveedor.", "Gestionar únicamente el hardware físico y la red de servidores.", "Desarrollar y administrar sus propias aplicaciones y datos dentro del entorno proporcionado.", "Mantener la virtualización, el middleware y el sistema operativo completo."],
   "correcta": 3, "concepto": "paas",
   "explicacion": "En PaaS el proveedor se encarga del sistema operativo, el middleware y el tiempo de ejecución; el cliente desarrolla y gestiona sus aplicaciones y datos."},
  {"enunciado": "¿Qué distingue principalmente a IaaS de SaaS y PaaS?",
   "opciones": ["IaaS permite a los clientes ejecutar aplicaciones del proveedor sin preocuparse por la infraestructura.", "En IaaS, el cliente gestiona desde el sistema operativo hasta las aplicaciones y los datos.", "IaaS ofrece únicamente el middleware y las aplicaciones preconfiguradas.", "IaaS es el modelo con menos control para el cliente sobre el entorno informático."],
   "correcta": 2, "concepto": "iaas",
   "explicacion": "En IaaS el proveedor solo pone el núcleo; el cliente administra el sistema operativo, el middleware, las aplicaciones y los datos, por eso es el modelo con más control."}
]$json$::jsonb);

-- Módulo 8
select pg_temp.sembrar_actividad('ruta-estudiantes', 'que-es-un-firewall', 'cuestionario',
  'Trivia: el portero de la red',
  'Elige la respuesta correcta sobre qué es un firewall y cómo funciona. Necesitas 60 % para aprobar.',
  '{}', $json$[
  {"enunciado": "¿De dónde viene el nombre «firewall» o cortafuegos?",
   "opciones": ["De un programa antiguo de Microsoft", "De las paredes físicas que frenan la propagación del fuego", "De un videojuego de bomberos", "De una marca de routers"],
   "correcta": 2, "concepto": "firewall",
   "explicacion": "Igual que esas paredes frenan el fuego hasta que llegan los bomberos, el firewall frena la propagación de las amenazas web."},
  {"enunciado": "¿Para qué sirve principalmente un firewall?",
   "opciones": ["Para acelerar la conexión a internet", "Para guardar tus contraseñas", "Para interrumpir conexiones no autorizadas o sospechosas entre tu equipo e internet", "Para borrar los archivos que ya están infectados"],
   "correcta": 3, "concepto": "firewall",
   "explicacion": "El firewall es un portero: decide qué conexiones pasan y corta las que no están autorizadas o parecen sospechosas."},
  {"enunciado": "Un malware instalado a escondidas intenta enviar tus datos a un servidor externo. ¿Qué hace el firewall?",
   "opciones": ["Corta la comunicación entre el malware y el exterior", "Le da más velocidad para que termine rápido", "Nada, porque el malware ya está dentro", "Apaga el computador"],
   "correcta": 1, "concepto": "firewall",
   "explicacion": "Al cortar la comunicación del malware con el exterior, el firewall le impide completar el ataque."},
  {"enunciado": "¿Qué permiten hacer las políticas de firewall?",
   "opciones": ["Cambiar el fondo de pantalla", "Instalar juegos sin permiso", "Descargar archivos más rápido", "Agrupar varias reglas que permiten o rechazan conexiones y actualizarlas todas a la vez"],
   "correcta": 4, "concepto": "politicas-firewall",
   "explicacion": "Las políticas reúnen reglas explícitas de permitir o rechazar; usan direcciones IP y otros datos para identificar cada conexión."},
  {"enunciado": "El wifi del colegio no te deja abrir ciertas páginas. ¿Qué procedimiento del firewall está actuando?",
   "opciones": ["Inspección profunda de paquetes", "Filtrado de contenido", "Actualización de Windows", "Cifrado de contraseñas"],
   "correcta": 2, "concepto": "filtrado-contenido",
   "explicacion": "El filtrado de contenido usa reglas de exclusión para bloquear páginas o servidores enteros como precaución."},
  {"enunciado": "¿Cómo ayudan los servicios de antimalware de un firewall?",
   "opciones": ["Usan definiciones de virus y malware para contener su expansión", "Reparan la pantalla del equipo", "Crean copias de seguridad en la nube", "Bloquean las llamadas telefónicas"],
   "correcta": 1, "concepto": "antimalware",
   "explicacion": "Muchos firewalls traen definiciones de virus y malware de programas defensivos, así ayudan a contener esos programas dañinos."},
  {"enunciado": "¿Qué significa DPI y qué hace?",
   "opciones": ["Dirección de Protocolo de Internet: asigna IP a los equipos", "Datos Personales Importantes: guarda tus datos", "Deep Packet Inspection: revisa a fondo el contenido de los paquetes", "Descarga Para Instalar: instala programas"],
   "correcta": 3, "concepto": "dpi",
   "explicacion": "La Inspección Profunda de Paquetes añade una segunda capa de seguridad: no solo mira de dónde viene el paquete, sino qué lleva dentro."},
  {"enunciado": "Un juego te pide desactivar el firewall para funcionar. ¿Qué es lo más seguro?",
   "opciones": ["Desactivarlo para siempre", "Apagar también el antivirus", "Desinstalar el sistema operativo", "Mantenerlo activo y, si confías en el juego, crear una excepción solo para él"],
   "correcta": 4, "concepto": "firewall",
   "explicacion": "Una excepción para un programa confiable mantiene el resto de la protección; apagar el firewall deja todo el equipo expuesto."}
]$json$::jsonb);

select pg_temp.sembrar_actividad('ruta-estudiantes', 'tipos-de-firewall', 'sopa_letras',
  'Sopa de letras: firewall',
  'Encuentra las palabras clave sobre los firewalls y sus tipos.',
  '{"palabras": ["FIREWALL", "CORTAFUEGOS", "PROXY", "PAQUETE", "PASARELA", "REGLAS", "CIRCUITO", "WINDOWS"], "tamano_cuadricula": 12}', '[]');

-- Módulo 9
select pg_temp.sembrar_actividad('ruta-estudiantes', 'cierre-de-la-ruta', 'cuestionario',
  'Repaso final de la ruta',
  'Repasa los temas principales de la ruta. Necesitas 60 % para aprobar.',
  '{}', $json$[
  {"enunciado": "¿Cuál de estas publicaciones expone más tu huella digital?",
   "opciones": ["Una foto de un paisaje sin ubicación", "Una foto con uniforme del colegio y ubicación en tiempo real", "Un dibujo hecho por ti", "Una reseña de un libro"],
   "correcta": 2, "concepto": "huella-digital",
   "explicacion": "El uniforme y la ubicación revelan dónde encontrarte a diario."},
  {"enunciado": "Un excompañero de trabajo descontento roba datos de su antigua empresa. ¿Qué motivación tiene el ataque?",
   "opciones": ["Política", "Personal", "Ninguna, es un accidente", "Publicitaria"],
   "correcta": 2, "concepto": "ciberataques",
   "explicacion": "Los atacantes con motivos personales buscan una retribución por un agravio percibido, como empleados o exempleados descontentos."},
  {"enunciado": "Un adulto que no conoces te escribe con halagos, se gana tu confianza y luego te pide fotos íntimas. ¿Cómo se llama esta práctica?",
   "opciones": ["Phishing", "Grooming", "Ransomware", "Adware"],
   "correcta": 2, "concepto": "grooming",
   "explicacion": "El grooming es cuando un adulto se gana poco a poco la confianza de un menor para involucrarlo en una actividad sexual. Bloquea, guarda evidencia y avisa a un adulto de confianza."},
  {"enunciado": "Aparece un aviso: «¡Tu computadora está infectada! Compra este antivirus ya». ¿Qué tipo de malware puede ser?",
   "opciones": ["Scareware", "Gusano", "Firewall", "Biometría"],
   "correcta": 1, "concepto": "malware",
   "explicacion": "El scareware asusta con falsas infecciones para que compres aplicaciones falsas."},
  {"enunciado": "¿Qué combinación protege mejor una cuenta?",
   "opciones": ["Contraseña corta y fácil de recordar", "Contraseña única y larga más verificación en dos pasos", "La misma contraseña en todo", "Guardar la contraseña en una nota pública"],
   "correcta": 2, "concepto": "contrasenas",
   "explicacion": "Una clave única y larga con un segundo factor bloquea la mayoría de ataques."},
  {"enunciado": "En el modelo SaaS (software como servicio), ¿de qué se encarga el usuario?",
   "opciones": ["De mantener los servidores", "De administrar el sistema operativo", "Solo de obtener y usar las aplicaciones", "Del cableado y la energía eléctrica"],
   "correcta": 3, "concepto": "nube",
   "explicacion": "En SaaS el proveedor administra todo lo demás; el cliente solo usa la aplicación."},
  {"enunciado": "¿Para qué sirve un firewall?",
   "opciones": ["Para acelerar el internet", "Para interrumpir conexiones no autorizadas o sospechosas entre tu equipo e internet", "Para guardar copias de seguridad", "Para reconocer tu huella dactilar"],
   "correcta": 2, "concepto": "firewall",
   "explicacion": "El firewall actúa como un portero que decide qué tráfico se permite y qué se bloquea."}
]$json$::jsonb);

-- -----------------------------------------------------------------------------
-- Actividades — Ruta Padres
-- -----------------------------------------------------------------------------
select pg_temp.sembrar_actividad('ruta-padres', 'bienvenida-ruta-padres', 'cuestionario',
  'Trivia rápida de bienvenida',
  'Tres preguntas para empezar. Elija una opción por pregunta.',
  '{}', $json$[
  {"enunciado": "¿Cuál es la mejor estrategia para proteger a los hijos en internet?",
   "opciones": ["Prohibir todo sin explicar", "Acordar reglas, explicar el porqué y mantener la confianza", "No hablar del tema", "Revisar el celular a escondidas"],
   "correcta": 2, "concepto": "acompanamiento",
   "explicacion": "Las reglas acordadas y la confianza hacen que los hijos busquen ayuda cuando la necesitan."},
  {"enunciado": "Un mensaje de texto le pide «actualizar sus datos bancarios» en un enlace. ¿Qué hace?",
   "opciones": ["Entro al enlace y actualizo", "Llamo yo al número oficial del banco o entro escribiendo su dirección", "Respondo con mis datos", "Reenvío el mensaje a la familia"],
   "correcta": 2, "concepto": "phishing",
   "explicacion": "Los bancos no piden datos por enlaces en SMS; verifique siempre por canales oficiales."},
  {"enunciado": "¿Qué dato NO debería publicar sobre sus hijos?",
   "opciones": ["Un logro deportivo sin datos personales", "El nombre del colegio y su horario de salida", "Una frase motivadora", "Una foto de un paisaje"],
   "correcta": 2, "concepto": "privacidad",
   "explicacion": "El colegio y el horario permiten ubicar físicamente a un menor."}
]$json$::jsonb);

select pg_temp.sembrar_actividad('ruta-padres', 'el-navegador-y-su-uso', 'sopa_letras',
  'Sopa de letras: el navegador',
  'Encuentre las partes y funciones del navegador escondidas en la cuadrícula.',
  '{"palabras": ["NAVEGADOR", "CANDADO", "HISTORIAL", "EXTENSION", "MARCADOR", "DESCARGAS", "COOKIES"], "tamano_cuadricula": 12}',
  '[]');

select pg_temp.sembrar_actividad('ruta-padres', 'como-detectar-noticias-falsas', 'verdadero_falso',
  'Verdadero o falso: noticias falsas',
  'Lea cada afirmación y decida si es verdadera o falsa.',
  '{}', $json$[
  {"enunciado": "Si una noticia la comparten muchas personas en el grupo familiar, seguro es verdadera.",
   "respuesta": false, "concepto": "fake-news",
   "explicacion": "La cantidad de veces que se comparte no prueba nada; las noticias falsas se viralizan por emoción."},
  {"enunciado": "Una búsqueda inversa de imágenes ayuda a saber si una foto fue sacada de contexto.",
   "respuesta": true, "concepto": "fake-news",
   "explicacion": "Permite encontrar dónde y cuándo apareció la imagen por primera vez."},
  {"enunciado": "Los titulares que provocan indignación o miedo extremo merecen verificación antes de compartirse.",
   "respuesta": true, "concepto": "fake-news",
   "explicacion": "Apelar a emociones fuertes es una técnica típica de la desinformación."},
  {"enunciado": "Una noticia antigua no puede circular como si fuera nueva.",
   "respuesta": false, "concepto": "fake-news",
   "explicacion": "Es muy común reciclar noticias viejas; revise siempre la fecha de publicación."}
]$json$::jsonb);

select pg_temp.sembrar_actividad('ruta-padres', 'identidad-digital-familiar', 'cuestionario',
  'Trivia de identidad digital',
  'Elija la respuesta correcta sobre identidad digital en familia.',
  '{}', $json$[
  {"enunciado": "¿Qué es la identidad digital?",
   "opciones": ["El número de la cédula", "La imagen que otros se forman de nosotros a partir de lo que hay en internet", "La contraseña del correo", "El modelo del celular"],
   "correcta": 2, "concepto": "huella-digital",
   "explicacion": "Se construye con perfiles, publicaciones y lo que otros publican sobre nosotros."},
  {"enunciado": "¿Qué es el sharenting?",
   "opciones": ["Compartir el Wi-Fi con vecinos", "Que los padres publiquen en exceso fotos e información de sus hijos", "Un tipo de virus", "Una red social para niños"],
   "correcta": 2, "concepto": "privacidad",
   "explicacion": "Publicar en exceso sobre los hijos construye su identidad digital sin su consentimiento."},
  {"enunciado": "¿Qué conviene hacer antes de publicar una foto de su hijo adolescente?",
   "opciones": ["Publicarla sin preguntar", "Pedirle permiso y revisar que no muestre datos de ubicación", "Etiquetar el colegio", "Ponerla como pública para que la vean más"],
   "correcta": 2, "concepto": "privacidad",
   "explicacion": "Pedir permiso enseña respeto por la privacidad y evita exponer datos sensibles."}
]$json$::jsonb);

select pg_temp.sembrar_actividad('ruta-padres', 'delitos-informaticos-y-denuncia', 'cuestionario',
  '¿Qué haría usted? Delitos informáticos',
  'Elija la acción correcta ante cada situación.',
  '{}', $json$[
  {"enunciado": "¿Qué ley colombiana tipifica los delitos informáticos?",
   "opciones": ["Ley 1273 de 2009", "Ley 100 de 1993", "Ley 30 de 1992", "Ley 115 de 1994"],
   "correcta": 1, "concepto": "delitos-informaticos",
   "explicacion": "La Ley 1273 de 2009 creó el bien jurídico de la protección de la información y de los datos."},
  {"enunciado": "Su hijo recibe amenazas de publicar fotos suyas si no paga. ¿Qué es lo primero?",
   "opciones": ["Pagar para que se detenga", "Borrar la conversación", "Guardar pruebas, no pagar y denunciar", "Responder con amenazas"],
   "correcta": 3, "concepto": "delitos-informaticos",
   "explicacion": "Las pruebas son clave para la denuncia; pagar no garantiza que la extorsión termine."},
  {"enunciado": "Alguien creó un perfil falso con el nombre y las fotos de usted. ¿Cómo se llama este delito?",
   "opciones": ["Phishing", "Suplantación de identidad", "Spam", "Adware"],
   "correcta": 2, "concepto": "delitos-informaticos",
   "explicacion": "Usar la identidad de otra persona sin permiso es suplantación; repórtelo en la red y denuncie."}
]$json$::jsonb);

select pg_temp.sembrar_actividad('ruta-padres', 'redes-sociales-seguras', 'verdadero_falso',
  'Verdadero o falso: redes sociales',
  'Decida si cada afirmación sobre redes sociales es verdadera o falsa.',
  '{}', $json$[
  {"enunciado": "La mayoría de redes sociales exige una edad mínima de 13 años.",
   "respuesta": true, "concepto": "privacidad",
   "explicacion": "Mentir sobre la edad quita protecciones pensadas para menores."},
  {"enunciado": "Un perfil público es igual de seguro que uno privado si no se publican fotos.",
   "respuesta": false, "concepto": "privacidad",
   "explicacion": "Un perfil público expone seguidores, comentarios y datos que facilitan el contacto de desconocidos."},
  {"enunciado": "Desactivar la ubicación en las publicaciones reduce riesgos para los menores.",
   "respuesta": true, "concepto": "privacidad",
   "explicacion": "La ubicación revela rutinas y lugares frecuentes."}
]$json$::jsonb);

select pg_temp.sembrar_actividad('ruta-padres', 'configurar-control-parental-paso-a-paso', 'cuestionario',
  'Simulador de control parental',
  'Responda cómo configuraría el control parental en casa.',
  '{}', $json$[
  {"enunciado": "¿Cuál es un buen primer paso al configurar el control parental?",
   "opciones": ["Instalarlo a escondidas", "Conversar con su hijo sobre las reglas y crear un perfil supervisado", "Quitarle el celular para siempre", "Darle su contraseña de administrador"],
   "correcta": 2, "concepto": "control-parental",
   "explicacion": "Involucrar al menor facilita que respete las reglas y mantiene la confianza."},
  {"enunciado": "¿Qué función evita compras o descargas sin su autorización?",
   "opciones": ["Modo avión", "Aprobación de descargas y compras", "Brillo automático", "Modo oscuro"],
   "correcta": 2, "concepto": "control-parental",
   "explicacion": "La aprobación hace que cada descarga o compra requiera su visto bueno."},
  {"enunciado": "¿Por qué proteger la configuración con un PIN?",
   "opciones": ["Para que el menor no desactive los controles", "Para que el celular cargue más rápido", "Porque lo exige la ley", "No es necesario"],
   "correcta": 1, "concepto": "control-parental",
   "explicacion": "Sin PIN, cualquiera podría cambiar o quitar las restricciones."},
  {"enunciado": "Configurar el control parental en el router de la casa permite…",
   "opciones": ["Proteger solo un celular", "Aplicar filtros a todos los dispositivos conectados a esa red", "Aumentar la velocidad del internet", "Ver las contraseñas de todos"],
   "correcta": 2, "concepto": "control-parental",
   "explicacion": "El router filtra el tráfico de todos los equipos conectados a la red del hogar."}
]$json$::jsonb);

select pg_temp.sembrar_actividad('ruta-padres', 'aplicaciones-de-seguridad', 'sopa_letras',
  'Sopa de letras: aplicaciones de seguridad',
  'Encuentre los nombres de las herramientas de seguridad que vimos en la lección.',
  '{"palabras": ["ANTIVIRUS", "GESTOR", "VPN", "ACTUALIZAR", "RESPALDO", "AUTENTICADOR", "BLOQUEO"], "tamano_cuadricula": 12}',
  '[]');

select pg_temp.sembrar_actividad('ruta-padres', 'ataques-ciberneticos-comunes', 'cuestionario',
  'Esquiva el ataque',
  'Identifique cada ataque y la reacción más segura.',
  '{}', $json$[
  {"enunciado": "Lo llaman «del banco» y le piden la clave que le llegó por SMS para «bloquear un fraude». Es…",
   "opciones": ["Un servicio normal del banco", "Vishing: fraude por llamada telefónica", "Una actualización del celular", "Un firewall"],
   "correcta": 2, "concepto": "phishing",
   "explicacion": "Ningún banco pide claves ni códigos por teléfono; cuelgue y llame al número oficial."},
  {"enunciado": "Los archivos del computador familiar aparecen cifrados y piden un pago. ¿Qué ataque es?",
   "opciones": ["Ransomware", "Spam", "Cookies", "Actualización automática"],
   "correcta": 1, "concepto": "malware",
   "explicacion": "El ransomware secuestra los archivos; las copias de seguridad permiten recuperarlos sin pagar."},
  {"enunciado": "Un contacto le escribe: «te envié un código de 6 dígitos por error, pásamelo». ¿Qué busca?",
   "opciones": ["Ayudarle", "Robar su cuenta de mensajería", "Saludarle", "Actualizar su app"],
   "correcta": 2, "concepto": "phishing",
   "explicacion": "Con ese código pueden registrar su número en otro dispositivo y quedarse con la cuenta."},
  {"enunciado": "Si cayó en un engaño y entregó su contraseña, ¿qué debe hacer primero?",
   "opciones": ["Esperar a ver qué pasa", "Cambiar la contraseña, activar la verificación en dos pasos y avisar a su banco si aplica", "Borrar la app", "Contárselo solo a un vecino"],
   "correcta": 2, "concepto": "contrasenas",
   "explicacion": "Actuar rápido limita el daño; después conviene denunciar."}
]$json$::jsonb);

commit;
