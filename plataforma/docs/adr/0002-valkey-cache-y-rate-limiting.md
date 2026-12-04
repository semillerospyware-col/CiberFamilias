# ADR-0002: Valkey para caché y límite de peticiones

- **Estado:** aceptada
- **Fecha:** 2026-12-02

## Contexto

El catálogo de cursos (rutas, módulos, lecciones y actividades) cambia poco y lo leen todos los usuarios. Los envíos de intentos y el inicio de sesión deben protegerse de abusos.

## Decisión

- **Valkey 8** (bifurcación abierta de Redis, licencia BSD) con el cliente `iovalkey`.
- **Cache-aside** con TTL de 5 minutos para el contenido público: claves `cf:courses:list`, `cf:courses:slug:{slug}` y `cf:lessons:{id}`. Nunca se cachean datos por usuario ni la columna `opciones_pregunta.es_correcta`.
- **Rate limiting** con ventana fija (`INCR` + `EXPIRE`): 10 inicios de sesión y 5 registros por minuto por IP, y 20 intentos por minuto por usuario.
- Valkey corre **sin persistencia** (`--save "" --appendonly no`) y con `maxmemory 128mb` + `allkeys-lru`: todo lo que guarda se puede reconstruir.
- **Degradación elegante:** si Valkey no responde, la caché lee de la base de datos y el límite de peticiones deja pasar (fail-open); `/api/health` responde `degraded`.

## Consecuencias

- Menos consultas a Postgres en las páginas más visitadas.
- Un cambio de contenido puede tardar hasta 5 minutos en verse si no se invalida la clave (no hay edición de contenido en el MVP).
- El fail-open prioriza la disponibilidad sobre la protección contra abuso; en producción conviene limitar también en el proxy inverso.
