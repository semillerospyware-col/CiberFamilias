-- =============================================================================
-- seed.sql — Contenido inicial de CiberFamilias (basado en docs/03-modulos.md)
-- Cursos: ruta-estudiantes (E0–E8) y ruta-padres (P0–P9).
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
  (1, 'Introducción', 'Qué vas a aprender en esta ruta y cómo funcionan los juegos.'),
  (2, 'Huella digital', 'Todo lo que publicas deja rastro: aprende a verlo y a controlarlo.'),
  (3, 'Protección digital', 'Contraseñas fuertes, gestores de claves y verificación en dos pasos.'),
  (4, 'Control y seguridad de redes sociales', 'Privacidad de tus perfiles y cómo detectar mensajes de phishing.'),
  (5, 'Malware', 'Virus, troyanos, ransomware y spyware: qué son y cómo evitarlos.'),
  (6, 'Seguridad biométrica', 'Huella, rostro y voz como llave: ventajas y riesgos.'),
  (7, 'Seguridad en la nube', 'Qué subir, qué compartir y cómo proteger tus archivos en línea.'),
  (8, 'Firewall', 'El portero de la red: qué deja pasar y qué bloquea.'),
  (9, 'Cierre y formulario', 'Repaso final y tu opinión sobre la ruta.')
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
(1, 1, 'bienvenida', 'Bienvenida a la Ruta Estudiantes', 5, $md$
## ¿Por qué aprender ciberseguridad?

Pasas buena parte del día conectado: clases, redes sociales, juegos y mensajería. Cada una de esas actividades maneja **datos personales** que alguien podría querer robar o usar en tu contra.

## Cómo funciona esta ruta

La ruta tiene **9 módulos cortos**. Cada uno incluye:

- Una micro-lección de 5 a 10 minutos.
- Un juego evaluable: trivia, verdadero o falso o sopa de letras.
- Retroalimentación inmediata que explica cada respuesta.

## Cómo se aprueba

Cada juego se aprueba con **60 % o más**. Puedes repetirlo las veces que quieras: se guarda tu mejor puntaje. Al terminar, califica el juego de 1 a 5 estrellas para ayudarnos a mejorarlo.

## Un acuerdo antes de empezar

Lo que aprendas aquí sirve para ti y para tu familia. Comparte en casa lo que descubras: muchas estafas llegan primero a los adultos.
$md$),
(2, 1, 'que-es-la-huella-digital', '¿Qué es la huella digital?', 8, $md$
## Todo deja rastro

La **huella digital** es el conjunto de rastros que dejas al usar internet: publicaciones, fotos, comentarios, búsquedas, «me gusta» y hasta la ubicación de tu celular.

## Huella activa y huella pasiva

- **Activa:** lo que publicas a propósito, como una foto, un estado o un comentario.
- **Pasiva:** lo que se recoge sin que lo notes, como las **cookies**, el historial de navegación o la ubicación que guardan las apps.

## ¿Por qué importa?

Universidades y empresas revisan perfiles públicos antes de admitir o contratar. Una foto con el uniforme del colegio y la etiqueta de ubicación también le dice a un desconocido **dónde estás cada día**.

## Cómo cuidarla

- Busca tu nombre en internet y revisa qué aparece.
- Pon tus perfiles en **privado** y revisa quién te sigue.
- Desactiva la ubicación en las fotos y en las apps que no la necesitan.
- Antes de publicar, pregúntate: **¿me sentiría bien si esto lo viera mi rector o mi futuro jefe?**
$md$),
(3, 1, 'contrasenas-seguras', 'Contraseñas seguras', 8, $md$
## La llave de tu vida digital

Una contraseña débil es como dejar la puerta de la casa abierta. Los atacantes usan programas que prueban **millones de combinaciones por segundo** y listas de claves filtradas.

## Qué hace fuerte a una contraseña

- **Longitud:** mínimo 12 caracteres; la longitud pesa más que los símbolos raros.
- **Frases de contraseña:** une cuatro palabras al azar, por ejemplo «nube-tigre-azul-cometa».
- **Única:** una clave distinta para cada cuenta.
- **Impredecible:** nada de fechas de cumpleaños, nombres de mascotas ni «123456».

## Un gestor de contraseñas te ayuda

Un **gestor de contraseñas** genera y guarda claves largas por ti. Solo debes recordar una contraseña maestra muy fuerte.

## Nunca la compartas

Ni con tu mejor amigo ni con tu pareja. Si crees que alguien la conoce, **cámbiala de inmediato**.
$md$),
(3, 2, 'verificacion-en-dos-pasos', 'Verificación en dos pasos', 6, $md$
## Una segunda cerradura

La **verificación en dos pasos** (2FA) pide algo más que tu contraseña para entrar: un código de una app autenticadora, un mensaje de texto o una llave física.

## ¿Por qué funciona?

Aunque alguien robe tu contraseña, **no podrá entrar** sin el segundo factor, que está en tu celular.

## Cómo activarla

- Entra a la configuración de seguridad de tu correo y de tus redes sociales.
- Busca «verificación en dos pasos» o «autenticación de dos factores».
- Prefiere una **app autenticadora** antes que los SMS.
- Guarda los **códigos de respaldo** en un lugar seguro.

## Señal de alerta

Si te llega un código que **no pediste**, alguien está intentando entrar con tu contraseña. No lo compartas con nadie y cambia la clave.
$md$),
(4, 1, 'phishing-en-redes-sociales', 'Phishing en redes sociales', 8, $md$
## ¿Qué es el phishing?

El **phishing** es un engaño en el que alguien se hace pasar por una persona, marca o plataforma de confianza para que entregues contraseñas, códigos o dinero.

## Cómo llega

- Mensajes directos que dicen «ganaste un sorteo» o «tu cuenta será suspendida».
- Enlaces a páginas que **imitan** el inicio de sesión de una red social.
- Cuentas falsas de amigos que piden un código «que te llegó por error».

## Señales de alerta

- **Urgencia:** «tienes 24 horas o pierdes tu cuenta».
- Enlaces raros o acortados, con letras cambiadas en el nombre del sitio.
- Errores de ortografía y saludos genéricos.
- Te piden contraseñas o códigos: **ninguna plataforma real lo hace**.

## Protege tu perfil

Configura tu cuenta en privado, limita quién puede escribirte y **reporta** las cuentas sospechosas. Si dudas de un mensaje de un amigo, confírmalo por otro medio.
$md$),
(5, 1, 'tipos-de-malware', 'Tipos de malware', 8, $md$
## Software con malas intenciones

**Malware** es cualquier programa creado para dañar, espiar o secuestrar un dispositivo.

## Los más comunes

- **Virus:** se pega a archivos y se propaga cuando los abres.
- **Troyano:** se disfraza de app o juego útil, pero abre una puerta trasera.
- **Ransomware:** cifra tus archivos y pide un rescate para devolverlos.
- **Spyware:** espía lo que escribes, tus fotos o tu ubicación.
- **Adware:** llena tu equipo de publicidad invasiva.

## Cómo entra

Descargas piratas, juegos «gratis» de páginas desconocidas, adjuntos inesperados y memorias USB prestadas.

## Cómo evitarlo

- Descarga apps **solo de tiendas oficiales**.
- Mantén el sistema y las apps **actualizados**.
- Usa un antivirus y no desactives las alertas de seguridad.
- Haz **copias de seguridad** para no depender de un rescate.
$md$),
(6, 1, 'seguridad-biometrica', 'Seguridad biométrica', 7, $md$
## Tu cuerpo como llave

La **biometría** usa rasgos únicos de tu cuerpo para identificarte: huella dactilar, rostro, iris o voz.

## Ventajas

- Es **rápida y cómoda**: desbloqueas el celular en un segundo.
- No tienes que recordar nada.
- Es difícil de adivinar a simple vista.

## Riesgos

- **No se puede cambiar:** si tu huella o tu rostro se filtran, no puedes «resetearlos» como una contraseña.
- Algunos sistemas de reconocimiento facial se engañan con una **foto**.
- Alguien podría usar tu dedo o tu cara mientras duermes.

## Buenas prácticas

Combina la biometría con un **PIN o contraseña** y úsala como uno de los factores de la verificación en dos pasos. Revisa qué apps tienen permiso para usar tu cámara y tu huella.
$md$),
(7, 1, 'seguridad-en-la-nube', 'Seguridad en la nube', 7, $md$
## ¿Qué es «la nube»?

La **nube** son servidores de empresas donde guardas fotos, tareas y copias de tu celular para usarlas desde cualquier lugar.

## Beneficios

- **Respaldo:** si pierdes el celular, tus archivos siguen ahí.
- **Sincronización** entre dispositivos.
- Facilidad para trabajar en equipo.

## Riesgos

- Un **enlace** compartido como «cualquier persona con el enlace» puede terminar en manos de desconocidos.
- Si roban tu contraseña, roban **todo** lo que guardaste.
- Algunas fotos o documentos **nunca deberían subirse**, como copias de tu documento de identidad sin protección.

## Cómo protegerte

- Activa la **verificación en dos pasos** en tu cuenta de nube.
- Revisa los **permisos** de cada carpeta compartida y quítalos cuando ya no se necesiten.
- Prefiere servicios que usen **cifrado**.
$md$),
(8, 1, 'que-es-un-firewall', '¿Qué es un firewall?', 7, $md$
## El portero de la red

Un **firewall** (cortafuegos) revisa el tráfico que entra y sale de tu dispositivo o de tu red y decide qué **permitir** y qué **bloquear** según unas reglas.

## Tipos

- **De software:** viene con tu sistema operativo y protege ese equipo.
- **De hardware:** suele estar en el router de la casa y protege toda la red.

## Qué hace y qué no hace

- **Sí** bloquea conexiones no autorizadas y puertos abiertos sin necesidad.
- **No** detecta un correo de phishing ni te impide descargar un archivo infectado: para eso necesitas criterio y antivirus.

## Buenas prácticas

- **No desactives** el firewall para «que funcione un juego».
- Si una app pide permiso de red y no la reconoces, **niégalo**.
- Cambia la contraseña por defecto del router de tu casa.
$md$),
(9, 1, 'cierre-de-la-ruta', 'Cierre de la ruta', 5, $md$
## ¡Lo lograste!

Recorriste la huella digital, las contraseñas, el phishing, el malware, la biometría, la nube y el firewall. Ahora tienes herramientas para **pensar antes de hacer clic**.

## Tus cinco hábitos clave

- Contraseñas largas, únicas y con **verificación en dos pasos**.
- Perfiles en privado y ubicación desactivada.
- Desconfiar de la **urgencia** y de los enlaces raros.
- Apps solo de tiendas oficiales y sistema **actualizado**.
- Copias de seguridad y carpetas compartidas con cuidado.

## Repaso final

Responde el repaso para comprobar lo que aprendiste. Después, **califica los juegos**: tu opinión ayuda al docente a mejorar la ruta.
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
  {"enunciado": "¿Qué es la ciberseguridad?",
   "opciones": ["Un tipo de videojuego", "El conjunto de prácticas para proteger dispositivos, cuentas y datos", "Una red social", "Un programa para descargar música"],
   "correcta": 2, "concepto": "ciberseguridad",
   "explicacion": "La ciberseguridad reúne hábitos y herramientas para proteger la información y los dispositivos."}
]$json$::jsonb);

select pg_temp.sembrar_actividad('ruta-estudiantes', 'que-es-la-huella-digital', 'sopa_letras',
  'Sopa de letras: huella digital',
  'Encuentra en la cuadrícula las palabras relacionadas con la huella digital. Pueden estar en horizontal, vertical o diagonal.',
  '{"palabras": ["HUELLA", "PERFIL", "COOKIES", "PRIVACIDAD", "ETIQUETA", "UBICACION", "HISTORIAL"], "tamano_cuadricula": 12}',
  '[]');

select pg_temp.sembrar_actividad('ruta-estudiantes', 'verificacion-en-dos-pasos', 'verdadero_falso',
  'Verdadero o falso: contraseñas y doble factor',
  'Lee cada afirmación y decide si es verdadera o falsa.',
  '{}', $json$[
  {"enunciado": "Una contraseña larga hecha con varias palabras al azar puede ser más segura que una corta con símbolos.",
   "respuesta": true, "concepto": "contrasenas",
   "explicacion": "La longitud es el factor que más dificulta los ataques de fuerza bruta."},
  {"enunciado": "Usar la misma contraseña en todas tus cuentas es seguro si es muy difícil.",
   "respuesta": false, "concepto": "contrasenas",
   "explicacion": "Si una página se filtra, los atacantes prueban esa clave en todas tus otras cuentas."},
  {"enunciado": "Con la verificación en dos pasos, alguien que robe tu contraseña aún necesita un segundo factor para entrar.",
   "respuesta": true, "concepto": "doble-factor",
   "explicacion": "El segundo factor (código o llave) está en tu poder, no en la contraseña robada."},
  {"enunciado": "Si te llega un código de verificación que no pediste, puedes ignorarlo sin cambiar tu contraseña.",
   "respuesta": false, "concepto": "doble-factor",
   "explicacion": "Un código no solicitado indica que alguien conoce tu contraseña: cámbiala cuanto antes."}
]$json$::jsonb);

select pg_temp.sembrar_actividad('ruta-estudiantes', 'phishing-en-redes-sociales', 'cuestionario',
  'Cazador de phishing',
  'Analiza cada situación y elige la respuesta más segura.',
  '{}', $json$[
  {"enunciado": "Recibes un mensaje: «Tu cuenta será eliminada en 2 horas, verifica aquí: bit.ly/xyz». ¿Qué señal de phishing tiene?",
   "opciones": ["Ninguna, es normal", "Urgencia y enlace acortado sospechoso", "Que llegó de día", "Que está bien escrito"],
   "correcta": 2, "concepto": "phishing",
   "explicacion": "La urgencia y los enlaces acortados que ocultan el destino son señales clásicas de phishing."},
  {"enunciado": "¿Cuál es la forma más segura de verificar un aviso de tu red social?",
   "opciones": ["Hacer clic en el enlace del mensaje", "Responder el mensaje con tus datos", "Abrir la app oficial y revisar las notificaciones allí", "Reenviarlo a tus amigos"],
   "correcta": 3, "concepto": "phishing",
   "explicacion": "Entrar por la app o el sitio oficial evita las páginas falsas que imitan el inicio de sesión."},
  {"enunciado": "¿Qué configuración reduce que desconocidos te contacten?",
   "opciones": ["Perfil público", "Permitir mensajes de cualquiera", "Perfil privado y mensajes solo de seguidores aprobados", "Compartir tu número en la biografía"],
   "correcta": 3, "concepto": "privacidad",
   "explicacion": "Un perfil privado con mensajes limitados reduce la exposición a estafadores y acosadores."},
  {"enunciado": "Una cuenta con el nombre de tu amigo te pide dinero prestado con urgencia. ¿Qué haces?",
   "opciones": ["Envío el dinero rápido", "Le confirmo por llamada u otro medio antes de hacer nada", "Le paso mis datos bancarios", "Le doy mi contraseña para que lo haga él"],
   "correcta": 2, "concepto": "phishing",
   "explicacion": "Las cuentas robadas o clonadas se usan para pedir dinero; confirma siempre por otro canal."}
]$json$::jsonb);

select pg_temp.sembrar_actividad('ruta-estudiantes', 'tipos-de-malware', 'cuestionario',
  'Trivia de malware',
  'Identifica cada tipo de malware y la mejor forma de protegerte.',
  '{}', $json$[
  {"enunciado": "¿Qué tipo de malware cifra tus archivos y pide un pago para devolverlos?",
   "opciones": ["Adware", "Ransomware", "Spyware", "Cookie"],
   "correcta": 2, "concepto": "malware",
   "explicacion": "El ransomware secuestra la información; las copias de seguridad evitan depender del rescate."},
  {"enunciado": "Descargas un juego «gratis» de una página desconocida y empieza a enviar tus datos a terceros. Es un…",
   "opciones": ["Troyano", "Firewall", "Navegador", "Antivirus"],
   "correcta": 1, "concepto": "malware",
   "explicacion": "El troyano se disfraza de programa útil para colarse en el dispositivo."},
  {"enunciado": "¿Cuál es la fuente más segura para instalar apps?",
   "opciones": ["Un enlace de un grupo de chat", "Una página de descargas piratas", "La tienda oficial del sistema", "Una memoria USB prestada"],
   "correcta": 3, "concepto": "malware",
   "explicacion": "Las tiendas oficiales revisan las apps y retiran las maliciosas; no es infalible, pero reduce mucho el riesgo."},
  {"enunciado": "¿Por qué es importante instalar las actualizaciones del sistema?",
   "opciones": ["Solo cambian los colores", "Corrigen fallas de seguridad que el malware aprovecha", "Hacen el celular más lento a propósito", "No sirven para nada"],
   "correcta": 2, "concepto": "actualizaciones",
   "explicacion": "Muchas actualizaciones cierran vulnerabilidades conocidas que usan los atacantes."}
]$json$::jsonb);

select pg_temp.sembrar_actividad('ruta-estudiantes', 'seguridad-biometrica', 'verdadero_falso',
  'Verdadero o falso: biometría',
  'Decide si cada afirmación sobre la seguridad biométrica es verdadera o falsa.',
  '{}', $json$[
  {"enunciado": "Si tu huella dactilar se filtra, puedes cambiarla como una contraseña.",
   "respuesta": false, "concepto": "biometria",
   "explicacion": "Los rasgos biométricos son permanentes; por eso conviene combinarlos con un PIN o contraseña."},
  {"enunciado": "Algunos sistemas de reconocimiento facial básicos pueden engañarse con una foto.",
   "respuesta": true, "concepto": "biometria",
   "explicacion": "Los sistemas sin detección de profundidad o de vida pueden aceptar una imagen plana."},
  {"enunciado": "La biometría puede usarse como uno de los factores de la verificación en dos pasos.",
   "respuesta": true, "concepto": "biometria",
   "explicacion": "Es un factor de «algo que eres», que se combina con «algo que sabes» o «algo que tienes»."}
]$json$::jsonb);

select pg_temp.sembrar_actividad('ruta-estudiantes', 'seguridad-en-la-nube', 'sopa_letras',
  'Sopa de letras: la nube',
  'Encuentra las palabras clave sobre seguridad en la nube.',
  '{"palabras": ["NUBE", "RESPALDO", "CIFRADO", "ENLACE", "PERMISOS", "SINCRONIZAR", "CUENTA"], "tamano_cuadricula": 12}',
  '[]');

select pg_temp.sembrar_actividad('ruta-estudiantes', 'que-es-un-firewall', 'cuestionario',
  'Defensor del firewall',
  'Elige la respuesta correcta sobre cómo funciona un firewall.',
  '{}', $json$[
  {"enunciado": "¿Cuál es la función principal de un firewall?",
   "opciones": ["Acelerar el internet", "Filtrar el tráfico de red permitiendo o bloqueando conexiones según reglas", "Guardar contraseñas", "Borrar virus de los archivos"],
   "correcta": 2, "concepto": "firewall",
   "explicacion": "El firewall actúa como portero: decide qué conexiones pasan según reglas definidas."},
  {"enunciado": "Un juego te pide desactivar el firewall para funcionar. ¿Qué es lo más seguro?",
   "opciones": ["Desactivarlo para siempre", "Mantenerlo activo y, si confías en el juego, permitir solo ese programa", "Apagar también el antivirus", "Desinstalar el sistema operativo"],
   "correcta": 2, "concepto": "firewall",
   "explicacion": "Crear una excepción para un programa confiable es mucho más seguro que apagar toda la protección."},
  {"enunciado": "¿Qué amenaza NO detiene un firewall por sí solo?",
   "opciones": ["Una conexión entrante no autorizada", "Un puerto abierto sin necesidad", "Un correo de phishing que te convence de entregar tu contraseña", "Un intento de acceso remoto bloqueado por reglas"],
   "correcta": 3, "concepto": "firewall",
   "explicacion": "El phishing engaña a la persona, no a la red; por eso el criterio propio sigue siendo clave."}
]$json$::jsonb);

select pg_temp.sembrar_actividad('ruta-estudiantes', 'cierre-de-la-ruta', 'cuestionario',
  'Repaso final de la ruta',
  'Repasa los temas principales de la ruta. Necesitas 60 % para aprobar.',
  '{}', $json$[
  {"enunciado": "¿Cuál de estas publicaciones expone más tu huella digital?",
   "opciones": ["Una foto de un paisaje sin ubicación", "Una foto con uniforme del colegio y ubicación en tiempo real", "Un dibujo hecho por ti", "Una reseña de un libro"],
   "correcta": 2, "concepto": "huella-digital",
   "explicacion": "El uniforme y la ubicación revelan dónde encontrarte a diario."},
  {"enunciado": "¿Qué combinación protege mejor una cuenta?",
   "opciones": ["Contraseña corta y fácil de recordar", "Contraseña única y larga más verificación en dos pasos", "La misma contraseña en todo", "Guardar la contraseña en una nota pública"],
   "correcta": 2, "concepto": "contrasenas",
   "explicacion": "Una clave única y larga con un segundo factor bloquea la mayoría de ataques."},
  {"enunciado": "Compartes una carpeta de la nube con «cualquier persona con el enlace». ¿Qué riesgo hay?",
   "opciones": ["Ninguno", "Que el enlace llegue a desconocidos y accedan a tus archivos", "Que se borre la carpeta", "Que la nube cobre más"],
   "correcta": 2, "concepto": "nube",
   "explicacion": "Los enlaces abiertos se reenvían fácilmente; comparte solo con personas específicas."},
  {"enunciado": "¿Qué deberías hacer antes de abrir un archivo adjunto inesperado?",
   "opciones": ["Abrirlo de inmediato", "Verificar con el remitente por otro medio y analizarlo con antivirus", "Reenviarlo a todos tus contactos", "Desactivar el antivirus"],
   "correcta": 2, "concepto": "malware",
   "explicacion": "Los adjuntos inesperados son una vía común de malware; verifica antes de abrir."}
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
