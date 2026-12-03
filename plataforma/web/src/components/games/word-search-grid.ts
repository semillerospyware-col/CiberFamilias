/*
 * Generador determinista de sopa de letras.
 * La misma lista de palabras y tamaño producen siempre la misma cuadrícula
 * (semilla derivada del contenido), así servidor y cliente coinciden.
 */

export type Cell = readonly [row: number, col: number];

export interface Placement {
  /** Palabra tal como viene en la configuración (se envía al servidor). */
  word: string;
  /** Palabra normalizada (A–Z) que aparece en la cuadrícula. */
  normalized: string;
  cells: Cell[];
}

export interface WordSearchGrid {
  size: number;
  letters: string[][];
  placements: Placement[];
}

const ALPHABET = "ABCDEFGHIJKLMNOPQRSTUVWXYZ";

/** Horizontal →, vertical ↓, diagonal ↘ y diagonal ↗. */
const DIRECTIONS: readonly Cell[] = [
  [0, 1],
  [1, 0],
  [1, 1],
  [-1, 1],
];

export function normalizeWord(word: string): string {
  return word
    .normalize("NFD")
    .replace(/[̀-ͯ]/g, "")
    .toUpperCase()
    .replace(/[^A-Z]/g, "");
}

function hashString(input: string): number {
  let h = 2166136261;
  for (let i = 0; i < input.length; i++) {
    h ^= input.charCodeAt(i);
    h = Math.imul(h, 16777619);
  }
  return h >>> 0;
}

/** PRNG mulberry32. */
function createRng(seed: number): () => number {
  let a = seed >>> 0;
  return () => {
    a = (a + 0x6d2b79f5) >>> 0;
    let t = a;
    t = Math.imul(t ^ (t >>> 15), t | 1);
    t ^= t + Math.imul(t ^ (t >>> 7), t | 61);
    return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
  };
}

function tryBuild(
  entries: { word: string; normalized: string }[],
  size: number,
  seed: number,
): WordSearchGrid | null {
  const rng = createRng(seed);
  const grid: (string | null)[][] = Array.from({ length: size }, () => Array<string | null>(size).fill(null));
  const placements: Placement[] = [];

  for (const entry of entries) {
    const len = entry.normalized.length;
    const candidates: { dr: number; dc: number; r: number; c: number }[] = [];

    for (const [dr, dc] of DIRECTIONS) {
      for (let r = 0; r < size; r++) {
        for (let c = 0; c < size; c++) {
          const endR = r + dr * (len - 1);
          const endC = c + dc * (len - 1);
          if (endR < 0 || endR >= size || endC < 0 || endC >= size) continue;
          let fits = true;
          for (let k = 0; k < len; k++) {
            const existing = grid[r + dr * k][c + dc * k];
            if (existing !== null && existing !== entry.normalized[k]) {
              fits = false;
              break;
            }
          }
          if (fits) candidates.push({ dr, dc, r, c });
        }
      }
    }

    if (candidates.length === 0) return null;
    const pick = candidates[Math.floor(rng() * candidates.length)];
    const cells: Cell[] = [];
    for (let k = 0; k < len; k++) {
      const rr = pick.r + pick.dr * k;
      const cc = pick.c + pick.dc * k;
      grid[rr][cc] = entry.normalized[k];
      cells.push([rr, cc]);
    }
    placements.push({ word: entry.word, normalized: entry.normalized, cells });
  }

  const letters = grid.map((row) => row.map((ch) => ch ?? ALPHABET[Math.floor(rng() * ALPHABET.length)]));
  return { size, letters, placements };
}

export function buildWordSearch(words: string[], requestedSize = 12): WordSearchGrid {
  const seen = new Set<string>();
  const entries = words
    .map((word) => ({ word, normalized: normalizeWord(word) }))
    .filter((e) => {
      if (e.normalized.length < 2 || seen.has(e.normalized)) return false;
      seen.add(e.normalized);
      return true;
    })
    // Las más largas primero: se ubican mejor.
    .sort((a, b) => b.normalized.length - a.normalized.length || a.normalized.localeCompare(b.normalized));

  const longest = entries[0]?.normalized.length ?? 0;
  const base = Math.max(6, Math.min(20, requestedSize), longest);
  const seed = hashString(`${entries.map((e) => e.normalized).join("|")}#${base}`);

  for (let size = base; size <= base + 6; size++) {
    for (let attempt = 0; attempt < 8; attempt++) {
      const built = tryBuild(entries, size, seed + attempt * 7919 + size);
      if (built) return built;
    }
  }
  // Último recurso (no debería ocurrir): cuadrícula vacía rellena.
  return tryBuild([], base, seed) ?? { size: base, letters: [], placements: [] };
}

/** Celdas de la línea recta entre a y b (horizontal, vertical o diagonal); null si no es recta. */
export function lineBetween(a: Cell, b: Cell): Cell[] | null {
  const dr = b[0] - a[0];
  const dc = b[1] - a[1];
  if (!(dr === 0 || dc === 0 || Math.abs(dr) === Math.abs(dc))) return null;
  const steps = Math.max(Math.abs(dr), Math.abs(dc));
  const sr = Math.sign(dr);
  const sc = Math.sign(dc);
  const cells: Cell[] = [];
  for (let k = 0; k <= steps; k++) cells.push([a[0] + sr * k, a[1] + sc * k]);
  return cells;
}

export function sameCells(a: Cell[], b: Cell[]): boolean {
  return a.length === b.length && a.every(([r, c], i) => r === b[i][0] && c === b[i][1]);
}
