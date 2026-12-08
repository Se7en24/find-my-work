import { readFileSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
import { defineConfig, type Plugin } from 'vite';
import { PRODUCT_NAME } from './src/config.ts';

const path = (p: string) => fileURLToPath(new URL(p, import.meta.url));

/**
 * Tiny build-time HTML templating, so shared markup and the product name are in
 * the static HTML (readable with JavaScript off):
 *   <!--@name key="value"-->  inlines partials/name.html, filling {{key}}
 *   %PRODUCT_NAME%            the constant from src/config.ts
 */
function html(): Plugin {
  const include = (source: string): string =>
    source.replace(/<!--@([\w-]+)((?:\s+\w+="[^"]*")*)\s*-->/g, (_m, name: string, attrs: string) => {
      let part = readFileSync(path(`./partials/${name}.html`), 'utf8');
      const vars = Object.fromEntries([...attrs.matchAll(/(\w+)="([^"]*)"/g)].map((a) => [a[1], a[2]]));
      part = part.replace(/\{\{(\w+)\}\}/g, (_x, key: string) => vars[key] ?? '');
      return include(part);
    });
  return {
    name: 'fmw-html',
    transformIndexHtml: {
      order: 'pre',
      handler: (source) => include(source).replaceAll('%PRODUCT_NAME%', PRODUCT_NAME),
    },
    handleHotUpdate({ file, server }) {
      if (file.includes('partials')) server.ws.send({ type: 'full-reload' });
    },
  };
}

export default defineConfig({
  base: './',
  plugins: [html()],
  build: {
    modulePreload: { polyfill: false },
    rolldownOptions: {
      input: {
        index: path('./index.html'),
        a: path('./a/index.html'),
        b: path('./b/index.html'),
        c: path('./c/index.html'),
      },
    },
  },
});
