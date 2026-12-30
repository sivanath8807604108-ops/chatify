'use client';
import { useEffect, useState } from 'react';

type InstallPrompt = Event & { prompt: () => Promise<void>; userChoice: Promise<{ outcome: string }> };
export default function InstallApp() {
  const [event, setEvent] = useState<InstallPrompt | null>(null);
  const [dismissed, setDismissed] = useState(false);
  useEffect(() => {
    const capture = (e: Event) => { e.preventDefault(); setEvent(e as InstallPrompt); };
    const installed = () => setEvent(null);
    window.addEventListener('beforeinstallprompt', capture);
    window.addEventListener('appinstalled', installed);
    return () => { window.removeEventListener('beforeinstallprompt', capture); window.removeEventListener('appinstalled', installed); };
  }, []);
  if (!event || dismissed) return null;
  return <div style={{position:'fixed', right:12, bottom:12, zIndex:20, display:'flex', gap:8, alignItems:'center', background:'#24203e', color:'#fff', border:'1px solid #6255a0', borderRadius:12, padding:10, boxShadow:'0 4px 20px #0006'}}>
    <button style={{background:'#6856d8',color:'white',border:0,borderRadius:8,padding:'9px 12px'}} onClick={async()=>{ await event.prompt(); await event.userChoice; setEvent(null); }}>Install Chatify</button>
    <button aria-label="Dismiss install offer" style={{background:'transparent',color:'white',border:0,padding:6}} onClick={()=>setDismissed(true)}>×</button>
  </div>;
}
