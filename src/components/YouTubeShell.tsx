import React, { useMemo, useState } from 'react';
import {
  Bell,
  Bookmark,
  Cast,
  Clock,
  Compass,
  Copy,
  Download,
  Flame,
  Gamepad2,
  History,
  Home,
  Library,
  ListPlus,
  Mic,
  MoreVertical,
  Pause,
  Play,
  PlaySquare,
  Radio,
  Search,
  Settings,
  Share2,
  SlidersHorizontal,
  Sparkles,
  ThumbsUp,
  Tv,
  X,
} from 'lucide-react';
import { useYTLite } from '../context/YTLiteContext';
import {
  FEED_CHIPS,
  SAMPLE_POSTS,
  SAMPLE_SHORTS,
  SAMPLE_VIDEOS,
} from '../data/mockCatalog';
import { TabId, VideoItem } from '../types/ytlite';
import { ShortsView } from './ShortsView';
import { VideoPlayerView } from './VideoPlayerView';

interface YouTubeShellProps {
  onOpenSettings: () => void;
}

export const YouTubeShell: React.FC<YouTubeShellProps> = ({ onOpenSettings }) => {
  const { settings, t, showToast, isRtl } = useYTLite();

  const [activeTab, setActiveTab] = useState<TabId>(
    settings.activeTabs.includes(settings.startupTab)
      ? settings.startupTab
      : settings.activeTabs[0] || 'home'
  );
  const [selectedChip, setSelectedChip] = useState('All');
  const [searchOpen, setSearchOpen] = useState(false);
  const [searchQuery, setSearchQuery] = useState('');
  const [activeVideo, setActiveVideo] = useState<VideoItem | null>(null);
  const [isMinimized, setIsMinimized] = useState(false);
  const [miniPlaying, setMiniPlaying] = useState(true);
  const [menuVideoId, setMenuVideoId] = useState<string | null>(null);

  const effectiveTab: TabId = settings.shortsOnlyMode ? 'shorts' : activeTab;

  const filteredVideos = useMemo(() => {
    return SAMPLE_VIDEOS.filter((v) => {
      if (settings.noAds && v.isAd) return false;
      if (settings.removeMixPlaylists && v.isMix) return false;
      if (settings.removeLiveVids && v.isLive && effectiveTab === 'home') return false;
      if (effectiveTab === 'subscriptions' && !v.isSubscribed) return false;
      if (selectedChip === 'Live' && !v.isLive) return false;
      if (
        selectedChip !== 'All' &&
        selectedChip !== 'Live' &&
        selectedChip !== 'Recently uploaded' &&
        v.category !== selectedChip
      ) {
        return false;
      }
      if (searchQuery.trim()) {
        const q = searchQuery.toLowerCase();
        return (
          v.title.toLowerCase().includes(q) ||
          v.channel.toLowerCase().includes(q) ||
          v.category.toLowerCase().includes(q)
        );
      }
      return true;
    });
  }, [
    settings.noAds,
    settings.removeMixPlaylists,
    settings.removeLiveVids,
    effectiveTab,
    selectedChip,
    searchQuery,
  ]);

  const showShortsShelf = useMemo(() => {
    if (effectiveTab === 'subscriptions') {
      return !settings.hideShorts || settings.keepSubsShorts;
    }
    return !settings.hideShorts && !settings.removeHorizontalFeeds && selectedChip === 'All' && !searchQuery;
  }, [
    effectiveTab,
    settings.hideShorts,
    settings.keepSubsShorts,
    settings.removeHorizontalFeeds,
    selectedChip,
    searchQuery,
  ]);

  const formatDuration = (sec: number) => {
    const m = Math.floor(sec / 60);
    const s = sec % 60;
    return `${m}:${s.toString().padStart(2, '0')}`;
  };

  const tabMeta: Record<TabId, { label: string; icon: React.ReactNode }> = {
    home: { label: t('FEwhat_to_watch', 'Home'), icon: <Home className="w-5 h-5" /> },
    explore: { label: t('FEexplore', 'Explore'), icon: <Compass className="w-5 h-5" /> },
    shorts: { label: t('FEshorts', 'Shorts'), icon: <Flame className="w-5 h-5" /> },
    subscriptions: { label: t('FEsubscriptions', 'Subscriptions'), icon: <PlaySquare className="w-5 h-5" /> },
    library: { label: t('FElibrary', 'You'), icon: <Library className="w-5 h-5" /> },
  };

  const shellBg = settings.oledTheme ? 'bg-black' : 'bg-[#0f0f0f]';
  const navBg = settings.oledTheme ? 'bg-black/95 border-zinc-900' : 'bg-[#0f0f0f]/95 border-white/10';
  const cardBg = settings.oledTheme ? 'bg-zinc-950 border-zinc-900' : 'bg-[#18181b] border-white/10';

  const openVideo = (video: VideoItem) => {
    setActiveVideo(video);
    setIsMinimized(false);
    setMiniPlaying(true);
  };

  return (
    <div
      dir={isRtl ? 'rtl' : 'ltr'}
      className={`relative flex flex-col h-full ${shellBg} text-white overflow-hidden`}
    >
      {/* Full Watch View when active & not minimized */}
      {activeVideo && !isMinimized ? (
        <VideoPlayerView
          video={activeVideo}
          onSelectVideo={openVideo}
          onMinimize={() => setIsMinimized(true)}
          onClose={() => {
            setActiveVideo(null);
            setIsMinimized(false);
          }}
        />
      ) : (
        <>
          {/* Navbar */}
          {!settings.shortsOnlyMode && (
            <header
              className={`${
                settings.stickyNavbar ? 'sticky top-0 z-30' : 'relative z-20'
              } backdrop-blur-md border-b ${navBg}`}
            >
              <div className="flex items-center justify-between px-4 h-13 gap-2">
                {!searchOpen ? (
                  <>
                    {/* Brand / Logo */}
                    <div className="flex items-center gap-2 min-w-0">
                      {!settings.noYTLogo && (
                        <div className="flex items-center gap-2">
                          <img src="/assets/icon.png" alt="YouTube Plus" className="w-7 h-7 rounded-lg" />
                          <span className="font-bold text-base tracking-tight text-white">
                            {settings.premiumYTLogo ? 'Premium' : 'YouTube'}
                          </span>
                          <span className="text-[10px] font-semibold px-1.5 py-0.5 rounded bg-[#E36678]/20 text-[#ff93a3] border border-[#E36678]/30">
                            +
                          </span>
                        </div>
                      )}
                    </div>

                    {/* Right Navigation Buttons */}
                    <div className="flex items-center gap-1">
                      {!settings.noCast && (
                        <button
                          onClick={() => showToast('Cast devices unavailable in web preview', true)}
                          className="p-2 rounded-full hover:bg-white/10 text-zinc-200"
                          title="Cast"
                        >
                          <Cast className="w-4.5 h-4.5" />
                        </button>
                      )}
                      {!settings.noNotifsButton && (
                        <button
                          onClick={() => showToast('No new notifications', true)}
                          className="p-2 rounded-full hover:bg-white/10 text-zinc-200 relative"
                          title={t('FEnotifications_inbox', 'Notifications')}
                        >
                          <Bell className="w-4.5 h-4.5" />
                          <span className="absolute top-2 right-2 w-1.5 h-1.5 rounded-full bg-[#E36678]" />
                        </button>
                      )}
                      {!settings.noSearchButton && (
                        <button
                          onClick={() => setSearchOpen(true)}
                          className="p-2 rounded-full hover:bg-white/10 text-zinc-200"
                          title={t('Search', 'Search')}
                        >
                          <Search className="w-4.5 h-4.5" />
                        </button>
                      )}
                      {!settings.noVoiceSearchButton && (
                        <button
                          onClick={() => showToast('Voice search ready', true)}
                          className="p-2 rounded-full hover:bg-white/10 text-zinc-200"
                          title="Voice search"
                        >
                          <Mic className="w-4.5 h-4.5" />
                        </button>
                      )}
                      <button
                        onClick={onOpenSettings}
                        className="ml-1 flex items-center gap-1.5 px-2.5 py-1.5 rounded-full bg-[#E36678]/15 hover:bg-[#E36678]/25 border border-[#E36678]/40 text-xs font-semibold text-[#ff93a3] lg:hidden"
                      >
                        <SlidersHorizontal className="w-3.5 h-3.5" />
                        <span>YTLite</span>
                      </button>
                    </div>
                  </>
                ) : (
                  <div className="flex items-center gap-2 w-full">
                    <div className="relative flex-1">
                      <Search className="w-4 h-4 text-zinc-400 absolute left-3 top-1/2 -translate-y-1/2" />
                      <input
                        type="text"
                        autoFocus
                        value={searchQuery}
                        onChange={(e) => setSearchQuery(e.target.value)}
                        placeholder={
                          settings.noSearchHistory
                            ? 'Search (history hidden)'
                            : 'Search YouTube Plus...'
                        }
                        className="w-full bg-white/10 border border-white/15 rounded-full pl-9 pr-8 py-1.5 text-xs text-white placeholder:text-zinc-400 focus:outline-none focus:border-[#E36678]"
                      />
                      {searchQuery && (
                        <button
                          onClick={() => setSearchQuery('')}
                          className="absolute right-2.5 top-1/2 -translate-y-1/2 text-zinc-400 hover:text-white"
                        >
                          <X className="w-3.5 h-3.5" />
                        </button>
                      )}
                    </div>
                    <button
                      onClick={() => {
                        setSearchOpen(false);
                        setSearchQuery('');
                      }}
                      className="text-xs font-medium text-zinc-300 hover:text-white px-2"
                    >
                      {t('Cancel', 'Cancel')}
                    </button>
                  </div>
                )}
              </div>

              {/* Search History Pills (hidden when noSearchHistory is ON) */}
              {searchOpen && !settings.noSearchHistory && !searchQuery && (
                <div className="flex items-center gap-1.5 px-4 pb-2.5 overflow-x-auto">
                  <History className="w-3.5 h-3.5 text-zinc-500 shrink-0" />
                  {['SponsorBlock', 'OLED', 'Tokyo 4K', 'Swift'].map((term) => (
                    <button
                      key={term}
                      onClick={() => setSearchQuery(term)}
                      className="px-2.5 py-1 rounded-full bg-white/10 hover:bg-white/15 text-[11px] text-zinc-300 shrink-0"
                    >
                      {term}
                    </button>
                  ))}
                </div>
              )}

              {/* Subbar Filter Chips */}
              {!settings.noSubbar && (effectiveTab === 'home' || effectiveTab === 'explore') && (
                <div className="flex items-center gap-2 px-4 py-2 overflow-x-auto border-t border-white/5">
                  {FEED_CHIPS.map((chip) => (
                    <button
                      key={chip}
                      onClick={() => setSelectedChip(chip)}
                      className={`px-3 py-1 rounded-lg text-xs font-medium whitespace-nowrap transition-colors ${
                        selectedChip === chip
                          ? 'bg-white text-black'
                          : 'bg-white/10 text-zinc-200 hover:bg-white/15'
                      }`}
                    >
                      {chip}
                    </button>
                  ))}
                </div>
              )}
            </header>
          )}

          {/* Main Tab Content */}
          <main className="flex-1 overflow-y-auto">
            {effectiveTab === 'shorts' ? (
              <ShortsView onOpenAsRegularVideo={openVideo} />
            ) : effectiveTab === 'library' ? (
              <div className="p-4 space-y-5">
                <div className={`rounded-2xl border p-4 flex items-center justify-between ${cardBg}`}>
                  <div className="flex items-center gap-3">
                    <img src="/assets/icon.png" alt="YTLite" className="w-12 h-12 rounded-2xl" />
                    <div>
                      <h2 className="text-base font-bold">YouTube Plus</h2>
                      <p className="text-xs text-zinc-400">
                        {t('Preferences', 'YouTube Plus preferences').replace('%@', 'YTLite')} · v5.2.1
                      </p>
                    </div>
                  </div>
                  <button
                    onClick={onOpenSettings}
                    className="px-3.5 py-2 rounded-xl bg-[#E36678] hover:bg-[#d45567] text-xs font-semibold text-white flex items-center gap-1.5"
                  >
                    <Settings className="w-3.5 h-3.5" />
                    <span>Open Settings</span>
                  </button>
                </div>

                <div className="grid grid-cols-2 gap-3">
                  {[
                    { icon: <History className="w-4 h-4 text-sky-400" />, label: t('FEhistory', 'History'), desc: '4 watched today' },
                    { icon: <Clock className="w-4 h-4 text-amber-400" />, label: t('VLWL', 'Watch Later'), desc: '6 saved videos' },
                    { icon: <Download className="w-4 h-4 text-[#E36678]" />, label: t('Downloading', 'Downloads'), desc: 'Download Manager' },
                    { icon: <Bookmark className="w-4 h-4 text-emerald-400" />, label: 'Playlists', desc: 'Mixes & collections' },
                  ].map((item) => (
                    <button
                      key={item.label}
                      onClick={() => showToast(`${item.label} opened`, true)}
                      className={`p-3.5 rounded-xl border text-left hover:border-white/25 transition-colors ${cardBg}`}
                    >
                      <div className="mb-2">{item.icon}</div>
                      <div className="text-sm font-semibold">{item.label}</div>
                      <div className="text-xs text-zinc-400">{item.desc}</div>
                    </button>
                  ))}
                </div>
              </div>
            ) : (
              <div className="p-4 space-y-5">
                {/* Explore Quick Tiles */}
                {effectiveTab === 'explore' && (
                  <div className="grid grid-cols-2 sm:grid-cols-4 gap-2">
                    {[
                      { label: 'Trending', icon: <Flame className="w-4 h-4 text-rose-400" />, chip: 'All' },
                      { label: t('UC-9-kyTW8ZkZNDHQJ6FgpwQ', 'Music'), icon: <Sparkles className="w-4 h-4 text-violet-400" />, chip: 'Music' },
                      { label: t('UCOpNcN46UbXVtpKMrmU4Abg', 'Gaming'), icon: <Gamepad2 className="w-4 h-4 text-emerald-400" />, chip: 'Gaming' },
                      { label: t('UC4R8DWoMoI7CAwX8_LjQHig', 'Live'), icon: <Radio className="w-4 h-4 text-red-400" />, chip: 'Live' },
                    ].map((tile) => (
                      <button
                        key={tile.label}
                        onClick={() => setSelectedChip(tile.chip)}
                        className={`flex items-center gap-2.5 p-3 rounded-xl border hover:border-white/25 transition-colors ${cardBg}`}
                      >
                        {tile.icon}
                        <span className="text-xs font-semibold">{tile.label}</span>
                      </button>
                    ))}
                  </div>
                )}

                {/* Playables Horizontal Shelf (hidden if removePlayables or removeHorizontalFeeds) */}
                {!settings.removePlayables && !settings.removeHorizontalFeeds && effectiveTab === 'home' && selectedChip === 'All' && (
                  <div className={`rounded-2xl border p-3.5 flex items-center justify-between ${cardBg}`}>
                    <div className="flex items-center gap-3">
                      <div className="w-10 h-10 rounded-xl bg-gradient-to-br from-indigo-500 to-purple-600 flex items-center justify-center">
                        <Gamepad2 className="w-5 h-5 text-white" />
                      </div>
                      <div>
                        <div className="text-xs font-bold">YouTube Playables</div>
                        <div className="text-[11px] text-zinc-400">Mini-games shelf (hide via Remove Playables)</div>
                      </div>
                    </div>
                    <button
                      onClick={() => showToast('Playables mini-game preview', true)}
                      className="px-3 py-1.5 rounded-full bg-white/10 hover:bg-white/20 text-xs font-semibold"
                    >
                      Play
                    </button>
                  </div>
                )}

                {/* Video Feed Grid */}
                <div className="grid grid-cols-1 sm:grid-cols-2 gap-4">
                  {filteredVideos.map((video) => (
                    <div key={video.id} className="group relative flex flex-col">
                      <button
                        onClick={() => openVideo(video)}
                        className="relative w-full aspect-video rounded-xl overflow-hidden bg-zinc-900 text-left"
                      >
                        <img
                          src={video.thumbnailUrl}
                          alt={video.title}
                          className="w-full h-full object-cover group-hover:scale-[1.02] transition-transform duration-300"
                        />

                        {video.isAd && (
                          <span className="absolute top-2 left-2 px-2 py-0.5 rounded bg-amber-500 text-black text-[10px] font-bold uppercase">
                            Ad
                          </span>
                        )}

                        {video.isLive ? (
                          <span className="absolute bottom-2 right-2 px-2 py-0.5 rounded bg-red-600 text-white text-[10px] font-bold uppercase">
                            LIVE
                          </span>
                        ) : (
                          <span className="absolute bottom-2 right-2 px-1.5 py-0.5 rounded bg-black/80 text-white text-[11px] font-mono">
                            {formatDuration(video.durationSeconds)}
                          </span>
                        )}

                        {video.isMix && (
                          <div className="absolute inset-x-0 bottom-0 h-7 bg-black/75 backdrop-blur-sm px-2.5 flex items-center gap-1.5 text-[11px] font-medium text-zinc-200">
                            <Tv className="w-3.5 h-3.5 text-[#BF80E6]" />
                            <span>Mix Playlist</span>
                          </div>
                        )}
                      </button>

                      <div className="flex items-start gap-2.5 pt-2.5">
                        <div
                          className="w-8 h-8 rounded-full flex items-center justify-center text-[11px] font-bold text-white shrink-0 mt-0.5"
                          style={{ backgroundColor: video.channelAvatarColor }}
                        >
                          {video.channel.slice(0, 2).toUpperCase()}
                        </div>

                        <div className="flex-1 min-w-0">
                          <button
                            onClick={() => openVideo(video)}
                            className="text-left text-sm font-semibold text-white line-clamp-2 leading-snug hover:text-[#ff93a3] transition-colors"
                          >
                            {video.title}
                          </button>
                          <div className="text-xs text-zinc-400 mt-1 truncate">
                            {video.channel} · {video.views} · {video.publishedAt}
                          </div>
                        </div>

                        {/* Context Menu Button */}
                        <div className="relative shrink-0">
                          <button
                            onClick={() => setMenuVideoId(menuVideoId === video.id ? null : video.id)}
                            className="p-1.5 rounded-full hover:bg-white/10 text-zinc-400 hover:text-white"
                          >
                            <MoreVertical className="w-4 h-4" />
                          </button>

                          {menuVideoId === video.id && (
                            <div
                              className={`absolute right-0 top-8 z-30 w-52 rounded-xl border p-1.5 shadow-2xl ${
                                settings.oledTheme ? 'bg-black border-zinc-800' : 'bg-zinc-900 border-white/15'
                              }`}
                            >
                              {!settings.removePlayNext && (
                                <button
                                  onClick={() => {
                                    setMenuVideoId(null);
                                    showToast('Added to queue', true);
                                  }}
                                  className="w-full flex items-center gap-2 px-2.5 py-2 rounded-lg hover:bg-white/10 text-xs text-left"
                                >
                                  <ListPlus className="w-3.5 h-3.5" />
                                  <span>Play next in queue</span>
                                </button>
                              )}
                              {!settings.removeWatchLaterMenu && (
                                <button
                                  onClick={() => {
                                    setMenuVideoId(null);
                                    showToast('Saved to Watch Later', true);
                                  }}
                                  className="w-full flex items-center gap-2 px-2.5 py-2 rounded-lg hover:bg-white/10 text-xs text-left"
                                >
                                  <Clock className="w-3.5 h-3.5" />
                                  <span>Save to Watch Later</span>
                                </button>
                              )}
                              {!settings.removeDownloadMenu && (
                                <button
                                  onClick={() => {
                                    setMenuVideoId(null);
                                    openVideo(video);
                                  }}
                                  className="w-full flex items-center gap-2 px-2.5 py-2 rounded-lg hover:bg-white/10 text-xs text-left"
                                >
                                  <Download className="w-3.5 h-3.5" />
                                  <span>Download</span>
                                </button>
                              )}
                              {!settings.removeShareMenu && (
                                <button
                                  onClick={() => {
                                    setMenuVideoId(null);
                                    showToast(t('Copied', 'Copied link'), true);
                                  }}
                                  className="w-full flex items-center gap-2 px-2.5 py-2 rounded-lg hover:bg-white/10 text-xs text-left"
                                >
                                  <Share2 className="w-3.5 h-3.5" />
                                  <span>{t('Share', 'Share')}</span>
                                </button>
                              )}
                              {!settings.removeNotInterestedMenu && (
                                <button
                                  onClick={() => {
                                    setMenuVideoId(null);
                                    showToast('Marked as not interested', true);
                                  }}
                                  className="w-full flex items-center gap-2 px-2.5 py-2 rounded-lg hover:bg-white/10 text-xs text-zinc-400 text-left"
                                >
                                  <X className="w-3.5 h-3.5" />
                                  <span>Not interested</span>
                                </button>
                              )}
                            </div>
                          )}
                        </div>
                      </div>
                    </div>
                  ))}
                </div>

                {/* Shorts Horizontal Shelf */}
                {showShortsShelf && (
                  <section className="space-y-2.5 pt-2">
                    <div className="flex items-center justify-between">
                      <div className="flex items-center gap-2">
                        <Flame className="w-4 h-4 text-[#E36678]" />
                        <h2 className="text-sm font-bold">{t('Shorts', 'Shorts')}</h2>
                      </div>
                      <button
                        onClick={() => setActiveTab('shorts')}
                        className="text-xs text-[#ff93a3] hover:underline"
                      >
                        View all
                      </button>
                    </div>
                    <div className="grid grid-cols-2 sm:grid-cols-4 gap-3">
                      {SAMPLE_SHORTS.map((sh) => (
                        <button
                          key={sh.id}
                          onClick={() => setActiveTab('shorts')}
                          className={`relative aspect-[9/15] rounded-xl overflow-hidden bg-gradient-to-br ${sh.gradient} border border-white/10 p-3 flex flex-col justify-end text-left hover:scale-[1.02] transition-transform`}
                        >
                          <div className="text-xs font-semibold text-white line-clamp-2 leading-snug">
                            {sh.title}
                          </div>
                          <div className="text-[10px] text-zinc-300 mt-1">{sh.channel}</div>
                        </button>
                      ))}
                    </div>
                  </section>
                )}

                {/* Community Posts */}
                {!settings.removeCommunityPosts && effectiveTab === 'home' && selectedChip === 'All' && !searchQuery && (
                  <section className="space-y-3 pt-2">
                    {SAMPLE_POSTS.map((post) => (
                      <div key={post.id} className={`rounded-2xl border p-4 space-y-3 ${cardBg}`}>
                        <div className="flex items-center justify-between">
                          <div className="flex items-center gap-2.5">
                            <div
                              className="w-8 h-8 rounded-full flex items-center justify-center text-xs font-bold text-white"
                              style={{ backgroundColor: post.channelColor }}
                            >
                              {post.channel.slice(0, 2).toUpperCase()}
                            </div>
                            <div>
                              <div className="text-xs font-semibold">{post.channel}</div>
                              <div className="text-[11px] text-zinc-400">{post.timeAgo}</div>
                            </div>
                          </div>

                          {settings.postManager && (
                            <button
                              onClick={async () => {
                                try {
                                  await navigator.clipboard.writeText(post.text);
                                } catch {
                                  // ignore
                                }
                                showToast(t('Copied', 'Copied post text'), true);
                              }}
                              className="flex items-center gap-1 px-2.5 py-1 rounded-full bg-white/10 hover:bg-white/15 text-[11px] text-[#BF80E6] font-medium"
                            >
                              <Copy className="w-3 h-3" />
                              <span>{t('CopyPostText', 'Copy post text')}</span>
                            </button>
                          )}
                        </div>

                        <p className="text-xs text-zinc-200 leading-relaxed">{post.text}</p>

                        {post.imagePreview && (
                          <img
                            src={post.imagePreview}
                            alt="Community post"
                            className="w-full max-h-44 object-cover rounded-xl border border-white/10"
                          />
                        )}

                        <div className="flex items-center gap-4 text-xs text-zinc-400">
                          <span className="flex items-center gap-1">
                            <ThumbsUp className="w-3.5 h-3.5" /> {post.likes}
                          </span>
                          <span>{post.commentsCount} comments</span>
                        </div>
                      </div>
                    ))}
                  </section>
                )}
              </div>
            )}
          </main>

          {/* Miniplayer Bar */}
          {activeVideo && isMinimized && (
            <div
              onClick={() => setIsMinimized(false)}
              className={`cursor-pointer border-t border-white/15 px-3 py-2 flex items-center justify-between gap-3 ${
                settings.oledTheme ? 'bg-zinc-950' : 'bg-[#1f1f23]'
              }`}
            >
              <div className="flex items-center gap-2.5 min-w-0">
                <img
                  src={activeVideo.thumbnailUrl}
                  alt={activeVideo.title}
                  className="w-14 h-9 rounded object-cover shrink-0"
                />
                <div className="min-w-0">
                  <div className="text-xs font-semibold truncate">{activeVideo.title}</div>
                  <div className="text-[11px] text-zinc-400 truncate">
                    {activeVideo.channel} · {settings.backgroundPlayback ? 'Background audio active' : 'Miniplayer'}
                  </div>
                </div>
              </div>
              <div className="flex items-center gap-1 shrink-0" onClick={(e) => e.stopPropagation()}>
                <button
                  onClick={() => setMiniPlaying((p) => !p)}
                  className="p-2 rounded-full hover:bg-white/10 text-white"
                >
                  {miniPlaying ? <Pause className="w-4 h-4" /> : <Play className="w-4 h-4 fill-white" />}
                </button>
                <button
                  onClick={() => {
                    setActiveVideo(null);
                    setIsMinimized(false);
                  }}
                  className="p-2 rounded-full hover:bg-white/10 text-zinc-400 hover:text-white"
                >
                  <X className="w-4 h-4" />
                </button>
              </div>
            </div>
          )}

          {/* Bottom Tab Bar */}
          {!settings.shortsOnlyMode && (
            <nav
              className={`border-t px-2 py-1.5 flex items-center justify-around ${
                settings.oledTheme ? 'bg-black border-zinc-900' : 'bg-[#0f0f0f]/95 border-white/10'
              }`}
            >
              {settings.activeTabs.map((tabId) => {
                const meta = tabMeta[tabId];
                const isActive = effectiveTab === tabId;
                return (
                  <button
                    key={tabId}
                    onClick={() => setActiveTab(tabId)}
                    className={`relative flex flex-col items-center justify-center gap-0.5 px-3 py-1 rounded-xl transition-colors ${
                      isActive ? 'text-white' : 'text-zinc-500 hover:text-zinc-300'
                    }`}
                  >
                    {meta.icon}
                    {!settings.removeLabels && (
                      <span className="text-[10px] font-medium leading-none">{meta.label}</span>
                    )}
                    {!settings.removeIndicators && isActive && (
                      <span className="w-4 h-0.5 rounded-full bg-[#E36678] mt-0.5" />
                    )}
                  </button>
                );
              })}
            </nav>
          )}
        </>
      )}
    </div>
  );
};
