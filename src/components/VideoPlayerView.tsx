import React, { useEffect, useMemo, useRef, useState } from 'react';
import {
  Bell,
  Bookmark,
  ChevronDown,
  Clock,
  Download,
  FastForward,
  Gauge,
  Lock,
  Maximize2,
  Minimize2,
  Moon,
  Pause,
  Play,
  Repeat,
  Rewind,
  Scissors,
  Share2,
  ShieldCheck,
  SkipBack,
  SkipForward,
  Sparkles,
  Subtitles,
  Sun,
  ThumbsDown,
  ThumbsUp,
  Unlock,
  Volume2,
  VolumeX,
  X,
} from 'lucide-react';
import { useYTLite } from '../context/YTLiteContext';
import { SAMPLE_VIDEOS } from '../data/mockCatalog';
import { SponsorSegment, VideoItem } from '../types/ytlite';
import { DownloadManagerModal } from './DownloadManagerModal';

interface VideoPlayerViewProps {
  video: VideoItem;
  onSelectVideo: (video: VideoItem) => void;
  onMinimize: () => void;
  onClose: () => void;
}

export const VideoPlayerView: React.FC<VideoPlayerViewProps> = ({
  video,
  onSelectVideo,
  onMinimize,
  onClose,
}) => {
  const { settings, t, showToast, toggleWhitelistChannel } = useYTLite();
  const videoRef = useRef<HTMLVideoElement | null>(null);
  const chimeAudioRef = useRef<HTMLAudioElement | null>(null);
  const holdTimerRef = useRef<number | null>(null);
  const lastSkippedIdRef = useRef<string | null>(null);

  const [isPlaying, setIsPlaying] = useState(!settings.disableAutoplay);
  const [currentTime, setCurrentTime] = useState(0);
  const [duration, setDuration] = useState(video.durationSeconds);
  const [playbackRate, setPlaybackRate] = useState(settings.defaultPlaybackRate);
  const [isMuted, setIsMuted] = useState(false);
  const [showOverlay, setShowOverlay] = useState(true);
  const [isLocked, setIsLocked] = useState(false);
  const [isFullscreen, setIsFullscreen] = useState(false);
  const [autoplayNext, setAutoplayNext] = useState(true);
  const [captionsOn, setCaptionsOn] = useState(!settings.disableAutoCaptions);
  const [isHoldingSpeed, setIsHoldingSpeed] = useState(false);
  const [preHoldRate, setPreHoldRate] = useState(settings.defaultPlaybackRate);
  const [brightness, setBrightness] = useState(100);
  const [volume, setVolume] = useState(85);
  const [gestureHud, setGestureHud] = useState<{ label: string; value: string } | null>(null);
  const [activePromptSeg, setActivePromptSeg] = useState<SponsorSegment | null>(null);
  const [unskipInfo, setUnskipInfo] = useState<{ seg: SponsorSegment; prevTime: number } | null>(null);
  const [showDownloadModal, setShowDownloadModal] = useState(false);
  const [showSleepTimerModal, setShowSleepTimerModal] = useState(false);
  const [sleepTimerSeconds, setSleepTimerSeconds] = useState<number | null>(null);
  const [commentSort, setCommentSort] = useState<'top' | 'newest'>('top');
  const [liked, setLiked] = useState(false);
  const [disliked, setDisliked] = useState(false);
  const [subscribed, setSubscribed] = useState(Boolean(video.isSubscribed));
  const [videoLoadFailed, setVideoLoadFailed] = useState(false);

  const isWhitelisted = settings.sbWhitelist.includes(video.channel);

  // Reset state when switching video
  useEffect(() => {
    setCurrentTime(0);
    setDuration(video.durationSeconds);
    setPlaybackRate(settings.defaultPlaybackRate);
    setIsPlaying(!settings.disableAutoplay);
    setActivePromptSeg(null);
    setUnskipInfo(null);
    setVideoLoadFailed(false);
    setSubscribed(Boolean(video.isSubscribed));
    lastSkippedIdRef.current = null;
  }, [video, settings.defaultPlaybackRate, settings.disableAutoplay]);

  // Sync playbackRate to HTML5 video element
  useEffect(() => {
    if (videoRef.current) {
      videoRef.current.playbackRate = playbackRate;
    }
  }, [playbackRate]);

  // Sync mute & volume
  useEffect(() => {
    if (videoRef.current) {
      videoRef.current.muted = isMuted;
      videoRef.current.volume = Math.max(0, Math.min(1, volume / 100));
    }
  }, [isMuted, volume]);

  // Fallback simulation timer so timeline & SponsorBlock run smoothly even if external MP4 stalls
  useEffect(() => {
    if (!isPlaying) return;
    const interval = window.setInterval(() => {
      const el = videoRef.current;
      if (el && !videoLoadFailed && el.readyState >= 2 && !el.paused) {
        setCurrentTime(el.currentTime);
      } else {
        setCurrentTime((prev) => {
          const next = prev + 0.25 * playbackRate;
          if (next >= duration) {
            setIsPlaying(false);
            return duration;
          }
          return next;
        });
      }
    }, 250);
    return () => window.clearInterval(interval);
  }, [isPlaying, playbackRate, duration, videoLoadFailed]);

  // Sleep timer countdown
  useEffect(() => {
    if (sleepTimerSeconds === null) return;
    if (sleepTimerSeconds <= 0) {
      setIsPlaying(false);
      videoRef.current?.pause();
      setSleepTimerSeconds(null);
      showToast(t('SleepTimer.StopMessage', 'Sleep timer ended. Playback has been paused.'), true);
      return;
    }
    const timer = window.setTimeout(() => {
      setSleepTimerSeconds((s) => (s !== null ? s - 1 : null));
    }, 1000);
    return () => window.clearTimeout(timer);
  }, [sleepTimerSeconds, showToast, t]);

  // SponsorBlock segment detection
  useEffect(() => {
    if (!settings.enableSponsorBlock || isWhitelisted) {
      setActivePromptSeg(null);
      return;
    }

    const activeSeg = video.sponsorSegments.find(
      (seg) => currentTime >= seg.startTime && currentTime < seg.endTime - 0.3
    );

    if (!activeSeg) {
      setActivePromptSeg(null);
      return;
    }

    const action = settings.sbActions[activeSeg.category] || 'display';
    if (action === 'skip' && lastSkippedIdRef.current !== activeSeg.id) {
      lastSkippedIdRef.current = activeSeg.id;
      const prevTime = currentTime;
      seekTo(activeSeg.endTime);
      setUnskipInfo({ seg: activeSeg, prevTime });
      if (settings.sbSegmentSkipAudio) {
        try {
          if (!chimeAudioRef.current) {
            chimeAudioRef.current = new Audio('/assets/SponsorAudio.m4a');
          }
          chimeAudioRef.current.currentTime = 0;
          chimeAudioRef.current.play().catch(() => {});
        } catch {
          // ignore autoplay restriction
        }
      }
      if (settings.sbShowNotifications) {
        const catName = t(`sb_${activeSeg.category}`, activeSeg.category);
        showToast(`${catName} ${t('SegmentSkipped', 'skipped').replace('%@', '')}`);
      }
      window.setTimeout(() => {
        setUnskipInfo((curr) => (curr?.seg.id === activeSeg.id ? null : curr));
      }, 4500);
    } else if (action === 'ask') {
      setActivePromptSeg(activeSeg);
    } else {
      setActivePromptSeg(null);
    }
  }, [currentTime, settings.enableSponsorBlock, settings.sbActions, settings.sbSegmentSkipAudio, settings.sbShowNotifications, isWhitelisted, video.sponsorSegments]);

  const seekTo = (time: number) => {
    const clamped = Math.max(0, Math.min(duration, time));
    setCurrentTime(clamped);
    if (videoRef.current && !videoLoadFailed) {
      try {
        videoRef.current.currentTime = clamped;
      } catch {
        // ignore
      }
    }
  };

  const togglePlay = () => {
    if (isLocked) return;
    const next = !isPlaying;
    setIsPlaying(next);
    if (videoRef.current && !videoLoadFailed) {
      if (next) videoRef.current.play().catch(() => {});
      else videoRef.current.pause();
    }
  };

  const handleOverlayToggle = () => {
    if (isLocked) return;
    const next = !showOverlay;
    setShowOverlay(next);
    if (settings.pauseOnOverlay) {
      if (next) {
        setIsPlaying(false);
        videoRef.current?.pause();
      } else {
        setIsPlaying(true);
        videoRef.current?.play().catch(() => {});
      }
    }
  };

  // Hold-to-speed gesture
  const startHoldSpeed = () => {
    if (settings.holdToSpeed === 'disabled' || isLocked) return;
    holdTimerRef.current = window.setTimeout(() => {
      setPreHoldRate(playbackRate);
      setPlaybackRate(settings.holdToSpeedRate);
      setIsHoldingSpeed(true);
    }, 280);
  };

  const stopHoldSpeed = () => {
    if (holdTimerRef.current) {
      window.clearTimeout(holdTimerRef.current);
      holdTimerRef.current = null;
    }
    if (isHoldingSpeed) {
      setPlaybackRate(preHoldRate);
      setIsHoldingSpeed(false);
    }
  };

  const triggerSideGesture = (side: 'left' | 'right', delta: number) => {
    const mode = side === 'left' ? settings.leftSideGesture : settings.rightSideGesture;
    if (mode === 'none') return;
    if (mode === 'brightness') {
      setBrightness((prev) => {
        const next = Math.max(30, Math.min(130, prev + delta));
        setGestureHud({ label: t('Toast.Brightness', 'Brightness'), value: `${next}%` });
        return next;
      });
    } else {
      setVolume((prev) => {
        const next = Math.max(0, Math.min(100, prev + delta));
        setGestureHud({ label: t('Toast.Volume', 'Volume'), value: `${next}%` });
        return next;
      });
    }
    window.setTimeout(() => setGestureHud(null), 1200);
  };

  const formatTime = (sec: number) => {
    const s = Math.max(0, Math.floor(sec));
    const m = Math.floor(s / 60);
    const r = s % 60;
    return `${m}:${r.toString().padStart(2, '0')}`;
  };

  const skippedTotal = useMemo(() => {
    if (!settings.enableSponsorBlock || isWhitelisted) return 0;
    return video.sponsorSegments.reduce((acc, seg) => {
      return settings.sbActions[seg.category] === 'skip' ? acc + (seg.endTime - seg.startTime) : acc;
    }, 0);
  }, [video.sponsorSegments, settings.enableSponsorBlock, settings.sbActions, isWhitelisted]);

  const effectiveDuration = Math.max(1, duration - (settings.sbDurationWithoutSegments ? skippedTotal : 0));

  const endTimeText = useMemo(() => {
    if (!settings.videoEndTime) return null;
    const remaining = Math.max(0, (duration - currentTime) / playbackRate);
    const finishDate = new Date(Date.now() + remaining * 1000);
    return finishDate.toLocaleTimeString([], {
      hour: '2-digit',
      minute: '2-digit',
      hour12: !settings.hour24Format,
    });
  }, [settings.videoEndTime, settings.hour24Format, currentTime, duration, playbackRate]);

  const sortedComments = useMemo(() => {
    const list = [...video.comments];
    if (commentSort === 'top') {
      return list.sort((a, b) => (b.isTop ? 1 : 0) - (a.isTop ? 1 : 0));
    }
    return list.reverse();
  }, [video.comments, commentSort]);

  const relatedVideos = SAMPLE_VIDEOS.filter(
    (v) => v.id !== video.id && !(settings.noAds && v.isAd)
  );

  const surfaceBg = settings.oledTheme ? 'bg-black' : 'bg-[#0f0f0f]';
  const cardBg = settings.oledTheme ? 'bg-zinc-950 border-zinc-800/80' : 'bg-zinc-900/80 border-white/10';

  return (
    <div className={`flex flex-col h-full ${surfaceBg} text-white overflow-y-auto`}>
      {/* Ambient glow */}
      <div className="relative">
        {!settings.disableAmbientMode && (
          <div
            className="pointer-events-none absolute -inset-x-6 -top-4 h-64 blur-3xl opacity-35 transition-opacity duration-700"
            style={{
              background:
                'radial-gradient(circle at 30% 40%, #E36678 0%, rgba(191,128,230,0.4) 45%, transparent 75%)',
            }}
          />
        )}

        {/* Player Box */}
        <div
          className={`relative w-full ${
            isFullscreen ? 'aspect-[16/9] min-h-[340px]' : 'aspect-video'
          } bg-black overflow-hidden select-none group`}
          style={{ filter: `brightness(${brightness}%)` }}
          onMouseDown={startHoldSpeed}
          onMouseUp={stopHoldSpeed}
          onMouseLeave={stopHoldSpeed}
          onTouchStart={startHoldSpeed}
          onTouchEnd={stopHoldSpeed}
        >
          <video
            ref={videoRef}
            src={video.videoUrl}
            poster={video.thumbnailUrl}
            playsInline
            autoPlay={!settings.disableAutoplay}
            onError={() => setVideoLoadFailed(true)}
            onLoadedMetadata={(e) => {
              const d = (e.currentTarget as HTMLVideoElement).duration;
              if (Number.isFinite(d) && d > 0) setDuration(d);
            }}
            className="w-full h-full object-cover"
            onClick={handleOverlayToggle}
          />

          {/* Paid Promotion Card */}
          {video.hasPaidPromotion && !settings.noPromotionCards && (
            <div className="absolute top-3 left-3 z-20 px-2.5 py-1 rounded-md bg-black/75 border border-white/15 text-[11px] font-medium text-white">
              Includes paid promotion
            </div>
          )}

          {/* Channel Watermark */}
          {!settings.noWatermarks && (
            <div className="absolute bottom-14 right-3 z-10 opacity-75 pointer-events-none">
              <div
                className="w-7 h-7 rounded-md flex items-center justify-center text-[10px] font-bold text-white border border-white/30 shadow"
                style={{ backgroundColor: video.channelAvatarColor }}
              >
                {video.channel.slice(0, 2).toUpperCase()}
              </div>
            </div>
          )}

          {/* End Screen Cards */}
          {!settings.noEndScreenCards && currentTime >= duration - 8 && (
            <div className="absolute inset-x-4 bottom-16 z-20 grid grid-cols-2 gap-3 pointer-events-auto">
              {relatedVideos.slice(0, 2).map((rel) => (
                <button
                  key={rel.id}
                  onClick={() => onSelectVideo(rel)}
                  className="flex items-center gap-2 p-2 rounded-lg bg-black/80 border border-white/20 hover:border-[#E36678] text-left transition-colors"
                >
                  <img
                    src={rel.thumbnailUrl}
                    alt={rel.title}
                    className="w-16 h-10 object-cover rounded shrink-0"
                  />
                  <div className="min-w-0">
                    <div className="text-[11px] font-semibold text-white line-clamp-2">{rel.title}</div>
                  </div>
                </button>
              ))}
            </div>
          )}

          {/* Live Captions Banner */}
          {captionsOn && (
            <div className="absolute bottom-12 inset-x-0 flex justify-center pointer-events-none z-20 px-4">
              <span className="px-2.5 py-1 rounded bg-black/80 text-xs text-white text-center">
                [{video.captions[0] || 'English'}] {video.title}
              </span>
            </div>
          )}

          {/* Hold-to-Speed Pill */}
          {isHoldingSpeed && (
            <div className="absolute top-3 left-1/2 -translate-x-1/2 z-30 flex items-center gap-1.5 px-3 py-1 rounded-full bg-black/85 border border-white/20 text-xs font-semibold text-white shadow-lg">
              <FastForward className="w-3.5 h-3.5 text-[#E36678]" />
              <span>{playbackRate}×</span>
            </div>
          )}

          {/* Side Gesture HUD */}
          {gestureHud && (
            <div className="absolute top-12 left-1/2 -translate-x-1/2 z-30 flex items-center gap-2 px-3 py-1.5 rounded-full bg-black/85 border border-white/15 text-xs font-medium text-white shadow-lg">
              {gestureHud.label.includes('Bright') ? (
                <Sun className="w-3.5 h-3.5 text-amber-300" />
              ) : (
                <Volume2 className="w-3.5 h-3.5 text-sky-300" />
              )}
              <span>
                {gestureHud.label}: {gestureHud.value}
              </span>
            </div>
          )}

          {/* SponsorBlock Ask / Unskip Banner */}
          {activePromptSeg && (
            <div className="absolute bottom-14 left-3 z-30 flex items-center gap-2 px-3 py-2 rounded-xl bg-zinc-900/95 border border-white/20 shadow-xl">
              <span
                className="w-2.5 h-2.5 rounded-full"
                style={{ backgroundColor: settings.sbColors[activePromptSeg.category] }}
              />
              <span className="text-xs font-medium">
                Skip {t(`sb_${activePromptSeg.category}`, activePromptSeg.category)}?
              </span>
              <button
                onClick={(e) => {
                  e.stopPropagation();
                  seekTo(activePromptSeg.endTime);
                  setActivePromptSeg(null);
                }}
                className="px-2.5 py-1 rounded-lg bg-[#E36678] text-xs font-semibold text-white"
              >
                Skip
              </button>
            </div>
          )}

          {unskipInfo && (
            <div className="absolute bottom-14 right-3 z-30 flex items-center gap-2 px-3 py-1.5 rounded-xl bg-zinc-900/95 border border-white/20 shadow-xl">
              <span className="text-xs text-zinc-200">Skipped {unskipInfo.seg.category}</span>
              <button
                onClick={(e) => {
                  e.stopPropagation();
                  seekTo(unskipInfo.prevTime);
                  setUnskipInfo(null);
                }}
                className="px-2 py-0.5 rounded bg-white/15 hover:bg-white/25 text-xs font-semibold text-white"
              >
                {t('Unskip', 'Unskip')}
              </button>
            </div>
          )}

          {/* Lock Screen Unlock Pill */}
          {isLocked && (
            <button
              onClick={() => setIsLocked(false)}
              className="absolute bottom-4 left-1/2 -translate-x-1/2 z-30 flex items-center gap-1.5 px-3 py-1.5 rounded-full bg-black/80 border border-white/20 text-xs font-medium text-white"
            >
              <Unlock className="w-3.5 h-3.5" />
              <span>Tap to unlock</span>
            </button>
          )}

          {/* Overlay Controls */}
          {showOverlay && !isLocked && (
            <div
              className={`absolute inset-0 z-10 flex flex-col justify-between p-3 transition-opacity ${
                settings.noDarkBg ? 'bg-transparent' : 'bg-gradient-to-b from-black/70 via-black/25 to-black/80'
              }`}
              onClick={handleOverlayToggle}
            >
              {/* Top Overlay Row */}
              <div className="flex items-center justify-between gap-2" onClick={(e) => e.stopPropagation()}>
                <div className="flex items-center gap-2 min-w-0">
                  <button
                    onClick={onMinimize}
                    className="p-1.5 rounded-full hover:bg-white/15 text-white"
                    title="Minimize to Miniplayer"
                  >
                    <ChevronDown className="w-5 h-5" />
                  </button>
                  {!settings.hideOverlayTitle && (
                    <span className="text-xs sm:text-sm font-medium text-white truncate">
                      {video.title}
                    </span>
                  )}
                </div>

                <div className="flex items-center gap-1.5 shrink-0">
                  {settings.enableSponsorBlock && settings.sbPlayerButton && (
                    <button
                      onClick={() => {
                        toggleWhitelistChannel(video.channel);
                        showToast(
                          isWhitelisted
                            ? t('SbRemoveFromWhitelist', 'Removed from SponsorBlock whitelist')
                            : t('Sb.Whitelisted', 'Added channel to SponsorBlock whitelist'),
                          true
                        );
                      }}
                      className={`p-1.5 rounded-full hover:bg-white/15 ${
                        isWhitelisted ? 'text-amber-400' : 'text-emerald-400'
                      }`}
                      title={isWhitelisted ? 'Channel whitelisted (click to re-enable SponsorBlock)' : 'SponsorBlock active (click to whitelist channel)'}
                    >
                      <ShieldCheck className="w-4 h-4" />
                    </button>
                  )}

                  {settings.sleepTimer && (
                    <button
                      onClick={() => setShowSleepTimerModal(true)}
                      className={`p-1.5 rounded-full hover:bg-white/15 ${
                        sleepTimerSeconds !== null ? 'text-[#E36678]' : 'text-white'
                      }`}
                      title={t('SleepTimer', 'Sleep timer')}
                    >
                      <Moon className="w-4 h-4" />
                    </button>
                  )}

                  {!settings.hideAutoplay && (
                    <button
                      onClick={() => setAutoplayNext((a) => !a)}
                      className={`px-2 py-1 rounded-full text-[10px] font-semibold border ${
                        autoplayNext
                          ? 'bg-white/20 border-white/40 text-white'
                          : 'bg-black/40 border-white/15 text-zinc-400'
                      }`}
                      title="Autoplay"
                    >
                      Auto {autoplayNext ? 'ON' : 'OFF'}
                    </button>
                  )}

                  {!settings.hideSubs && (
                    <button
                      onClick={() => setCaptionsOn((c) => !c)}
                      className={`p-1.5 rounded-full hover:bg-white/15 ${
                        captionsOn ? 'text-[#E36678]' : 'text-white'
                      }`}
                      title="Captions"
                    >
                      <Subtitles className="w-4 h-4" />
                    </button>
                  )}

                  {settings.muteButton && (
                    <button
                      onClick={() => setIsMuted((m) => !m)}
                      className="p-1.5 rounded-full hover:bg-white/15 text-white"
                      title="Mute"
                    >
                      {isMuted ? <VolumeX className="w-4 h-4 text-rose-400" /> : <Volume2 className="w-4 h-4" />}
                    </button>
                  )}

                  {settings.lockButton && (
                    <button
                      onClick={() => setIsLocked(true)}
                      className="p-1.5 rounded-full hover:bg-white/15 text-white"
                      title="Lock screen"
                    >
                      <Lock className="w-4 h-4" />
                    </button>
                  )}

                  <button
                    onClick={onClose}
                    className="p-1.5 rounded-full hover:bg-white/15 text-zinc-300"
                    title="Close player"
                  >
                    <X className="w-4 h-4" />
                  </button>
                </div>
              </div>

              {/* Center Playback Controls + Gesture Controls */}
              <div className="flex items-center justify-center gap-6" onClick={(e) => e.stopPropagation()}>
                {!settings.hidePrevNext && (
                  <button
                    onClick={() => {
                      if (settings.replacePrevNext) {
                        seekTo(currentTime - 10);
                      } else {
                        const idx = SAMPLE_VIDEOS.findIndex((v) => v.id === video.id);
                        const prev = SAMPLE_VIDEOS[(idx - 1 + SAMPLE_VIDEOS.length) % SAMPLE_VIDEOS.length];
                        onSelectVideo(prev);
                      }
                    }}
                    className="p-2.5 rounded-full bg-black/45 hover:bg-black/70 text-white"
                    title={settings.replacePrevNext ? 'Rewind 10s' : 'Previous video'}
                  >
                    {settings.replacePrevNext ? <Rewind className="w-5 h-5" /> : <SkipBack className="w-5 h-5" />}
                  </button>
                )}

                <button
                  onClick={togglePlay}
                  className="p-3.5 rounded-full bg-black/60 hover:bg-black/80 border border-white/15 text-white transition-transform active:scale-95"
                >
                  {isPlaying ? <Pause className="w-6 h-6" /> : <Play className="w-6 h-6 fill-white" />}
                </button>

                {!settings.hidePrevNext && (
                  <button
                    onClick={() => {
                      if (settings.replacePrevNext) {
                        seekTo(currentTime + 10);
                      } else {
                        const idx = SAMPLE_VIDEOS.findIndex((v) => v.id === video.id);
                        const next = SAMPLE_VIDEOS[(idx + 1) % SAMPLE_VIDEOS.length];
                        onSelectVideo(next);
                      }
                    }}
                    className="p-2.5 rounded-full bg-black/45 hover:bg-black/70 text-white"
                    title={settings.replacePrevNext ? 'Fast forward 10s' : 'Next video'}
                  >
                    {settings.replacePrevNext ? <FastForward className="w-5 h-5" /> : <SkipForward className="w-5 h-5" />}
                  </button>
                )}
              </div>

              {/* Bottom Controls Row */}
              <div className="space-y-1.5" onClick={(e) => e.stopPropagation()}>
                <div className="flex items-center justify-between text-[11px] text-zinc-200">
                  <div className="flex items-center gap-2">
                    <span className="font-mono">
                      {formatTime(currentTime)} / {formatTime(effectiveDuration)}
                    </span>
                    {endTimeText && (
                      <span className="px-1.5 py-0.5 rounded bg-black/60 text-zinc-300 font-mono">
                        Ends {endTimeText}
                      </span>
                    )}
                    {sleepTimerSeconds !== null && (
                      <span className="px-1.5 py-0.5 rounded bg-[#E36678]/25 text-[#E36678] font-mono">
                        Sleep {formatTime(sleepTimerSeconds)}
                      </span>
                    )}
                  </div>

                  <div className="flex items-center gap-1.5">
                    {settings.speedControls && (
                      <button
                        onClick={() => {
                          const steps = [0.5, 1.0, 1.25, 1.5, 2.0, 3.0];
                          const idx = steps.indexOf(playbackRate);
                          const next = steps[(idx + 1) % steps.length];
                          setPlaybackRate(next);
                        }}
                        className="flex items-center gap-1 px-2 py-0.5 rounded bg-black/60 hover:bg-black/80 text-white font-semibold"
                        title="Playback speed"
                      >
                        <Gauge className="w-3 h-3 text-[#BF80E6]" />
                        <span>{playbackRate}×</span>
                      </button>
                    )}

                    {(settings.ytlButtonPosition === 'overlay' || settings.ytlButtonPosition === 'both') &&
                      settings.downloadManager && (
                        <button
                          onClick={() => setShowDownloadModal(true)}
                          className="p-1 rounded hover:bg-white/15 text-[#E36678]"
                          title={t('DownloadManager', 'Download manager')}
                        >
                          <Download className="w-4 h-4" />
                        </button>
                      )}

                    <button
                      onClick={() => setIsFullscreen((f) => !f)}
                      className="p-1 rounded hover:bg-white/15 text-white"
                      title="Toggle size"
                    >
                      {isFullscreen ? <Minimize2 className="w-4 h-4" /> : <Maximize2 className="w-4 h-4" />}
                    </button>
                  </div>
                </div>
              </div>
            </div>
          )}

          {/* Progress Bar (always shown if persistentProgressBar is ON) */}
          {(showOverlay || settings.persistentProgressBar) && (
            <div
              className="absolute bottom-0 inset-x-0 z-20 px-3 pb-2 pt-3 cursor-pointer"
              onClick={(e) => {
                e.stopPropagation();
                if (!settings.tapToSeek && !showOverlay) return;
                const rect = e.currentTarget.getBoundingClientRect();
                const ratio = Math.max(0, Math.min(1, (e.clientX - rect.left) / rect.width));
                seekTo(ratio * duration);
              }}
            >
              <div className="relative h-1.5 w-full rounded-full bg-white/25 overflow-hidden">
                {/* Base progress */}
                <div
                  className="absolute inset-y-0 left-0 rounded-full transition-all duration-150"
                  style={{
                    width: `${Math.min(100, (currentTime / duration) * 100)}%`,
                    background: settings.redProgressBar
                      ? '#FF0000'
                      : 'linear-gradient(90deg, #E36678 0%, #BF80E6 100%)',
                  }}
                />
                {/* SponsorBlock Segments */}
                {settings.enableSponsorBlock &&
                  !isWhitelisted &&
                  video.sponsorSegments.map((seg) => {
                    const action = settings.sbActions[seg.category];
                    if (action === 'disable') return null;
                    const left = (seg.startTime / duration) * 100;
                    const width = ((seg.endTime - seg.startTime) / duration) * 100;
                    return (
                      <div
                        key={seg.id}
                        className="absolute inset-y-0 opacity-90"
                        style={{
                          left: `${left}%`,
                          width: `${width}%`,
                          backgroundColor: settings.sbColors[seg.category],
                        }}
                        title={`${seg.category}: ${formatTime(seg.startTime)}–${formatTime(seg.endTime)}`}
                      />
                    );
                  })}
              </div>
            </div>
          )}
        </div>
      </div>

      {/* Quick Gesture Simulator Strip (Brightness / Volume / Hold-to-Speed) */}
      <div className="flex items-center justify-between px-4 py-2 border-b border-white/10 text-[11px] text-zinc-400 bg-white/[0.02]">
        <div className="flex items-center gap-2">
          <span>Gestures:</span>
          <button
            onClick={() => triggerSideGesture('left', -10)}
            className="px-2 py-0.5 rounded bg-white/5 hover:bg-white/10 text-zinc-300"
          >
            L-Swipe -
          </button>
          <button
            onClick={() => triggerSideGesture('left', 10)}
            className="px-2 py-0.5 rounded bg-white/5 hover:bg-white/10 text-zinc-300"
          >
            L-Swipe +
          </button>
          <button
            onClick={() => triggerSideGesture('right', -10)}
            className="px-2 py-0.5 rounded bg-white/5 hover:bg-white/10 text-zinc-300"
          >
            R-Swipe -
          </button>
          <button
            onClick={() => triggerSideGesture('right', 10)}
            className="px-2 py-0.5 rounded bg-white/5 hover:bg-white/10 text-zinc-300"
          >
            R-Swipe +
          </button>
        </div>
        <span className="hidden sm:inline text-zinc-500">
          {settings.holdToSpeed !== 'disabled'
            ? `Hold player for ${settings.holdToSpeedRate}×`
            : 'Hold-to-speed off'}
        </span>
      </div>

      {/* Video Metadata & Action Pills */}
      <div className="p-4 space-y-4">
        <div>
          <h1 className="text-base sm:text-lg font-bold leading-snug">{video.title}</h1>
          <div className="flex flex-wrap items-center gap-2 text-xs text-zinc-400 mt-1">
            <span>{video.views}</span>
            <span>·</span>
            <span>{video.publishedAt}</span>
            <span>·</span>
            <span className="text-[#E36678] font-medium">{settings.wiFiQuality}</span>
            {settings.enableSponsorBlock && video.sponsorSegments.length > 0 && (
              <>
                <span>·</span>
                <span className="text-emerald-400">
                  SponsorBlock: {video.sponsorSegments.length} segments
                </span>
              </>
            )}
          </div>
        </div>

        {/* Channel Row */}
        <div className="flex items-center justify-between gap-3">
          <div className="flex items-center gap-3 min-w-0">
            <div
              onContextMenu={(e) => {
                if (settings.saveProfilePhoto) {
                  e.preventDefault();
                  showToast(t('Saved', 'Saved profile picture'), true);
                }
              }}
              className="w-9 h-9 rounded-full flex items-center justify-center text-xs font-bold text-white shrink-0"
              style={{ backgroundColor: video.channelAvatarColor }}
            >
              {video.channel.slice(0, 2).toUpperCase()}
            </div>
            <div className="min-w-0">
              <div className="text-sm font-semibold truncate">{video.channel}</div>
              <div className="text-xs text-zinc-400">1.24M subscribers</div>
            </div>
          </div>

          {!settings.noSubUnderPlayer && (
            <button
              onClick={() => setSubscribed((s) => !s)}
              className={`px-4 py-1.5 rounded-full text-xs font-semibold transition-colors shrink-0 ${
                subscribed
                  ? 'bg-white/10 text-zinc-200 hover:bg-white/15'
                  : 'bg-white text-black hover:bg-zinc-200'
              }`}
            >
              {subscribed ? (
                <span className="flex items-center gap-1">
                  <Bell className="w-3.5 h-3.5" /> Subscribed
                </span>
              ) : (
                'Subscribe'
              )}
            </button>
          )}
        </div>

        {/* Under-Player Action Bar (with Return YouTube Dislikes & YTLite toggles) */}
        <div className="flex items-center gap-2 overflow-x-auto pb-1">
          <div className="flex items-center rounded-full bg-white/10 overflow-hidden shrink-0">
            <button
              onClick={() => {
                setLiked((l) => !l);
                if (disliked) setDisliked(false);
              }}
              className={`flex items-center gap-1.5 px-3 py-1.5 text-xs font-medium hover:bg-white/10 ${
                liked ? 'text-[#E36678]' : 'text-white'
              }`}
            >
              <ThumbsUp className="w-3.5 h-3.5" />
              <span>{video.likes}</span>
            </button>
            <div className="w-px h-4 bg-white/15" />
            <button
              onClick={() => {
                setDisliked((d) => !d);
                if (liked) setLiked(false);
              }}
              className={`flex items-center gap-1.5 px-3 py-1.5 text-xs font-medium hover:bg-white/10 ${
                disliked ? 'text-[#E36678]' : 'text-zinc-300'
              }`}
              title="Return YouTube Dislikes integration"
            >
              <ThumbsDown className="w-3.5 h-3.5" />
              <span>{video.dislikes}</span>
            </button>
          </div>

          {!settings.playerNoShare && (
            <button
              onClick={async () => {
                const url = settings.copyWithTimestamp
                  ? `https://youtu.be/${video.id}?t=${Math.floor(currentTime)}`
                  : `https://youtu.be/${video.id}`;
                try {
                  await navigator.clipboard.writeText(url);
                } catch {
                  // ignore
                }
                showToast(`${t('Copied', 'Copied')}: ${url}`, true);
              }}
              className="flex items-center gap-1.5 px-3 py-1.5 rounded-full bg-white/10 hover:bg-white/15 text-xs font-medium shrink-0"
            >
              <Share2 className="w-3.5 h-3.5" />
              <span>{t('Share', 'Share')}</span>
            </button>
          )}

          {!settings.playerNoDownload &&
            (settings.ytlButtonPosition === 'under' || settings.ytlButtonPosition === 'both') && (
              <button
                onClick={() => {
                  if (settings.downloadManager) setShowDownloadModal(true);
                  else showToast('Native download started', true);
                }}
                className="flex items-center gap-1.5 px-3 py-1.5 rounded-full bg-[#E36678]/20 border border-[#E36678]/40 hover:bg-[#E36678]/30 text-xs font-semibold text-[#ff93a3] shrink-0"
              >
                <Download className="w-3.5 h-3.5" />
                <span>{settings.downloadManager ? 'YTLite Download' : 'Download'}</span>
              </button>
            )}

          {!settings.playerNoRemix && (
            <button
              onClick={() => showToast('Remix opened', true)}
              className="flex items-center gap-1.5 px-3 py-1.5 rounded-full bg-white/10 hover:bg-white/15 text-xs font-medium shrink-0"
            >
              <Repeat className="w-3.5 h-3.5" />
              <span>Remix</span>
            </button>
          )}

          {!settings.playerNoClip && (
            <button
              onClick={() => showToast('Clip tool opened', true)}
              className="flex items-center gap-1.5 px-3 py-1.5 rounded-full bg-white/10 hover:bg-white/15 text-xs font-medium shrink-0"
            >
              <Scissors className="w-3.5 h-3.5" />
              <span>Clip</span>
            </button>
          )}

          {!settings.playerNoSave && (
            <button
              onClick={() => showToast('Saved to Watch Later', true)}
              className="flex items-center gap-1.5 px-3 py-1.5 rounded-full bg-white/10 hover:bg-white/15 text-xs font-medium shrink-0"
            >
              <Bookmark className="w-3.5 h-3.5" />
              <span>Save</span>
            </button>
          )}
        </div>

        {/* Description Card */}
        <div className={`rounded-xl border p-3 text-xs text-zinc-300 space-y-1.5 ${cardBg}`}>
          <div className="whitespace-pre-line leading-relaxed">{video.description}</div>
        </div>

        {/* Comments Section */}
        {!settings.removeInlineComment && (
          <div className={`rounded-xl border p-3.5 space-y-3 ${cardBg}`}>
            <div
              className={`flex items-center justify-between ${
                settings.stickSortComments ? 'sticky top-0 z-10 py-1 bg-inherit' : ''
              }`}
            >
              <span className="text-sm font-semibold">
                Comments <span className="text-zinc-400 font-normal">({video.comments.length})</span>
              </span>
              {!settings.hideSortComments && (
                <div className="flex items-center gap-1.5">
                  <button
                    onClick={() => setCommentSort('top')}
                    className={`px-2.5 py-1 rounded-full text-xs font-medium ${
                      commentSort === 'top' ? 'bg-white text-black' : 'bg-white/10 text-zinc-300'
                    }`}
                  >
                    Top
                  </button>
                  <button
                    onClick={() => setCommentSort('newest')}
                    className={`px-2.5 py-1 rounded-full text-xs font-medium ${
                      commentSort === 'newest' ? 'bg-white text-black' : 'bg-white/10 text-zinc-300'
                    }`}
                  >
                    Newest
                  </button>
                </div>
              )}
            </div>

            <div className="space-y-3">
              {sortedComments.length === 0 ? (
                <p className="text-xs text-zinc-500">No comments yet.</p>
              ) : (
                sortedComments.map((comment) => (
                  <div key={comment.id} className="flex gap-2.5 text-xs">
                    <div
                      className="w-7 h-7 rounded-full flex items-center justify-center text-[10px] font-bold text-white shrink-0"
                      style={{ backgroundColor: comment.avatarColor }}
                    >
                      {comment.author.slice(1, 3).toUpperCase()}
                    </div>
                    <div className="flex-1 min-w-0 space-y-1">
                      <div className="flex items-center gap-2 text-zinc-400">
                        <span className="font-semibold text-zinc-200">{comment.author}</span>
                        <span>{comment.timeAgo}</span>
                      </div>
                      <p className="text-zinc-200 leading-relaxed">{comment.text}</p>
                      <div className="flex items-center gap-3 text-zinc-400 pt-0.5">
                        <span className="flex items-center gap-1">
                          <ThumbsUp className="w-3 h-3" /> {comment.likes}
                        </span>
                        {comment.timestampSeconds !== undefined && (
                          <button
                            onClick={() => seekTo(comment.timestampSeconds!)}
                            className="text-sky-400 hover:underline font-mono"
                          >
                            Jump to {formatTime(comment.timestampSeconds)}
                          </button>
                        )}
                        {settings.commentManager && (
                          <button
                            onClick={async () => {
                              try {
                                await navigator.clipboard.writeText(comment.text);
                              } catch {
                                // ignore
                              }
                              showToast(t('Copied', 'Copied comment text'), true);
                            }}
                            className="text-[#BF80E6] hover:underline"
                          >
                            {t('CopyCommentText', 'Copy comment')}
                          </button>
                        )}
                      </div>
                    </div>
                  </div>
                ))
              )}
            </div>
          </div>
        )}

        {/* Related Videos */}
        {!settings.noRelatedWatchNexts && (
          <div className="space-y-2.5">
            <h3 className="text-xs font-semibold uppercase tracking-wider text-zinc-400">Up Next</h3>
            <div className="space-y-2.5">
              {relatedVideos.map((rel) => (
                <button
                  key={rel.id}
                  onClick={() => onSelectVideo(rel)}
                  className="w-full flex gap-3 text-left rounded-xl hover:bg-white/5 p-1.5 transition-colors"
                >
                  <div className="relative w-36 aspect-video rounded-lg overflow-hidden shrink-0 bg-zinc-800">
                    <img src={rel.thumbnailUrl} alt={rel.title} className="w-full h-full object-cover" />
                    <span className="absolute bottom-1 right-1 px-1 py-0.5 rounded bg-black/80 text-[10px] font-mono text-white">
                      {formatTime(rel.durationSeconds)}
                    </span>
                  </div>
                  <div className="min-w-0 flex-1">
                    <div className="text-xs font-semibold text-white line-clamp-2">{rel.title}</div>
                    <div className="text-[11px] text-zinc-400 mt-1">{rel.channel}</div>
                    <div className="text-[11px] text-zinc-500">
                      {rel.views} · {rel.publishedAt}
                    </div>
                  </div>
                </button>
              ))}
            </div>
          </div>
        )}
      </div>

      {/* Download Manager Modal */}
      {showDownloadModal && (
        <DownloadManagerModal
          video={video}
          currentTime={currentTime}
          onClose={() => setShowDownloadModal(false)}
        />
      )}

      {/* Sleep Timer Modal */}
      {showSleepTimerModal && (
        <div
          className="fixed inset-0 z-50 flex items-center justify-center bg-black/70 p-4"
          onClick={() => setShowSleepTimerModal(false)}
        >
          <div
            className="w-full max-w-xs rounded-2xl bg-zinc-900 border border-white/15 p-4 space-y-3 shadow-2xl"
            onClick={(e) => e.stopPropagation()}
          >
            <div className="flex items-center justify-between">
              <div className="flex items-center gap-2 text-sm font-semibold">
                <Clock className="w-4 h-4 text-[#E36678]" />
                <span>{t('SleepTimer', 'Sleep timer')}</span>
              </div>
              <button onClick={() => setShowSleepTimerModal(false)} className="text-zinc-400 hover:text-white">
                <X className="w-4 h-4" />
              </button>
            </div>
            <div className="space-y-1.5">
              {[
                { label: t('SleepTimer.EndOfVideo', 'End of video'), secs: Math.max(5, Math.floor(duration - currentTime)) },
                { label: '5 minutes', secs: 300 },
                { label: '15 minutes', secs: 900 },
                { label: '30 minutes', secs: 1800 },
                { label: '10 seconds (Demo)', secs: 10 },
              ].map((opt) => (
                <button
                  key={opt.label}
                  onClick={() => {
                    setSleepTimerSeconds(opt.secs);
                    setShowSleepTimerModal(false);
                    showToast(`Sleep timer set: ${opt.label}`, true);
                  }}
                  className="w-full text-left px-3 py-2 rounded-xl bg-white/5 hover:bg-white/10 text-xs font-medium transition-colors"
                >
                  {opt.label}
                </button>
              ))}
              {sleepTimerSeconds !== null && (
                <button
                  onClick={() => {
                    setSleepTimerSeconds(null);
                    setShowSleepTimerModal(false);
                    showToast('Sleep timer turned off', true);
                  }}
                  className="w-full text-left px-3 py-2 rounded-xl bg-rose-500/20 text-rose-300 text-xs font-semibold"
                >
                  {t('SleepTimer.TurnOff', 'Turn off')}
                </button>
              )}
            </div>
          </div>
        </div>
      )}
    </div>
  );
};
