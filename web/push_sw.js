// Shows push notifications, also while the app is closed. Registered by
// lib/ui/push.dart with its own scope ("push/"), so that it doesn't clash
// with Flutter's service worker.

const app = new URL('./', self.location).href;

self.addEventListener('install', () => self.skipWaiting());

self.addEventListener('push', (event) => {
  const n = event.data ? event.data.json() : {};
  event.waitUntil(self.registration.showNotification(n.title || 'MyOclub', {
    body: n.body || '',
    icon: app + 'icons/Icon-192.png',
  }));
});

// A tap brings the app to the front, or opens it.
self.addEventListener('notificationclick', (event) => {
  event.notification.close();
  event.waitUntil((async () => {
    const windows = await self.clients.matchAll({ type: 'window', includeUncontrolled: true });
    const open = windows.find((w) => w.url.startsWith(app));
    return open ? open.focus() : self.clients.openWindow(app);
  })());
});
