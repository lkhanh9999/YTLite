import React, { useEffect, useState } from 'react';
import {
  Camera,
  ChevronDown,
  ChevronUp,
  ExternalLink,
  MessageSquare,
  MoreVertical,
  Music2,
  Repeat,
  Search,
  Share2,
  ThumbsDown,
  ThumbsUp,
} from 'lucide-react';
import { useYTLite } from '../context/YTLiteContext';
import { SAMPLE_SHORTS, SAMPLE_VIDEOS } from '../data/mockCatalog';
import { ShortItem, VideoItem } from '../types/ytlite';

interface ShortsViewProps {
  onOpenAsRegularVideo: (video: VideoItem) => void;
}

export const ShortsView: React.FC<ShortsViewProps> = ({ onOpenAsRegularVideo }) => {
  const { settings, updateSetting, t, showToast } = useYTLite();
  const [index, setIndex] = useState(0);
  const [progress, setProgress] = useState(0);
  const [speedBoost, setSpeedBoost] = useState(false);

  const current: ShortItem = SAMPLE_SHORTS[index % SAMPLE_SHORTS.length];

  useEffect(() => {
    setProgress(0);
  }, [index]);

  useEffect(() => {
    const timer = window.setInterval(() => {
      setProgress((prev) => {
        const next = prev + (speedBoost ? 2.8 : 1.4);
        if (next >= 100) {
          if (settings.autoSkipShorts) {
            setIndex((i) => (i + 1) % SAMPLE_SHORTS.length);
            return 0;
          }
          return 0;
        }
        return next;
      });
    }, 200);
    return () => window.clearInterval(timer);
  }, [speedBoost, settings.autoSkipShorts]);

  const convertShortToVideo = (short: ShortItem): VideoItem => ({
    ...SAMPLE_VIDEOS[0],
    id: short.id,
    title: short.title,
    channel: short.channel,
    videoUrl: short.videoUrl,
    durationSeconds: short.durationSeconds,
    likes: short.likes,
    dislikes: short.dislikes,
    sponsorSegments: [],
  });

  return (
    <div className="relative h-full w-full flex flex-col items-center justify-center bg-black overflow-hidden select-none">
      {/* Shorts Only Mode Banner */}
      {settings.shortsOnlyMode && (
        <div className="w-full px-3 py-1.5 bg-[#E36678]/20 border-b border-[#E36678]/40 flex items-center justify-between text-[11px] text-rose-200 z-30">
          <span>Shorts Only Mode active</span>
          <button
            onClick={() => {
              updateSetting('shortsOnlyMode', false);
              showToast(t('ShortsModeTurnedOff', 'Shorts Only Mode has been turned off'), true);
            }}
            className="px-2 py-0.5 rounded bg-[#E36678] text-white font-semibold"
          >
            Exit
          </button>
        </div>
      )}

      {/* Vertical Shorts Stage */}
      <div
        className={`relative flex-1 w-full max-w-sm mx-auto my-2 rounded-2xl overflow-hidden bg-gradient-to-br ${current.gradient} border border-white/10 shadow-2xl flex flex-col justify-between`}
        onMouseDown={() => setSpeedBoost(true)}
        onMouseUp={() => setSpeedBoost(false)}
        onMouseLeave={() => setSpeedBoost(false)}
        onTouchStart={() => setSpeedBoost(true)}
        onTouchEnd={() => setSpeedBoost(false)}
      >
        {/* Top Overlay */}
        <div className="relative z-20 flex items-center justify-between p-3.5 bg-gradient-to-b from-black/65 to-transparent">
          {!settings.hideShortsLogo ? (
            <span className="text-sm font-bold tracking-tight text-white">Shorts</span>
          ) : (
            <span />
          )}

          <div className="flex items-center gap-2">
            {speedBoost && (
              <span className="px-2 py-0.5 rounded-full bg-black/70 text-[10px] font-bold text-[#E36678]">
                2.0×
              </span>
            )}
            {!settings.hideShortsSearch && (
              <button
                onClick={() => showToast('Shorts search', true)}
                className="p-1.5 rounded-full bg-black/35 hover:bg-black/60 text-white"
              >
                <Search className="w-4 h-4" />
              </button>
            )}
            {!settings.hideShortsCamera && (
              <button
                onClick={() => showToast('Create Short', true)}
                className="p-1.5 rounded-full bg-black/35 hover:bg-black/60 text-white"
              >
                <Camera className="w-4 h-4" />
              </button>
            )}
            {!settings.hideShortsMore && (
              <button
                onClick={() => {
                  if (settings.shortsToRegular) {
                    onOpenAsRegularVideo(convertShortToVideo(current));
                  } else {
                    showToast('Shorts options', true);
                  }
                }}
                className="p-1.5 rounded-full bg-black/35 hover:bg-black/60 text-white"
                title={settings.shortsToRegular ? t('OpenAsRegularVideo', 'Open as regular video') : 'More'}
              >
                <MoreVertical className="w-4 h-4" />
              </button>
            )}
          </div>
        </div>

        {/* Center Background Video + Open as Regular Video chip */}
        <div className="absolute inset-0 z-0 opacity-65">
          <video
            key={current.id}
            src={current.videoUrl}
            autoPlay
            loop={!settings.autoSkipShorts}
            muted
            playsInline
            className="w-full h-full object-cover"
          />
        </div>

        {/* Bottom Info + Right Action Rail */}
        <div className="relative z-20 flex items-end justify-between gap-3 p-4 bg-gradient-to-t from-black/85 via-black/35 to-transparent">
          <div className="flex-1 min-w-0 space-y-2">
            {settings.shortsToRegular && (
              <button
                onClick={(e) => {
                  e.stopPropagation();
                  onOpenAsRegularVideo(convertShortToVideo(current));
                }}
                className="inline-flex items-center gap-1 px-2.5 py-1 rounded-full bg-white/15 hover:bg-white/25 text-[11px] font-medium text-white backdrop-blur-sm"
              >
                <ExternalLink className="w-3 h-3" />
                <span>{t('OpenAsRegularVideo', 'Open as regular video')}</span>
              </button>
            )}

            {!settings.hideShortsUsername && (
              <div className="flex items-center gap-2">
                <div className="w-7 h-7 rounded-full bg-[#E36678] flex items-center justify-center text-[10px] font-bold">
                  {current.channel.slice(1, 3).toUpperCase()}
                </div>
                <span className="text-xs font-semibold text-white truncate">{current.channel}</span>
                {!settings.hideShortsSubscribe && (
                  <button
                    onClick={(e) => {
                      e.stopPropagation();
                      showToast(`Subscribed to ${current.channel}`, true);
                    }}
                    className="px-2.5 py-1 rounded-full bg-white text-black text-[11px] font-semibold"
                  >
                    Subscribe
                  </button>
                )}
              </div>
            )}

            {!settings.hideShortsDescription && (
              <p className="text-xs text-zinc-100 leading-snug line-clamp-2">{current.title}</p>
            )}

            <div className="flex items-center gap-1.5 text-[11px] text-zinc-300">
              <Music2 className="w-3 h-3 shrink-0" />
              <span className="truncate">{current.audioName}</span>
            </div>
          </div>

          {/* Right Action Rail */}
          <div className="flex flex-col items-center gap-3.5 shrink-0" onClick={(e) => e.stopPropagation()}>
            {!settings.hideShortsLike && (
              <button
                onClick={() => showToast('Liked Short', true)}
                className="flex flex-col items-center gap-0.5 text-white"
              >
                <div className="p-2 rounded-full bg-black/45 hover:bg-black/65">
                  <ThumbsUp className="w-4 h-4" />
                </div>
                <span className="text-[10px]">{current.likes}</span>
              </button>
            )}

            {!settings.hideShortsDislike && (
              <button
                onClick={() => showToast('Disliked Short', true)}
                className="flex flex-col items-center gap-0.5 text-white"
              >
                <div className="p-2 rounded-full bg-black/45 hover:bg-black/65">
                  <ThumbsDown className="w-4 h-4" />
                </div>
                <span className="text-[10px]">{current.dislikes}</span>
              </button>
            )}

            {!settings.hideShortsComments && (
              <button
                onClick={() => showToast('Comments opened', true)}
                className="flex flex-col items-center gap-0.5 text-white"
              >
                <div className="p-2 rounded-full bg-black/45 hover:bg-black/65">
                  <MessageSquare className="w-4 h-4" />
                </div>
                <span className="text-[10px]">{current.commentsCount}</span>
              </button>
            )}

            {!settings.hideShortsShare && (
              <button
                onClick={() => showToast('Short link copied', true)}
                className="flex flex-col items-center gap-0.5 text-white"
              >
                <div className="p-2 rounded-full bg-black/45 hover:bg-black/65">
                  <Share2 className="w-4 h-4" />
                </div>
                <span className="text-[10px]">{t('Share', 'Share')}</span>
              </button>
            )}

            {!settings.hideShortsRemix && (
              <button
                onClick={() => showToast('Remix Short', true)}
                className="flex flex-col items-center gap-0.5 text-white"
              >
                <div className="p-2 rounded-full bg-black/45 hover:bg-black/65">
                  <Repeat className="w-4 h-4" />
                </div>
                <span className="text-[10px]">Remix</span>
              </button>
            )}

            <div className="flex flex-col gap-1 pt-1">
              <button
                onClick={() => setIndex((i) => (i - 1 + SAMPLE_SHORTS.length) % SAMPLE_SHORTS.length)}
                className="p-1.5 rounded-full bg-white/15 hover:bg-white/25 text-white"
                title="Previous Short"
              >
                <ChevronUp className="w-4 h-4" />
              </button>
              <button
                onClick={() => setIndex((i) => (i + 1) % SAMPLE_SHORTS.length)}
                className="p-1.5 rounded-full bg-white/15 hover:bg-white/25 text-white"
                title="Next Short"
              >
                <ChevronDown className="w-4 h-4" />
              </button>
            </div>
          </div>
        </div>

        {/* Shorts Progress Bar */}
        {settings.shortsProgress && (
          <div className="relative z-30 h-1 w-full bg-white/20">
            <div
              className="h-full bg-[#E36678] transition-all duration-150"
              style={{ width: `${progress}%` }}
            />
          </div>
        )}
      </div>
    </div>
  );
};
