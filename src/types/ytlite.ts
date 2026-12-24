export type YtlButtonPosition = 'under' | 'overlay' | 'both';
export type HoldToSpeedMode = 'disabled' | 'standard' | 'extended';
export type SponsorBlockAction = 'disable' | 'skip' | 'ask' | 'display';
export type SponsorBlockCategory =
  | 'sponsor'
  | 'intro'
  | 'outro'
  | 'interaction'
  | 'selfpromo'
  | 'music_offtopic'
  | 'preview'
  | 'poi_highlight'
  | 'filler';

export type TabId = 'home' | 'explore' | 'shorts' | 'subscriptions' | 'library';

export type SupportedLocale =
  | 'en'
  | 'vi'
  | 'ru'
  | 'es'
  | 'fr'
  | 'it'
  | 'ja'
  | 'ko'
  | 'pl'
  | 'tr'
  | 'ar'
  | 'zh-Hans'
  | 'zh-Hant';

export interface YTLiteSettings {
  // Meta & Language
  language: SupportedLocale;
  advancedMode: boolean;

  // General
  noAds: boolean;
  backgroundPlayback: boolean;

  // Downloading
  downloadManager: boolean;
  ytlButtonPosition: YtlButtonPosition;
  audioDRC: boolean;
  embedThumbnails: boolean;
  embedCaps: boolean;
  postManager: boolean;
  commentManager: boolean;
  saveProfilePhoto: boolean;

  // Navbar
  noCast: boolean;
  noNotifsButton: boolean;
  noSearchButton: boolean;
  noVoiceSearchButton: boolean;
  stickyNavbar: boolean;
  noSubbar: boolean;
  noYTLogo: boolean;
  premiumYTLogo: boolean;

  // Feed
  hideShorts: boolean;
  keepSubsShorts: boolean;
  removeCommunityPosts: boolean;
  removeMixPlaylists: boolean;
  removeLiveVids: boolean;
  removeHorizontalFeeds: boolean;
  removePlayables: boolean;
  fixAlbums: boolean;

  // Player Interface
  sleepTimer: boolean;
  speedControls: boolean;
  muteButton: boolean;
  lockButton: boolean;
  hideOverlayTitle: boolean;
  hideAutoplay: boolean;
  hideSubs: boolean;
  hidePrevNext: boolean;
  replacePrevNext: boolean;
  noDarkBg: boolean;
  noEndScreenCards: boolean;
  noFullscreenActions: boolean;
  noHUDMsgs: boolean;
  persistentProgressBar: boolean;
  redProgressBar: boolean;
  noPromotionCards: boolean;
  noWatermarks: boolean;
  disableAmbientMode: boolean;
  videoEndTime: boolean;
  hour24Format: boolean;
  noRelatedWatchNexts: boolean;
  removeInlineComment: boolean;
  noSubUnderPlayer: boolean;
  playerNoShare: boolean;
  playerNoRemix: boolean;
  playerNoDownload: boolean;
  playerNoClip: boolean;
  playerNoSave: boolean;

  // Player Actions & Gestures
  defaultPlaybackRate: number;
  holdToSpeed: HoldToSpeedMode;
  holdToSpeedRate: number;
  wiFiQuality: string;
  cellQuality: string;
  disableAutoplay: boolean;
  disableAutoCaptions: boolean;
  noContentWarning: boolean;
  copyWithTimestamp: boolean;
  pauseOnOverlay: boolean;
  tapToSeek: boolean;
  seekAnywhere: boolean;
  leftSideGesture: 'none' | 'brightness' | 'volume';
  rightSideGesture: 'none' | 'brightness' | 'volume';

  // Shorts
  shortsOnlyMode: boolean;
  autoSkipShorts: boolean;
  shortsProgress: boolean;
  shortsToRegular: boolean;
  hideShortsLogo: boolean;
  hideShortsSearch: boolean;
  hideShortsCamera: boolean;
  hideShortsMore: boolean;
  hideShortsLike: boolean;
  hideShortsDislike: boolean;
  hideShortsComments: boolean;
  hideShortsShare: boolean;
  hideShortsRemix: boolean;
  hideShortsSubscribe: boolean;
  hideShortsUsername: boolean;
  hideShortsDescription: boolean;

  // Tab bar
  startupTab: TabId;
  removeLabels: boolean;
  removeIndicators: boolean;
  activeTabs: TabId[];

  // Interface & Context Menu
  oledTheme: boolean;
  noSearchHistory: boolean;
  stickSortComments: boolean;
  hideSortComments: boolean;
  oldYTUI: boolean;
  disableRTL: boolean;
  removePlayNext: boolean;
  removeDownloadMenu: boolean;
  removeWatchLaterMenu: boolean;
  removeSaveToPlaylistMenu: boolean;
  removeShareMenu: boolean;
  removeNotInterestedMenu: boolean;
  removeDontRecommendMenu: boolean;

  // SponsorBlock
  enableSponsorBlock: boolean;
  sbPlayerButton: boolean;
  sbShowNotifications: boolean;
  sbSegmentSkipAudio: boolean;
  sbDurationWithoutSegments: boolean;
  sbActions: Record<SponsorBlockCategory, SponsorBlockAction>;
  sbColors: Record<SponsorBlockCategory, string>;
  sbWhitelist: string[];

  // Cache
  clearCacheAtStart: boolean;
}

export interface SponsorSegment {
  id: string;
  category: SponsorBlockCategory;
  startTime: number;
  endTime: number;
}

export interface CommentItem {
  id: string;
  author: string;
  avatarColor: string;
  text: string;
  likes: string;
  timeAgo: string;
  timestampSeconds?: number;
  isTop?: boolean;
}

export interface VideoItem {
  id: string;
  title: string;
  channel: string;
  channelAvatarColor: string;
  views: string;
  publishedAt: string;
  durationSeconds: number;
  thumbnailUrl: string;
  videoUrl: string;
  description: string;
  category: string;
  isLive?: boolean;
  isMix?: boolean;
  isAd?: boolean;
  hasPaidPromotion?: boolean;
  isSubscribed?: boolean;
  likes: string;
  dislikes: string;
  sponsorSegments: SponsorSegment[];
  audioTracks: string[];
  captions: string[];
  comments: CommentItem[];
}

export interface ShortItem {
  id: string;
  title: string;
  channel: string;
  likes: string;
  dislikes: string;
  commentsCount: string;
  durationSeconds: number;
  gradient: string;
  videoUrl: string;
  audioName: string;
  isSubscribedFeed?: boolean;
}

export interface CommunityPost {
  id: string;
  channel: string;
  channelColor: string;
  timeAgo: string;
  text: string;
  likes: string;
  commentsCount: string;
  imagePreview?: string;
}
