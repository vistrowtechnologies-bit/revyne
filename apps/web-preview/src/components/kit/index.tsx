// Shared components (CLONE_SPEC.md section 3, build order step 1). Built on React Aria,
// so keyboard use, focus and screen-reader roles come with them. Android mirrors the
// behaviour described in each doc comment. Styles: components/kit/kit.css.
import { useEffect, useId, useRef, useState, type ReactNode } from 'react';
import { t } from '../../i18n';
import {
  Button,
  Dialog,
  DialogTrigger,
  Disclosure,
  DisclosurePanel,
  Heading,
  Input,
  Modal,
  ModalOverlay,
  Popover,
  Radio,
  RadioGroup,
  SearchField,
} from 'react-aria-components';
import { Icon } from '../../ui';
import './kit.css';

/** Spec section 8: the phone's floating pill becomes a primary button at the top right of the
 *  page header. Shown from 900 px up only; phones keep their own bar and floating actions. */
export function PageHead({ title, subtitle, action }: { title: string; subtitle?: ReactNode; action?: ReactNode }) {
  return (
    <div className="page-head">
      <div className="grow" style={{ minWidth: 0 }}>
        <h1 className="h-medium">{title}</h1>
        {subtitle}
      </div>
      {action && <div className="page-action">{action}</div>}
    </div>
  );
}

export type Option<T extends string> = { value: T; label: string; icon?: string; /** a goal reached: the icon is drawn filled and green (white when the chip is selected) */ met?: boolean };

/** Spec 7: one row of single-choice chips (filters, tabs inside a page).
 *  Arrow keys move the choice; the selected chip is filled. */
export function FilterChips<T extends string>({ label, options, value, onChange }: { label: string; options: Option<T>[]; value: T; onChange: (v: T) => void }) {
  return (
    <RadioGroup aria-label={label} orientation="horizontal" value={value} onChange={(v) => onChange(v as T)} className="kit-chips">
      {options.map((o) => (
        <Radio key={o.value} value={o.value} className="kit-chip">
          {o.icon && <Icon name={o.icon} size={18} fill={o.met} color={o.met ? 'var(--success)' : undefined} />}
          {o.label}
        </Radio>
      ))}
    </RadioGroup>
  );
}

/** Spec 8: a small funnel button with the current choice; opens a pop-over of choices
 *  anchored under it. Esc or a click outside closes it; picking a choice closes it. */
export function DateFilter<T extends string>({ title = t('common.dateFilter'), icon = 'calendar_month', options, value, onChange }: { title?: string; icon?: string; options: Option<T>[]; value: T; onChange: (v: T) => void }) {
  const [open, setOpen] = useState(false);
  const current = options.find((o) => o.value === value)?.label ?? '';
  return (
    <DialogTrigger isOpen={open} onOpenChange={setOpen}>
      <Button className="kit-filter-btn" aria-label={`${title}: ${current}`}>
        <Icon name={icon} size={18} />
        {current}
        <Icon name="expand_more" size={18} />
      </Button>
      <Popover placement="bottom end" offset={6} className="kit-popover">
        <Dialog className="kit-popover-body" aria-label={title}>
          <div className="kit-popover-title">{title}</div>
          <RadioGroup
            aria-label={title}
            value={value}
            onChange={(v) => {
              onChange(v as T);
              setOpen(false);
            }}
            className="kit-radio-list"
          >
            {options.map((o) => (
              <Radio key={o.value} value={o.value} className="kit-radio">
                <span className="grow">{o.label}</span>
                <span className="kit-radio-dot" aria-hidden />
              </Radio>
            ))}
          </RadioGroup>
        </Dialog>
      </Popover>
    </DialogTrigger>
  );
}

/** Spec 9: a section that opens in place, with an "x/y filled" counter that turns green
 *  when complete (or "x/y on" for toggles). */
export function FillSection({ icon, title, description, done, total, unit = 'filled', defaultOpen = false, children }: { icon: string; title: string; description?: string; done: number; total: number; unit?: 'filled' | 'on'; defaultOpen?: boolean; children: ReactNode }) {
  const complete = total > 0 && done >= total;
  return (
    <Disclosure className="kit-fill" defaultExpanded={defaultOpen}>
      <Heading level={3} className="kit-fill-h">
        <Button slot="trigger" className="kit-fill-head">
          <span className="kit-fill-icon"><Icon name={icon} size={22} /></span>
          <span className="grow" style={{ minWidth: 0 }}>
            <span className="kit-fill-title">{title}</span>
            {description && <span className="kit-fill-desc">{description}</span>}
          </span>
          <span className={`kit-fill-count${complete ? ' done' : ''}`}>{done}/{total} {unit === 'on' ? t('kit.on') : t('kit.filled')}</span>
          <Icon name="expand_more" size={22} style={{ transition: 'transform var(--t-fast)' }} />
        </Button>
      </Heading>
      <DisclosurePanel className="kit-fill-panel">{children}</DisclosurePanel>
    </Disclosure>
  );
}

/** Spec 10: a value that is read-only until the pencil is pressed; then it edits in place
 *  with Cancel and Save. Esc cancels, Enter saves (text). Save waits for onSave and shows
 *  its error message if it throws; nothing changes until it succeeds. */
export function FieldCard({ icon, label, value, placeholder = t('kit.notAdded'), options, onSave, maxLength = 200 }: { icon: string; label: string; value: string; placeholder?: string; options?: Option<string>[]; onSave: (v: string) => Promise<void>; maxLength?: number }) {
  const [editing, setEditing] = useState(false);
  const [draft, setDraft] = useState(value);
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const inputRef = useRef<HTMLInputElement | HTMLSelectElement>(null);
  const id = useId();
  useEffect(() => {
    if (editing) inputRef.current?.focus();
  }, [editing]);
  const start = () => {
    setDraft(value);
    setError(null);
    setEditing(true);
  };
  const cancel = () => {
    if (busy) return;
    setEditing(false);
    setError(null);
  };
  const save = async () => {
    if (busy) return;
    if (draft === value) return setEditing(false);
    setBusy(true);
    setError(null);
    try {
      await onSave(draft);
      setEditing(false);
    } catch (e) {
      setError((e as Error).message || t('kit.saveFailed'));
    } finally {
      setBusy(false);
    }
  };
  const shown = options ? options.find((o) => o.value === value)?.label ?? '' : value;
  return (
    <div className={`kit-field${editing ? ' editing' : ''}`}>
      <span className="kit-field-icon"><Icon name={icon} size={22} /></span>
      <div className="grow" style={{ minWidth: 0 }}>
        <label className="kit-field-label" htmlFor={id}>{label}</label>
        {!editing ? (
          <div className={`kit-field-value${shown ? '' : ' empty'}`}>{shown || placeholder}</div>
        ) : options ? (
          <select id={id} ref={inputRef as React.RefObject<HTMLSelectElement>} className="kit-input" value={draft} disabled={busy} onChange={(e) => setDraft(e.target.value)} onKeyDown={(e) => e.key === 'Escape' && cancel()}>
            {options.map((o) => <option key={o.value} value={o.value}>{o.label}</option>)}
          </select>
        ) : (
          <input
            id={id}
            ref={inputRef as React.RefObject<HTMLInputElement>}
            className="kit-input"
            value={draft}
            maxLength={maxLength}
            disabled={busy}
            onChange={(e) => setDraft(e.target.value)}
            onKeyDown={(e) => {
              if (e.key === 'Escape') cancel();
              if (e.key === 'Enter') save();
            }}
          />
        )}
        {error && <div className="kit-field-error" role="alert">{error}</div>}
      </div>
      {!editing ? (
        <button className="kit-icon-btn" aria-label={t('kit.editLabel', { label })} onClick={start}><Icon name="edit" size={20} /></button>
      ) : (
        <div className="kit-field-actions">
          <button className="kit-icon-btn" aria-label={t('common.cancel')} onClick={cancel} disabled={busy}><Icon name="close" size={20} /></button>
          <button className="kit-icon-btn save" aria-label={t('common.save')} onClick={save} disabled={busy}>
            {busy ? <span className="spinner" style={{ width: 16, height: 16, borderWidth: 2 }} /> : <Icon name="check" size={20} />}
          </button>
        </div>
      )}
    </div>
  );
}

/** Spec 11: pick one item from a long list (country, language) with a search box.
 *  A centred dialog on desktop, a bottom sheet on phones (same CSS as Sheet). */
export function SearchPicker<T extends string>({ title, options, value, onPick, onClose, searchLabel = t('common.search') }: { title: string; options: (Option<T> & { hint?: string })[]; value?: T; onPick: (v: T) => void; onClose: () => void; searchLabel?: string }) {
  const [q, setQ] = useState('');
  const term = q.trim().toLowerCase();
  const shown = term ? options.filter((o) => o.label.toLowerCase().includes(term) || (o.hint ?? '').toLowerCase().includes(term)) : options;
  return (
    <ModalOverlay className="scrim" isOpen isDismissable onOpenChange={(o) => !o && onClose()}>
      <Modal className="sheet-modal">
        <Dialog className="sheet kit-picker" aria-label={title}>
          <div className="handle" />
          <div className="row kit-picker-head">
            <Heading slot="title" className="h-small grow" style={{ margin: 0 }}>{title}</Heading>
            <button className="kit-icon-btn" aria-label={t('common.close')} onClick={onClose}><Icon name="close" size={20} /></button>
          </div>
          <SearchField aria-label={searchLabel} value={q} onChange={setQ} className="kit-search" autoFocus>
            <Icon name="search" size={20} color="var(--outline)" />
            <Input placeholder={searchLabel} className="kit-search-input" />
          </SearchField>
          <div className="kit-picker-list" role="listbox" aria-label={title}>
            {shown.length === 0 ? (
              <div className="muted" style={{ padding: 16, textAlign: 'center' }}>{t('kit.noMatch', { q })}</div>
            ) : (
              shown.map((o) => (
                <button key={o.value} role="option" aria-selected={o.value === value} className={`kit-picker-item${o.value === value ? ' on' : ''}`} onClick={() => onPick(o.value)}>
                  {o.icon && <Icon name={o.icon} size={20} />}
                  <span className="grow">{o.label}</span>
                  {o.hint && <span className="muted" style={{ fontSize: 'var(--fs-chip)' }}>{o.hint}</span>}
                  {o.value === value && <Icon name="check" size={20} color="var(--violet)" />}
                </button>
              ))
            )}
          </div>
        </Dialog>
      </Modal>
    </ModalOverlay>
  );
}
