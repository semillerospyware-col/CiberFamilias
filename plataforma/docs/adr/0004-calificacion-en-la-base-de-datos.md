# ADR-0004: Calificación de actividades en la base de datos

- **Estado:** aceptada
- **Fecha:** 2026-12-02

## Contexto

Los puntajes alimentan el dashboard docente (dónde se sacan más puntos y dónde hay falencias). Si el navegador conociera las respuestas correctas o calculara el puntaje, cualquiera podría falsearlo.

## Decisión

- La columna `opciones_pregunta.es_correcta` no es legible por los roles `anon` ni `authenticated` (privilegios por columna; PostgREST los respeta).
- El puntaje lo calcula la función `enviar_intento_actividad` (`security definer`) a partir de las respuestas enviadas, y guarda el intento (`intentos_actividad`) y cada respuesta (`respuestas_intento`) asociada a su pregunta y `preguntas.concepto`.
- La retroalimentación (respuesta correcta y explicación) solo se devuelve después de enviar el intento.

## Consecuencias

- Los puntajes del dashboard son confiables.
- Toda mecánica nueva de juego necesita su regla de calificación en SQL.
