import { useState, useEffect, useCallback, useRef } from 'react';
import { useNavigate, useLocation, useSearchParams } from 'react-router-dom';
import {
  Loader2, Users, ArrowUp, Plus, Search, Flame, UserCheck, PenLine, ChevronUp, X, CheckCircle2,
} from 'lucide-react';
import { PostCard } from '@/components/features/feed/PostCard';
import { CommunityPostCard } from '@/components/features/feed/CommunityPostCard';
import { PostComposer } from '@/components/features/feed/PostComposer';
import { CommentSheet } from '@/components/features/feed/CommentSheet';
import { VideoFeed } from '@/components/features/feed/VideoFeed';
import { WalkthroughOverlay, shouldShowWalkthrough } from '@/components/features/onboarding/WalkthroughOverlay';
import { ErrorBanner } from '@/components/ui/ErrorBanner';
import { feedApi, profilesApi } from '@/api';
import { messagingApi, type Community } from '@/api/messaging';
import { track } from '@/lib/analytics';
import type { FeedTab } from '@/api/feed';
import type { Post } from '@/types';
import { replacePostsById, mergePostsById } from '@/lib/feedMerge';
import { OUTBOX_SYNCED } from '@/lib/offlineOutbox';

export { replacePostsById, mergePostsById };

const TAB_ROUTES: Record<string, FeedTab> = {
  '/feed': 'for_you',
  '/feed/following': 'following',
  '/feed/communities': 'communities',
  '/feed/bud-press': 'videos',
};

const NEW_POSTS_POLL_MS = 45_000;

const REMOVED_BANNER_MS = 6_000;

/** Pure helpers for card removal (block drops one card, mute drops every card
 *  showing the author — including repost rows that quote them). Unit-tested. */
export function removePostFromList(posts: Post[], postId: string): Post[] {
  return posts.filter((p) => p.id !== postId);
}

export function postShowsAuthor(p: Post, username: string): boolean {
  return (
    p.author_data?.username === username ||
    p.original_post_data?.author_data?.username === username
  );
}

export function removeAuthorFromList(posts: Post[], username: string): Post[] {
  return posts.filter((p) => !postShowsAuthor(p, username));
}

export default function Feed() {
  const navigate = useNavigate();
  const location = useLocation();
  const [activeTab, setActiveTab] = useState<FeedTab>(TAB_ROUTES[location.pathname] || 'for_you');
  const [posts, setPosts] = useState<Post[]>([]);
  const [isLoading, setIsLoading] = useState(true);
  const [isRefreshing, setIsRefreshing] = useState(false);
  const [myCommunities, setMyCommunities] = useState<Community[]>([]);
  const [commentPostId, setCommentPostId] = useState<{ postId: string; communityId?: string } | null>(null);
  const [fetchError, setFetchError] = useState<{ msg: string; reset: boolean } | null>(null);

  // Bud Press
  const [videoVariant, setVideoVariant] = useState<'fyp' | 'following'>('fyp');

  // The collapsed prompt expands IN PLACE into the full composer — no page,
  // no overlay. Works identically on phone, tablet and desktop.
  const [composerExpanded, setComposerExpanded] = useState(false);
  const composerRef = useRef<HTMLDivElement | null>(null);

  // "New posts" pill (X-style) — never auto-inserts while the user reads.
  const [newPostsCount, setNewPostsCount] = useState(0);
  const [pendingNewPosts, setPendingNewPosts] = useState<Post[]>([]);
  const feedTopRef = useRef<HTMLDivElement | null>(null);

  // Tab bar scroll-hide: hide on scroll down, show on scroll up.
  // Community tabs disappear LAST — they stay visible at higher scroll
  // offsets than the main For You / Following tabs.
  const [tabBarHidden, setTabBarHidden] = useState(false);
  const lastScrollYRef = useRef(0);

  useEffect(() => {
    let ticking = false;
    const handleScroll = () => {
      if (!ticking) {
        window.requestAnimationFrame(() => {
          const currentScrollY = window.scrollY;
          const isCommunityTab = activeTab.startsWith('community_');
          const hideThreshold = isCommunityTab ? 140 : 60;
          if (currentScrollY > lastScrollYRef.current && currentScrollY > hideThreshold) {
            setTabBarHidden(true);
          } else if (currentScrollY < lastScrollYRef.current) {
            setTabBarHidden(false);
          }
          lastScrollYRef.current = currentScrollY;
          ticking = false;
        });
        ticking = true;
      }
    };
    window.addEventListener('scroll', handleScroll, { passive: true });
    return () => window.removeEventListener('scroll', handleScroll);
  }, [activeTab]);

  const cursorRef = useRef<string | undefined>(undefined);
  const loadingPageRef = useRef(false);
  const stalePagesRef = useRef(0);
  const [hasMore, setHasMore] = useState(true);
  const observerRef = useRef<HTMLDivElement | null>(null);
  const knownIdsRef = useRef<Set<string>>(new Set());
  const postsCountRef = useRef(0);
  useEffect(() => { postsCountRef.current = posts.length; }, [posts.length]);
  // Ref mirror so removal handlers can snapshot the removed cards for undo.
  const postsRef = useRef<Post[]>([]);
  useEffect(() => { postsRef.current = posts; }, [posts]);

  // Undo banner for block/mute removals (hide uses PostCard's inline undo).
  const [removedBanner, setRemovedBanner] = useState<{
    posts: Post[]; label: string; kind: 'block' | 'mute'; username: string;
  } | null>(null);
  useEffect(() => {
    if (!removedBanner) return;
    const t = setTimeout(() => setRemovedBanner(null), REMOVED_BANNER_MS);
    return () => clearTimeout(t);
  }, [removedBanner]);

  // First-time user walkthrough (skippable, shows once after onboarding)
  const [showWalkthrough, setShowWalkthrough] = useState(false);
  const [searchParams, setSearchParams] = useSearchParams();
  useEffect(() => {
    const params = new URLSearchParams(window.location.search);
    if (params.get('walkthrough') === '1' && shouldShowWalkthrough()) {
      setShowWalkthrough(true);
      // Use React Router to clear the param
      setSearchParams((prev) => {
        const next = new URLSearchParams(prev);
        next.delete('walkthrough');
        return next;
      }, { replace: true });
    }
  }, [setSearchParams]);

  const handleRemovePost = (postId: string) => {
    const gone = postsRef.current.filter((p) => p.id === postId);
    if (gone.length > 0) {
      const username = gone[0].author_data?.username ?? 'user';
      setRemovedBanner({ posts: gone, label: `Blocked @${username}.`, kind: 'block', username });
    }
    setPosts((prev) => removePostFromList(prev, postId));
  };

  const handleRemoveAuthor = (username: string) => {
    const gone = postsRef.current.filter((p) => postShowsAuthor(p, username));
    if (gone.length > 0) {
      setRemovedBanner({ posts: gone, label: `Muted @${username}.`, kind: 'mute', username });
    }
    setPosts((prev) => removeAuthorFromList(prev, username));
  };

  const undoRemoved = async () => {
    const banner = removedBanner;
    if (!banner) return;
    setRemovedBanner(null);
    try {
      if (banner.kind === 'block') await profilesApi.unblock(banner.username);
      else await feedApi.unmuteAuthor(banner.username);
    } catch {
      /* restore the cards regardless — the undo intent wins locally */
    }
    setPosts((prev) => {
      const seen = new Set(prev.map((p) => p.id));
      const restored = banner.posts.filter((p) => !seen.has(p.id));
      restored.forEach((p) => knownIdsRef.current.add(p.id));
      return [...restored, ...prev];
    });
  };

  useEffect(() => {
    messagingApi.getCommunities()
      .then((data) => setMyCommunities(data.mine || []))
      .catch(() => {});
  }, []);

  // Deep-link: Bud Press "Create" expands the inline composer on /feed.
  useEffect(() => {
    const st = location.state as { expandComposer?: boolean } | null;
    if (st?.expandComposer && location.pathname === '/feed') {
      setComposerExpanded(true);
      requestAnimationFrame(() =>
        composerRef.current?.scrollIntoView({ behavior: 'smooth', block: 'nearest' }),
      );
    }
  }, [location]);

  const tabs: { key: FeedTab; label: string; to: string }[] = [
    { key: 'for_you', label: 'For You', to: '/feed' },
    { key: 'following', label: 'Following', to: '/feed/following' },
    { key: 'communities' as FeedTab, label: 'Communities', to: '/feed/communities' },
    { key: 'videos', label: 'Bud Press', to: '/feed/bud-press' },
  ];

  // Community sub-tab state (nested inside Communities tab)
  const [communitySubTab, setCommunitySubTab] = useState<string | null>(null);

  // Initialize community sub-tab from URL on mount
  useEffect(() => {
    const params = new URLSearchParams(window.location.search);
    const communityParam = params.get('community');
    if (communityParam) {
      setCommunitySubTab(communityParam);
    } else {
      setCommunitySubTab('all');
    }
  }, []);

  // Update URL when community sub-tab changes
  const updateCommunitySubTab = useCallback((slug: string) => {
    setCommunitySubTab(slug);
    setSearchParams((prev) => {
      const next = new URLSearchParams(prev);
      if (slug === 'all') {
        next.delete('community');
      } else {
        next.set('community', slug);
      }
      return next;
    }, { replace: true });
  }, [setSearchParams]);

  const fetchCommunityPosts = useCallback(async (slug: string, reset = false) => {
    if (loadingPageRef.current && !reset) return;
    loadingPageRef.current = true;
    const hasContent = postsCountRef.current > 0;
    if (!hasContent || !reset) setIsLoading(true);
    else setIsRefreshing(true);
    setFetchError(null);
    const c = reset ? undefined : cursorRef.current;
    try {
      const res = await feedApi.getCommunityPosts(slug, c);
      const newPosts = res.data || [];
      if (reset) {
        const seen = new Set<string>();
        const unique = newPosts.filter((p) => (seen.has(p.id) ? false : (seen.add(p.id), true)));
        setPosts(unique);
        knownIdsRef.current = seen;
      } else {
        const unseenPosts = newPosts.filter(p => !knownIdsRef.current.has(p.id));
        unseenPosts.forEach(p => knownIdsRef.current.add(p.id));
        setPosts((prev) => mergePostsById(prev, newPosts));
      }
      cursorRef.current = res.pagination?.next
        ? new URLSearchParams(res.pagination.next.split('?')[1]).get('cursor') || undefined
        : undefined;
      setHasMore(!!res.pagination?.next);
    } catch {
      if (!reset) setHasMore(false);
      setFetchError({ msg: reset ? 'Could not load community posts.' : 'Could not load more posts.', reset });
    } finally {
      loadingPageRef.current = false;
      setIsLoading(false);
      setIsRefreshing(false);
    }
  }, []);

  const fetchPosts = useCallback(async (tab: FeedTab, reset = false) => {
    if (loadingPageRef.current && !reset) return;
    loadingPageRef.current = true;
    // Silent loading: when we already have content, refresh in the background
    // (slim top bar only) instead of flashing a spinner and blanking the list.
    const hasContent = postsCountRef.current > 0;
    if (!hasContent || !reset) setIsLoading(true);
    else setIsRefreshing(true);
    setFetchError(null);

    const c = reset ? undefined : cursorRef.current;
    try {
      const res = await feedApi.getFeed(tab, c);
      const newPosts = res.data || [];
      if (reset) {
        stalePagesRef.current = 0;
        const seen = new Set<string>();
        const unique = newPosts.filter((p) => (seen.has(p.id) ? false : (seen.add(p.id), true)));
        setPosts(unique);
        knownIdsRef.current = seen;
      } else {
        const unseenPosts = newPosts.filter(p => !knownIdsRef.current.has(p.id));
        unseenPosts.forEach(p => knownIdsRef.current.add(p.id));
        // Replace overlapping rows with their fresh payloads, append the rest.
        setPosts((prev) => mergePostsById(prev, newPosts));
        // Two pages in a row with nothing new means the cursor is stuck
        // rather than the feed ending — stop instead of hammering the API.
        if (unseenPosts.length === 0) {
          stalePagesRef.current += 1;
          if (stalePagesRef.current >= 2) setHasMore(false);
        } else {
          stalePagesRef.current = 0;
        }
      }
      cursorRef.current = res.pagination?.next
        ? new URLSearchParams(res.pagination.next.split('?')[1]).get('cursor') || undefined
        : undefined;
      setHasMore(!!res.pagination?.next);
      if (reset) {
        track('feed.loaded', {
          surface: 'feed',
          properties: { feed_tab: tab, count: newPosts.length },
        });
      }
    } catch {
      // A failed continuation must not leave the observer in an automatic retry loop.
      if (!reset) setHasMore(false);
      setFetchError({
        msg: reset ? 'Could not load your feed. Check your connection.' : 'Could not load more posts.',
        reset,
      });
    } finally {
      loadingPageRef.current = false;
      setIsLoading(false);
      setIsRefreshing(false);
    }
  }, []);

  useEffect(() => {
    setActiveTab(TAB_ROUTES[location.pathname] || 'for_you');
  }, [location.pathname]);

  useEffect(() => {
    cursorRef.current = undefined;
    setPendingNewPosts([]);
    setNewPostsCount(0);
    if (activeTab !== 'communities') {
      fetchPosts(activeTab === 'videos' ? 'for_you' : activeTab, true);
    }
  }, [activeTab, fetchPosts]);

  // Queued posts publish in the background; refresh once they land so the
  // pending (clock) copy is replaced by the server post.
  useEffect(() => {
    const onSynced = () => {
      if (activeTab !== 'communities') {
        fetchPosts(activeTab === 'videos' ? 'for_you' : activeTab, true);
      }
    };
    window.addEventListener(OUTBOX_SYNCED, onSynced);
    return () => window.removeEventListener(OUTBOX_SYNCED, onSynced);
  }, [activeTab, fetchPosts]);

  // Fetch community posts when sub-tab changes
  useEffect(() => {
    if (activeTab !== 'communities') return;
    if (communitySubTab === null) return;
    fetchCommunityPosts(communitySubTab, true);
  }, [activeTab, communitySubTab, fetchCommunityPosts]);

  // Deep-link: /feed?post=:id (shared links) prepends the post and scrolls
  // it into view; notification links already clear the param first.
  useEffect(() => {
    const postId = searchParams.get('post');
    if (!postId) return;
    setSearchParams({}, { replace: true });
    feedApi.getPost(postId)
      .then((res) => {
        const post = res.data;
        if (!post) return;
        knownIdsRef.current.add(post.id);
        setPosts((prev) => (prev.some((p) => p.id === post.id) ? replacePostsById(prev, [post]) : [post, ...prev]));
        if (searchParams.get('comments') === '1') {
          setCommentPostId({ postId: post.id, communityId: post.community_id ?? undefined });
          return;
        }
        requestAnimationFrame(() => {
          requestAnimationFrame(() => {
            document.getElementById(`post-${post.id}`)?.scrollIntoView({ behavior: 'smooth', block: 'center' });
          });
        });
      })
      .catch(() => {});
  }, [searchParams, setSearchParams]);

  // ── Silent polling for fresh posts (text tabs only) ────────────────────────
  const isVideoTab = activeTab === 'videos';
  useEffect(() => {
    if (isVideoTab || activeTab === 'communities') return;
    const interval = setInterval(async () => {
      try {
        const res = await feedApi.getFeed(activeTab, undefined);
        const all = res.data || [];
        // Replace existing posts by id with the fresh payload (live metrics,
        // reaction/comment counts) while keeping new posts behind the pill.
        setPosts((prev) => replacePostsById(prev, all));
        setPendingNewPosts((prev) => replacePostsById(prev, all));
        const incoming = all.filter(p => !knownIdsRef.current.has(p.id));
        if (incoming.length > 0) {
          setPendingNewPosts(prev => {
            const seen = new Set([...prev.map(p => p.id)]);
            return [...prev, ...incoming.filter(p => !seen.has(p.id))];
          });
          setNewPostsCount(count => count + incoming.length);
        }
      } catch {}
    }, NEW_POSTS_POLL_MS);
    return () => clearInterval(interval);
  }, [activeTab, isVideoTab]);

  const showNewPosts = () => {
    const incoming = pendingNewPosts;
    setPosts(prev => [...incoming.filter(p => !prev.some(x => x.id === p.id)), ...replacePostsById(prev, incoming)]);
    incoming.forEach(p => knownIdsRef.current.add(p.id));
    setPendingNewPosts([]);
    setNewPostsCount(0);
    feedTopRef.current?.scrollIntoView({ behavior: 'smooth', block: 'start' });
  };

  useEffect(() => {
    const obs = new IntersectionObserver(
      (entries) => {
        if (entries[0].isIntersecting && hasMore && !isLoading && !isVideoTab && activeTab !== 'communities') {
          fetchPosts(activeTab, false);
        } else if (entries[0].isIntersecting && hasMore && !isLoading && activeTab === 'communities') {
          fetchCommunityPosts(communitySubTab || 'all', false);
        }
      },
      { threshold: 0.1 },
    );
    if (observerRef.current) obs.observe(observerRef.current);
    return () => obs.disconnect();
  }, [hasMore, isLoading, activeTab, isVideoTab, fetchPosts, fetchCommunityPosts, communitySubTab]);

  // After a page lands the sentinel can still be on screen (the page did not
  // fill the viewport). IntersectionObserver only fires on threshold
  // transitions, so re-check here instead of dropping the request — otherwise
  // a short page silently ends the feed.
  useEffect(() => {
    if (isLoading || !hasMore || isVideoTab || activeTab === 'communities') return;
    const el = observerRef.current;
    if (!el) return;
    const rect = el.getBoundingClientRect();
    if (rect.top > window.innerHeight + 80) return;
    const timer = setTimeout(() => {
      if (!loadingPageRef.current && hasMore) fetchPosts(activeTab, false);
    }, 80);
    return () => clearTimeout(timer);
  }, [isLoading, hasMore, activeTab, isVideoTab, posts.length, fetchPosts]);

  // ── Post impression tracking (50% visible for ≥1s, once per post) ──────────
  const activeTabRef = useRef(activeTab);
  activeTabRef.current = activeTab;
  const visibleSinceRef = useRef(new Map<string, number>());
  const firedImpressionsRef = useRef(new Set<string>());
  const impressionObserverRef = useRef<IntersectionObserver | null>(null);

  useEffect(() => {
    const obs = new IntersectionObserver((entries) => {
      for (const entry of entries) {
        const postId = (entry.target as HTMLElement).dataset.postId;
        if (!postId || firedImpressionsRef.current.has(postId)) continue;
        if (entry.intersectionRatio >= 0.5) {
          if (!visibleSinceRef.current.has(postId)) {
            visibleSinceRef.current.set(postId, Date.now());
            window.setTimeout(() => {
              const since = visibleSinceRef.current.get(postId);
              if (since && Date.now() - since >= 900) {
                firedImpressionsRef.current.add(postId);
                track('feed.post_impression', {
                  surface: 'feed',
                  object_type: 'post',
                  object_id: postId,
                  properties: { feed_tab: activeTabRef.current },
                });
              }
            }, 1000);
          }
        } else {
          visibleSinceRef.current.delete(postId);
        }
      }
    }, { threshold: [0.5] });
    impressionObserverRef.current = obs;
    return () => obs.disconnect();
  }, []);

  const registerPostCard = useCallback((el: HTMLDivElement | null) => {
    if (el?.dataset.postId) impressionObserverRef.current?.observe(el);
  }, []);

  const handleNewPost = (post: Post) => {
    knownIdsRef.current.add(post.id);
    setPosts(prev => [post, ...prev]);
    setComposerExpanded(false);
    setPendingNewPosts([]); // our own post IS the fresh content
  };

  return (
    <div className="max-w-lg lg:max-w-2xl xl:max-w-3xl mx-auto">
      {/* Tab bar */}
      <div className={`sticky top-12 lg:top-0 z-10 bg-buddy-black border-b border-buddy-surface px-4 py-3 transition-transform duration-300 ease-in-out ${tabBarHidden ? '-translate-y-full' : 'translate-y-0'}`}>
        <div className="flex gap-1 bg-buddy-surface rounded-xl p-1 overflow-x-auto scrollbar-none">
          {tabs.map((tab) => (
            <button
              key={tab.key}
              onClick={() => {
                if (tab.key !== activeTab) {
                  track('feed.tab_selected', { surface: 'feed', properties: { feed_tab: tab.key } });
                }
                navigate(tab.to);
              }}
              className={`flex items-center gap-2 px-3 py-2 rounded-full font-medium text-sm whitespace-nowrap transition-colors ${
                activeTab === tab.key
                  ? 'bg-buddy-green text-[#04241A]'
                  : 'text-buddy-text-secondary hover:text-buddy-text-primary hover:bg-buddy-surface/50'
              }`}
            >
              {tab.label}
            </button>
          ))}
        </div>
      </div>

      {activeTab === 'communities' ? (
        <>
          {/* Community sub-tabs: All Communities + individual communities */}
          <div className="sticky top-12 lg:top-0 z-10 bg-buddy-black border-b border-buddy-surface px-4 py-2 transition-transform duration-300 ease-in-out ${tabBarHidden ? '-translate-y-full' : 'translate-y-0'}">
            <div className="flex gap-0.5 bg-buddy-surface rounded-xl p-0.5 overflow-x-auto scrollbar-none">
              <button
                key="community_all"
                onClick={() => {
                  updateCommunitySubTab('all');
                  fetchCommunityPosts('all', true);
                }}
                className={`flex items-center gap-1.5 px-2 py-1.5 rounded-full font-medium text-xs whitespace-nowrap transition-colors ${
                  communitySubTab === 'all'
                    ? 'bg-buddy-green text-[#04241A]'
                    : 'text-buddy-text-secondary hover:text-buddy-text-primary hover:bg-buddy-surface/50'
                }`}
              >
                All
              </button>
              {myCommunities.map((c) => (
                <button
                  key={`community-${c.id}`}
                  onClick={() => {
                    updateCommunitySubTab(c.id);
                    fetchCommunityPosts(c.id, true);
                  }}
                  className={`flex items-center gap-1.5 px-2 py-1.5 rounded-full font-medium text-sm whitespace-nowrap transition-colors ${
                    communitySubTab === c.id
                      ? 'bg-buddy-green text-[#04241A]'
                      : 'text-buddy-text-secondary hover:text-buddy-text-primary hover:bg-buddy-surface/50'
                  }`}
                >
                  {c.group_avatar_url ? (
                    <img src={c.group_avatar_url} alt="" className="w-5 h-5 rounded-full object-cover shrink-0" />
                  ) : (
                    <div className="w-5 h-5 rounded-full bg-buddy-surface-raised flex items-center justify-center shrink-0">
                      <Users size={14} className="text-buddy-green" />
                    </div>
                  )}
                  <span className="truncate max-w-[90px]">{c.group_name || 'Community'}</span>
                </button>
              ))}
            </div>
          </div>

          {/* Community Posts Feed */}
          <div className="px-4 space-y-3 pb-8 pt-2">
            {!isLoading && fetchError && (
              <ErrorBanner
                message={fetchError.msg}
                onRetry={() => fetchCommunityPosts(communitySubTab || 'all', true)}
              />
            )}

            {posts.length === 0 && !isLoading && !fetchError && (
              <div className="text-center py-20">
                <Users size={32} className="mx-auto mb-2 opacity-50" />
                <p className="text-buddy-text-secondary text-lg">
                  {communitySubTab === 'all'
                    ? 'No community posts yet.'
                    : `No posts in this community yet.`}
                </p>
                <p className="text-buddy-text-secondary/50 text-sm mt-1">
                  Join a community or post something to get started.
                </p>
              </div>
            )}

              {posts.map((post) => {
                const communityId = post.community_id ?? undefined;
                return (
                  <div key={post.id} data-post-id={post.id} ref={registerPostCard}>
                    <CommunityPostCard
                      key={post.id}
                      post={post}
                      communityId={communityId}
                      isMember={post.is_member ?? false}
                      onComment={() => {
                        setCommentPostId({ postId: post.id, communityId: post.community_id ?? undefined });
                      }}
                      onRemove={() => {}}
                      onRemoveAuthor={() => {}}
                      onLike={(id) => {
                        if (!communityId) return;
                        setPosts((prev) =>
                          prev.map((p) => {
                            if (p.id !== id) return p;
                            const wasLiked = p.user_reaction === '💪';
                            return {
                              ...p,
                              user_reaction: wasLiked ? null : '💪',
                              reaction_counts: {
                                ...p.reaction_counts,
                                '💪': (p.reaction_counts?.['💪'] || 0) + (wasLiked ? -1 : 1),
                              },
                            };
                          })
                        );
                        messagingApi.togglePostLike(communityId, id).catch(() => {});
                      }}
                      onRepost={(id) => {
                        if (!communityId) return;
                        setPosts((prev) =>
                          prev.map((p) => {
                            if (p.id !== id) return p;
                            const wasReposted = p.is_reposted_by_me;
                            return {
                              ...p,
                              is_reposted_by_me: !wasReposted,
                              repost_count: Math.max(
                                0,
                                (p.repost_count || 0) + (wasReposted ? -1 : 1),
                              ),
                            };
                          })
                        );
                        messagingApi.repostCommunityPost(communityId, id).catch(() => {});
                      }}
                      onSave={(id) => {
                        if (!communityId) return;
                        setPosts((prev) =>
                          prev.map((p) => {
                            if (p.id !== id) return p;
                            const wasSaved = p.is_saved;
                            return {
                              ...p,
                              is_saved: !wasSaved,
                              save_count: Math.max(
                                0,
                                (p.save_count || 0) + (wasSaved ? -1 : 1),
                              ),
                            };
                          })
                        );
                        messagingApi.saveCommunityPost(communityId, id).catch(() => {});
                      }}
                      onReact={(id, reaction) => {
                        if (!communityId) return;
                        setPosts((prev) =>
                          prev.map((p) => {
                            if (p.id !== id) return p;
                            const wasReacted = p.user_reaction === reaction;
                            const counts = { ...p.reaction_counts };
                            if (wasReacted) {
                              counts[reaction] = Math.max(0, (counts[reaction] || 1) - 1);
                              if (counts[reaction] === 0) delete counts[reaction];
                            } else {
                              counts[reaction] = (counts[reaction] || 0) + 1;
                            }
                            return {
                              ...p,
                              user_reaction: wasReacted ? null : reaction,
                              reaction_counts: counts,
                            };
                          })
                        );
                        messagingApi.reactCommunityPost(communityId, id, reaction).catch(() => {});
                      }}
                    />
                  </div>
                )})}
            {isLoading && (
              <div className="flex justify-center py-8">
                <Loader2 size={24} className="animate-spin text-buddy-green" />
              </div>
            )}

            <div ref={observerRef} className="h-4" />
          </div>
        </>
      ) : activeTab === 'videos' ? (
        /* ── Bud Press — TikTok-style with FYP/Following switch ── */
        <div className="px-4 pt-3 pb-8">
          {/* Create + search row */}
          <div className="flex items-center gap-2 mb-3">
            <button
              onClick={() => navigate('/create')}
              className="flex items-center gap-1.5 px-3.5 py-2 rounded-full bg-buddy-green text-[#04241A] text-sm font-bold hover:bg-buddy-green/90 transition-colors"
              title="Create a video post"
            >
              <Plus size={16} strokeWidth={3} />
              Create
            </button>
            <button
              onClick={() => navigate('/discover')}
              className="p-2 rounded-full bg-buddy-surface text-buddy-text-secondary hover:text-buddy-green transition-colors"
              title="Discover creators and videos"
            >
              <Search size={17} />
            </button>
            <div className="ml-auto flex items-center bg-buddy-surface rounded-xl p-1">
              <button
                onClick={() => setVideoVariant('fyp')}
                className={`flex items-center gap-1 px-3 py-1.5 rounded-lg text-xs font-semibold transition-colors ${
                  videoVariant === 'fyp' ? 'bg-buddy-green text-[#04241A]' : 'text-buddy-text-secondary'
                }`}
                title="For You Page — personalised video feed"
              >
                <Flame size={13} /> For You
              </button>
              <button
                onClick={() => setVideoVariant('following')}
                className={`flex items-center gap-1 px-3 py-1.5 rounded-lg text-xs font-semibold transition-colors ${
                  videoVariant === 'following' ? 'bg-buddy-green text-[#04241A]' : 'text-buddy-text-secondary'
                }`}
                title="Videos from people you follow"
              >
                <UserCheck size={13} /> Following
              </button>
            </div>
          </div>

          <VideoFeed variant={videoVariant} />

        </div>
      ) : (
        <>
          {/* Composer: collapsed prompt expands in place — never a separate page */}
          <div className="px-4 pt-4 pb-2" ref={composerRef}>
            {composerExpanded ? (
              <div className="animate-in fade-in slide-in-from-top-2 duration-200 relative">
                <button
                  onClick={() => setComposerExpanded(false)}
                  className="absolute right-3 top-3 z-10 p-1.5 rounded-full bg-buddy-surface text-buddy-text-secondary hover:text-buddy-text-primary transition-colors"
                  title="Collapse composer"
                >
                  <ChevronUp size={16} />
                </button>
                <PostComposer
                  placeholder="Share your workout..."
                  onPost={handleNewPost}
                  onClose={() => setComposerExpanded(false)}
                />
              </div>
            ) : (
              <button
                onClick={() => {
                  setComposerExpanded(true);
                  requestAnimationFrame(() =>
                    composerRef.current?.scrollIntoView({ behavior: 'smooth', block: 'nearest' }),
                  );
                }}
                className="w-full flex items-center gap-3 px-4 py-3.5 rounded-2xl bg-buddy-surface text-buddy-text-secondary hover:bg-buddy-surface-raised transition-all hover:ring-1 hover:ring-buddy-green/30"
              >
                <span className="p-1.5 rounded-full bg-buddy-green/15 text-buddy-green">
                  <PenLine size={16} />
                </span>
                Share your workout, meal, or progress...
              </button>
            )}
          </div>

          {/* Background-refresh indicator */}
          {isRefreshing && (
            <div className="sticky top-[7.25rem] lg:top-[3.75rem] z-20 h-0.5 overflow-hidden">
              <div className="h-full w-1/3 bg-buddy-green animate-pulse" style={{ animation: 'slide 1s ease-in-out infinite alternate' }} />
            </div>
          )}

          {/* New posts pill (X-style) */}
          <div ref={feedTopRef} />
          {newPostsCount > 0 && (
            <div className="sticky top-[7.25rem] lg:top-[3.75rem] z-20 flex justify-center pointer-events-none">
              <button
                onClick={showNewPosts}
                className="pointer-events-auto -mt-2 mb-2 flex items-center gap-1.5 px-4 py-1.5 rounded-full bg-buddy-green text-[#04241A] text-xs font-bold shadow-lg shadow-buddy-green/30 hover:bg-buddy-green/90 transition-colors animate-in fade-in slide-in-from-top-2"
              >
                <ArrowUp size={13} strokeWidth={3} />
                {newPostsCount >= 10 ? '10+' : newPostsCount} new post{newPostsCount !== 1 ? 's' : ''}
              </button>
            </div>
          )}

          {/* Feed */}
          <div className="px-4 space-y-3 pb-8 pt-2">
            {!isLoading && fetchError && (
              <ErrorBanner
                message={fetchError.msg}
                onRetry={() => fetchPosts(activeTab, fetchError.reset)}
              />
            )}

            {posts.length === 0 && !isLoading && !fetchError && (
              <div className="text-center py-20">
                <p className="text-buddy-text-secondary text-lg">
                  No posts yet
                </p>
                <p className="text-buddy-text-secondary/50 text-sm mt-1">
                  Buddy up with some people to see their posts here.
                </p>
              </div>
            )}

            {posts.map((post) => (
              <div key={post.id} data-post-id={post.id} ref={registerPostCard}>
                <PostCard
                  post={post}
                  onRemove={handleRemovePost}
                  onRemoveAuthor={handleRemoveAuthor}
                  onComment={(id) => {
                    track('feed.post_opened', {
                      surface: 'feed',
                      object_type: 'post',
                      object_id: id,
                      properties: { feed_tab: activeTab, via: 'comments' },
                    });
                    setCommentPostId({ postId: id });
                  }}
                />
              </div>
            ))}

            {!hasMore && (
              <div className="flex flex-col items-center gap-3 py-8 border-t border-buddy-surface-raised">
                <p className="text-sm text-buddy-text-secondary flex items-center gap-1.5">
                  <CheckCircle2 size={16} className="text-buddy-green" /> You&apos;re all caught up
                </p>
                <button
                  onClick={() => fetchPosts(activeTab, true)}
                  disabled={isLoading}
                  className="flex items-center gap-2 px-5 py-2.5 rounded-full border border-buddy-green/40 bg-buddy-green/10 text-buddy-green text-sm font-bold hover:bg-buddy-green hover:text-[#04241A] transition-colors"
                >
                  {isLoading ? <Loader2 size={14} className="animate-spin" /> : <ArrowUp size={14} strokeWidth={3} />}
                  Load latest posts
                </button>
              </div>
            )}

            {isLoading && (
              <div className="flex justify-center py-8">
                <Loader2 size={24} className="animate-spin text-buddy-green" />
              </div>
            )}

            <div ref={observerRef} className="h-4" />
          </div>
        </>
      )}

      {removedBanner && (
        <div
          role="status"
          className="fixed bottom-20 left-1/2 -translate-x-1/2 z-40 flex items-center gap-3 pl-4 pr-2 py-2.5 rounded-xl bg-buddy-surface-raised border border-buddy-surface shadow-xl animate-in fade-in slide-in-from-bottom-2"
        >
          <span className="text-sm text-buddy-text-primary whitespace-nowrap">{removedBanner.label}</span>
          <button
            onClick={() => void undoRemoved()}
            className="text-sm font-bold text-buddy-green hover:underline px-1"
          >
            Undo
          </button>
          <button
            onClick={() => setRemovedBanner(null)}
            aria-label="Dismiss"
            className="p-1.5 rounded-lg text-buddy-text-secondary hover:text-buddy-text-primary transition-colors"
          >
            <X size={14} />
          </button>
        </div>
      )}

      {commentPostId && (
        <CommentSheet
          postId={commentPostId.postId}
          communityId={commentPostId.communityId}
          isOpen={!!commentPostId}
          onClose={() => setCommentPostId(null)}
        />
      )}

      {showWalkthrough && <WalkthroughOverlay onClose={() => setShowWalkthrough(false)} />}
    </div>
  );
}
