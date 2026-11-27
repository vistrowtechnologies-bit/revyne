// Posts page (navigation change, 27 Nov): the weekly idea, posts waiting to go out and posts on
// Google, split out of the Google profile page. Creating a post still opens Create Post, where the
// owner edits and confirms every post.
import { useState } from 'react';
import '../components/kit/kit.css';
import '../styles.google.css';
import { PageHead } from '../components/kit';
import WeeklyIdea from '../components/WeeklyIdea';
import { useBusiness, usePosts, useScheduled, useStore } from '../store';
import { invalidate } from '../lib/query';
import * as api from '../lib/api';
import { timeAgo, whenLabel } from '../lib/format';
import { Card, ConfirmDialog, EmptyState, Gap, GradientButton, Icon, StatusPill, useToast } from '../ui';
import { CardLoading } from '../widgets';

export default function PostsScreen() {
  const s = useStore();
  const b = useBusiness();
  return (
    <div className="page posts-page">
      <PageHead
        title="Posts"
        subtitle={<div className="muted" style={{ fontSize: 15, marginTop: 6 }}>Updates on your Google profile. Nothing is posted until you confirm it.</div>}
        action={b.isVerified ? <button className="btn-primary" onClick={() => s.go('new-post')}><Icon name="edit_note" />Create post</button> : undefined}
      />
      <Gap h={20} />
      {!b.isVerified ? (
        <>
          <EmptyState icon="campaign" title="Link your Google profile to post" body="Posts appear on your Google Business Profile, so RevYne needs it linked first." />
          <Gap h={12} />
          <GradientButton label="Link Google profile" icon="link" onClick={() => s.go('google')} />
        </>
      ) : (
        <div className="col" style={{ gap: 20 }}>
          <WeeklyIdea />
          <PostsSection />
        </div>
      )}
    </div>
  );
}

export function PostsSection() {
  const s = useStore();
  const toast = useToast();
  const posts = usePosts();
  const sched = useScheduled();
  const [confirm, setConfirm] = useState<{ kind: 'post' | 'sched'; id: string } | null>(null);
  const run = async () => {
    const c = confirm!;
    setConfirm(null);
    try {
      if (c.kind === 'post') await api.deletePost(c.id);
      else await api.cancelScheduled(c.id);
      invalidate(c.kind === 'post' ? 'posts' : 'scheduled', 'profile', 'activity');
    } catch (e) {
      toast((e as Error).message);
    }
  };
  return (
    <div className="col">
      <div className="hide-wide">
        <GradientButton label="Create a post" icon="edit_note" onClick={() => s.go('new-post')} />
        <Gap h={12} />
      </div>
      <div className="col post-list" style={{ gap: 12 }}>
        {(sched.data ?? []).map((x) => {
          const failed = x.status === 'failed';
          return (
            <Card key={x.id} pad="12px 4px 14px 16px" border={failed ? 'rgba(208,47,53,.35)' : 'var(--violet200)'}>
              <div className="row" style={{ gap: 8 }}>
                {failed ? (
                  <StatusPill label="Not posted" bg="var(--danger-soft)" fg="var(--danger)" dot />
                ) : (
                  <StatusPill label={x.status === 'publishing' ? 'Posting now' : 'Scheduled'} bg="var(--violet50)" fg="var(--violet700)" dot />
                )}
                <span className="grow muted ellipsis" style={{ fontSize: 13 }}>{api.postTypeLabel(x.type)} · {whenLabel(x.publishAt)}</span>
                {x.status === 'pending' && <button className="ibtn" title="Cancel" onClick={() => setConfirm({ kind: 'sched', id: x.id })}><Icon name="close" color="var(--muted)" /></button>}
              </div>
              {x.title && <div style={{ fontWeight: 800, fontSize: 16 }}>{x.title}</div>}
              <div className="clamp" style={{ WebkitLineClamp: 3, fontSize: 14.5, lineHeight: 1.45, paddingRight: 12 }}>{x.summary}</div>
              {failed && x.error && <div style={{ color: 'var(--danger)', fontSize: 13.5, marginTop: 6 }}>{x.error}</div>}
            </Card>
          );
        })}
        {posts.error ? (
          <div className="muted">{posts.error.message || "Couldn't load posts."}</div>
        ) : !posts.data ? (
          <CardLoading />
        ) : posts.data.length === 0 ? (
          <EmptyState icon="campaign" title="No posts yet" body="A weekly update or festival offer keeps your profile fresh on Google." />
        ) : (
          posts.data.map((p) => <PostCard key={p.name} post={p} onDelete={() => setConfirm({ kind: 'post', id: p.name })} />)
        )}
      </div>
      {confirm && (
        <ConfirmDialog
          title={confirm.kind === 'post' ? 'Delete this post?' : 'Cancel this scheduled post?'}
          body={confirm.kind === 'post' ? 'It will be removed from your Google profile.' : "It won't be posted on Google."}
          action={confirm.kind === 'post' ? 'Delete' : 'Cancel post'}
          danger
          onCancel={() => setConfirm(null)}
          onConfirm={run}
        />
      )}
    </div>
  );
}

function PostCard({ post: p, onDelete }: { post: api.GbpPost; onDelete: () => void }) {
  const [label, bg, fg] =
    p.state === 'LIVE' ? ['Live', 'var(--success-soft)', 'var(--success)'] : p.state === 'REJECTED' ? ['Rejected by Google', 'var(--danger-soft)', 'var(--danger)'] : ['Google is checking', 'var(--amber-soft)', 'var(--amber-ink)'];
  const [imgOk, setImgOk] = useState(true);
  return (
    <Card pad={0} className={`flat${p.searchUrl ? ' tap' : ''}`} onClick={p.searchUrl ? () => window.open(p.searchUrl!, '_blank', 'noopener') : undefined}>
      {p.photoUrl && imgOk && <img src={p.photoUrl} alt="" onError={() => setImgOk(false)} style={{ width: '100%', height: 150, objectFit: 'cover', display: 'block' }} />}
      <div style={{ padding: '12px 4px 14px 16px' }}>
        <div className="row" style={{ gap: 8 }}>
          <StatusPill label={label} bg={bg} fg={fg} dot />
          <span className="muted" style={{ fontSize: 13 }}>{api.postTypeLabel(p.type)} · {timeAgo(p.createdAt)}</span>
          <div className="grow" />
          <button className="ibtn" title="Delete" onClick={(e) => { e.stopPropagation(); onDelete(); }}><Icon name="delete" color="var(--muted)" /></button>
        </div>
        {p.title && <div style={{ fontWeight: 800, fontSize: 16 }}>{p.title}</div>}
        <div className="clamp" style={{ WebkitLineClamp: 4, fontSize: 14.5, lineHeight: 1.45, paddingRight: 12 }}>{p.summary}</div>
      </div>
    </Card>
  );
}
