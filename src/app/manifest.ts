import type { MetadataRoute } from 'next';

export default function manifest(): MetadataRoute.Manifest {
  return {
    id: '/cloud', name: 'Chatify', short_name: 'Chatify',
    description: 'Group conversations and project progress.',
    start_url: '/cloud', scope: '/', display: 'standalone',
    background_color: '#090b12', theme_color: '#090b12',
    icons: [
      { src: '/chatify-192.png', sizes: '192x192', type: 'image/png' },
      { src: '/chatify-512.png', sizes: '512x512', type: 'image/png', purpose: 'any' },
      { src: '/chatify-maskable.png', sizes: '512x512', type: 'image/png', purpose: 'maskable' },
    ],
  };
}
