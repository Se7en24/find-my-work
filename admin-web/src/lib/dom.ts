// The only way the site puts text on the page. Everything goes through textContent / text nodes (SA-23):
// innerHTML, outerHTML, insertAdjacentHTML, eval, new Function and document.write are banned by a source-scan test.

type Child = Node | string | null | undefined | false;

export interface ElProps {
  class?: string;
  text?: string;
  id?: string;
  attrs?: Record<string, string | number | boolean | null | undefined>;
  on?: Partial<{ [K in keyof HTMLElementEventMap]: (ev: HTMLElementEventMap[K]) => void }>;
}

export function el<K extends keyof HTMLElementTagNameMap>(tag: K, props: ElProps = {}, ...children: Child[]): HTMLElementTagNameMap[K] {
  const node = document.createElement(tag);
  if (props.class) node.className = props.class;
  if (props.id) node.id = props.id;
  if (props.text !== undefined) node.textContent = props.text;
  if (props.attrs) {
    for (const [k, v] of Object.entries(props.attrs)) {
      if (v === null || v === undefined || v === false) continue;
      node.setAttribute(k, v === true ? '' : String(v));
    }
  }
  if (props.on) {
    for (const [k, fn] of Object.entries(props.on)) node.addEventListener(k, fn as EventListener);
  }
  append(node, children);
  return node;
}

export function append(parent: Node, children: Child[]): void {
  for (const c of children) {
    if (c === null || c === undefined || c === false) continue;
    parent.appendChild(typeof c === 'string' ? document.createTextNode(c) : c);
  }
}

export function clear(node: Node): void {
  while (node.firstChild) node.removeChild(node.firstChild);
}

export function replaceChildren(node: Node, ...children: Child[]): void {
  clear(node);
  append(node, children);
}

const SVG_NS = 'http://www.w3.org/2000/svg';

/** Small inline icons, built with the DOM API. Always paired with a word by the caller; hidden from assistive tech. */
export type IconName = 'alert' | 'check' | 'info' | 'lock' | 'clock' | 'x';
const PATHS: Record<IconName, string> = {
  alert: 'M12 3 2 20h20L12 3Zm0 6v6m0 3v.5',
  check: 'M4 12.5 9.5 18 20 6.5',
  info: 'M12 3a9 9 0 1 0 0 18 9 9 0 0 0 0-18Zm0 8v6m0-9.5v.5',
  lock: 'M6 11h12v9H6v-9Zm3 0V8a3 3 0 0 1 6 0v3',
  clock: 'M12 3a9 9 0 1 0 0 18 9 9 0 0 0 0-18Zm0 4.5V12l3 2',
  x: 'M6 6l12 12M18 6 6 18',
};

export function icon(name: IconName): SVGSVGElement {
  const svg = document.createElementNS(SVG_NS, 'svg');
  svg.setAttribute('viewBox', '0 0 24 24');
  svg.setAttribute('width', '16');
  svg.setAttribute('height', '16');
  svg.setAttribute('aria-hidden', 'true');
  svg.setAttribute('focusable', 'false');
  svg.setAttribute('class', 'icon');
  const p = document.createElementNS(SVG_NS, 'path');
  p.setAttribute('d', PATHS[name]);
  p.setAttribute('fill', 'none');
  p.setAttribute('stroke', 'currentColor');
  p.setAttribute('stroke-width', '2');
  p.setAttribute('stroke-linecap', 'round');
  p.setAttribute('stroke-linejoin', 'round');
  svg.appendChild(p);
  return svg;
}

/** A status chip: icon plus word, never colour alone. */
export function chip(kind: 'success' | 'warning' | 'danger' | 'info', word: string, ic?: IconName): HTMLSpanElement {
  const defaultIcon: IconName = kind === 'success' ? 'check' : kind === 'info' ? 'info' : 'alert';
  return el('span', { class: `chip chip-${kind}` }, icon(ic ?? defaultIcon), word);
}
