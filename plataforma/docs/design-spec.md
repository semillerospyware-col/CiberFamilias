# Guía visual: estilo nextjs.org / Geist

Referencia para el frontend. Basada en el sistema de diseño Geist de Vercel (nextjs.org). Los radios están verificados en vercel.com/geist/materials; los colores hex son aproximados.

## Principios

- Minimalismo: superficies planas, bordes de 1px en lugar de sombras, jerarquía con la escala de grises.
- Sin gradientes ni brillos en texto o botones. Un único acento azul para foco y enlaces.
- Modo oscuro por defecto (como nextjs.org) con modo claro vía `prefers-color-scheme`.
- Tipografía Geist Sans / Geist Mono (paquete `geist`).

## Colores (escala Geist)

Semántica de pasos: 100 fondo, 200 fondo hover, 300 fondo activo, 400 borde, 500 borde hover, 600 borde activo, 700 fondo alto contraste, 800 hover alto contraste, 900 texto secundario, 1000 texto principal.

| Token | Oscuro | Claro |
| --- | --- | --- |
| background | #000000 | #ffffff |
| background-2 | #0a0a0a | #fafafa |
| gray-100 | #111111 | #fafafa |
| gray-200 | #1a1a1a | #f2f2f2 |
| gray-300 | #282828 | #ebebeb |
| gray-400 (borde) | #333333 | #eaeaea |
| gray-500 | #444444 | #d4d4d4 |
| gray-600 | #5a5a5a | #a8a8a8 |
| gray-700 | #8f8f8f | #8f8f8f |
| gray-900 (texto 2.º) | #a1a1a1 | #666666 |
| gray-1000 (texto) | #ededed | #171717 |
| blue (acento) | #3291ff | #0070f3 |
| success | #45d483 | #00a152 |
| error | #ff4d4d | #e00000 |

## Tipografía

| Uso | Tamaño | Peso | Tracking | Interlineado |
| --- | --- | --- | --- | --- |
| Hero h1 | 56px (40px móvil) | 600 | -0.04em | 1.05 |
| h2 de portada | 32px (26px móvil) | 600 | -0.03em | 1.15 |
| h1 de vistas de trabajo (`text-title`) | 24px | 600 | -0.03em | 1.2 |
| Subtítulo | 18px | 600 | -0.02em | 1.3 |
| Cuerpo | 16px | 400 | 0 | 1.5 |
| Pequeño / etiqueta | 13–14px | 400–500 | 0 | 1.4 |
| Mono | 13–14px Geist Mono | 400 | 0 | 1.5 |

## Layout

- Referencia: un portátil de 1366×768, con unos 650px de alto útil. Se prioriza aprovechar la pantalla.
- Ancho máximo 1440px, márgenes 16 / 24 / 32 px (móvil / tablet / escritorio).
- Secciones de portada separadas 80–96px; bloques de las vistas de trabajo, 12–24px.
- **Panel docente:** en escritorio cabe entero en la pantalla (`h-app`). Cada bloque es un `Panel` con título fijo, desplazamiento propio y cabecera de tabla fija.
- **Mi perfil (`/perfil`):** resumen a la izquierda y formulario en dos columnas a la derecha. Los campos cambian con el rol. Se llega desde «Hola, …» en la cabecera.
- **Lección:** en escritorio, lectura a la izquierda y actividad fija a la derecha; en móvil, una columna.
- Hero con cuadrícula de guías de 1px (gray-400, discontinuas) y cruces «+» de 12px en las esquinas (dos líneas de 1px en gray-500), `aria-hidden`.

## Radios

Botones e inputs 6px · tarjetas, menús y modales 12px · pantalla completa 16px · pills 9999px.

## Componentes

- **Botón primario:** fondo gray-1000, texto background, alto 40px, padding 0 16px, radio 6px, 14px/500; hover un paso más tenue.
- **Botón secundario:** transparente, borde 1px gray-400, texto gray-1000; hover fondo gray-200 y borde gray-500.
- **Caja de comando** (como `npx create-next-app@latest`): fondo gray-100, borde gray-400, radio 6px, padding 12px 16px, Geist Mono 14px, botón copiar de 28px a la derecha.
- **Tarjeta:** fondo gray-100 o background, borde gray-400, radio 12px, padding 16px; hover borde gray-500 y fondo gray-200 (200ms).
- **Navbar:** 56px (`--header-h`), sticky, fondo con 80 % de opacidad + `backdrop-blur` 12px, borde inferior gray-400, enlaces 14px/500 gray-900 → gray-1000.
- **Footer:** borde superior gray-400, alto 48px en escritorio (`--footer-h`), enlaces 13px gray-900.
- **Badge:** alto 24px, padding 0 8px, pill, fondo gray-200, borde gray-400, 12px/500.
- **Código:** fondo gray-100, borde gray-400, radio 8px, padding 16px, Geist Mono 13px.

## Efectos

- Transiciones `transition-colors 150ms ease-out`; tarjetas 200ms.
- Foco solo con `focus-visible`: contorno 2px azul, offset 2px.
- Sombras solo en menús/modales: `0 8px 30px rgba(0,0,0,0.12)`.
