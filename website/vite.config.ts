import { readFileSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
import { defineConfig, type Plugin } from 'vite';
import { DELETION_EMAIL, DELETION_TEXT_FINAL, PRODUCT_NAME } from './src/config.ts';

const path = (p: string) => fileURLToPath(new URL(p, import.meta.url));

/**
 * Tiny build-time HTML templating, so shared markup and the product name are in
 * the static HTML (readable with JavaScript off):
 *   <!--@name key="value"-->  inlines partials/name.html, filling {{key}}
 *   %PRODUCT_NAME%            the constant from src/config.ts
 *   %DELETION_CONTACT%        the deletion request address as a link, or a plain "not set up yet" line
 *   %DRAFT_NOTE%              a visible draft note until DELETION_TEXT_FINAL is true
 */
const escapeHtml = (v: string): string => v.replace(/[&<>"']/g, (c) => `&#${c.charCodeAt(0)};`);
const contact = DELETION_EMAIL
  ? `<a href="mailto:${escapeHtml(DELETION_EMAIL)}">${escapeHtml(DELETION_EMAIL)}</a>`
  : '<strong>the request address is added before the app opens</strong>';
const draft = DELETION_TEXT_FINAL ? '' : '<p class="draft" role="note">Draft text. Not final until legal review.</p>';
function html(): Plugin {
  const include = (source: string): string =>
    source.replace(/<!--@([\w-]+)((?:\s+\w+="[^"]*")*)\s*-->/g, (_m, name: string, attrs: string) => {
      let part = readFileSync(path(`./partials/${name}.html`), 'utf8');
      const vars: Record<string, string> = Object.fromEntries([...attrs.matchAll(/(\w+)="([^"]*)"/g)].map((a) => [a[1], a[2]]));
      part = part.replace(/\{\{(\w+)\}\}/g, (_x: string, key: string) => vars[key] ?? '');
      return include(part);
    });
  return {
    name: 'fmw-html',
    transformIndexHtml: {
      order: 'pre',
      handler: (source) => include(source).replaceAll('%PRODUCT_NAME%', PRODUCT_NAME).replaceAll('%DELETION_CONTACT%', contact).replaceAll('%DRAFT_NOTE%', draft),
    },
    handleHotUpdate({ file, server }) {
      if (file.includes('partials')) server.ws.send({ type: 'full-reload' });
    },
  };
}

// `npm run preview` sends the same security headers as the host, so a policy mistake shows up locally
const hosting = JSON.parse(readFileSync(path('./vercel.json'), 'utf8')) as {
  headers: { headers: { key: string; value: string }[] }[];
};
const headers = Object.fromEntries(hosting.headers[0]!.headers.map((h) => [h.key, h.value]));

export default defineConfig({
  base: './',
  plugins: [html()],
  build: { modulePreload: { polyfill: false }, rollupOptions: { input: { main: path('./index.html'), deleteAccount: path('./delete-account/index.html') } } },
  preview: { headers },
});
