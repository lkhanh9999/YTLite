import React, { useState } from 'react';
import { Monitor, Smartphone } from 'lucide-react';
import { SettingsStudio } from './components/SettingsStudio';
import { YouTubeShell } from './components/YouTubeShell';
import { useYTLite, YTLiteProvider } from './context/YTLiteContext';

const AppContent: React.FC = () => {
  const { settings, toasts } = useYTLite();
  const [mobileSettingsOpen, setMobileSettingsOpen] = useState(false);
  const [viewportMode, setViewportMode] = useState<'phone' | 'wide'>('phone');

  return (
    <div
      className={`h-screen w-screen overflow-hidden flex flex-col lg:flex-row ${
        settings.oledTheme ? 'bg-black' : 'bg-[#09090b]'
      } text-white`}
    >
      {/* Left / Main Interactive YouTube Plus Preview */}
      <div className="flex-1 flex flex-col min-w-0 h-full relative">
        {/* Top Utility Strip (Desktop viewport switcher) */}
        <div className="hidden lg:flex items-center justify-between px-5 py-2.5 border-b border-white/10 bg-black/40">
          <div className="flex items-center gap-2.5">
            <img src="/assets/icon.png" alt="YTLite" className="w-6 h-6 rounded-md" />
            <span className="text-xs font-semibold text-zinc-200">
              YouTube Plus (YTLite) Interactive Preview
            </span>
            {settings.oledTheme && (
              <span className="px-2 py-0.5 rounded-full bg-zinc-900 border border-zinc-700 text-[10px] font-medium text-zinc-300">
                OLED Black
              </span>
            )}
          </div>

          <div className="flex items-center gap-1 bg-white/5 p-1 rounded-xl border border-white/10">
            <button
              onClick={() => setViewportMode('phone')}
              className={`flex items-center gap-1.5 px-2.5 py-1 rounded-lg text-xs font-medium transition-colors ${
                viewportMode === 'phone' ? 'bg-white/15 text-white' : 'text-zinc-400 hover:text-white'
              }`}
            >
              <Smartphone className="w-3.5 h-3.5" />
              <span>iOS Frame</span>
            </button>
            <button
              onClick={() => setViewportMode('wide')}
              className={`flex items-center gap-1.5 px-2.5 py-1 rounded-lg text-xs font-medium transition-colors ${
                viewportMode === 'wide' ? 'bg-white/15 text-white' : 'text-zinc-400 hover:text-white'
              }`}
            >
              <Monitor className="w-3.5 h-3.5" />
              <span>Wide</span>
            </button>
          </div>
        </div>

        {/* Preview Stage */}
        <div className="flex-1 min-h-0 flex items-center justify-center lg:p-5 overflow-hidden">
          {viewportMode === 'phone' ? (
            <div className="w-full h-full lg:max-w-[430px] lg:max-h-[840px] lg:rounded-[34px] lg:border-[6px] lg:border-zinc-800 lg:shadow-[0_25px_80px_-15px_rgba(0,0,0,0.9)] overflow-hidden flex flex-col">
              <YouTubeShell onOpenSettings={() => setMobileSettingsOpen(true)} />
            </div>
          ) : (
            <div className="w-full h-full lg:rounded-2xl lg:border lg:border-white/10 overflow-hidden shadow-2xl">
              <YouTubeShell onOpenSettings={() => setMobileSettingsOpen(true)} />
            </div>
          )}
        </div>
      </div>

      {/* Right Desktop Settings Studio */}
      <aside className="hidden lg:block w-[420px] xl:w-[460px] h-full shrink-0">
        <SettingsStudio />
      </aside>

      {/* Mobile Settings Drawer */}
      {mobileSettingsOpen && (
        <div className="fixed inset-0 z-50 lg:hidden bg-black/70 backdrop-blur-sm flex justify-end">
          <div className="w-full max-w-md h-full">
            <SettingsStudio onCloseMobile={() => setMobileSettingsOpen(false)} />
          </div>
        </div>
      )}

      {/* HUD Toast Stack */}
      <div className="fixed bottom-16 left-1/2 -translate-x-1/2 z-[60] flex flex-col items-center gap-2 pointer-events-none">
        {toasts.map((toast) => (
          <div
            key={toast.id}
            className="px-4 py-2 rounded-full bg-zinc-900/95 border border-white/15 text-xs font-medium text-white shadow-2xl backdrop-blur-md"
          >
            {toast.message}
          </div>
        ))}
      </div>
    </div>
  );
};

export function App() {
  return (
    <YTLiteProvider>
      <AppContent />
    </YTLiteProvider>
  );
}

export default App;
