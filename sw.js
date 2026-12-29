// Tidewound offline support: keeps the game and its icons so it opens without a connection.
const CACHE = 'tidewound-v169';
const ART = 'tidewound-art-1';
const CORE = ['./', './index.html', './manifest.webmanifest', './icons/icon-192.png', './icons/icon-512.png', './icons/apple-180.png'];
self.addEventListener('install', e => { e.waitUntil(caches.open(CACHE).then(c => c.addAll(CORE)).then(() => self.skipWaiting())); });
self.addEventListener('activate', e => { e.waitUntil(caches.keys().then(ks => Promise.all(ks.filter(k => k.startsWith('tidewound-') && k !== CACHE && k !== ART).map(k => caches.delete(k)))).then(() => self.clients.claim())); });
self.addEventListener('fetch', e => {
  const req = e.request; if (req.method !== 'GET') return;
  const url = new URL(req.url), same = url.origin === self.location.origin, font = /fonts\.(googleapis|gstatic)\.com$/.test(url.hostname);
  if (!same && !font) return;
  // music tracks stream from the network and are not kept offline (they are large)
  if (same && /\/music\//.test(url.pathname)) return;
  if (req.mode === 'navigate' || (same && /\/(index\.html)?$/.test(url.pathname))) {
    // the newest game when online, the saved copy when offline
    e.respondWith(fetch(req, {cache: 'no-store'}).then(r => { const cp = r.clone(); caches.open(CACHE).then(c => c.put('./index.html', cp)); return r; }).catch(() => caches.match('./index.html')));
    return;
  }
  // art files keep their own cache across updates, so a new version doesn't make every picture load again
  const box = same && /\/art\//.test(url.pathname) ? ART : CACHE;
  e.respondWith(caches.match(req).then(hit => hit || fetch(req).then(r => { if (r.ok || r.type === 'opaque') { const cp = r.clone(); caches.open(box).then(c => c.put(req, cp)); } return r; })));
});
