/* Forge's service worker. It exists so browsers treat Forge as an installable app
   and so the app opens, with a friendly page, when the server can't be reached.
   It never touches the API, audio or the voice creator: only the pages and files
   that make up the interface, always network first so an update shows at once. */
const CACHE = "forge-shell-v1";
const SHELL = ["/static/offline.html", "/static/app.css", "/static/icons/icon-192.png", "/static/icons/icon.svg"];

self.addEventListener("install", (event) => {
  event.waitUntil(caches.open(CACHE).then((c) => c.addAll(SHELL)).then(() => self.skipWaiting()));
});

self.addEventListener("activate", (event) => {
  event.waitUntil(
    caches.keys()
      .then((keys) => Promise.all(keys.filter((k) => k !== CACHE).map((k) => caches.delete(k))))
      .then(() => self.clients.claim()));
});

self.addEventListener("fetch", (event) => {
  const req = event.request;
  if (req.method !== "GET" || req.headers.has("range")) return;
  const url = new URL(req.url);
  if (url.origin !== location.origin) return;
  const path = url.pathname;

  if (req.mode === "navigate") {
    if (path.startsWith("/createvoice")) return;  // the voice creator is its own server
    event.respondWith(fetch(req).catch(() => caches.match("/static/offline.html")));
    return;
  }
  if (path.startsWith("/static/")) {
    event.respondWith(
      fetch(req)
        .then((res) => {
          if (res.ok) { const copy = res.clone(); caches.open(CACHE).then((c) => c.put(req, copy)); }
          return res;
        })
        .catch(() => caches.match(req)));
  }
});
