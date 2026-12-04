# ADR-0003: Autenticación con Server Actions y cookies httpOnly

- **Estado:** aceptada
- **Fecha:** 2026-12-02

## Contexto

Los usuarios son en su mayoría menores de edad. Guardar tokens en `localStorage` los expone a XSS, y que el navegador hable directo con Supabase obliga a publicar la URL de la API y duplicar la lógica de sesión.

## Decisión

- El inicio de sesión, el registro y el cierre de sesión son **Server Actions** que usan `@supabase/ssr` en el servidor de Next.
- La sesión vive en cookies **httpOnly** con nombre fijo `sb-ciberfamilias-auth-token`, para que no dependa del host (`api-gw` dentro de Docker frente a `localhost` fuera).
- `src/proxy.ts` (el antiguo middleware en Next 16) refresca la sesión en cada petición y protege `/mi-progreso` y `/docente`.
- La identidad se valida siempre con `supabase.auth.getUser()` (consulta a GoTrue), nunca solo leyendo la cookie.
- El registro nunca concede el rol de docente: el trigger `trg_auth_usuario_creado` (función `crear_perfil_nuevo_usuario()` sobre `auth.users`) solo acepta `estudiante` o `acudiente` en `perfiles.rol`.

## Consecuencias

- El navegador no recibe tokens ni claves salvo la anónima.
- Todas las lecturas con sesión son dinámicas (`cookies()`), por lo que en Next 16 (`cacheComponents`) deben ir dentro de `<Suspense>`.
