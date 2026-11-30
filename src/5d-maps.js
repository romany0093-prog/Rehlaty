
/* ---------- 5d. Maps: meeting point + trip route (Leaflet + OpenStreetMap, loaded on demand) ----------
   Free, no API key. Leaflet only loads when a map is on screen. If it can't load (offline, blocked),
   the page keeps working: every stop is listed with a Google Maps link. Companies pick a point by
   clicking the map or pasting a Google Maps link / coordinates. */
const LEAFLET = {
  css: 'https://cdn.jsdelivr.net/npm/leaflet@1.9.4/dist/leaflet.css', cssSri: 'sha256-p4NxAoJBhIIN+hmNHrzRCf9tD/miZyoHS5obTRR9BMY=',
  js: 'https://cdn.jsdelivr.net/npm/leaflet@1.9.4/dist/leaflet.js', jsSri: 'sha256-20nQCchB9co0qIjJZRGuk2/Z9VM+kNiyxNV1lvTlZBo='
};
let LEAFLET_P = null;
function loadLeaflet() {
  if (window.L && window.L.map) return Promise.resolve(window.L);
  if (LEAFLET_P) return LEAFLET_P;
  LEAFLET_P = new Promise((res, rej) => {
    const css = document.createElement('link'); Object.assign(css, { rel: 'stylesheet', href: LEAFLET.css, integrity: LEAFLET.cssSri, crossOrigin: '' }); document.head.appendChild(css);
    const js = document.createElement('script'); Object.assign(js, { src: LEAFLET.js, integrity: LEAFLET.jsSri, crossOrigin: '', async: true });
    const t = setTimeout(() => rej(new Error('timeout')), 9000);
    js.onload = () => { clearTimeout(t); window.L && window.L.map ? res(window.L) : rej(new Error('no L')); };
    js.onerror = () => { clearTimeout(t); rej(new Error('load')); };
    document.head.appendChild(js);
  });
  LEAFLET_P.catch(() => { LEAFLET_P = null; });
  return LEAFLET_P;
}
const llStr = (p) => `${(+p.lat).toFixed(6)},${(+p.lng).toFixed(6)}`;
const gmapsPlace = (p) => `https://www.google.com/maps/search/?api=1&query=${llStr(p)}`;
const gmapsDirections = (p) => `https://www.google.com/maps/dir/?api=1&destination=${llStr(p)}`;
const gmapsRoute = (pts) => 'https://www.google.com/maps/dir/' + pts.map(llStr).join('/');
/** "30.0478, 31.2336" or a Google Maps link (…/@30.04,31.23,… or ?q=30.04,31.23) → {lat,lng}; short links can't be read */
function parseLatLng(s) {
  s = String(s || '').trim(); if (!s) return null;
  const pats = [/@(-?\d{1,2}\.\d+),\s*(-?\d{1,3}\.\d+)/, /[?&](?:q|query|ll|destination|center)=(-?\d{1,2}\.\d+)(?:,|%2C)\s*(-?\d{1,3}\.\d+)/i, /!3d(-?\d{1,2}\.\d+)!4d(-?\d{1,3}\.\d+)/, /^(-?\d{1,2}(?:\.\d+)?)\s*[,،\s]\s*(-?\d{1,3}(?:\.\d+)?)$/];
  for (const re of pats) { const m = s.match(re); if (m) { const lat = +m[1], lng = +m[2]; if (Math.abs(lat) <= 90 && Math.abs(lng) <= 180) return { lat: Math.round(lat * 1e6) / 1e6, lng: Math.round(lng * 1e6) / 1e6 }; } }
  return null;
}
/** route points: the meeting point / airport first, then each day's place (repeats dropped) */
function routePoints(t) {
  const out = [], m = (t && t.meet) || {}, start = m.mode === 'flight' ? m.airport : m.point;
  if (hasLL(start)) out.push({ name: start.name || '', lat: +start.lat, lng: +start.lng, tag: m.mode === 'flight' ? tr('المطار', 'Airport') : tr('التجمع', 'Meeting') });
  (t.itinerary || []).forEach((d) => { const p = d.place; if (hasLL(p) && !out.some((x) => x.lat === +p.lat && x.lng === +p.lng)) out.push({ name: p.name || L(d.title), lat: +p.lat, lng: +p.lng, tag: tr('اليوم', 'Day') + ' ' + d.day }); });
  return out;
}
/** a map with numbered pins (+ dashed route line); the stop list underneath always works */
function mapBlock(points, opts) {
  const o = Object.assign({ route: true, height: 320, title: '' }, opts || {});
  const pts = points.filter(hasLL); if (!pts.length) return '';
  const list = `<ol class="map-stops">${pts.map((p, i) => `<li><span class="ms-n">${i + 1}</span><div class="grow"><b>${esc(p.name)}</b>${p.tag ? `<small>${esc(p.tag)}</small>` : ''}</div><a class="btn-link small" href="${gmapsPlace(p)}" target="_blank" rel="noopener">${tr('افتح في خرائط جوجل', 'Open in Google Maps')}</a></li>`).join('')}</ol>`;
  const all = pts.length > 1 && o.route ? `<a class="btn btn-ghost btn-sm" href="${gmapsRoute(pts)}" target="_blank" rel="noopener">${ic('map')}${tr('خط السير كله على خرائط جوجل', 'Whole route in Google Maps')}</a>` : pts.length === 1 ? `<a class="btn btn-soft btn-sm" href="${gmapsDirections(pts[0])}" target="_blank" rel="noopener">${ic('compass')}${tr('الاتجاهات للمكان', 'Directions')}</a>` : '';
  return `<div class="map-wrap"><div class="map-box" dir="ltr" style="height:${o.height}px" data-map="${esc(JSON.stringify({ pts, route: o.route }))}" role="region" aria-label="${esc(o.title || tr('خريطة', 'Map'))}"><div class="map-msg">${ic('map')}<span>${tr('بنحمّل الخريطة…', 'Loading map…')}</span></div></div>
    <div class="row between wrapx map-actions"><span class="xs muted">${tr('الخريطة من OpenStreetMap', 'Map data © OpenStreetMap')}</span>${all}</div>${list}</div>`;
}
/** company form: pick a point (click the map, or paste a Google Maps link / coordinates) */
function mapPicker(prefix, p, opts) {
  const o = Object.assign({ label: tr('المكان على الخريطة', 'Location on the map'), required: false }, opts || {});
  const has = hasLL(p);
  return `<div class="field full map-pick" data-pick="${prefix}"><span class="lbl">${o.label}${o.required ? ' *' : ''}</span>
    <div class="row" style="gap:8px"><input class="input" name="${prefix}_link" id="f-${prefix}_link" dir="ltr" placeholder="${tr('الصق لينك جوجل ماب أو الإحداثيات (30.0478, 31.2336)', 'Paste a Google Maps link or coordinates')}" data-on="ll-parse" data-pick="${prefix}" value="${has ? llStr(p) : ''}" aria-label="${o.label}"></div>
    <input type="hidden" name="${prefix}_lat" value="${has ? +p.lat : ''}"><input type="hidden" name="${prefix}_lng" value="${has ? +p.lng : ''}">
    <span class="hint">${tr('أو دوس على الخريطة في المكان بالظبط. لينكات الموبايل المختصرة (maps.app.goo.gl) افتحها الأول وانسخ اللينك الطويل.', 'Or click the exact spot on the map. Open short phone links (maps.app.goo.gl) first and copy the long link.')}</span><span class="err-msg"></span>
    <div class="map-box map-picker" dir="ltr" style="height:240px" data-map="${esc(JSON.stringify({ pts: has ? [{ lat: +p.lat, lng: +p.lng, name: '' }] : [], pick: prefix }))}"><div class="map-msg">${ic('map')}<span>${tr('بنحمّل الخريطة…', 'Loading map…')}</span></div></div></div>`;
}
CHANGES['ll-parse'] = (el) => {
  const box = el.closest('.map-pick'), pr = el.dataset.pick, fe = box, msg = $('.err-msg', fe);
  const v = el.value.trim(), ll = v ? parseLatLng(v) : null;
  fe.classList.toggle('err', !!v && !ll); msg.textContent = v && !ll ? tr('مش قادرين نقرا المكان من اللينك ده. الصق اللينك الطويل أو الإحداثيات.', 'Couldn’t read a location from that. Paste the long link or the coordinates.') : '';
  box.querySelector(`[name=${pr}_lat]`).value = ll ? ll.lat : ''; box.querySelector(`[name=${pr}_lng]`).value = ll ? ll.lng : '';
  const mb = $('.map-box', box); if (ll && mb && mb._setPin) mb._setPin(ll, true);
};
const pinIcon = (Lf, n, kind) => Lf.divIcon({ className: 'map-pin' + (kind ? ' ' + kind : ''), html: `<span>${n}</span>`, iconSize: [30, 38], iconAnchor: [15, 36], tooltipAnchor: [0, -30] });
function mountMap(el) {
  el.setAttribute('data-mounted', '');
  let cfg; try { cfg = JSON.parse(el.getAttribute('data-map')); } catch (e) { return; }
  loadLeaflet().then((Lf) => {
    if (!document.body.contains(el)) return;
    el.innerHTML = '';
    const map = Lf.map(el, { scrollWheelZoom: false, zoomControl: true, attributionControl: true });
    Lf.tileLayer('https://tile.openstreetmap.org/{z}/{x}/{y}.png', { maxZoom: 19, attribution: '&copy; OpenStreetMap' }).addTo(map);
    const pts = (cfg.pts || []).filter(hasLL);
    pts.forEach((p, i) => { const mk = Lf.marker([p.lat, p.lng], { icon: pinIcon(Lf, cfg.pick ? '' : i + 1, i === 0 && !cfg.pick ? 'first' : ''), keyboard: true, title: p.name || '' }).addTo(map); if (p.name) mk.bindTooltip(esc(p.name), { direction: 'top' }); });
    if (cfg.route && pts.length > 1) Lf.polyline(pts.map((p) => [p.lat, p.lng]), { color: '#C8A96E', weight: 4, opacity: 0.9, dashArray: '8 10' }).addTo(map);
    if (pts.length > 1) map.fitBounds(pts.map((p) => [p.lat, p.lng]), { padding: [36, 36] });
    else if (pts.length === 1) map.setView([pts[0].lat, pts[0].lng], 15);
    else map.setView([26.8, 30.8], 5); // Egypt
    if (cfg.pick) {
      let pin = null;
      el._setPin = (ll, pan) => { if (pin) pin.setLatLng([ll.lat, ll.lng]); else pin = Lf.marker([ll.lat, ll.lng], { icon: pinIcon(Lf, '', 'first') }).addTo(map); if (pan) map.setView([ll.lat, ll.lng], Math.max(map.getZoom(), 15)); };
      map.eachLayer((ly) => { if (ly instanceof Lf.Marker) pin = ly; });
      map.on('click', (e) => {
        const ll = { lat: Math.round(e.latlng.lat * 1e6) / 1e6, lng: Math.round(e.latlng.lng * 1e6) / 1e6 }; el._setPin(ll, false);
        const box = el.closest('.map-pick'); box.querySelector(`[name=${cfg.pick}_lat]`).value = ll.lat; box.querySelector(`[name=${cfg.pick}_lng]`).value = ll.lng;
        box.querySelector(`[name=${cfg.pick}_link]`).value = llStr(ll); box.classList.remove('err'); $('.err-msg', box).textContent = '';
      });
    }
    setTimeout(() => map.invalidateSize(), 60);
  }).catch(() => {
    el.classList.add('map-off');
    el.innerHTML = `<div class="map-msg">${ic('map')}<span>${cfg.pick ? tr('الخريطة مش متاحة دلوقتي. الصق لينك جوجل ماب أو الإحداثيات في الخانة اللي فوق.', 'The map isn’t available right now. Paste a Google Maps link or coordinates above.') : tr('الخريطة مش متاحة دلوقتي. افتح الأماكن في خرائط جوجل من القائمة اللي تحت.', 'The map isn’t available right now. Open the places in Google Maps from the list below.')}</span></div>`;
  });
}
function mapsEnhance() { document.querySelectorAll('.map-box:not([data-mounted])').forEach(mountMap); }
new MutationObserver(() => mapsEnhance()).observe(document.documentElement, { childList: true, subtree: true });
/* Egyptian airports for the company form (codes + approximate terminal-area coordinates) */
const AIRPORTS = [
  ['CAI', 'مطار القاهرة الدولي', 'Cairo International', 30.1118, 31.4000], ['SPX', 'مطار سفنكس الدولي', 'Sphinx International', 30.1097, 30.8944],
  ['HBE', 'مطار برج العرب', 'Borg El Arab', 30.9177, 29.6964], ['HRG', 'مطار الغردقة الدولي', 'Hurghada International', 27.1783, 33.7994],
  ['SSH', 'مطار شرم الشيخ الدولي', 'Sharm El Sheikh International', 27.9773, 34.3950], ['LXR', 'مطار الأقصر الدولي', 'Luxor International', 25.6710, 32.7066],
  ['ASW', 'مطار أسوان الدولي', 'Aswan International', 23.9644, 32.8200], ['RMF', 'مطار مرسى علم الدولي', 'Marsa Alam International', 25.5571, 34.5837],
  ['DBB', 'مطار العلمين الدولي', 'El Alamein International', 30.9245, 28.4613], ['TCP', 'مطار طابا الدولي', 'Taba International', 29.5878, 34.7781]
];
