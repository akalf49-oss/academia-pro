self.addEventListener('push', e => {
  const d = e.data ? e.data.json() : {};
  e.waitUntil(self.registration.showNotification('أكاديميا برو', { body: d.body || 'يوجد تحديث جديد', icon: 'icon-192.png', badge: 'icon-192.png', dir: 'rtl', lang: 'ar' }));
});
self.addEventListener('notificationclick', e => {
  e.notification.close();
  e.waitUntil(clients.matchAll({ type: 'window' }).then(w => w.length ? w[0].focus() : clients.openWindow('./')));
});
// تسريع الفتح: المكتبات من الذاكرة، والصفحة من الشبكة أولاً حتى تصل التحديثات
const PRECACHE = ['attend.html', 'https://cdn.jsdelivr.net/npm/@supabase/supabase-js@2.45.4/dist/umd/supabase.min.js', 'https://cdnjs.cloudflare.com/ajax/libs/html5-qrcode/2.3.8/html5-qrcode.min.js', 'https://cdnjs.cloudflare.com/ajax/libs/qrcodejs/1.0.0/qrcode.min.js'];
self.addEventListener('install', e => { self.skipWaiting(); e.waitUntil(caches.open('academia-v2').then(c => Promise.all(PRECACHE.map(p => { const u = new URL(p, location.href); return fetch(u).then(r => r.ok && c.put(u.origin === location.origin ? u.pathname : p, r)).catch(() => {}); })))); });
self.addEventListener('activate', e => e.waitUntil(clients.claim()));
self.addEventListener('fetch', e => {
  const r = e.request, u = new URL(r.url);
  if (r.method !== 'GET') return;
  const page = r.mode === 'navigate' && u.origin === location.origin;
  const lib = ['cdnjs.cloudflare.com', 'cdn.jsdelivr.net', 'fonts.googleapis.com', 'fonts.gstatic.com', 'cdn.tailwindcss.com'].includes(u.hostname);
  if (!page && !lib) return;
  e.respondWith(caches.open('academia-v2').then(async c => {
    const key = page ? u.pathname : r;
    const net = () => fetch(r).then(res => { if (res.ok || res.type === 'opaque') c.put(key, res.clone()); return res; });
    if (page) return net().catch(async () => (await c.match(key)) || Response.error());
    return (await c.match(key)) || net();
  }));
});
