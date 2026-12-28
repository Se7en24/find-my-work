// Categories manager (SA-80 to SA-85) over admin_list_categories and admin_upsert_category. The slug never changes; categories are hidden, never deleted.
import { listCategories, upsertCategory, type CategoryItem } from '../api';
import { T } from '../lib/copy';
import { clear, el, chip } from '../lib/dom';
import { actionMessage } from '../lib/errors';
import { checkLabel, checkSlug, slugFromName } from '../lib/mask';
import { button, emptyState, errorPanel, field, openDialog, pageHead, skeleton, textInput, type Ctx } from '../ui/common';

export function mountCategories(ctx: Ctx): () => void {
  let items: CategoryItem[] = [];
  let status: 'loading' | 'ready' | 'error' = 'loading';
  let disposed = false;
  const working = new Set<string>();

  const addBtn = button(T.catAdd, () => openAdd(), { kind: 'primary' });
  const head = pageHead(T.catTitle, () => void load(), addBtn);
  const body = el('div', { class: 'page-body' });
  ctx.main.append(head.root, body);

  async function load(): Promise<void> {
    if (ctx.role !== 'admin') { status = 'ready'; items = []; draw(); return; }
    if (status !== 'ready') { status = 'loading'; draw(); }
    head.setRefreshing(true);
    const r = await ctx.guard(() => listCategories(), { consequential: false });
    head.setRefreshing(false);
    if (disposed) return;
    if (!r.ok) { if (status !== 'ready') { status = 'error'; draw(); } return; }
    items = [...r.value].sort((a, b) => a.sort_order - b.sort_order || a.slug.localeCompare(b.slug));
    status = 'ready';
    head.setUpdated(Date.now());
    draw();
  }

  function draw(): void {
    clear(body);
    head.summary.textContent = '';
    addBtn.hidden = ctx.role !== 'admin';
    if (ctx.role !== 'admin') { body.append(el('div', { class: 'panel' }, el('p', { text: T.auditRoleOnly }))); return; }
    if (status === 'loading') { body.append(skeleton()); return; }
    if (status === 'error') { body.append(errorPanel(T.errPage, () => void load())); return; }
    if (!items.length) { body.append(emptyState(T.catTitle, '')); return; }
    head.summary.textContent = T.catSummary(items.length);
    const table = el('table', { class: 'table' },
      el('caption', { class: 'sr-only', text: T.catTitle }),
      el('thead', {}, el('tr', {}, ...[T.catColOrder, T.catColName, T.catColSlug, T.catColStatus, T.catColUsed, T.catColActions].map((h) => el('th', { text: h, attrs: { scope: 'col' } })))));
    const tb = el('tbody');
    for (const c of items) {
      const busy = working.has(c.slug);
      const used = c.jobs_count + c.seekers_count === 0 ? T.catNotUsed : T.catUsed(c.jobs_count, c.seekers_count);
      tb.append(el('tr', { attrs: { 'data-slug': c.slug } },
        el('td', { class: 'num', text: String(c.sort_order) }),
        el('th', { attrs: { scope: 'row' }, text: c.label_en }),
        el('td', {}, el('code', { text: c.slug })),
        el('td', {}, c.is_active ? chip('success', T.catShown) : chip('info', T.catHidden, 'lock')),
        el('td', { text: used }),
        el('td', {}, el('div', { class: 'actions' },
          button(T.catRename, () => openRename(c), { kind: 'secondary', label: T.catRenameFor(c.label_en), disabled: busy }),
          c.slug === 'other' ? el('span', { class: 'sub', text: T.catAlwaysShown })
            : c.is_active ? button(T.catHide, () => openHide(c), { kind: 'secondary', label: T.catHideFor(c.label_en), disabled: busy })
              : button(T.catShow, () => void setActive(c, true), { kind: 'secondary', label: T.catShowFor(c.label_en), disabled: busy })))));
    }
    table.append(tb);
    body.append(el('div', { class: 'table-wrap', attrs: { tabindex: '0', role: 'region', 'aria-label': T.catTitle } }, table), el('p', { class: 'hint', text: T.catReorderNA }));
  }

  function serverMessage(code: string, detail: string): string {
    if (code === 'INVALID_SLUG') return T.catSlugBad;
    if (code === 'INVALID_LABEL') return T.catNameBad;
    if (code === 'INVALID_STATE') return T.errInvalidState;
    return actionMessage(code as never, detail);
  }

  function openAdd(): void {
    const name = textInput({ maxlength: 40 });
    const nf = field(T.catAddName, name);
    const slug = textInput({ maxlength: 40 });
    const sf = field(T.catAddSlug, slug, T.catSlugWarn);
    const see = el('p', { class: 'hint' });
    const msg = el('p', { class: 'field-error', attrs: { role: 'alert' } });
    let slugEdited = false;
    name.addEventListener('input', () => { if (!slugEdited) slug.value = slugFromName(name.value); see.textContent = name.value.trim() ? T.catSeekersSee(name.value.trim()) : ''; });
    slug.addEventListener('input', () => { slugEdited = true; });
    openDialog({
      title: T.catAdd,
      build(b, h) {
        b.append(nf.root, sf.root, see, msg, el('div', { class: 'dialog-actions' }, button(T.cancel, () => h.close(), { kind: 'secondary' }), button(T.catAddConfirm, () => void submit(h), { kind: 'primary', id: 'cat-add-confirm' })));
        for (const i of [name, slug]) i.addEventListener('keydown', (e) => { if (e.key === 'Enter') { e.preventDefault(); void submit(h); } });
      },
      focus: () => name,
    });
    async function submit(h: { close(): void; setBusy(b: boolean): void }): Promise<void> {
      nf.error.textContent = ''; sf.error.textContent = ''; msg.textContent = '';
      const label = name.value.trim();
      const s = slug.value.trim();
      if (!checkLabel(label)) { nf.error.textContent = T.catNameBad; return; }
      if (items.some((c) => c.label_en.toLowerCase() === label.toLowerCase())) { nf.error.textContent = T.catNameTaken; return; }
      if (!checkSlug(s)) { sf.error.textContent = T.catSlugBad; return; }
      // the server upserts: an existing slug would be renamed, so a duplicate is refused here
      if (items.some((c) => c.slug === s)) { sf.error.textContent = T.catSlugTaken; return; }
      h.setBusy(true);
      const r = await ctx.guard(() => upsertCategory(s, label, null, true), { consequential: true });
      if (disposed) return;
      if (!r.ok) { h.setBusy(false); msg.textContent = serverMessage(r.error.apiCode, r.error.detail); return; }
      h.close();
      ctx.announce(T.catAddDone(label));
      void load();
    }
  }

  function openRename(c: CategoryItem): void {
    const name = textInput({ maxlength: 40 });
    name.value = c.label_en;
    const nf = field(T.catRenameNew, name, `${T.catColSlug}: ${c.slug}. ${T.catSlugFixedAlways}`);
    const msg = el('p', { class: 'field-error', attrs: { role: 'alert' } });
    openDialog({
      title: T.catRenameFor(c.label_en),
      build(b, h) {
        b.append(nf.root, msg, el('div', { class: 'dialog-actions' }, button(T.cancel, () => h.close(), { kind: 'secondary' }), button(T.catRenameConfirm, () => void submit(h), { kind: 'primary', id: 'cat-rename-confirm' })));
        name.addEventListener('keydown', (e) => { if (e.key === 'Enter') { e.preventDefault(); void submit(h); } });
      },
      focus: () => { name.select(); return name; },
    });
    async function submit(h: { close(): void; setBusy(b: boolean): void }): Promise<void> {
      nf.error.textContent = ''; msg.textContent = '';
      const label = name.value.trim();
      if (!checkLabel(label)) { nf.error.textContent = T.catNameBad; return; }
      if (items.some((x) => x.slug !== c.slug && x.label_en.toLowerCase() === label.toLowerCase())) { nf.error.textContent = T.catNameTaken; return; }
      h.setBusy(true);
      const r = await ctx.guard(() => upsertCategory(c.slug, label, null, null), { consequential: true });
      if (disposed) return;
      if (!r.ok) { h.setBusy(false); msg.textContent = serverMessage(r.error.apiCode, r.error.detail); return; }
      h.close();
      ctx.announce(T.catRenameDone(label));
      void load();
    }
  }

  function openHide(c: CategoryItem): void {
    const msg = el('p', { class: 'field-error', attrs: { role: 'alert' } });
    openDialog({
      title: T.catHideFor(c.label_en),
      build(b, h) {
        b.append(el('p', { text: T.catHideConfirm(c.label_en, c.jobs_count, c.seekers_count) }), msg,
          el('div', { class: 'dialog-actions' }, button(T.cancel, () => h.close(), { kind: 'secondary' }),
            button(T.catHideButton, () => {
              h.setBusy(true);
              void setActive(c, false).then((err) => { if (err) { h.setBusy(false); msg.textContent = err; } else h.close(); });
            }, { kind: 'danger', id: 'cat-hide-confirm' })));
      },
    });
  }

  /** Returns an error message, or null on success. Every category change asks for a fresh code (SA-08). */
  async function setActive(c: CategoryItem, active: boolean): Promise<string | null> {
    if (working.has(c.slug)) return null;
    working.add(c.slug);
    if (active) draw();
    const r = await ctx.guard(() => upsertCategory(c.slug, c.label_en, null, active), { consequential: true });
    working.delete(c.slug);
    if (disposed) return null;
    if (!r.ok) { const m = serverMessage(r.error.apiCode, r.error.detail); if (active) { ctx.announce(m, 'alert'); draw(); } return m; }
    ctx.announce(active ? T.catShowDone(c.label_en) : T.catHideDone(c.label_en));
    await load();
    return null;
  }

  void load();
  return () => { disposed = true; };
}
