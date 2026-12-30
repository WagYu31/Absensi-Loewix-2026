/* sw.js - Absensi Loewix PWA Service Worker */

const CACHE_NAME = 'absensi-loewix-v25';
const ASSETS_TO_CACHE = [
  '/img/loewix-icon-192.png',
  '/img/loewix-icon-512.png',
  '/img/loewix-logo.png',
  '/img/pwa-icon-192.png',
  '/img/pwa-icon-512.png',
  '/img/logo.png',
  '/img/giti.png',
  '/manifest.json',
  '/manifest-v2.json'
];

self.addEventListener('install', (event) => {
  event.waitUntil(
    caches.open(CACHE_NAME).then((cache) => {
      return cache.addAll(ASSETS_TO_CACHE).catch(() => {});
    })
  );
  self.skipWaiting();
});

self.addEventListener('activate', (event) => {
  event.waitUntil(
    caches.keys().then((cacheNames) => {
      return Promise.all(
        cacheNames.map((cache) => {
          if (cache !== CACHE_NAME) {
            return caches.delete(cache);
          }
        })
      );
    })
  );
  self.clients.claim();
});

self.addEventListener('fetch', (event) => {
  if (event.request.method !== 'GET') return;

  const url = new URL(event.request.url);
  if (url.pathname.startsWith('/api/') || url.pathname.startsWith('/ios/')) return;
  const isPhpPage = url.pathname.endsWith('.php') || url.pathname === '/' || !url.pathname.includes('.');

  if (isPhpPage) {
    // NETWORK-FIRST Strategy for PHP pages so layout updates show instantly without stale caching
    event.respondWith(
      fetch(event.request)
        .then((networkResponse) => {
          if (networkResponse && networkResponse.status === 200) {
            const responseToCache = networkResponse.clone();
            caches.open(CACHE_NAME).then((cache) => {
              cache.put(event.request, responseToCache);
            });
          }
          return networkResponse;
        })
        .catch(() => caches.match(event.request))
    );
  } else {
    // STALE-WHILE-REVALIDATE Strategy for static media/assets
    event.respondWith(
      caches.match(event.request).then((cachedResponse) => {
        const fetchPromise = fetch(event.request)
          .then((networkResponse) => {
            if (networkResponse && networkResponse.status === 200) {
              const responseToCache = networkResponse.clone();
              caches.open(CACHE_NAME).then((cache) => {
                cache.put(event.request, responseToCache);
              });
            }
            return networkResponse;
          })
          .catch(() => cachedResponse);

        return cachedResponse || fetchPromise;
      })
    );
  }
});
