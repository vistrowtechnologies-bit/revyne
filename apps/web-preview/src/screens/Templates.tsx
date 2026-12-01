// lib/features/templates/reply_templates.dart — Account → Reply templates.
import { useState } from 'react';
import { useBusiness, useTemplates } from '../store';
import { invalidate } from '../lib/query';
import * as api from '../lib/api';
import { Card, ConfirmDialog, EmptyState, Gap, GradientButton, Icon, Sheet, useToast } from '../ui';
import { ListSkeleton, LoadError } from '../widgets';
import { AppBar } from './AppBar';
import { t, useLang } from '../i18n';

/** Add or edit one template. */
export function TemplateEditor({ existing, initialBody, onClose }: { existing?: api.ReplyTemplate; initialBody?: string; onClose: () => void }) {
  useLang();
  const b = useBusiness();
  const toast = useToast();
  const [title, setTitle] = useState(existing?.title ?? '');
  const [body, setBody] = useState(existing?.body ?? initialBody ?? '');
  const [saving, setSaving] = useState(false);
  const save = async () => {
    setSaving(true);
    try {
      await api.saveTemplate(b.id, { id: existing?.id, title, body });
      invalidate('templates');
      toast(t('tpl.toast.saved'));
      onClose();
    } catch {
      toast(t('tpl.toast.saveFailed'));
      setSaving(false);
    }
  };
  return (
    <Sheet label={t('tpl.title')} onClose={onClose}>
      <h2 className="h-small">{existing ? t('tpl.edit') : t('tpl.new')}</h2>
      <div className="muted" style={{ fontSize: 'var(--fs-body)', marginTop: 4 }}>{t('tpl.hint', { name: '{name}', business: '{business}' })}</div>
      <Gap h={16} />
      <input className="input" maxLength={60} value={title} onChange={(e) => setTitle(e.target.value)} placeholder={t('tpl.namePlaceholder')} />
      <div className="counter">{title.length}/60</div>
      <textarea className="input" rows={5} maxLength={1500} value={body} onChange={(e) => setBody(e.target.value)} placeholder={t('tpl.bodyPlaceholder', { name: '{name}' })} />
      <div className="counter">{body.length}/1500</div>
      <Gap h={8} />
      <GradientButton label={t('tpl.save')} icon="bookmark_add" busy={saving} disabled={!title.trim() || !body.trim()} onClick={save} />
    </Sheet>
  );
}

export default function TemplatesScreen() {
  const b = useBusiness();
  const toast = useToast();
  useLang();
  const tp = useTemplates();
  const [edit, setEdit] = useState<api.ReplyTemplate | 'new' | null>(null);
  const [del, setDel] = useState<string | null>(null);
  const [adding, setAdding] = useState(false);

  return (
    <>
      <AppBar title={t('tpl.screenTitle')} maxWidth={680} />
      <div className="page pushed" style={{ maxWidth: 680, paddingBottom: 100 }}>
        <Gap h={8} />
        <div className="muted" style={{ fontSize: 'var(--fs-body)', padding: '0 4px 16px' }}>{t('tpl.intro')}</div>
        {tp.error ? (
          <LoadError title={t('tpl.loadError')} error={tp.error} onRetry={tp.reload} />
        ) : !tp.data ? (
          <ListSkeleton rows={4} label={t('tpl.loading')} />
        ) : (
          <>
            {tp.data.length === 0 && (
              <>
                <EmptyState icon="bookmarks" title={t('tpl.empty.title')} body={t('tpl.empty.body')} />
                <Gap h={16} />
                <button
                  className="obtn"
                  disabled={adding}
                  onClick={async () => {
                    setAdding(true);
                    try {
                      await api.addStarterTemplates(b.id);
                      await invalidate('templates');
                    } catch {
                      toast(t('tpl.toast.addFailed'));
                    } finally {
                      setAdding(false);
                    }
                  }}
                >
                  <Icon name="auto_awesome" />{t('tpl.addStarters')}
                </button>
              </>
            )}
            <div className="col" style={{ gap: 12 }}>
              {tp.data.map((x) => (
                <Card key={x.id} pad="12px 4px 14px 16px" onClick={() => setEdit(x)}>
                  <div className="row">
                    <span className="grow" style={{ fontWeight: 800, fontSize: 'var(--fs-card-title)' }}>{x.title}</span>
                    <button className="ibtn" title={t('common.delete')} onClick={(e) => { e.stopPropagation(); setDel(x.id); }}><Icon name="delete" color="var(--muted)" /></button>
                  </div>
                  <div className="muted clamp" style={{ WebkitLineClamp: 3, fontSize: 'var(--fs-body)', paddingRight: 12 }}>{x.body}</div>
                </Card>
              ))}
            </div>
          </>
        )}
      </div>
      <button className="fab-wide" onClick={() => setEdit('new')}><Icon name="add" />{t('tpl.newButton')}</button>
      {edit && <TemplateEditor existing={edit === 'new' ? undefined : edit} onClose={() => setEdit(null)} />}
      {del && (
        <ConfirmDialog
          title={t('tpl.confirmDelete.title')}
          body={t('tpl.confirmDelete.body')}
          action={t('common.delete')}
          danger
          onCancel={() => setDel(null)}
          onConfirm={async () => {
            const id = del;
            setDel(null);
            try {
              await api.deleteTemplate(id);
              invalidate('templates');
            } catch {
              toast(t('common.toast.deleteFailed'));
            }
          }}
        />
      )}
    </>
  );
}
