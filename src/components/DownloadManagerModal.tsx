import React, { useState } from 'react';
import {
  Check,
  Copy,
  Download,
  FileAudio,
  FileText,
  Film,
  Image as ImageIcon,
  Subtitles,
  X,
} from 'lucide-react';
import { useYTLite } from '../context/YTLiteContext';
import { VideoItem } from '../types/ytlite';

interface DownloadManagerModalProps {
  video: VideoItem;
  currentTime: number;
  onClose: () => void;
}

export const DownloadManagerModal: React.FC<DownloadManagerModalProps> = ({
  video,
  currentTime,
  onClose,
}) => {
  const { settings, t, showToast } = useYTLite();
  const [selectedAudio, setSelectedAudio] = useState(
    settings.audioDRC && video.audioTracks.some((a) => a.includes('DRC'))
      ? video.audioTracks.find((a) => a.includes('DRC')) || video.audioTracks[0]
      : video.audioTracks[0]
  );
  const [selectedCaption, setSelectedCaption] = useState(video.captions[0] || 'English');
  const [downloadingKind, setDownloadingKind] = useState<string | null>(null);
  const [copiedKey, setCopiedKey] = useState<string | null>(null);

  const formatTimestamp = (sec: number) => {
    const s = Math.floor(sec);
    const m = Math.floor(s / 60);
    const rem = s % 60;
    return `${m}:${rem.toString().padStart(2, '0')}`;
  };

  const handleCopy = async (labelKey: string, text: string) => {
    try {
      await navigator.clipboard.writeText(text);
    } catch {
      // fallback silently if clipboard API blocked
    }
    setCopiedKey(labelKey);
    showToast(t('Copied', 'Copied to clipboard'), true);
    setTimeout(() => setCopiedKey(null), 1500);
  };

  const triggerTextDownload = (filename: string, content: string, mime = 'text/plain') => {
    const blob = new Blob([content], { type: mime });
    const url = URL.createObjectURL(blob);
    const a = document.createElement('a');
    a.href = url;
    a.download = filename;
    a.click();
    URL.revokeObjectURL(url);
  };

  const simulateMediaDownload = (kind: 'video' | 'audio' | 'thumbnail' | 'captions') => {
    setDownloadingKind(kind);
    setTimeout(() => {
      setDownloadingKind(null);
      if (kind === 'captions') {
        const srt = `1\n00:00:00,000 --> 00:00:04,500\n[${selectedCaption}] ${video.title}\n\n2\n00:00:04,500 --> 00:00:10,000\nChannel: ${video.channel}\n`;
        triggerTextDownload(`${video.id}.${selectedCaption.toLowerCase().replace(/\W+/g, '_')}.srt`, srt);
      } else if (kind === 'thumbnail') {
        const a = document.createElement('a');
        a.href = video.thumbnailUrl;
        a.target = '_blank';
        a.download = `${video.id}-thumbnail.jpg`;
        a.click();
      } else {
        const manifest = {
          app: 'YouTube Plus (YTLite) Web Download Manager',
          type: kind,
          videoId: video.id,
          title: video.title,
          channel: video.channel,
          quality: settings.wiFiQuality,
          audioTrack: selectedAudio,
          embedThumbnail: settings.embedThumbnails,
          embedCaptions: settings.embedCaps ? selectedCaption : false,
          sourceStream: video.videoUrl,
        };
        triggerTextDownload(
          `${video.id}-${kind}-package.json`,
          JSON.stringify(manifest, null, 2),
          'application/json'
        );
      }
      showToast(t('DownloadCompleted', 'Download completed'), true);
    }, 650);
  };

  return (
    <div
      className="fixed inset-0 z-50 flex items-end sm:items-center justify-center bg-black/75 backdrop-blur-sm p-0 sm:p-4"
      onClick={onClose}
    >
      <div
        className={`w-full max-w-lg rounded-t-2xl sm:rounded-2xl border ${
          settings.oledTheme ? 'bg-black border-zinc-800' : 'bg-[#18181b] border-zinc-700/70'
        } text-white shadow-2xl overflow-hidden`}
        onClick={(e) => e.stopPropagation()}
      >
        {/* Header */}
        <div className="flex items-center justify-between px-5 py-4 border-b border-white/10">
          <div className="flex items-center gap-3 min-w-0">
            <img src="/assets/icon.png" alt="YTLite" className="w-8 h-8 rounded-lg shrink-0" />
            <div className="min-w-0">
              <h3 className="text-sm font-semibold text-white truncate">
                {t('DownloadManager', 'Download manager')}
              </h3>
              <p className="text-xs text-zinc-400 truncate">{video.title}</p>
            </div>
          </div>
          <button
            onClick={onClose}
            className="p-1.5 rounded-full hover:bg-white/10 text-zinc-400 hover:text-white transition-colors"
            aria-label={t('Cancel', 'Cancel')}
          >
            <X className="w-5 h-5" />
          </button>
        </div>

        <div className="p-5 space-y-5 max-h-[75vh] overflow-y-auto">
          {/* Audio Track & Captions Selection */}
          <div className="grid grid-cols-1 sm:grid-cols-2 gap-3">
            <div className="rounded-xl bg-white/5 border border-white/10 p-3">
              <label className="block text-[11px] uppercase tracking-wider text-zinc-400 mb-1.5">
                {t('SelectAudioTrack', 'Select audio track')}
              </label>
              <select
                value={selectedAudio}
                onChange={(e) => setSelectedAudio(e.target.value)}
                className="w-full bg-zinc-900 border border-white/15 rounded-lg px-2.5 py-1.5 text-xs text-white focus:outline-none focus:border-[#E36678]"
              >
                {video.audioTracks.map((track) => (
                  <option key={track} value={track}>
                    {track}
                  </option>
                ))}
              </select>
            </div>

            <div className="rounded-xl bg-white/5 border border-white/10 p-3">
              <label className="block text-[11px] uppercase tracking-wider text-zinc-400 mb-1.5">
                {t('SelectCaption', 'Select captions/subtitles')}
              </label>
              <select
                value={selectedCaption}
                onChange={(e) => setSelectedCaption(e.target.value)}
                className="w-full bg-zinc-900 border border-white/15 rounded-lg px-2.5 py-1.5 text-xs text-white focus:outline-none focus:border-[#E36678]"
              >
                {video.captions.map((cap) => (
                  <option key={cap} value={cap}>
                    {cap}
                  </option>
                ))}
              </select>
            </div>
          </div>

          {/* Download Actions */}
          <div className="space-y-2">
            <div className="text-xs font-medium text-zinc-400 uppercase tracking-wider">
              {t('SelectAction', 'Select action')}
            </div>

            <button
              onClick={() => simulateMediaDownload('video')}
              disabled={downloadingKind !== null}
              className="w-full flex items-center justify-between px-4 py-3 rounded-xl bg-white/5 hover:bg-white/10 border border-white/10 transition-colors text-left"
            >
              <div className="flex items-center gap-3">
                <Film className="w-5 h-5 text-[#E36678]" />
                <div>
                  <div className="text-sm font-medium">{t('DownloadVideo', 'Download video')}</div>
                  <div className="text-xs text-zinc-400">
                    MP4 · {settings.wiFiQuality} · {selectedAudio}
                  </div>
                </div>
              </div>
              <span className="text-xs font-medium text-[#E36678]">
                {downloadingKind === 'video' ? t('Converting', 'Converting...') : <Download className="w-4 h-4" />}
              </span>
            </button>

            <button
              onClick={() => simulateMediaDownload('audio')}
              disabled={downloadingKind !== null}
              className="w-full flex items-center justify-between px-4 py-3 rounded-xl bg-white/5 hover:bg-white/10 border border-white/10 transition-colors text-left"
            >
              <div className="flex items-center gap-3">
                <FileAudio className="w-5 h-5 text-[#BF80E6]" />
                <div>
                  <div className="text-sm font-medium">{t('DownloadAudio', 'Download audio')}</div>
                  <div className="text-xs text-zinc-400">
                    M4A · {settings.audioDRC ? 'DRC Enabled' : 'Standard'} · {selectedAudio}
                  </div>
                </div>
              </div>
              <span className="text-xs font-medium text-[#BF80E6]">
                {downloadingKind === 'audio' ? t('Converting', 'Converting...') : <Download className="w-4 h-4" />}
              </span>
            </button>

            <div className="grid grid-cols-2 gap-2">
              <button
                onClick={() => simulateMediaDownload('thumbnail')}
                className="flex items-center gap-2.5 px-3.5 py-2.5 rounded-xl bg-white/5 hover:bg-white/10 border border-white/10 transition-colors text-left"
              >
                <ImageIcon className="w-4 h-4 text-sky-400 shrink-0" />
                <span className="text-xs font-medium truncate">
                  {t('DownloadThumbnail', 'Save thumbnail')}
                </span>
              </button>

              <button
                onClick={() => simulateMediaDownload('captions')}
                className="flex items-center gap-2.5 px-3.5 py-2.5 rounded-xl bg-white/5 hover:bg-white/10 border border-white/10 transition-colors text-left"
              >
                <Subtitles className="w-4 h-4 text-emerald-400 shrink-0" />
                <span className="text-xs font-medium truncate">
                  {t('DownloadCaptions', 'Download captions')}
                </span>
              </button>
            </div>
          </div>

          {/* Copy Info Actions */}
          <div className="space-y-2">
            <div className="text-xs font-medium text-zinc-400 uppercase tracking-wider">
              {t('CopyInformation', 'Copy information')}
            </div>

            <div className="grid grid-cols-2 gap-2">
              {[
                { key: 'CopyTitle', label: t('CopyTitle', 'Copy title'), val: video.title },
                { key: 'CopyChannelName', label: t('CopyChannelName', 'Copy channel name'), val: video.channel },
                { key: 'CopyDescription', label: t('CopyDescription', 'Copy description'), val: video.description },
                {
                  key: 'CopyTimestampedLink',
                  label: `${t('CopyTimestampedLink', 'Copy timestamp')} (${formatTimestamp(currentTime)})`,
                  val: `https://youtu.be/${video.id}?t=${Math.floor(currentTime)}`,
                },
                {
                  key: 'CopyTranscript',
                  label: t('CopyTranscript', 'Copy transcript'),
                  val: `[00:00] ${video.title}\n${video.description}`,
                },
              ].map((item) => (
                <button
                  key={item.key}
                  onClick={() => handleCopy(item.key, item.val)}
                  className="flex items-center justify-between gap-2 px-3 py-2 rounded-xl bg-white/5 hover:bg-white/10 border border-white/10 text-xs text-zinc-200 transition-colors"
                >
                  <span className="truncate flex items-center gap-2">
                    <FileText className="w-3.5 h-3.5 text-zinc-400 shrink-0" />
                    {item.label}
                  </span>
                  {copiedKey === item.key ? (
                    <Check className="w-3.5 h-3.5 text-emerald-400 shrink-0" />
                  ) : (
                    <Copy className="w-3.5 h-3.5 text-zinc-500 shrink-0" />
                  )}
                </button>
              ))}
            </div>
          </div>
        </div>
      </div>
    </div>
  );
};
