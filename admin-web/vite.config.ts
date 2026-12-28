import { defineConfig, loadEnv, type Plugin } from 'vite';
import { securityHeaders, headersFile } from './build/csp.ts';
import { assertCleanBundle, assertCleanEnv } from './build/guard.ts';


function hardening(supabaseUrl: string): Plugin {
  return {
    name: 'fmw-hardening',
    // Fails the build if a service-role key could be in any emitted file (SA-20). Also writes the _headers file for static hosts.
    generateBundle(_o, bundle) {
      const files: Record<string, string> = {};
      for (const [name, item] of Object.entries(bundle)) {
        if (item.type === 'chunk') files[name] = item.code;
        else if (typeof item.source === 'string') files[name] = item.source;
      }
      assertCleanBundle(files);
      this.emitFile({ type: 'asset', fileName: '_headers', source: headersFile(supabaseUrl) });
    },
  };
}

export default defineConfig(({ mode, command }) => {
  const env = loadEnv(mode, process.cwd(), 'VITE_');
  const merged: Record<string, string | undefined> = { ...env };
  for (const [k, v] of Object.entries(process.env)) if (k.startsWith('VITE_')) merged[k] = v;
  assertCleanEnv(merged);
  const url = merged.VITE_SUPABASE_URL ?? 'http://127.0.0.1:54321';
  const dev = command === 'serve';
  return {
    base: './',
    plugins: [hardening(url)],
    build: {
      target: 'es2022',
      assetsInlineLimit: 0,
      cssCodeSplit: false,
      modulePreload: { polyfill: false },
      sourcemap: false,
    },
    server: { host: '127.0.0.1', port: 5173, headers: securityHeaders(url, { dev }) },
    preview: { host: '127.0.0.1', port: 4173, strictPort: true, headers: securityHeaders(url) },
  };
});
