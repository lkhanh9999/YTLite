import React, { createContext, useCallback, useContext, useEffect, useMemo, useState } from 'react';
import localesData from '../data/locales.json';
import {
  SponsorBlockCategory,
  SupportedLocale,
  TabId,
  YTLiteSettings,
} from '../types/ytlite';

const STORAGE_KEY = 'com.dvntm.ytlite.settings';
const CACHE_STORAGE_KEY = 'com.dvntm.ytlite.cacheSizeKb';

export const DEFAULT_SB_COLORS: Record<SponsorBlockCategory, string> = {
  sponsor: '#00D400',
  intro: '#00FFFF',
  outro: '#0202ED',
  interaction: '#CC00FF',
  selfpromo: '#FFFF00',
  music_offtopic: '#FF9900',
  preview: '#008FD6',
  poi_highlight: '#FF1684',
  filler: '#7300FF',
};

export const DEFAULT_SETTINGS: YTLiteSettings = {
  language: 'en',
  advancedMode: true,

  // Defaults mirrored from Utils/YTLUserDefaults.m
  noAds: true,
  backgroundPlayback: true,

  downloadManager: true,
  ytlButtonPosition: 'both',
  audioDRC: true,
  embedThumbnails: true,
  embedCaps: true,
  postManager: true,
  commentManager: true,
  saveProfilePhoto: true,

  noCast: false,
  noNotifsButton: false,
  noSearchButton: false,
  noVoiceSearchButton: false,
  stickyNavbar: true,
  noSubbar: false,
  noYTLogo: false,
  premiumYTLogo: true,

  hideShorts: false,
  keepSubsShorts: true,
  removeCommunityPosts: false,
  removeMixPlaylists: false,
  removeLiveVids: false,
  removeHorizontalFeeds: false,
  removePlayables: true,
  fixAlbums: false,

  sleepTimer: true,
  speedControls: true,
  muteButton: true,
  lockButton: true,
  hideOverlayTitle: false,
  hideAutoplay: false,
  hideSubs: false,
  hidePrevNext: false,
  replacePrevNext: false,
  noDarkBg: false,
  noEndScreenCards: false,
  noFullscreenActions: false,
  noHUDMsgs: false,
  persistentProgressBar: false,
  redProgressBar: false,
  noPromotionCards: true,
  noWatermarks: false,
  disableAmbientMode: false,
  videoEndTime: true,
  hour24Format: true,
  noRelatedWatchNexts: false,
  removeInlineComment: false,
  noSubUnderPlayer: false,
  playerNoShare: false,
  playerNoRemix: false,
  playerNoDownload: false,
  playerNoClip: false,
  playerNoSave: false,

  defaultPlaybackRate: 1.0,
  holdToSpeed: 'standard',
  holdToSpeedRate: 2.0,
  wiFiQuality: '2160p60',
  cellQuality: '1080p60',
  disableAutoplay: false,
  disableAutoCaptions: false,
  noContentWarning: true,
  copyWithTimestamp: true,
  pauseOnOverlay: false,
  tapToSeek: true,
  seekAnywhere: true,
  leftSideGesture: 'brightness',
  rightSideGesture: 'volume',

  shortsOnlyMode: false,
  autoSkipShorts: false,
  shortsProgress: true,
  shortsToRegular: true,
  hideShortsLogo: false,
  hideShortsSearch: false,
  hideShortsCamera: false,
  hideShortsMore: false,
  hideShortsLike: false,
  hideShortsDislike: false,
  hideShortsComments: false,
  hideShortsShare: false,
  hideShortsRemix: false,
  hideShortsSubscribe: false,
  hideShortsUsername: false,
  hideShortsDescription: false,

  startupTab: 'home',
  removeLabels: false,
  removeIndicators: false,
  activeTabs: ['home', 'explore', 'shorts', 'subscriptions', 'library'],

  oledTheme: false,
  noSearchHistory: false,
  stickSortComments: true,
  hideSortComments: false,
  oldYTUI: false,
  disableRTL: false,
  removePlayNext: false,
  removeDownloadMenu: false,
  removeWatchLaterMenu: false,
  removeSaveToPlaylistMenu: false,
  removeShareMenu: false,
  removeNotInterestedMenu: false,
  removeDontRecommendMenu: false,

  enableSponsorBlock: true,
  sbPlayerButton: true,
  sbShowNotifications: true,
  sbSegmentSkipAudio: true,
  sbDurationWithoutSegments: true,
  sbActions: {
    sponsor: 'skip',
    intro: 'skip',
    outro: 'display',
    interaction: 'ask',
    selfpromo: 'skip',
    music_offtopic: 'display',
    preview: 'display',
    poi_highlight: 'display',
    filler: 'display',
  },
  sbColors: { ...DEFAULT_SB_COLORS },
  sbWhitelist: [],

  clearCacheAtStart: false,
};

interface ToastItem {
  id: number;
  message: string;
}

interface YTLiteContextValue {
  settings: YTLiteSettings;
  updateSetting: <K extends keyof YTLiteSettings>(key: K, value: YTLiteSettings[K]) => void;
  updateSettingsBatch: (patch: Partial<YTLiteSettings>) => void;
  resetSettings: () => void;
  importSettings: (rawJson: string) => boolean;
  exportSettings: () => void;
  t: (key: string, fallback?: string) => string;
  toasts: ToastItem[];
  showToast: (message: string, bypassNoHud?: boolean) => void;
  cacheSizeLabel: string;
  clearCache: () => void;
  toggleWhitelistChannel: (channel: string) => void;
  isRtl: boolean;
}

const locales = localesData as Record<string, Record<string, string>>;

const YTLiteContext = createContext<YTLiteContextValue | null>(null);

function loadInitialSettings(): YTLiteSettings {
  try {
    const raw = localStorage.getItem(STORAGE_KEY);
    if (!raw) return DEFAULT_SETTINGS;
    const parsed = JSON.parse(raw);
    return {
      ...DEFAULT_SETTINGS,
      ...parsed,
      sbActions: { ...DEFAULT_SETTINGS.sbActions, ...(parsed.sbActions || {}) },
      sbColors: { ...DEFAULT_SETTINGS.sbColors, ...(parsed.sbColors || {}) },
      activeTabs: Array.isArray(parsed.activeTabs) && parsed.activeTabs.length > 0
        ? parsed.activeTabs
        : DEFAULT_SETTINGS.activeTabs,
      sbWhitelist: Array.isArray(parsed.sbWhitelist) ? parsed.sbWhitelist : [],
    };
  } catch {
    return DEFAULT_SETTINGS;
  }
}

export const YTLiteProvider: React.FC<{ children: React.ReactNode }> = ({ children }) => {
  const [settings, setSettings] = useState<YTLiteSettings>(loadInitialSettings);
  const [toasts, setToasts] = useState<ToastItem[]>([]);
  const [cacheKb, setCacheKb] = useState<number>(() => {
    try {
      const saved = localStorage.getItem(CACHE_STORAGE_KEY);
      if (saved !== null) return Number(saved) || 0;
    } catch {
      // ignore
    }
    return 42800;
  });

  useEffect(() => {
    try {
      localStorage.setItem(STORAGE_KEY, JSON.stringify(settings));
    } catch {
      // ignore storage quota
    }
  }, [settings]);

  useEffect(() => {
    if (settings.clearCacheAtStart) {
      setCacheKb(0);
      localStorage.setItem(CACHE_STORAGE_KEY, '0');
    }
  }, []);

  const showToast = useCallback(
    (message: string, bypassNoHud = false) => {
      if (settings.noHUDMsgs && !bypassNoHud) return;
      const id = Date.now() + Math.floor(Math.random() * 1000);
      setToasts((prev) => [...prev.slice(-2), { id, message }]);
      setTimeout(() => {
        setToasts((prev) => prev.filter((item) => item.id !== id));
      }, 2600);
    },
    [settings.noHUDMsgs]
  );

  const t = useCallback(
    (key: string, fallback?: string): string => {
      const langMap = locales[settings.language] || locales.en || {};
      const enMap = locales.en || {};
      return langMap[key] || enMap[key] || fallback || key;
    },
    [settings.language]
  );

  const updateSetting = useCallback(
    <K extends keyof YTLiteSettings>(key: K, value: YTLiteSettings[K]) => {
      setSettings((prev) => ({ ...prev, [key]: value }));
    },
    []
  );

  const updateSettingsBatch = useCallback((patch: Partial<YTLiteSettings>) => {
    setSettings((prev) => ({ ...prev, ...patch }));
  }, []);

  const resetSettings = useCallback(() => {
    setSettings(DEFAULT_SETTINGS);
    try {
      localStorage.removeItem(STORAGE_KEY);
    } catch {
      // ignore
    }
    showToast(t('Done', 'Done'), true);
  }, [showToast, t]);

  const exportSettings = useCallback(() => {
    const blob = new Blob([JSON.stringify(settings, null, 2)], { type: 'application/json' });
    const url = URL.createObjectURL(blob);
    const a = document.createElement('a');
    a.href = url;
    a.download = 'ytlite-preferences.json';
    a.click();
    URL.revokeObjectURL(url);
    showToast(t('Done', 'Exported preferences'), true);
  }, [settings, showToast, t]);

  const importSettings = useCallback(
    (rawJson: string): boolean => {
      try {
        const parsed = JSON.parse(rawJson);
        if (!parsed || typeof parsed !== 'object') {
          showToast(t('Error.FailedToImport', 'Failed to import preferences'), true);
          return false;
        }
        setSettings((prev) => ({
          ...DEFAULT_SETTINGS,
          ...prev,
          ...parsed,
          sbActions: { ...DEFAULT_SETTINGS.sbActions, ...(parsed.sbActions || {}) },
          sbColors: { ...DEFAULT_SETTINGS.sbColors, ...(parsed.sbColors || {}) },
          activeTabs:
            Array.isArray(parsed.activeTabs) && parsed.activeTabs.length > 0
              ? (parsed.activeTabs as TabId[])
              : prev.activeTabs,
        }));
        showToast(t('Done', 'Imported preferences'), true);
        return true;
      } catch {
        showToast(t('Error.FailedToImport', 'Failed to import preferences'), true);
        return false;
      }
    },
    [showToast, t]
  );

  const clearCache = useCallback(() => {
    setCacheKb(0);
    try {
      localStorage.setItem(CACHE_STORAGE_KEY, '0');
    } catch {
      // ignore
    }
    showToast(t('Done', 'Cache cleared'), true);
  }, [showToast, t]);

  const toggleWhitelistChannel = useCallback(
    (channel: string) => {
      setSettings((prev) => {
        const exists = prev.sbWhitelist.includes(channel);
        const next = exists
          ? prev.sbWhitelist.filter((c) => c !== channel)
          : [...prev.sbWhitelist, channel];
        return { ...prev, sbWhitelist: next };
      });
    },
    []
  );

  const cacheSizeLabel = useMemo(() => {
    if (cacheKb <= 0) return '0 KB';
    if (cacheKb < 1024) return `${cacheKb} KB`;
    return `${(cacheKb / 1024).toFixed(1)} MB`;
  }, [cacheKb]);

  const isRtl = settings.language === 'ar' && !settings.disableRTL;

  const value = useMemo<YTLiteContextValue>(
    () => ({
      settings,
      updateSetting,
      updateSettingsBatch,
      resetSettings,
      importSettings,
      exportSettings,
      t,
      toasts,
      showToast,
      cacheSizeLabel,
      clearCache,
      toggleWhitelistChannel,
      isRtl,
    }),
    [
      settings,
      updateSetting,
      updateSettingsBatch,
      resetSettings,
      importSettings,
      exportSettings,
      t,
      toasts,
      showToast,
      cacheSizeLabel,
      clearCache,
      toggleWhitelistChannel,
      isRtl,
    ]
  );

  return <YTLiteContext.Provider value={value}>{children}</YTLiteContext.Provider>;
};

export function useYTLite(): YTLiteContextValue {
  const ctx = useContext(YTLiteContext);
  if (!ctx) throw new Error('useYTLite must be used inside YTLiteProvider');
  return ctx;
}
