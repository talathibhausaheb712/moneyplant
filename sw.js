const V="ga-23",F="pzf-1",C=["./","manifest.json","icon-192.png","zad.webp","chart.js","indicators.js?v=1"];
self.addEventListener("install",e=>{self.skipWaiting();e.waitUntil(caches.open(V).then(c=>c.addAll(C.map(u=>new Request(u,{cache:"reload"})))))});
self.addEventListener("activate",e=>e.waitUntil(caches.keys().then(k=>Promise.all(k.filter(x=>x.startsWith("ga-")&&x!==V).map(x=>caches.delete(x)))).then(()=>self.clients.claim())));
self.addEventListener("fetch",e=>{const q=e.request,u=new URL(q.url);if(q.method!=="GET")return;
 if(/^fonts\.(googleapis|gstatic)\.com$/.test(u.hostname)){e.respondWith(caches.open(F).then(c=>c.match(q).then(r=>r||fetch(q).then(n=>{if(n.ok)e.waitUntil(c.put(q,n.clone()));return n}))));return}
 if(u.origin===location.origin&&/\.(webp|png)$|\/(manifest\.json|chart\.js|indicators\.js)$/.test(u.pathname)){e.respondWith(caches.open(V).then(c=>c.match(q)).then(r=>r||fetch(q)));return}
 if(q.mode!=="navigate"||/\/(privacy|terms)\.html$/.test(u.pathname))return;
 e.respondWith(fetch(q).then(r=>{if(r.ok){const c=r.clone();e.waitUntil(caches.open(V).then(h=>h.put("./",c)))}return r}).catch(()=>caches.match("./")))});
/* सूचना : मजकूर सर्व्हरवरून घेतो */
self.addEventListener("push",e=>e.waitUntil((async()=>{let m=[];try{const c=await(await(await caches.open("pz-cfg")).match("cfg")).json();m=(await(await fetch(c.u,{method:"POST",body:JSON.stringify({k:c.k,a:"last"})})).json()).m||[]}catch(x){}if(!m.length)m=[{t:"Money Plant",b:"नवीन घडामोड आहे. ॲप उघडून पहा."}];for(const n of m)await self.registration.showNotification(n.t,{body:n.b,icon:"icon-192.png",lang:"mr",data:"./#paper"})})()));
self.addEventListener("notificationclick",e=>{e.notification.close();e.waitUntil(clients.matchAll({type:"window",includeUncontrolled:true}).then(w=>{for(const c of w)if(c.url.startsWith(self.registration.scope))return c.focus();return clients.openWindow("./#paper")}))});
