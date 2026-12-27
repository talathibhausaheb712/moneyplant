const V="ga-2",C=["./","manifest.json","icon-192.png","paisa.webp"];
self.addEventListener("install",e=>{self.skipWaiting();e.waitUntil(caches.open(V).then(c=>c.addAll(C)))});
self.addEventListener("activate",e=>e.waitUntil(caches.keys().then(k=>Promise.all(k.filter(x=>x.startsWith("ga-")&&x!==V).map(x=>caches.delete(x)))).then(()=>self.clients.claim())));
self.addEventListener("fetch",e=>{if(e.request.url.endsWith("/paisa.webp")){e.respondWith(caches.match(e.request).then(r=>r||fetch(e.request)));return}if(e.request.mode!=="navigate")return;e.respondWith(fetch(e.request).then(r=>{if(r.ok){const c=r.clone();e.waitUntil(caches.open(V).then(h=>h.put("./",c)))}return r}).catch(()=>caches.match("./")))});
