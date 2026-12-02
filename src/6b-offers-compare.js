
/* ---------- 6b. Seasonal offers, platform rating, trip comparison ---------- */
const seasonChip = (c) => { const s = SEASONS[c.season] || SEASONS.christmas; return `<span class="offer-chip" style="background:${s.c}">${ic(s.i)}${esc(L(s.l))}</span>`; };
const starPath = '<path d="m12 3 2.7 5.6 6.1.9-4.4 4.3 1 6.1L12 17l-5.4 2.9 1-6.1L3.2 9.5l6.1-.9z"/>';
/** Travel U's own rating of a company: n of 5 filled stars */
const pStars = (n) => `<span class="pstars" role="img" aria-label="${tr(`${n} من ٥`, `${n} of 5`)}">${[1, 2, 3, 4, 5].map((i) => `<svg viewBox="0 0 24 24" class="${i <= n ? 'on' : ''}">${starPath}</svg>`).join('')}</span>`;
const prate = (c) => (c && c.platformRating ? `<span class="prate" title="${tr('تقييم فريق Travel U للشركة', 'Travel U team’s rating of this company')}">${pStars(c.platformRating)}${tr('تقييم Travel U', 'Travel U rating')}</span>` : '');

/* ---- homepage: live seasonal offers ---- */
function campaignCard(c) {
  const co = compById(c.companyId), trips = (c.tripIds || []).map(tripById).filter((t) => t && publicTrips().includes(t));
  if (!co || !trips.length) return '';
  const from = Math.min(...trips.map((t) => offerPrice(tripStats(t).minPrice, c)));
  return `<a class="camp" href="#/trips?offer=${c.id}"><img src="${imgSrc(trips[0].images[0])}" alt=""><span class="top">${seasonChip(c)}</span><span class="pct">−${c.percent}٪<small>${tr('خصم', 'off')}</small></span>
    <div class="cb"><h3>${esc(L(c.title))}</h3><p>${esc(L(c.note || {}))}</p><div class="row wrapx small" style="color:#D6E2EC;gap:10px">${coLogo(co)}<span>${esc(L(co.name))}</span><span>· ${tr(`${trips.length} رحلة`, `${trips.length} trips`)}</span><span>· ${tr('حتى', 'until')} ${fmtD(c.until)}</span></div>
    <div class="row between" style="margin-top:6px"><span class="price num" style="color:#fff"><small style="color:#B9C7D4">${tr('يبدأ من / للفرد', 'From / person')}</small>${money(from)}</span><span class="btn btn-sand btn-sm">${tr('شوف الرحلات', 'See trips')}</span></div></div></a>`;
}
function homeOffers() {
  const live = liveCampaigns().map(campaignCard).filter(Boolean);
  if (!live.length) return '';
  return `<section class="sec" style="padding-bottom:16px"><div class="wrap"><div class="sec-h"><div><h2>${tr('عروض الموسم', 'Seasonal offers')}</h2><p>${tr('خصومات متفق عليها مع شركات السياحة، والخصم بيتطبق تلقائيًا وقت الحجز.', 'Discounts agreed with tour operators — applied automatically when you book.')}</p></div><a class="btn btn-ghost btn-sm" href="#/offers">${tr('كل العروض', 'All offers')}</a></div>
    <div class="grid ${live.length === 2 ? 'g2' : 'g3'} rail">${live.slice(0, 3).join('')}</div></div></section>`;
}
/* ---- traveller: offers up front (top of the dashboard, and under the header on the home page) ---- */
const livePromos = () => (db.settings.offers || []).filter((o) => o.active && o.until >= iso(TODAY));
/* "Exclusive offers for you" side drawer (visitors and travellers: home page, and the traveller's dashboard).
   A tab stays stuck to the side of the screen. The card slides out from that side, shows the live seasonal
   offers and promo codes one after another, slides back in after a while and comes out again later, so it
   keeps catching the eye without staying in the way: open 20 s, closed 20 s, over and over. A mouse resting
   on it (or keyboard focus) holds it open; the × stops the automatic opening for the rest of the visit,
   and opening it again from the tab restarts it. */
const OFC = { i: 0, timer: null, show: null, cycle: null, paused: false, auto: false, key: '' };
const OFC_OPEN_MS = 20000, OFC_SHUT_MS = 20000, OFC_SLIDE_MS = 4500; // opens for 20 s, rests 20 s, and again
const OFC_CLOSED = 'utravel_ofc_closed';
function ofcSlides() {
  const camps = liveCampaigns().map((c) => { const co = compById(c.companyId), trips = (c.tripIds || []).map(tripById).filter((t) => t && publicTrips().includes(t)); if (!co || !trips.length) return ''; const from = Math.min(...trips.map((t) => offerPrice(tripStats(t).minPrice, c)));
    return `<a class="ofc-slide" href="#/trips?offer=${c.id}"><img src="${imgSrc(trips[0].images[0])}" alt=""><div class="ofc-b"><span class="ofc-pct">−${c.percent}٪</span><b>${esc(L(c.title))}</b><small>${esc(L(co.name))} · ${tr('حتى', 'until')} ${fmtD(c.until)}</small><span class="ofc-go"><span class="num">${tr('يبدأ من', 'From')} ${money(from)}</span><span class="btn btn-sand btn-sm">${tr('شوف الرحلات', 'See trips')}</span></span></div></a>`; }).filter(Boolean);
  const promos = livePromos().map((o) => { const where = o.dests && o.dests.length ? o.dests.map((d) => esc(L((destById(d) || { name: { ar: d, en: d } }).name))).join(tr('، ', ', ')) : tr('كل الرحلات', 'all trips');
    return `<div class="ofc-slide ofc-promo"><span class="ofc-big num">−${o.percent}٪</span><div class="ofc-b"><b>${tr(`خصم ${o.percent}٪ على ${where}`, `${o.percent}% off ${where}`)}</b><small>${tr('اكتب الكود وقت الدفع · لحد', 'Enter it at checkout · until')} ${fmtD(o.until)}</small><button type="button" class="cp-code" data-a="copy-code" data-code="${esc(o.code)}" aria-label="${tr('انسخ الكود', 'Copy code')} ${esc(o.code)}"><span dir="ltr">${esc(o.code)}</span>${ic('doc')}</button></div></div>`; });
  return camps.concat(promos);
}
const ofcTitle = () => tr('عروض حصرية ليك', 'Exclusive offers for you');
function ofcLayer() { let l = document.getElementById('ofc-layer'); if (!l) { l = document.createElement('div'); l.id = 'ofc-layer'; document.body.appendChild(l); } return l; }
const ofcCalm = () => matchMedia('(prefers-reduced-motion: reduce)').matches;
function ofcStop() { clearInterval(OFC.timer); clearTimeout(OFC.show); clearTimeout(OFC.cycle); OFC.timer = OFC.show = OFC.cycle = null; document.body.classList.remove('ofc-on'); }
function ofcMount() {
  const path = (location.hash.replace(/^#/, '') || '/').split('?')[0].replace(/\/$/, '') || '/';
  const r = role(); // visitors who haven't signed in see it too: they are the travellers we want to win
  const slides = (r === 'customer' && (path === '/' || path === '/me')) || (r === 'guest' && path === '/') ? ofcSlides() : [];
  const layer = ofcLayer(), key = slides.length ? path + '|' + LANG + '|' + slides.length : '';
  document.body.classList.toggle('ofc-top', path === '/');
  if (key && key === OFC.key && layer.firstChild) return; // same page: keep the drawer as it is
  ofcStop(); OFC.key = key; OFC.i = 0; OFC.paused = false;
  if (!slides.length) { layer.innerHTML = ''; return; }
  let closed = false; try { closed = sessionStorage.getItem(OFC_CLOSED) === '1'; } catch (e) { }
  const n = slides.length;
  layer.innerHTML = `<div class="ofd">
    <button type="button" class="ofd-tab" data-a="ofc-toggle" aria-expanded="false" aria-controls="ofc-card"><span class="ofd-ic">${ic('tag')}</span><span class="ofd-t">${ofcTitle()}</span><span class="ofd-n num">${n}</span></button>
    <aside class="ofc" id="ofc-card" role="region" aria-label="${ofcTitle()}" data-n="${n}" aria-hidden="true" inert>
    <div class="ofc-h"><span class="ofc-ic">${ic('tag')}</span><b>${ofcTitle()}</b>${n > 1 ? `<span class="ofc-n num" dir="ltr" aria-hidden="true">1 / ${n}</span>` : ''}<button type="button" class="ofc-x" data-a="ofc-close" aria-label="${tr('إخفاء العروض', 'Hide offers')}">${ic('x')}</button></div>
    <div class="ofc-track">${slides.map((h, k) => h.replace('class="ofc-slide', `data-k="${k}" ${k ? 'aria-hidden="true" inert' : ''} class="ofc-slide${k ? '' : ' on'}`)).join('')}</div>
    <div class="ofc-f">${n > 1 ? `<div class="ofc-dots" role="group" aria-label="${tr('اختار عرض', 'Choose an offer')}">${slides.map((_, k) => `<button type="button" data-a="ofc-dot" data-k="${k}" class="${k ? '' : 'on'}" aria-label="${tr('عرض', 'Offer')} ${k + 1}" aria-pressed="${!k}"></button>`).join('')}</div>` : '<span></span>'}<a class="btn-link small" href="#/offers">${tr('كل العروض', 'All offers')}</a></div>
    ${n > 1 ? '<i class="ofc-bar" aria-hidden="true"></i>' : ''}</aside></div>`;
  const card = layer.querySelector('.ofc');
  // hold it open for a mouse pointer or keyboard focus (a tap on a phone must not freeze it)
  const hold = (on) => { OFC.paused = on; card.classList.toggle('paused', on); if (on) clearTimeout(OFC.cycle); else ofcSchedule(5000); };
  card.addEventListener('pointerenter', (e) => { if (e.pointerType === 'mouse') hold(true); });
  card.addEventListener('pointerleave', (e) => { if (e.pointerType === 'mouse') hold(false); });
  card.addEventListener('focusin', (e) => { if (e.target.matches(':focus-visible')) hold(true); });
  card.addEventListener('focusout', () => setTimeout(() => { if (!card.contains(document.activeElement)) hold(false); }, 0));
  OFC.auto = !closed;
  if (!closed) OFC.show = setTimeout(() => ofcOpen(false), 1600);
}
/** next automatic step: close an open drawer after a while, open a closed one again later */
function ofcSchedule(ms) {
  clearTimeout(OFC.cycle); OFC.cycle = null;
  if (!OFC.auto || OFC.paused) return; // keeps going even with 'reduce motion' on: it then just appears/disappears
  const open = !!document.querySelector('.ofd.open');
  OFC.cycle = setTimeout(() => { if (document.hidden) return ofcSchedule(3000); open ? ofcClose(false) : ofcOpen(false); }, ms != null ? ms : open ? OFC_OPEN_MS : OFC_SHUT_MS);
}
function ofcOpen(byUser) {
  const d = document.querySelector('.ofd'), card = d && d.querySelector('.ofc'); if (!d) return;
  if (byUser && !OFC.auto) { OFC.auto = true; try { sessionStorage.removeItem(OFC_CLOSED); } catch (e) { } } // opened from the tab: the 20 s cycle starts again
  else if (d.classList.contains('was-open')) ofcGo(OFC.i + 1); // each time it comes back it leads with another offer
  d.classList.add('open', 'was-open'); card.classList.add('in'); card.removeAttribute('inert'); card.setAttribute('aria-hidden', 'false');
  d.querySelector('.ofd-tab').setAttribute('aria-expanded', 'true'); document.body.classList.add('ofc-on');
  const bar = card.querySelector('.ofc-bar'); if (bar) { bar.classList.remove('run'); void bar.offsetWidth; bar.classList.add('run'); }
  clearInterval(OFC.timer);
  if (+card.dataset.n > 1) OFC.timer = setInterval(() => { if (!OFC.paused && !document.hidden) ofcGo(OFC.i + 1); }, OFC_SLIDE_MS);
  ofcSchedule();
}
function ofcClose(byUser) {
  const d = document.querySelector('.ofd'), card = d && d.querySelector('.ofc'); if (!d) return;
  if (byUser) { OFC.auto = false; try { sessionStorage.setItem(OFC_CLOSED, '1'); } catch (e) { } }
  if (card.contains(document.activeElement)) d.querySelector('.ofd-tab').focus();
  d.classList.remove('open'); card.classList.remove('in', 'paused'); card.setAttribute('inert', ''); card.setAttribute('aria-hidden', 'true'); OFC.paused = false;
  d.querySelector('.ofd-tab').setAttribute('aria-expanded', 'false'); document.body.classList.remove('ofc-on');
  clearInterval(OFC.timer); OFC.timer = null;
  ofcSchedule();
}
function ofcGo(k) {
  const card = document.querySelector('.ofc'); if (!card) return;
  const n = +card.dataset.n; OFC.i = ((k % n) + n) % n;
  card.querySelectorAll('.ofc-slide').forEach((el) => { const on = +el.dataset.k === OFC.i; el.classList.toggle('on', on); el.toggleAttribute('inert', !on); el.setAttribute('aria-hidden', String(!on)); });
  card.querySelectorAll('.ofc-dots button').forEach((el) => { const on = +el.dataset.k === OFC.i; el.classList.toggle('on', on); el.setAttribute('aria-pressed', String(on)); });
  const c = card.querySelector('.ofc-n'); if (c) c.textContent = (OFC.i + 1) + ' / ' + n;
  const bar = card.querySelector('.ofc-bar'); if (bar) { bar.classList.remove('run'); void bar.offsetWidth; bar.classList.add('run'); }
}
// step aside while the traveller is filling in the search box, come back when they leave it
document.addEventListener('focusin', (e) => document.body.classList.toggle('ofc-away', !!(e.target.closest && e.target.closest('form.ticket'))));
document.addEventListener('focusout', () => setTimeout(() => { const a = document.activeElement; if (!(a && a.closest && a.closest('form.ticket'))) document.body.classList.remove('ofc-away'); }, 0));
ACTIONS['ofc-dot'] = (el) => { ofcGo(+el.dataset.k); clearInterval(OFC.timer); if (+document.querySelector('.ofc').dataset.n > 1 && !ofcCalm()) OFC.timer = setInterval(() => { if (!OFC.paused && !document.hidden) ofcGo(OFC.i + 1); }, OFC_SLIDE_MS); };
ACTIONS['ofc-close'] = () => ofcClose(true);
ACTIONS['ofc-toggle'] = () => { clearTimeout(OFC.show); document.querySelector('.ofd.open') ? ofcClose(false) : ofcOpen(true); }; // the tab only opens/closes; the × is what stops the cycle
ACTIONS['copy-code'] = async (el) => { const c = el.dataset.code; try { await navigator.clipboard.writeText(c); toast(tr(`اتنسخ الكود ${c}. اكتبه وقت الدفع.`, `Copied ${c}. Enter it at checkout.`)); } catch (e) { toast(tr(`الكود: ${c}`, `Code: ${c}`), 'info'); } };

function viewOffers() {
  const live = liveCampaigns(), soon = campaigns().filter((c) => campaignState(c) === 'upcoming' && (compById(c.companyId) || {}).status === 'approved');
  const band = (c) => { const co = compById(c.companyId), trips = (c.tripIds || []).map(tripById).filter((t) => t && publicTrips().includes(t)); if (!trips.length) return ''; return `<section class="camp-band" style="margin-bottom:24px" id="${c.id}"><div class="bh">${seasonChip(c)}<div class="grow"><h2 style="font-size:20px">${esc(L(c.title))}</h2><p class="small muted">${esc(L(c.note || {}))} · ${esc(L(co.name))} · ${tr(`للحجز من ${fmtD(c.from)} حتى ${fmtD(c.until)}`, `Book ${fmtD(c.from)} – ${fmtD(c.until)}`)}</p></div><span class="price num" style="color:var(--ok)">−${c.percent}٪</span></div><div class="card-pad"><div class="grid g3">${trips.map(tripCard).join('')}</div></div></section>`; };
  return publicLayout(`<section class="phead"><div class="wrap"><h1>${tr('عروض الموسم', 'Seasonal offers')}</h1><p>${tr('عروض الكريسماس ونصف العام والصيف والعيد، بالاتفاق مع شركات السياحة على Travel U.', 'Christmas, mid‑year, summer and Eid offers agreed with Travel U’s tour operators.')}</p></div></section>
  <div class="wrap sec" style="padding-top:28px">${live.length ? live.map(band).join('') : `<div class="card">${empty('tag', tr('مفيش عروض شغالة دلوقتي', 'No offers running right now'), tr('تابعنا، العروض الجاية هتظهر هنا.', 'Upcoming offers will appear here.'), `<a class="btn btn-primary" href="#/trips">${tr('تصفح كل الرحلات', 'Browse all trips')}</a>`)}</div>`}
  ${soon.length ? `<h2 style="margin:12px 0 14px">${tr('عروض قادمة', 'Coming soon')}</h2><div class="grid g3">${soon.map((c) => `<div class="card card-pad stack">${seasonChip(c)}<h3>${esc(L(c.title))}</h3><p class="small muted">${esc(L((compById(c.companyId) || {}).name))} · ${tr(`تبدأ ${fmtD(c.from)}`, `Starts ${fmtD(c.from)}`)}</p><b style="color:var(--ok)">${tr(`خصم ${c.percent}٪`, `${c.percent}% off`)}</b></div>`).join('')}</div>` : ''}</div>`);
}

/* ---- comparison: up to 4 trips, a separate list per account on this device ----
   Key = rehlati_compare:<user id> (or :guest). Logging out or switching account
   switches lists. A guest's picks move into the account when they log in. */
const CMP_MAX = 4, CMP_MEM = {};
try { localStorage.removeItem('rehlati_compare'); } catch (e) { } // old shared list from before accounts were separated
const cmpKey = (who) => 'rehlati_compare:' + (who || (me() ? me().id : 'guest'));
function cmpRead(key) { try { return JSON.parse(localStorage.getItem(key) || '[]'); } catch (e) { return CMP_MEM[key] || []; } }
function cmpWrite(key, a) { CMP_MEM[key] = a; try { a.length ? localStorage.setItem(key, JSON.stringify(a)) : localStorage.removeItem(key); } catch (e) { } }
function cmpList() {
  const key = cmpKey(); let a = cmpRead(key);
  if (me()) { const g = cmpRead(cmpKey('guest')); if (g.length) { a = a.concat(g.filter((id) => !a.includes(id))); cmpWrite(cmpKey('guest'), []); cmpWrite(key, a.slice(0, CMP_MAX)); } }
  return a.filter((id) => tripById(id) && publicTrips().includes(tripById(id))).slice(0, CMP_MAX);
}
function cmpSave(a) { cmpWrite(cmpKey(), a.slice(0, CMP_MAX)); }
const cmpBtn = (t) => { const on = cmpList().includes(t.id); return `<button class="cmp-btn ${on ? 'on' : ''}" data-a="cmp-toggle" data-id="${t.id}" aria-pressed="${on}" title="${tr('أضف للمقارنة', 'Add to compare')}"><span class="bx">${on ? ic('check') : ''}</span>${tr('قارن', 'Compare')}</button>`; };
function cmpTray() {
  const a = cmpList(); if (!a.length || (location.hash || '').startsWith('#/compare')) return '';
  return `<div class="cmp-tray" role="region" aria-label="${tr('المقارنة', 'Comparison')}"><div class="th">${a.map((id) => `<img src="${imgSrc(tripById(id).images[0])}" alt="" title="${esc(L(tripById(id).title))}">`).join('')}${'<span class="slot"></span>'.repeat(CMP_MAX - a.length)}</div><span class="small">${tr(`${a.length} من ${CMP_MAX} رحلات`, `${a.length} of ${CMP_MAX} trips`)}</span><a class="btn btn-teal btn-sm" href="#/compare">${tr('قارن الآن', 'Compare now')}</a><button class="icon-btn" style="width:32px;height:32px;background:transparent;border-color:rgba(255,255,255,.25);color:#fff" data-a="cmp-clear" aria-label="${tr('مسح المقارنة', 'Clear comparison')}">${ic('x')}</button></div>`;
}
ACTIONS['cmp-toggle'] = (el) => {
  const id = el.dataset.id, a = cmpList(), i = a.indexOf(id);
  if (i >= 0) a.splice(i, 1);
  else { if (a.length >= CMP_MAX) return toast(tr(`تقدر تقارن ${CMP_MAX} رحلات بحد أقصى. شيل رحلة الأول.`, `You can compare up to ${CMP_MAX} trips. Remove one first.`), 'info'); a.push(id); }
  cmpSave(a);
  if (i < 0 && a.length === 1) toast(tr('اتضافت للمقارنة. اختار رحلة تانية علشان تقارن.', 'Added. Pick another trip to compare.'), 'info');
  const y = scrollY; render(); scrollTo(0, y);
};
ACTIONS['cmp-clear'] = () => { cmpSave([]); const y = scrollY; render(); scrollTo(0, y); };
ACTIONS['cmp-remove'] = (el) => { cmpSave(cmpList().filter((x) => x !== el.dataset.id)); history.replaceState(null, '', '#/compare'); render(); };
CHANGES['cmp-add'] = (el) => { if (!el.value) return; const a = cmpList(); if (a.length >= CMP_MAX) { el.value = ''; return toast(tr(`الحد الأقصى ${CMP_MAX} رحلات.`, `Maximum ${CMP_MAX} trips.`), 'info'); } if (!a.includes(el.value)) a.push(el.value); cmpSave(a); history.replaceState(null, '', '#/compare'); render(); };
const pickBy = (filterFn) => publicTrips().filter(filterFn).sort((a, b) => tripStats(b).rating - tripStats(a).rating).slice(0, CMP_MAX).map((t) => t.id);
CHANGES['cmp-dest'] = (el) => { if (!el.value) return; cmpSave(pickBy((t) => t.destId === el.value)); history.replaceState(null, '', '#/compare'); render(); };
CHANGES['cmp-co'] = (el) => { if (!el.value) return; cmpSave(pickBy((t) => t.companyId === el.value)); history.replaceState(null, '', '#/compare'); render(); };
CHANGES['cmp-sort'] = (el) => { UI.cmpSort = el.value; render(); };
function viewCompare() {
  const q = readQuery();
  if (q.ids) cmpSave(q.ids.split(',').filter((id) => tripById(id)).slice(0, CMP_MAX));
  else if (q.dest) cmpSave(pickBy((t) => t.destId === q.dest));
  else if (q.co) cmpSave(pickBy((t) => t.companyId === q.co));
  let ids = cmpList();
  const rows = ids.map((id) => { const t = tripById(id), s = tripStats(t), c = compById(t.companyId), cr = companyRating(c.id), camp = tripCampaign(t), price = offerPrice(s.minPrice, camp); return { t, s, c, cr, camp, price, perDay: Math.round(price / t.days), seats: s.next ? s.remaining : 0 }; });
  const sorts = { price: (a, b) => a.price - b.price, rating: (a, b) => b.s.rating - a.s.rating, company: (a, b) => ((b.c.platformRating || 0) - (a.c.platformRating || 0)) || (b.cr.avg - a.cr.avg), dest: (a, b) => L(destById(a.t.destId).name).localeCompare(L(destById(b.t.destId).name)) };
  if (UI.cmpSort && sorts[UI.cmpSort]) rows.sort(sorts[UI.cmpSort]);
  const best = (vals, dir) => { const v = vals.filter((x) => x > 0); if (rows.length < 2 || !v.length) return null; return dir === 'min' ? Math.min(...v) : Math.max(...v); };
  const bPrice = best(rows.map((r) => r.price), 'min'), bDay = best(rows.map((r) => r.perDay), 'min'), bRate = best(rows.map((r) => r.s.rating), 'max'), bCo = best(rows.map((r) => r.cr.avg), 'max'), bPr = best(rows.map((r) => +r.c.platformRating || 0), 'max'), bSeats = best(rows.map((r) => r.seats), 'max');
  const cell = (val, isBest, html) => `<td class="${isBest && val === isBest ? 'best' : ''}">${html}${isBest != null && val === isBest ? `<span class="best-tag">${tr('الأفضل', 'Best')}</span>` : ''}</td>`;
  const tripOpts = db.destinations.map((d) => { const ts = publicTrips().filter((t) => t.destId === d.id && !ids.includes(t.id)); return ts.length ? `<optgroup label="${esc(L(d.name))}">${ts.map((t) => `<option value="${t.id}">${esc(L(t.title))} — ${esc(L(compById(t.companyId).name))}</option>`).join('')}</optgroup>` : ''; }).join('');
  const tools = `<div class="card card-pad" style="margin-bottom:18px"><div class="grid g4" style="gap:14px;align-items:end">
    <div class="field"><label for="cmp-add">${tr('أضف رحلة للمقارنة', 'Add a trip')}</label><select class="select" id="cmp-add" data-ch="cmp-add" ${ids.length >= CMP_MAX ? 'disabled' : ''}><option value="">${ids.length >= CMP_MAX ? tr('وصلت للحد الأقصى (٤)', 'Maximum reached (4)') : tr('اختر رحلة…', 'Choose a trip…')}</option>${tripOpts}</select></div>
    <div class="field"><label for="cmp-dest">${tr('قارن رحلات وجهة', 'Compare a destination')}</label><select class="select" id="cmp-dest" data-ch="cmp-dest"><option value="">${tr('اختر الوجهة…', 'Choose destination…')}</option>${db.destinations.filter((d) => publicTrips().some((t) => t.destId === d.id)).map((d) => `<option value="${d.id}">${esc(L(d.name))} (${publicTrips().filter((t) => t.destId === d.id).length})</option>`).join('')}</select></div>
    <div class="field"><label for="cmp-co">${tr('قارن رحلات شركة', 'Compare an operator')}</label><select class="select" id="cmp-co" data-ch="cmp-co"><option value="">${tr('اختر الشركة…', 'Choose operator…')}</option>${db.companies.filter((c) => c.status === 'approved' && publicTrips().some((t) => t.companyId === c.id)).map((c) => `<option value="${c.id}">${esc(L(c.name))}</option>`).join('')}</select></div>
    <div class="field"><label for="cmp-sort">${tr('رتّب الأعمدة حسب', 'Order columns by')}</label><select class="select" id="cmp-sort" data-ch="cmp-sort"><option value="">${tr('ترتيب الإضافة', 'Order added')}</option>${[['price', tr('السعر: الأقل أولًا', 'Price: lowest first')], ['rating', tr('تقييم الرحلة', 'Trip rating')], ['company', tr('تقييم الشركة', 'Company rating')], ['dest', tr('الوجهة', 'Destination')]].map(([v, l]) => `<option value="${v}" ${UI.cmpSort === v ? 'selected' : ''}>${l}</option>`).join('')}</select></div>
  </div></div>`;
  const R = (label, fn) => `<tr><th scope="row">${label}</th>${rows.map(fn).join('')}</tr>`;
  const table = rows.length ? `<div class="cmp-wrap"><table class="cmp"><thead><tr><th scope="row" style="vertical-align:bottom">${tr(`${rows.length} رحلات`, `${rows.length} trips`)}${rows.length > 1 ? `<div style="margin-top:8px"><button class="btn-link small" data-a="cmp-clear">${tr('مسح الكل', 'Clear all')}</button></div>` : ''}</th>${rows.map((r) => `<td class="tt"><img src="${imgSrc(r.t.images[0])}" alt=""><a href="#/trip/${r.t.id}"><b style="color:var(--navy)">${esc(L(r.t.title))}</b></a><div style="margin-top:8px"><button class="btn-link small" data-a="cmp-remove" data-id="${r.t.id}">${tr('إزالة', 'Remove')}</button></div></td>`).join('')}</tr></thead><tbody>
    ${R(tr('الوجهة', 'Destination'), (r) => `<td><span class="row" style="gap:5px;color:var(--teal-700);font-weight:600">${ic('pin')}${esc(L(destById(r.t.destId).name))}</span><div class="xs muted">${esc(L(catById(r.t.catId).name))}</div></td>`)}
    ${R(tr('الشركة', 'Operator'), (r) => `<td><a class="row" href="#/company/${r.c.id}" style="gap:8px">${coLogo(r.c)}<b style="color:var(--navy)">${esc(L(r.c.name))}</b></a></td>`)}
    ${R(tr('تقييم Travel U للشركة', 'Travel U rating'), (r) => cell(+r.c.platformRating || 0, bPr, r.c.platformRating ? pStars(r.c.platformRating) : `<span class="faint">${tr('لم تُقيَّم بعد', 'Not rated yet')}</span>`))}
    ${R(tr('تقييم العملاء للشركة', 'Customer rating (company)'), (r) => cell(r.cr.avg, bCo, starsHTML(r.cr.avg, r.cr.count)))}
    ${R(tr('تقييم الرحلة', 'Trip rating'), (r) => cell(r.s.rating, bRate, starsHTML(r.s.rating, r.s.reviews)))}
    ${R(tr('السعر يبدأ من / للفرد', 'From / person'), (r) => cell(r.price, bPrice, `<b class="price num" style="font-size:18px">${money(r.price)}</b>${r.camp ? `<div><s class="was">${money(r.s.minPrice)}</s> ${seasonChip(r.camp)}</div>` : ''}`))}
    ${R(tr('السعر لليوم الواحد', 'Price per day'), (r) => cell(r.perDay, bDay, `<span class="num">${money(r.perDay)}</span>`))}
    ${R(tr('المدة', 'Duration'), (r) => `<td>${nightsLabel(r.t.days)}</td>`)}
    ${R(tr('أقرب موعد', 'Next departure'), (r) => `<td>${r.s.next ? fmtD(r.s.next.start, { weekday: 'short', day: 'numeric', month: 'short' }) : '—'}<div class="xs muted">${tr(`${r.s.deps.length} موعد متاح`, `${r.s.deps.length} dates`)}</div></td>`)}
    ${R(tr('المقاعد المتاحة', 'Seats left'), (r) => cell(r.seats, bSeats, `<span class="num">${r.seats}</span>`))}
    ${R(tr('الإقامة', 'Stay'), (r) => `<td class="small">${esc(L(r.t.accommodation))}</td>`)}
    ${R(tr('الانتقالات', 'Transport'), (r) => `<td class="small">${esc(L(r.t.transport))}</td>`)}
    ${R(tr('السعر يشمل', 'Included'), (r) => `<td><ul class="ticklist tick-ok small">${r.t.included.map((x) => `<li>${ic('check')}${esc(L(x))}</li>`).join('')}</ul></td>`)}
    ${R('', (r) => `<td><a class="btn btn-teal btn-sm btn-block" href="#/trip/${r.t.id}">${tr('التفاصيل والحجز', 'Details & booking')}</a></td>`)}
  </tbody></table></div>${rows.length === 1 ? `<div class="callout" style="margin-top:14px">${ic('info')}<div>${tr('أضف رحلة تانية على الأقل علشان تظهر أفضل قيمة في كل صف.', 'Add at least one more trip to see the best value in each row.')}</div></div>` : ''}`
    : `<div class="card">${empty('layers', tr('لسه ما اخترتش رحلات للمقارنة', 'No trips to compare yet'), tr('اضغط "قارن" على أي رحلة، أو اختار وجهة أو شركة من فوق وهنجيبلك أعلى رحلاتها تقييمًا.', 'Tap “Compare” on any trip, or pick a destination or operator above and we’ll load its top‑rated trips.'), `<a class="btn btn-primary" href="#/trips">${tr('تصفح الرحلات', 'Browse trips')}</a>`)}</div>`;
  return publicLayout(`<section class="phead"><div class="wrap"><h1>${tr('قارن بين الرحلات', 'Compare trips')}</h1><p>${tr('قارن لحد ٤ رحلات بالوجهة والشركة والسعر والتقييم. الخانة الخضرا هي الأفضل في كل صف.', 'Compare up to 4 trips by destination, operator, price and rating. Green cells are the best in each row.')}</p></div></section>
  <div class="wrap sec" style="padding-top:24px">${tools}${table}</div>`);
}

/* ---- customer dashboard: top-rated companies & recommended trips ---- */
function topCompaniesCard(limit) {
  const list = rankedCompanies().slice(0, limit || 5);
  if (!list.length) return '';
  return `<div class="card"><div class="card-h"><h3>${tr('الشركات الأعلى تقييمًا', 'Top‑rated operators')}</h3><a class="btn-link small" href="#/companies">${tr('كل الشركات', 'All operators')}</a></div><div class="card-pad stack">
    ${list.map((x, i) => `<a class="row" href="#/company/${x.c.id}" style="gap:12px;align-items:center"><span class="rank ${i === 0 ? 'r1' : ''}">${i + 1}</span>${coLogo(x.c, 'md')}<div class="grow" style="min-width:0"><b style="color:var(--navy)">${esc(L(x.c.name))}</b><div class="row wrapx xs muted" style="gap:10px;margin-top:2px">${x.pr ? `<span class="row" style="gap:4px">${pStars(x.pr)}${tr('Travel U', 'Travel U')}</span>` : ''}<span>${starsHTML(x.cr.avg, x.cr.count)}</span><span>${tr(`${x.trips} رحلة`, `${x.trips} trips`)}</span></div></div>${ic(LANG === 'ar' ? 'chev' : 'chevr')}</a>`).join('')}
    <p class="xs faint">${tr('الترتيب حسب تقييم فريق Travel U للشركة، وبعده تقييمات العملاء اللي سافروا معاها.', 'Ranked by the Travel U team’s rating, then by reviews from travellers who went with them.')}</p></div></div>`;
}
function recommendedTrips(n) {
  const u = me(), mine = new Set(db.bookings.filter((b) => b.customerId === (u || {}).id).map((b) => b.tripId));
  const rank = new Map(rankedCompanies().map((x, i) => [x.c.id, i]));
  const pool = publicTrips().filter((t) => !mine.has(t.id) && tripStats(t).avail.length && rank.has(t.companyId))
    .sort((a, b) => (rank.get(a.companyId) - rank.get(b.companyId)) || ((tripCampaign(b) ? 1 : 0) - (tripCampaign(a) ? 1 : 0)) || (tripStats(b).rating - tripStats(a).rating));
  // one trip from each top company first, then fill
  const out = [], seen = new Set(); n = n || 3;
  pool.forEach((t) => { if (out.length < n && !seen.has(t.companyId)) { out.push(t); seen.add(t.companyId); } });
  pool.forEach((t) => { if (out.length < n && !out.includes(t)) out.push(t); });
  return out;
}
