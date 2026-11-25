// Minimal Node typings for the test and tooling code only (the @types/node package is not on the approved list).
declare module 'node:fs' {
  export function readFileSync(path: string, enc: 'utf8'): string;
  export function readFileSync(path: string): Uint8Array;
  export function existsSync(path: string): boolean;
  export function readdirSync(path: string): string[];
  export function statSync(path: string): { isDirectory(): boolean; size: number };
  export function writeFileSync(path: string, data: string | Uint8Array): void;
  export function mkdirSync(path: string, o?: { recursive?: boolean }): void;
}
declare module 'node:path' {
  export function join(...p: string[]): string;
  export function resolve(...p: string[]): string;
  export function dirname(p: string): string;
  export function extname(p: string): string;
  export const sep: string;
}
declare module 'node:url' {
  export function fileURLToPath(u: string | URL): string;
}
declare module 'node:crypto' {
  export function createHmac(alg: string, key: Uint8Array): { update(d: Uint8Array): { digest(): Uint8Array } };
}
declare module 'node:child_process' {
  export function execSync(cmd: string, o?: { encoding?: 'utf8'; cwd?: string; env?: Record<string, string | undefined>; stdio?: unknown[] }): string;
  export function spawn(cmd: string, args: string[], o?: { cwd?: string; env?: Record<string, string | undefined>; stdio?: unknown; shell?: boolean }): { on(ev: string, fn: (...a: unknown[]) => void): void; kill(): void; pid?: number };
}
declare module 'node:module' {
  export function createRequire(u: string | URL): (id: string) => unknown;
}
declare const process: { cwd(): string; env: Record<string, string | undefined>; platform: string; argv: string[]; exit(code?: number): never; on(ev: string, fn: (...a: unknown[]) => void): void };
declare class Buffer extends Uint8Array {
  static alloc(n: number): Buffer;
  static from(a: number[] | string | Uint8Array, enc?: string): Buffer;
  writeBigUInt64BE(v: bigint, o?: number): number;
  readUInt32BE(o: number): number;
  toString(enc?: string): string;
}
interface ImportMeta { url: string }
