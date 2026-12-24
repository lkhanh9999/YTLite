import React, { useMemo, useRef, useState } from 'react';
import {
  ArrowDown,
  ArrowUp,
  ChevronRight,
  Download,
  ExternalLink,
  Eye,
  Film,
  Flame,
  Globe,
  Info,
  Layers,
  Layout,
  RotateCcw,
  Search,
  Shield,
  Sliders,
  Sparkles,
  Trash2,
  Upload,
  X,
} from 'lucide-react';
import { useYTLite } from '../context/YTLiteContext';
import { LANGUAGE_LABELS } from '../data/mockCatalog';
import {
  SponsorBlockAction,
  SponsorBlockCategory,
  SupportedLocale,
  TabId,
  YTLiteSettings,
} from '../types/ytlite';

type SectionId =
  | 'general'
  | 'navbar'
  | 'feed'
  | 'player'
  | 'gestures'
  | 'shorts'
  | 'tabbar'
  | 'sponsorblock'
  | 'interface'
  | 'preferences'
  | 'about';

interface ToggleDef {
  key: keyof YTLiteSettings;
  titleKey: string;
  descKey?: string;
  fallbackTitle: string;
  fallbackDesc?: string;
  section: SectionId;
}

const TOGGLE_DEFS: ToggleDef[] = [
  // General & Downloading
  { key: 'noAds', titleKey: 'RemoveAds', descKey: 'RemoveAdsDesc', fallbackTitle: 'Remove ads', section: 'general' },
  { key: 'backgroundPlayback', titleKey: 'BackgroundPlayback', descKey: 'BackgroundPlaybackDesc', fallbackTitle: 'Background playback', section: 'general' },
  { key: 'downloadManager', titleKey: 'DownloadManager', descKey: 'DownloadManagerDesc', fallbackTitle: 'Download manager', section: 'general' },
  { key: 'audioDRC', titleKey: 'AudioDRC', descKey: 'AudioDRCDesc', fallbackTitle: 'Prefer stable volume (DRC)', section: 'general' },
  { key: 'embedThumbnails', titleKey: 'EmbedThumbnailsToVideos', descKey: 'EmbedThumbnailsToVideosDesc', fallbackTitle: 'Embed thumbnails', section: 'general' },
  { key: 'embedCaps', titleKey: 'EmbedCapsToVideos', descKey: 'EmbedCapsToVideosDesc', fallbackTitle: 'Embed captions', section: 'general' },
  { key: 'postManager', titleKey: 'PostManager', descKey: 'PostManagerDesc', fallbackTitle: 'Save post information', section: 'general' },
  { key: 'commentManager', titleKey: 'CommentManager', descKey: 'CommentManagerDesc', fallbackTitle: 'Save comment information', section: 'general' },
  { key: 'saveProfilePhoto', titleKey: 'SaveProfilePhoto', descKey: 'SaveProfilePhotoDesc', fallbackTitle: 'Save profile picture', section: 'general' },

  // Navbar
  { key: 'noCast', titleKey: 'RemoveCast', descKey: 'RemoveCastDesc', fallbackTitle: 'Hide Cast button', section: 'navbar' },
  { key: 'noNotifsButton', titleKey: 'RemoveNotifications', descKey: 'RemoveNotificationsDesc', fallbackTitle: 'Hide Notifications button', section: 'navbar' },
  { key: 'noSearchButton', titleKey: 'RemoveSearch', descKey: 'RemoveSearchDesc', fallbackTitle: 'Hide Search button', section: 'navbar' },
  { key: 'noVoiceSearchButton', titleKey: 'RemoveVoiceSearch', descKey: 'RemoveVoiceSearchDesc', fallbackTitle: 'Hide Voice search button', section: 'navbar' },
  { key: 'stickyNavbar', titleKey: 'StickyNavbar', descKey: 'StickyNavbarDesc', fallbackTitle: 'Sticky Navigation bar', section: 'navbar' },
  { key: 'noSubbar', titleKey: 'NoSubbar', descKey: 'NoSubbarDesc', fallbackTitle: 'Hide Subbar', section: 'navbar' },
  { key: 'noYTLogo', titleKey: 'NoLogo', fallbackTitle: 'Remove logo', section: 'navbar' },
  { key: 'premiumYTLogo', titleKey: 'LogoImage', descKey: 'LogoImageDesc', fallbackTitle: 'Premium YouTube logo', section: 'navbar' },

  // Feed
  { key: 'hideShorts', titleKey: 'HideShorts', descKey: 'HideShortsDesc', fallbackTitle: 'Hide Shorts videos', section: 'feed' },
  { key: 'keepSubsShorts', titleKey: 'KeepSubsShorts', descKey: 'KeepSubsShortsDesc', fallbackTitle: 'Keep Shorts in Subscriptions', section: 'feed' },
  { key: 'removeCommunityPosts', titleKey: 'RemoveCommunityPosts', descKey: 'RemoveCommunityPostsDesc', fallbackTitle: 'Remove community posts', section: 'feed' },
  { key: 'removeMixPlaylists', titleKey: 'RemoveMixPlaylists', descKey: 'RemoveMixPlaylistsDesc', fallbackTitle: 'Remove mixes', section: 'feed' },
  { key: 'removeLiveVids', titleKey: 'RemoveLiveVids', descKey: 'RemoveLiveVidsDesc', fallbackTitle: 'Remove Live videos', section: 'feed' },
  { key: 'removeHorizontalFeeds', titleKey: 'RemoveHorizontalFeeds', descKey: 'RemoveHorizontalFeedsDesc', fallbackTitle: 'Remove horizontal feeds', section: 'feed' },
  { key: 'removePlayables', titleKey: 'RemovePlayables', descKey: 'RemovePlayablesDesc', fallbackTitle: 'Remove playables', section: 'feed' },

  // Player Interface
  { key: 'sleepTimer', titleKey: 'SleepTimer', descKey: 'SleepTimerDesc', fallbackTitle: 'Sleep timer', section: 'player' },
  { key: 'speedControls', titleKey: 'SpeedControls', descKey: 'SpeedControlsDesc', fallbackTitle: 'Speed controls', section: 'player' },
  { key: 'muteButton', titleKey: 'MuteButton', descKey: 'MuteButtonDesc', fallbackTitle: 'Mute button', section: 'player' },
  { key: 'lockButton', titleKey: 'LockButton', descKey: 'LockButtonDesc', fallbackTitle: 'Lock button', section: 'player' },
  { key: 'hideOverlayTitle', titleKey: 'HideOverlayTitle', descKey: 'HideOverlayTitleDesc', fallbackTitle: 'Hide video title', section: 'player' },
  { key: 'hideAutoplay', titleKey: 'HideAutoplay', descKey: 'HideAutoplayDesc', fallbackTitle: 'Hide Autoplay switch', section: 'player' },
  { key: 'hideSubs', titleKey: 'HideSubs', descKey: 'HideSubsDesc', fallbackTitle: 'Hide Subtitles button', section: 'player' },
  { key: 'hidePrevNext', titleKey: 'HidePrevNext', descKey: 'HidePrevNextDesc', fallbackTitle: 'Hide Previous and Next buttons', section: 'player' },
  { key: 'replacePrevNext', titleKey: 'ReplacePrevNext', descKey: 'ReplacePrevNextDesc', fallbackTitle: 'Fast forward and Rewind buttons', section: 'player' },
  { key: 'noDarkBg', titleKey: 'NoDarkBg', descKey: 'NoDarkBgDesc', fallbackTitle: 'Remove dark background', section: 'player' },
  { key: 'noEndScreenCards', titleKey: 'NoEndScreenCards', descKey: 'NoEndScreenCardsDesc', fallbackTitle: 'Hide End screens hover cards', section: 'player' },
  { key: 'noPromotionCards', titleKey: 'NoPromotionCards', descKey: 'NoPromotionCardsDesc', fallbackTitle: 'Hide Paid Promotion cards', section: 'player' },
  { key: 'noWatermarks', titleKey: 'NoWatermarks', descKey: 'NoWatermarksDesc', fallbackTitle: 'Hide Watermarks', section: 'player' },
  { key: 'disableAmbientMode', titleKey: 'DisableAmbientMode', descKey: 'DisableAmbientModeDesc', fallbackTitle: 'Disable ambient mode', section: 'player' },
  { key: 'persistentProgressBar', titleKey: 'PersistentProgressBar', descKey: 'PersistentProgressBarDesc', fallbackTitle: 'Persistent progress bar', section: 'player' },
  { key: 'redProgressBar', titleKey: 'RedProgressBar', descKey: 'RedProgressBarDesc', fallbackTitle: 'Red progress bar', section: 'player' },
  { key: 'videoEndTime', titleKey: 'VideoEndTime', descKey: 'VideoEndTimeDesc', fallbackTitle: 'Show playback end time', section: 'player' },
  { key: 'hour24Format', titleKey: '24hrFormat', descKey: '24hrFormatDesc', fallbackTitle: '24-hour format', section: 'player' },
  { key: 'noRelatedWatchNexts', titleKey: 'NoRelatedWatchNexts', descKey: 'NoRelatedWatchNextsDesc', fallbackTitle: 'Hide all videos under player', section: 'player' },
  { key: 'removeInlineComment', titleKey: 'RemoveInlineComment', descKey: 'RemoveInlineCommentDesc', fallbackTitle: 'Remove inline comment', section: 'player' },
  { key: 'noSubUnderPlayer', titleKey: 'NoSubUnderPlayer', descKey: 'NoSubUnderPlayerDesc', fallbackTitle: 'Remove Subscribe button', section: 'player' },
  { key: 'playerNoShare', titleKey: 'PlayerNoShare', descKey: 'PlayerNoShareDesc', fallbackTitle: 'Remove Share button', section: 'player' },
  { key: 'playerNoRemix', titleKey: 'PlayerNoRemix', descKey: 'PlayerNoRemixDesc', fallbackTitle: 'Remove Remix button', section: 'player' },
  { key: 'playerNoDownload', titleKey: 'PlayerNoDownload', descKey: 'PlayerNoDownloadDesc', fallbackTitle: 'Remove Download button', section: 'player' },
  { key: 'playerNoClip', titleKey: 'PlayerNoClip', descKey: 'PlayerNoClipDesc', fallbackTitle: 'Remove Clip button', section: 'player' },
  { key: 'playerNoSave', titleKey: 'PlayerNoSave', descKey: 'PlayerNoSaveDesc', fallbackTitle: 'Remove Save button', section: 'player' },

  // Gestures & Actions
  { key: 'disableAutoplay', titleKey: 'DisableAutoplay', descKey: 'DisableAutoplayDesc', fallbackTitle: 'Disable autoplay videos', section: 'gestures' },
  { key: 'disableAutoCaptions', titleKey: 'DisableAutoCaptions', descKey: 'DisableAutoCaptionsDesc', fallbackTitle: 'Disable auto captions', section: 'gestures' },
  { key: 'copyWithTimestamp', titleKey: 'CopyWithTimestamp', descKey: 'CopyWithTimestampDesc', fallbackTitle: 'Copy timestamped links', section: 'gestures' },
  { key: 'pauseOnOverlay', titleKey: 'PauseOnOverlay', descKey: 'PauseOnOverlayDesc', fallbackTitle: 'Pause on overlay', section: 'gestures' },
  { key: 'tapToSeek', titleKey: 'TapToSeek', descKey: 'TapToSeekDesc', fallbackTitle: 'Tap to seek', section: 'gestures' },
  { key: 'noHUDMsgs', titleKey: 'NoHudMsgs', descKey: 'NoHudMsgsDesc', fallbackTitle: 'Disable snackbars', section: 'gestures' },

  // Shorts
  { key: 'shortsOnlyMode', titleKey: 'ShortsOnlyMode', descKey: 'ShortsOnlyModeDesc', fallbackTitle: 'Shorts only mode', section: 'shorts' },
  { key: 'autoSkipShorts', titleKey: 'AutoSkipShorts', fallbackTitle: 'Auto-skip Shorts', section: 'shorts' },
  { key: 'shortsProgress', titleKey: 'ShortsProgress', descKey: 'ShortsProgressDesc', fallbackTitle: 'Enable progress bar', section: 'shorts' },
  { key: 'shortsToRegular', titleKey: 'ShortsToRegular', descKey: 'ShortsToRegularDesc', fallbackTitle: 'Shorts to regular videos', section: 'shorts' },
  { key: 'hideShortsLogo', titleKey: 'HideShortsLogo', descKey: 'HideShortsLogoDesc', fallbackTitle: 'Hide Shorts logo', section: 'shorts' },
  { key: 'hideShortsSearch', titleKey: 'HideShortsSearch', descKey: 'HideShortsSearchDesc', fallbackTitle: 'Hide Search button', section: 'shorts' },
  { key: 'hideShortsCamera', titleKey: 'HideShortsCamera', descKey: 'HideShortsCameraDesc', fallbackTitle: 'Hide Camera button', section: 'shorts' },
  { key: 'hideShortsMore', titleKey: 'HideShortsMore', descKey: 'HideShortsMoreDesc', fallbackTitle: 'Hide More button', section: 'shorts' },
  { key: 'hideShortsLike', titleKey: 'HideShortsLike', descKey: 'HideShortsLikeDesc', fallbackTitle: 'No Like button', section: 'shorts' },
  { key: 'hideShortsDislike', titleKey: 'HideShortsDislike', descKey: 'HideShortsDislikeDesc', fallbackTitle: 'No Dislike button', section: 'shorts' },
  { key: 'hideShortsComments', titleKey: 'HideShortsComments', descKey: 'HideShortsCommentsDesc', fallbackTitle: 'No Comments button', section: 'shorts' },
  { key: 'hideShortsShare', titleKey: 'HideShortsShare', descKey: 'HideShortsShareDesc', fallbackTitle: 'No Share button', section: 'shorts' },
  { key: 'hideShortsRemix', titleKey: 'HideShortsRemix', descKey: 'HideShortsRemixDesc', fallbackTitle: 'No Remix button', section: 'shorts' },
  { key: 'hideShortsSubscribe', titleKey: 'HideShortsSubscribe', descKey: 'HideShortsSubscribeDesc', fallbackTitle: 'No follow button', section: 'shorts' },
  { key: 'hideShortsUsername', titleKey: 'HideShortsUsername', descKey: 'HideShortsUsernameDesc', fallbackTitle: 'No username', section: 'shorts' },
  { key: 'hideShortsDescription', titleKey: 'HideShortsDescription', descKey: 'HideShortsDescriptionDesc', fallbackTitle: 'No description', section: 'shorts' },

  // Tab bar
  { key: 'removeLabels', titleKey: 'RemoveLabels', fallbackTitle: 'Remove tab labels', section: 'tabbar' },
  { key: 'removeIndicators', titleKey: 'RemoveIndicators', fallbackTitle: 'Remove tab indicators', section: 'tabbar' },

  // Interface & Context Menu
  { key: 'oledTheme', titleKey: 'OledTheme', descKey: 'OledThemeDesc', fallbackTitle: 'OLED theme', section: 'interface' },
  { key: 'noSearchHistory', titleKey: 'NoSearchHistory', descKey: 'NoSearchHistoryDesc', fallbackTitle: 'Hide search history', section: 'interface' },
  { key: 'stickSortComments', titleKey: 'StickSortComments', descKey: 'StickSortCommentsDesc', fallbackTitle: 'Stick comments header', section: 'interface' },
  { key: 'hideSortComments', titleKey: 'HideSortComments', descKey: 'HideSortCommentsDesc', fallbackTitle: 'Hide comments header', section: 'interface' },
  { key: 'disableRTL', titleKey: 'DisableRTL', descKey: 'DisableRTLDesc', fallbackTitle: 'Disable RTL formatting', section: 'interface' },
  { key: 'removePlayNext', titleKey: 'RemovePlayNext', descKey: 'RemovePlayNextDesc', fallbackTitle: 'Remove Play next in queue', section: 'interface' },
  { key: 'removeDownloadMenu', titleKey: 'RemoveDownloadMenu', descKey: 'RemoveDownloadMenuDesc', fallbackTitle: 'Remove Download', section: 'interface' },
  { key: 'removeWatchLaterMenu', titleKey: 'RemoveWatchLaterMenu', descKey: 'RemoveWatchLaterMenuDesc', fallbackTitle: 'Remove Save to Watch Later', section: 'interface' },
  { key: 'removeShareMenu', titleKey: 'RemoveShareMenu', descKey: 'RemoveShareMenuDesc', fallbackTitle: 'Remove Share', section: 'interface' },
  { key: 'removeNotInterestedMenu', titleKey: 'RemoveNotInterestedMenu', descKey: 'RemoveNotInterestedMenuDesc', fallbackTitle: 'Remove Not interested', section: 'interface' },
];

const SB_CATEGORIES: { id: SponsorBlockCategory; titleKey: string; fallback: string }[] = [
  { id: 'sponsor', titleKey: 'Sponsor', fallback: 'Sponsor' },
  { id: 'intro', titleKey: 'Intro', fallback: 'Intro animation' },
  { id: 'outro', titleKey: 'Endcards', fallback: 'Endcards / Credits' },
  { id: 'interaction', titleKey: 'Interaction', fallback: 'Interaction reminders' },
  { id: 'selfpromo', titleKey: 'SelfPromo', fallback: 'Self promotion' },
  { id: 'music_offtopic', titleKey: 'MusicOfftopic', fallback: 'Non-music section' },
  { id: 'preview', titleKey: 'Preview', fallback: 'Preview' },
  { id: 'poi_highlight', titleKey: 'Highlight', fallback: 'Highlight' },
  { id: 'filler', titleKey: 'Jokes', fallback: 'Filler / Jokes' },
];

const ALL_TABS: TabId[] = ['home', 'explore', 'shorts', 'subscriptions', 'library'];

interface SettingsStudioProps {
  onCloseMobile?: () => void;
}

export const SettingsStudio: React.FC<SettingsStudioProps> = ({ onCloseMobile }) => {
  const {
    settings,
    updateSetting,
    updateSettingsBatch,
    resetSettings,
    exportSettings,
    importSettings,
    t,
    showToast,
    cacheSizeLabel,
    clearCache,
    toggleWhitelistChannel,
  } = useYTLite();

  const [activeSection, setActiveSection] = useState<SectionId>('general');
  const [searchQuery, setSearchQuery] = useState('');
  const [shortsWarningPending, setShortsWarningPending] = useState(false);
  const fileInputRef = useRef<HTMLInputElement | null>(null);

  const sections: { id: SectionId; label: string; icon: React.ReactNode }[] = [
    { id: 'general', label: t('Downloading', 'General & Downloading'), icon: <Download className="w-4 h-4" /> },
    { id: 'navbar', label: t('Navbar', 'Navigation bar'), icon: <Layout className="w-4 h-4" /> },
    { id: 'feed', label: t('Feed', 'Feed'), icon: <Layers className="w-4 h-4" /> },
    { id: 'player', label: t('Player', 'Player & Overlay'), icon: <Film className="w-4 h-4" /> },
    { id: 'gestures', label: t('Player.Gestures', 'Gestures & Quality'), icon: <Sliders className="w-4 h-4" /> },
    { id: 'shorts', label: t('Shorts', 'Shorts'), icon: <Flame className="w-4 h-4" /> },
    { id: 'tabbar', label: t('Tabbar', 'Tab bar'), icon: <Eye className="w-4 h-4" /> },
    { id: 'sponsorblock', label: 'SponsorBlock', icon: <Shield className="w-4 h-4" /> },
    { id: 'interface', label: t('Interface', 'Interface'), icon: <Sparkles className="w-4 h-4" /> },
    { id: 'preferences', label: t('ManagePreferences', 'Preferences & Cache'), icon: <RotateCcw className="w-4 h-4" /> },
    { id: 'about', label: t('Credits', 'About & Gallery'), icon: <Info className="w-4 h-4" /> },
  ];

  const handleToggle = (key: keyof YTLiteSettings, nextVal: boolean) => {
    if (key === 'shortsOnlyMode' && nextVal) {
      setShortsWarningPending(true);
      return;
    }
    updateSetting(key, nextVal as never);
  };

  const applyPreset = (preset: 'oled' | 'clean' | 'sponsor' | 'reset') => {
    if (preset === 'reset') {
      resetSettings();
      return;
    }
    if (preset === 'oled') {
      updateSettingsBatch({
        oledTheme: true,
        noAds: true,
        noDarkBg: false,
        disableAmbientMode: true,
        removeLabels: true,
      });
      showToast('Applied OLED Minimalist preset', true);
    } else if (preset === 'clean') {
      updateSettingsBatch({
        noAds: true,
        hideShorts: true,
        removeCommunityPosts: true,
        removeMixPlaylists: true,
        removePlayables: true,
        removeHorizontalFeeds: true,
      });
      showToast('Applied Clean Feed preset', true);
    } else if (preset === 'sponsor') {
      updateSettingsBatch({
        enableSponsorBlock: true,
        sbShowNotifications: true,
        sbSegmentSkipAudio: true,
        sbActions: {
          sponsor: 'skip',
          intro: 'skip',
          outro: 'skip',
          interaction: 'skip',
          selfpromo: 'skip',
          music_offtopic: 'ask',
          preview: 'skip',
          poi_highlight: 'display',
          filler: 'skip',
        },
      });
      showToast('Applied SponsorBlock Max preset', true);
    }
  };

  const moveTab = (idx: number, dir: -1 | 1) => {
    const next = [...settings.activeTabs];
    const target = idx + dir;
    if (target < 0 || target >= next.length) return;
    [next[idx], next[target]] = [next[target], next[idx]];
    updateSetting('activeTabs', next);
  };

  const toggleTabActive = (tab: TabId) => {
    const exists = settings.activeTabs.includes(tab);
    if (exists) {
      if (settings.activeTabs.length <= 1) {
        showToast(t('AtLeastOneTab', 'At least one tab must remain active'), true);
        return;
      }
      updateSetting(
        'activeTabs',
        settings.activeTabs.filter((id) => id !== tab)
      );
    } else {
      updateSetting('activeTabs', [...settings.activeTabs, tab]);
    }
  };

  const searchResults = useMemo(() => {
    const q = searchQuery.trim().toLowerCase();
    if (!q) return [];
    return TOGGLE_DEFS.filter((item) => {
      const title = t(item.titleKey, item.fallbackTitle).toLowerCase();
      const desc = item.descKey ? t(item.descKey, item.fallbackDesc || '').toLowerCase() : '';
      return title.includes(q) || desc.includes(q) || String(item.key).toLowerCase().includes(q);
    });
  }, [searchQuery, t]);

  const currentToggles = TOGGLE_DEFS.filter((item) => item.section === activeSection);

  const renderToggleRow = (item: ToggleDef) => {
    const checked = Boolean(settings[item.key]);
    const title = t(item.titleKey, item.fallbackTitle);
    const desc = item.descKey ? t(item.descKey, item.fallbackDesc || '') : undefined;

    return (
      <div
        key={String(item.key)}
        className="flex items-start justify-between gap-3 py-3 border-b border-white/5 last:border-b-0"
      >
        <div className="min-w-0 flex-1">
          <div className="text-xs sm:text-sm font-medium text-white">{title}</div>
          {desc && desc !== item.descKey && (
            <p className="text-[11px] text-zinc-400 mt-0.5 leading-relaxed">{desc}</p>
          )}
        </div>

        <button
          role="switch"
          aria-checked={checked}
          onClick={() => handleToggle(item.key, !checked)}
          className={`relative inline-flex h-6 w-11 shrink-0 cursor-pointer rounded-full border-2 border-transparent transition-colors duration-200 ${
            checked ? 'bg-[#BF80E6]' : 'bg-zinc-700'
          }`}
        >
          <span
            className={`pointer-events-none inline-block h-5 w-5 transform rounded-full bg-white shadow transition duration-200 ${
              checked ? 'translate-x-5' : 'translate-x-0'
            }`}
          />
        </button>
      </div>
    );
  };

  return (
    <div
      className={`flex flex-col h-full ${
        settings.oledTheme ? 'bg-black' : 'bg-[#121215]'
      } text-white border-l border-white/10`}
    >
      {/* Studio Header */}
      <div className="px-4 py-3 border-b border-white/10 flex items-center justify-between gap-3">
        <div className="flex items-center gap-2.5 min-w-0">
          <img src="/assets/icon.png" alt="YouTube Plus" className="w-8 h-8 rounded-xl shrink-0" />
          <div className="min-w-0">
            <div className="flex items-center gap-2">
              <h2 className="text-sm font-bold truncate">YouTube Plus</h2>
              <span className="text-[10px] font-semibold px-1.5 py-0.5 rounded bg-[#E36678]/20 text-[#ff93a3]">
                v5.2.1
              </span>
            </div>
            <p className="text-[11px] text-zinc-400 truncate">YTLite Preferences Studio</p>
          </div>
        </div>

        <div className="flex items-center gap-2 shrink-0">
          <div className="flex items-center gap-1 bg-white/5 border border-white/10 rounded-lg px-2 py-1">
            <Globe className="w-3.5 h-3.5 text-zinc-400" />
            <select
              value={settings.language}
              onChange={(e) => updateSetting('language', e.target.value as SupportedLocale)}
              className="bg-transparent text-[11px] text-white focus:outline-none cursor-pointer"
              aria-label={t('Language', 'Language')}
            >
              {Object.entries(LANGUAGE_LABELS).map(([code, label]) => (
                <option key={code} value={code} className="bg-zinc-900 text-white">
                  {label}
                </option>
              ))}
            </select>
          </div>

          {onCloseMobile && (
            <button
              onClick={onCloseMobile}
              className="p-1.5 rounded-lg bg-white/10 text-zinc-300 hover:text-white lg:hidden"
            >
              <X className="w-4 h-4" />
            </button>
          )}
        </div>
      </div>

      {/* Search & Quick Presets */}
      <div className="p-3 border-b border-white/10 space-y-2.5">
        <div className="relative">
          <Search className="w-3.5 h-3.5 text-zinc-400 absolute left-3 top-1/2 -translate-y-1/2" />
          <input
            type="text"
            value={searchQuery}
            onChange={(e) => setSearchQuery(e.target.value)}
            placeholder={`${t('Search', 'Search')} 80+ options...`}
            className="w-full bg-white/5 border border-white/10 rounded-xl pl-8 pr-8 py-1.5 text-xs text-white placeholder:text-zinc-500 focus:outline-none focus:border-[#E36678]"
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

        <div className="flex items-center gap-1.5 overflow-x-auto pb-0.5">
          <button
            onClick={() => applyPreset('oled')}
            className="px-2.5 py-1 rounded-lg bg-white/5 hover:bg-white/10 border border-white/10 text-[11px] font-medium whitespace-nowrap"
          >
            OLED Minimal
          </button>
          <button
            onClick={() => applyPreset('clean')}
            className="px-2.5 py-1 rounded-lg bg-white/5 hover:bg-white/10 border border-white/10 text-[11px] font-medium whitespace-nowrap"
          >
            Clean Feed
          </button>
          <button
            onClick={() => applyPreset('sponsor')}
            className="px-2.5 py-1 rounded-lg bg-white/5 hover:bg-white/10 border border-white/10 text-[11px] font-medium whitespace-nowrap"
          >
            SponsorBlock Max
          </button>
          <button
            onClick={() => applyPreset('reset')}
            className="px-2.5 py-1 rounded-lg bg-white/5 hover:bg-rose-500/20 border border-white/10 text-[11px] text-zinc-300 whitespace-nowrap"
          >
            Defaults
          </button>
        </div>
      </div>

      {/* Body: Search Results OR Section Pills + Content */}
      {searchQuery.trim() ? (
        <div className="flex-1 overflow-y-auto p-4">
          <div className="text-xs text-zinc-400 mb-2">
            {searchResults.length} results for "{searchQuery}"
          </div>
          {searchResults.length === 0 ? (
            <p className="text-xs text-zinc-500 py-8 text-center">No matching settings found.</p>
          ) : (
            searchResults.map(renderToggleRow)
          )}
        </div>
      ) : (
        <div className="flex-1 flex flex-col min-h-0">
          {/* Category Pills */}
          <div className="flex items-center gap-1.5 px-3 py-2.5 overflow-x-auto border-b border-white/10 shrink-0">
            {sections.map((sec) => {
              const active = activeSection === sec.id;
              return (
                <button
                  key={sec.id}
                  onClick={() => setActiveSection(sec.id)}
                  className={`flex items-center gap-1.5 px-2.5 py-1.5 rounded-lg text-xs font-medium whitespace-nowrap transition-colors ${
                    active
                      ? 'bg-[#E36678] text-white'
                      : 'bg-white/5 text-zinc-300 hover:bg-white/10'
                  }`}
                >
                  {sec.icon}
                  <span>{sec.label}</span>
                </button>
              );
            })}
          </div>

          {/* Active Section Pane */}
          <div className="flex-1 overflow-y-auto p-4 space-y-4">
            {/* Download button position selector in General */}
            {activeSection === 'general' && (
              <div className="rounded-xl bg-white/5 border border-white/10 p-3 space-y-2">
                <label className="block text-xs font-semibold text-white">
                  {t('YtlButtonPosition', 'Downloading button placement')}
                </label>
                <div className="grid grid-cols-3 gap-1.5">
                  {(
                    [
                      { id: 'under', label: t('UnderPlayer', 'Under player') },
                      { id: 'overlay', label: t('Overlay', 'Overlay') },
                      { id: 'both', label: t('Both', 'Both') },
                    ] as const
                  ).map((pos) => (
                    <button
                      key={pos.id}
                      onClick={() => updateSetting('ytlButtonPosition', pos.id)}
                      className={`py-1.5 px-2 rounded-lg text-[11px] font-medium border ${
                        settings.ytlButtonPosition === pos.id
                          ? 'bg-[#BF80E6]/25 border-[#BF80E6] text-white'
                          : 'bg-black/30 border-white/10 text-zinc-400'
                      }`}
                    >
                      {pos.label}
                    </button>
                  ))}
                </div>
              </div>
            )}

            {/* Gestures & Quality pickers */}
            {activeSection === 'gestures' && (
              <div className="space-y-3">
                <div className="grid grid-cols-2 gap-2.5">
                  <div className="rounded-xl bg-white/5 border border-white/10 p-3">
                    <label className="block text-[11px] text-zinc-400 mb-1">
                      {t('DefaultPlaybackRate', 'Default playback rate')}
                    </label>
                    <select
                      value={settings.defaultPlaybackRate}
                      onChange={(e) => updateSetting('defaultPlaybackRate', Number(e.target.value))}
                      className="w-full bg-zinc-900 border border-white/15 rounded-lg px-2 py-1.5 text-xs text-white"
                    >
                      {[0.25, 0.5, 0.75, 1.0, 1.25, 1.5, 1.75, 2.0, 3.0, 4.0, 5.0].map((r) => (
                        <option key={r} value={r}>
                          {r}×
                        </option>
                      ))}
                    </select>
                  </div>

                  <div className="rounded-xl bg-white/5 border border-white/10 p-3">
                    <label className="block text-[11px] text-zinc-400 mb-1">
                      {t('HoldToSpeed', 'Hold to speed')}
                    </label>
                    <select
                      value={settings.holdToSpeedRate}
                      onChange={(e) => {
                        const val = Number(e.target.value);
                        if (val === 0) updateSetting('holdToSpeed', 'disabled');
                        else {
                          updateSettingsBatch({
                            holdToSpeed: val > 5 ? 'extended' : 'standard',
                            holdToSpeedRate: val,
                          });
                        }
                      }}
                      className="w-full bg-zinc-900 border border-white/15 rounded-lg px-2 py-1.5 text-xs text-white"
                    >
                      <option value={0}>{t('Disabled', 'Disabled')}</option>
                      {[1.5, 2.0, 2.5, 3.0, 4.0, 5.0].map((r) => (
                        <option key={r} value={r}>
                          {r}×
                        </option>
                      ))}
                    </select>
                  </div>
                </div>

                <div className="grid grid-cols-2 gap-2.5">
                  <div className="rounded-xl bg-white/5 border border-white/10 p-3">
                    <label className="block text-[11px] text-zinc-400 mb-1">
                      {t('PlaybackQualityOnWiFi', 'Quality on WiFi')}
                    </label>
                    <select
                      value={settings.wiFiQuality}
                      onChange={(e) => updateSetting('wiFiQuality', e.target.value)}
                      className="w-full bg-zinc-900 border border-white/15 rounded-lg px-2 py-1.5 text-xs text-white"
                    >
                      {['2160p60', '2160p', '1440p60', '1080p60', '1080p', '720p60', '480p'].map((q) => (
                        <option key={q} value={q}>
                          {q}
                        </option>
                      ))}
                    </select>
                  </div>

                  <div className="rounded-xl bg-white/5 border border-white/10 p-3">
                    <label className="block text-[11px] text-zinc-400 mb-1">
                      {t('LeftSideGesture', 'Left side gesture')}
                    </label>
                    <select
                      value={settings.leftSideGesture}
                      onChange={(e) =>
                        updateSetting('leftSideGesture', e.target.value as 'none' | 'brightness' | 'volume')
                      }
                      className="w-full bg-zinc-900 border border-white/15 rounded-lg px-2 py-1.5 text-xs text-white"
                    >
                      <option value="brightness">{t('Toast.Brightness', 'Brightness')}</option>
                      <option value="volume">{t('Toast.Volume', 'Volume')}</option>
                      <option value="none">{t('Disabled', 'Disabled')}</option>
                    </select>
                  </div>
                </div>
              </div>
            )}

            {/* Tabbar Reordering & Startup */}
            {activeSection === 'tabbar' && (
              <div className="space-y-3">
                <div className="rounded-xl bg-white/5 border border-white/10 p-3">
                  <label className="block text-xs font-semibold mb-1.5">
                    {t('Startup', 'Startup page')}
                  </label>
                  <select
                    value={settings.startupTab}
                    onChange={(e) => updateSetting('startupTab', e.target.value as TabId)}
                    className="w-full bg-zinc-900 border border-white/15 rounded-lg px-2.5 py-1.5 text-xs text-white"
                  >
                    {settings.activeTabs.map((tab) => (
                      <option key={tab} value={tab}>
                        {tab.toUpperCase()}
                      </option>
                    ))}
                  </select>
                </div>

                <div className="rounded-xl bg-white/5 border border-white/10 p-3 space-y-2">
                  <div className="text-xs font-semibold">{t('ActiveTabs', 'Active tabs')}</div>
                  {settings.activeTabs.map((tab, idx) => (
                    <div
                      key={tab}
                      className="flex items-center justify-between px-2.5 py-1.5 rounded-lg bg-black/30 border border-white/5"
                    >
                      <span className="text-xs font-medium capitalize">{tab}</span>
                      <div className="flex items-center gap-1">
                        <button
                          onClick={() => moveTab(idx, -1)}
                          disabled={idx === 0}
                          className="p-1 rounded hover:bg-white/10 disabled:opacity-30"
                        >
                          <ArrowUp className="w-3.5 h-3.5" />
                        </button>
                        <button
                          onClick={() => moveTab(idx, 1)}
                          disabled={idx === settings.activeTabs.length - 1}
                          className="p-1 rounded hover:bg-white/10 disabled:opacity-30"
                        >
                          <ArrowDown className="w-3.5 h-3.5" />
                        </button>
                        <button
                          onClick={() => toggleTabActive(tab)}
                          className="px-2 py-0.5 rounded bg-rose-500/20 text-rose-300 text-[10px]"
                        >
                          Hide
                        </button>
                      </div>
                    </div>
                  ))}

                  {ALL_TABS.filter((id) => !settings.activeTabs.includes(id)).length > 0 && (
                    <div className="pt-2 space-y-1.5">
                      <div className="text-[11px] text-zinc-400">{t('InactiveTabs', 'Inactive tabs')}</div>
                      <div className="flex flex-wrap gap-1.5">
                        {ALL_TABS.filter((id) => !settings.activeTabs.includes(id)).map((tab) => (
                          <button
                            key={tab}
                            onClick={() => toggleTabActive(tab)}
                            className="px-2.5 py-1 rounded-lg bg-white/10 hover:bg-white/15 text-xs capitalize"
                          >
                            + {tab}
                          </button>
                        ))}
                      </div>
                    </div>
                  )}
                </div>
              </div>
            )}

            {/* SponsorBlock Section */}
            {activeSection === 'sponsorblock' && (
              <div className="space-y-4">
                <div className="rounded-xl bg-white/5 border border-white/10 p-3 space-y-1 divide-y divide-white/5">
                  {[
                    { key: 'enableSponsorBlock' as const, title: t('EnableSponsorBlock', 'Enable'), desc: t('EnableSponsorBlockDesc', 'Activates SponsorBlock') },
                    { key: 'sbPlayerButton' as const, title: t('SbPlayerButton', 'Display button in overlay') },
                    { key: 'sbShowNotifications' as const, title: t('ShowNotifications', 'Show notifications') },
                    { key: 'sbSegmentSkipAudio' as const, title: t('SegmentSkipAudio', 'Audio notification (SponsorAudio.m4a)') },
                    { key: 'sbDurationWithoutSegments' as const, title: t('DurationWithoutSegments', 'Display new duration') },
                  ].map((item) => {
                    const checked = Boolean(settings[item.key]);
                    return (
                      <div key={item.key} className="flex items-center justify-between py-2.5 first:pt-0 last:pb-0">
                        <div>
                          <div className="text-xs font-medium">{item.title}</div>
                          {item.desc && <div className="text-[11px] text-zinc-400">{item.desc}</div>}
                        </div>
                        <button
                          onClick={() => updateSetting(item.key, !checked)}
                          className={`relative inline-flex h-6 w-11 shrink-0 rounded-full transition-colors ${
                            checked ? 'bg-[#BF80E6]' : 'bg-zinc-700'
                          }`}
                        >
                          <span
                            className={`inline-block h-5 w-5 mt-0.5 rounded-full bg-white transition-transform ${
                              checked ? 'translate-x-5.5' : 'translate-x-0.5'
                            }`}
                          />
                        </button>
                      </div>
                    );
                  })}
                </div>

                <div className="space-y-2">
                  <div className="text-xs font-semibold text-zinc-300">{t('Segments', 'Segments')}</div>
                  {SB_CATEGORIES.map((cat) => (
                    <div
                      key={cat.id}
                      className="flex items-center justify-between gap-2 px-3 py-2 rounded-xl bg-white/5 border border-white/10"
                    >
                      <div className="flex items-center gap-2 min-w-0">
                        <span
                          className="w-3 h-3 rounded-full shrink-0"
                          style={{ backgroundColor: settings.sbColors[cat.id] }}
                        />
                        <span className="text-xs font-medium truncate">{t(cat.titleKey, cat.fallback)}</span>
                      </div>
                      <select
                        value={settings.sbActions[cat.id]}
                        onChange={(e) =>
                          updateSetting('sbActions', {
                            ...settings.sbActions,
                            [cat.id]: e.target.value as SponsorBlockAction,
                          })
                        }
                        className="bg-zinc-900 border border-white/15 rounded-lg px-2 py-1 text-[11px] text-white"
                      >
                        <option value="skip">{t('Sb.Skip', 'Auto-skip')}</option>
                        <option value="ask">{t('Sb.Ask', 'Ask')}</option>
                        <option value="display">{t('Sb.Display', 'Display in player')}</option>
                        <option value="disable">{t('Sb.Disable', 'Disable')}</option>
                      </select>
                    </div>
                  ))}
                </div>

                <div className="rounded-xl bg-white/5 border border-white/10 p-3 space-y-2">
                  <div className="text-xs font-semibold">{t('Sb.Whitelist', 'Whitelisted channels')}</div>
                  {settings.sbWhitelist.length === 0 ? (
                    <p className="text-[11px] text-zinc-500">
                      {t('Sb.ChannelsHere', 'Whitelisted channels appear here (toggle shield icon in player)')}
                    </p>
                  ) : (
                    <div className="flex flex-wrap gap-1.5">
                      {settings.sbWhitelist.map((ch) => (
                        <button
                          key={ch}
                          onClick={() => toggleWhitelistChannel(ch)}
                          className="flex items-center gap-1 px-2.5 py-1 rounded-full bg-white/10 text-xs text-zinc-200 hover:bg-rose-500/20"
                        >
                          <span>{ch}</span>
                          <X className="w-3 h-3" />
                        </button>
                      ))}
                    </div>
                  )}
                </div>
              </div>
            )}

            {/* Preferences & Cache */}
            {activeSection === 'preferences' && (
              <div className="space-y-3">
                <div className="rounded-xl bg-white/5 border border-white/10 p-3.5 space-y-2.5">
                  <div className="text-xs font-semibold text-zinc-300">
                    {t('ManagePreferences', 'Preferences management')}
                  </div>
                  <button
                    onClick={exportSettings}
                    className="w-full flex items-center justify-between px-3 py-2.5 rounded-xl bg-white/5 hover:bg-white/10 text-xs font-medium"
                  >
                    <span className="flex items-center gap-2">
                      <Download className="w-4 h-4 text-[#E36678]" />
                      {t('ExportPreferences', 'Export preferences')}
                    </span>
                    <ChevronRight className="w-4 h-4 text-zinc-500" />
                  </button>

                  <button
                    onClick={() => fileInputRef.current?.click()}
                    className="w-full flex items-center justify-between px-3 py-2.5 rounded-xl bg-white/5 hover:bg-white/10 text-xs font-medium"
                  >
                    <span className="flex items-center gap-2">
                      <Upload className="w-4 h-4 text-[#BF80E6]" />
                      {t('ImportPreferences', 'Import preferences')}
                    </span>
                    <ChevronRight className="w-4 h-4 text-zinc-500" />
                  </button>
                  <input
                    ref={fileInputRef}
                    type="file"
                    accept="application/json"
                    className="hidden"
                    onChange={(e) => {
                      const file = e.target.files?.[0];
                      if (!file) return;
                      const reader = new FileReader();
                      reader.onload = () => {
                        if (typeof reader.result === 'string') {
                          importSettings(reader.result);
                        }
                      };
                      reader.readAsText(file);
                      e.target.value = '';
                    }}
                  />

                  <button
                    onClick={resetSettings}
                    className="w-full flex items-center justify-between px-3 py-2.5 rounded-xl bg-rose-500/10 hover:bg-rose-500/20 text-rose-300 text-xs font-medium"
                  >
                    <span className="flex items-center gap-2">
                      <RotateCcw className="w-4 h-4" />
                      {t('ResetSettings', 'Restore default settings')}
                    </span>
                    <ChevronRight className="w-4 h-4" />
                  </button>
                </div>

                <div className="rounded-xl bg-white/5 border border-white/10 p-3.5 space-y-2.5">
                  <div className="text-xs font-semibold text-zinc-300">{t('ManageCache', 'Cache management')}</div>
                  <div className="flex items-center justify-between py-1">
                    <span className="text-xs">{t('ClearCacheAtStart', 'Clear cache on startup')}</span>
                    <button
                      onClick={() => updateSetting('clearCacheAtStart', !settings.clearCacheAtStart)}
                      className={`relative inline-flex h-6 w-11 rounded-full transition-colors ${
                        settings.clearCacheAtStart ? 'bg-[#BF80E6]' : 'bg-zinc-700'
                      }`}
                    >
                      <span
                        className={`inline-block h-5 w-5 mt-0.5 rounded-full bg-white transition-transform ${
                          settings.clearCacheAtStart ? 'translate-x-5.5' : 'translate-x-0.5'
                        }`}
                      />
                    </button>
                  </div>

                  <button
                    onClick={clearCache}
                    className="w-full flex items-center justify-between px-3 py-2.5 rounded-xl bg-white/5 hover:bg-white/10 text-xs font-medium"
                  >
                    <span className="flex items-center gap-2">
                      <Trash2 className="w-4 h-4 text-zinc-300" />
                      {t('ClearCache', 'Clear cache')}
                    </span>
                    <span className="text-zinc-400 font-mono">{cacheSizeLabel}</span>
                  </button>
                </div>
              </div>
            )}

            {/* About, Credits & Repository Screenshots */}
            {activeSection === 'about' && (
              <div className="space-y-4">
                <div className="rounded-xl overflow-hidden border border-white/10 bg-white/5">
                  <img src="/assets/header.png" alt="YouTube Plus Banner" className="w-full h-28 object-cover" />
                  <div className="p-3.5 space-y-1.5">
                    <div className="flex items-center justify-between">
                      <span className="text-sm font-bold">YouTube Plus (YTLite)</span>
                      <span className="text-[11px] font-mono text-zinc-400">com.dvntm.ytlite</span>
                    </div>
                    <p className="text-xs text-zinc-400 leading-relaxed">
                      Web interactive port of the iOS YouTube Plus tweak. Replicates live feed filtering, SponsorBlock segment skipping, OLED dark theme, player gestures, Shorts customization, Download Manager, and 13 community localizations.
                    </p>
                  </div>
                </div>

                <div className="rounded-xl bg-white/5 border border-white/10 p-3 space-y-2">
                  <div className="text-xs font-semibold">Integrated Tweaks & Libraries</div>
                  <div className="text-[11px] text-zinc-400 space-y-1">
                    <div>· <strong className="text-zinc-200">YouPiP / YTUHD / YouQuality / Return YouTube Dislikes</strong> — PoomSmart</div>
                    <div>· <strong className="text-zinc-200">DontEatMyContent</strong> — therealFoxster</div>
                    <div>· <strong className="text-zinc-200">YTNoShorts</strong> — MiRO92</div>
                    <div>· <strong className="text-zinc-200">Developer</strong> — Dayanch96</div>
                  </div>
                  <a
                    href="https://github.com/dayanch96/YTLite"
                    target="_blank"
                    rel="noreferrer"
                    className="inline-flex items-center gap-1.5 text-xs text-[#ff93a3] hover:underline pt-1"
                  >
                    <span>{t('VisitGithub', 'Github repository')}</span>
                    <ExternalLink className="w-3 h-3" />
                  </a>
                </div>

                <div className="space-y-2">
                  <div className="text-xs font-semibold">Original iOS Screenshots</div>
                  <div className="flex gap-2 overflow-x-auto pb-2">
                    {[1, 2, 3, 4, 5, 6, 7, 8, 9].map((num) => (
                      <img
                        key={num}
                        src={`/assets/scr${num}.jpg`}
                        alt={`YTLite Screenshot ${num}`}
                        className="h-44 rounded-lg border border-white/10 object-cover shrink-0"
                      />
                    ))}
                  </div>
                </div>
              </div>
            )}

            {/* Standard Toggle List for the active section */}
            {currentToggles.length > 0 && (
              <div className="rounded-xl bg-white/5 border border-white/10 px-3.5 py-1">
                {currentToggles.map(renderToggleRow)}
              </div>
            )}
          </div>
        </div>
      )}

      {/* Shorts Only Mode Confirmation Modal (from Settings.x) */}
      {shortsWarningPending && (
        <div className="fixed inset-0 z-50 flex items-center justify-center bg-black/75 p-4">
          <div className="w-full max-w-sm rounded-2xl bg-zinc-900 border border-white/15 p-5 space-y-4 shadow-2xl">
            <h3 className="text-base font-bold text-white">{t('Warning', 'Warning')}</h3>
            <p className="text-xs text-zinc-300 whitespace-pre-line leading-relaxed">
              {t('ShortsOnlyWarning', 'Are you sure you want to activate Shorts Only Mode?')}
            </p>
            <div className="flex items-center justify-end gap-2">
              <button
                onClick={() => setShortsWarningPending(false)}
                className="px-4 py-2 rounded-xl bg-white/10 hover:bg-white/15 text-xs font-semibold"
              >
                {t('No', 'No')}
              </button>
              <button
                onClick={() => {
                  updateSetting('shortsOnlyMode', true);
                  setShortsWarningPending(false);
                }}
                className="px-4 py-2 rounded-xl bg-[#E36678] hover:bg-[#d45567] text-xs font-semibold text-white"
              >
                {t('Yes', 'Yes')}
              </button>
            </div>
          </div>
        </div>
      )}
    </div>
  );
};
