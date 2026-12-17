// Schichtplan – Service Worker: App offline verfügbar, Daten immer frisch vom Netz (Fallback: letzte Version)
const CACHE = "schichtplan-v12";
const SHELL = ["./", "./index.html", "./manifest.webmanifest", "./icon-192.png", "./icon-512.png", "./apple-touch-icon.png", "./favicon-32.png", "./icon-maskable-512.png"];
self.addEventListener("install", e => { e.waitUntil(caches.open(CACHE).then(c => c.addAll(SHELL))); self.skipWaiting(); });
self.addEventListener("activate", e => { e.waitUntil(caches.keys().then(ks => Promise.all(ks.filter(k => k !== CACHE).map(k => caches.delete(k))))); self.clients.claim(); });
self.addEventListener("fetch", e => {
  const u = new URL(e.request.url);
  if (e.request.method !== "GET" || u.origin !== location.origin) return;
  // Immer am Browser-Cache vorbei frisch vom Netz holen, damit Updates sofort ankommen.
  // Offline-Kopie ohne ?t=/?v= speichern, damit der Speicher nicht mit jeder Abfrage wächst.
  const key = u.origin + u.pathname;
  e.respondWith(fetch(e.request, { cache: "no-store" }).then(r => { if (r.ok) { const c = r.clone(); caches.open(CACHE).then(x => x.put(key, c)); } return r; })
    .catch(() => caches.match(key).then(m => m || caches.match(e.request, { ignoreSearch: true }))));
});
