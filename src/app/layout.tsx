import type { Metadata, Viewport } from 'next';
import './globals.css';
import InstallApp from './install-app';
import ThemeToggle from './theme-toggle';

const site = 'https://chatify-sand-three.vercel.app';
export const metadata: Metadata = {
  metadataBase: new URL(site),
  title: { default: 'Chatify — Group chat and project workspace', template: '%s | Chatify' },
  description: 'Chatify brings group conversations, tasks, files and decisions together in one workspace.',
  applicationName: 'Chatify',
  openGraph: {
    type: 'website', siteName: 'Chatify', url: site,
    title: 'Chatify — Group chat and project workspace',
    description: 'Bring group conversations, tasks, files and decisions together.',
    images: [{ url: '/chatify-share.png', width: 1200, height: 630, alt: 'Chatify group workspace' }],
  },
  twitter: { card: 'summary_large_image', title: 'Chatify — Group chat and project workspace', description: 'Bring group conversations, tasks, files and decisions together.', images: ['/chatify-share.png'] },
  appleWebApp: { capable: true, title: 'Chatify', statusBarStyle: 'default' },
  icons: { icon: '/chatify-192.png', apple: '/chatify-apple.png' },
};
export const viewport: Viewport = { themeColor: '#090b12' };
export default function RootLayout({children}:{children:React.ReactNode}) {
    return <html lang="en"><body suppressHydrationWarning>{children}<InstallApp /><ThemeToggle /></body></html>;
}
