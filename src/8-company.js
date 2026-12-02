
/* ---------- 9. Company dashboard (every read goes through the company scope) ---------- */
const coTrips = () => db.trips.filter((t) => t.companyId === me().companyId && t.status !== 'private');
const coBookings = () => db.bookings.filter((b) => b.companyId === me().companyId);
function coGate(content, title) {
  const c = myCompany();
  if (c.status === 'approved') return null;
  const msg = { pending: [tr('طلبك قيد المراجعة', 'Your application is under review'), tr('فريق Travel U بيراجع مستنداتك. هنبلغك هنا وعلى البريد أول ما الطلب يتعتمد، وبعدها تقدر تضيف رحلاتك.', 'The Travel U team is reviewing your documents. We’ll notify you here and by email once approved; then you can add trips.'), 'clock'], rejected: [tr('تم رفض الطلب', 'Application declined'), (c.rejectReason ? c.rejectReason + ' — ' : '') + tr('تواصل معنا لو عايز تعيد التقديم.', 'Contact us to reapply.'), 'alert'], suspended: [tr('الحساب موقوف مؤقتًا', 'Account temporarily suspended'), tr('رحلاتك مش ظاهرة للعملاء حاليًا. تواصل مع إدارة المنصة.', 'Your trips are hidden from customers. Contact platform support.'), 'ban'] }[c.status];
  return dashLayout('co', title || tr('لوحة الشركة', 'Company dashboard'), `<div class="card">${empty(msg[2], msg[0], msg[1], `<a class="btn btn-ghost" href="#/co/profile">${tr('راجع ملف الشركة', 'Review company profile')}</a>`)}<div class="card-pad" style="border-top:1px solid var(--line-2)"><h3 style="font-size:15px;margin-bottom:8px">${tr('المستندات المرسلة', 'Submitted documents')}</h3>${(c.docs || []).map((d) => `<div class="row small" style="padding:4px 0">${ic('doc')}${esc(d.name)}</div>`).join('')}</div></div>`);
}
function viewCo() {
  const g = coGate(); if (g) return g;
  const c = myCompany(), trips = coTrips(), bs = coBookings(), fin = companyFinance(c.id);
  const paid = bs.filter((b) => ['paid', 'partially_refunded'].includes(b.paymentStatus));
  const upDeps = db.departures.filter((d) => trips.some((t) => t.id === d.tripId) && isBookable(d)).sort((a, b) => a.start.localeCompare(b.start));
  const seatsLeft = sum(upDeps, (d) => seatInfo(d).remaining);
  const m = monthly(paid, 6, retained), mNet = monthly(paid, 6, (b) => retained(b) - b.commission), mCount = monthly(bs.filter((b) => b.status !== 'cancelled'), 6, (b) => b.count);
  const rec = bs.slice().sort((a, b) => b.createdAt.localeCompare(a.createdAt)).slice(0, 6);
  const myCamps = campaigns().filter((x) => x.companyId === c.id && ['live', 'upcoming'].includes(campaignState(x)));
  return dashLayout('co', tr('نظرة عامة', 'Overview'), `
    ${coRequestsBanner() ? `<div style="margin-bottom:16px">${coRequestsBanner()}</div>` : ''}
    ${c.platformRating || myCamps.length ? `<div class="card card-pad row wrapx" style="margin-bottom:16px;gap:18px">${c.platformRating ? `<div><small class="muted">${tr('تقييم Travel U لشركتك', 'Your Travel U rating')}</small><div>${pStars(c.platformRating)} <b class="num">${c.platformRating}/5</b></div></div>` : ''}${myCamps.map((x) => `<div class="row" style="gap:8px">${seasonChip(x)}<span class="small"><b style="color:var(--navy)">${esc(L(x.title))}</b> · ${tr(`خصم ${x.percent}٪ على ${x.tripIds.length} رحلة`, `${x.percent}% off ${x.tripIds.length} trips`)} · ${badge(CSTATE, campaignState(x))}</span></div>`).join('')}</div>` : ''}
    <div class="kpis">${kpi(tr('إيراد الحجوزات', 'Booking revenue'), money(fin.gross), tr(`صافي لك ${money(fin.net)} بعد عمولة ${effectiveRate(c)}٪`, `Net ${money(fin.net)} after ${effectiveRate(c)}% commission`), 'money', true)}${kpi(tr('إجمالي الحجوزات', 'Total bookings'), bs.filter((b) => b.status !== 'cancelled').length, tr(`${bs.filter((b) => b.status === 'completed').length} مكتمل · ${bs.filter((b) => b.status === 'confirmed').length} مؤكد`, `${bs.filter((b) => b.status === 'completed').length} completed · ${bs.filter((b) => b.status === 'confirmed').length} confirmed`), 'ticket')}${kpi(tr('بانتظار إجراء', 'Pending'), bs.filter((b) => ['pending_payment', 'refund_pending'].includes(b.status)).length, tr('دفع معلق أو طلب استرداد', 'Unpaid or refund requested'), 'clock')}${kpi(tr('الرحلات', 'Trips'), `${trips.filter((t) => t.status === 'active').length} / ${trips.length}`, tr(`نشطة من الإجمالي · ${fmtN(seatsLeft)} مقعد متاح`, `active of total · ${fmtN(seatsLeft)} seats available`), 'map')}</div>
    <div class="grid" style="grid-template-columns:1.6fr 1fr;margin-top:20px;align-items:start" id="co-grid">
      <div class="card"><div class="card-h"><h3>${tr('الإيراد آخر ٦ شهور', 'Revenue, last 6 months')}</h3><span class="small muted">${tr('ج.م', 'EGP')}</span></div><div class="card-pad">${barChart({ labels: m.map((x) => x.label), series: [{ name: tr('إجمالي الحجوزات', 'Gross'), color: '#1E3F5B', values: m.map((x) => x.v) }, { name: tr('صافي بعد العمولة', 'Net after commission'), color: '#3D6C93', values: mNet.map((x) => x.v) }] })}</div></div>
      <div class="card"><div class="card-h"><h3>${tr('المسافرون شهريًا', 'Travellers per month')}</h3></div><div class="card-pad">${lineChart({ labels: mCount.map((x) => x.label), values: mCount.map((x) => x.v), color: '#C8A96E' })}</div></div>
    </div>
    <div class="grid" style="grid-template-columns:1.6fr 1fr;margin-top:20px;align-items:start" id="co-grid2">
      <div class="card"><div class="card-h"><h3>${tr('أحدث الحجوزات', 'Recent bookings')}</h3><a class="btn-link small" href="#/co/bookings">${tr('كل الحجوزات', 'All bookings')}</a></div><div class="tbl-wrap"><table class="tbl"><thead><tr><th>${tr('الحجز', 'Ref')}</th><th>${tr('العميل', 'Customer')}</th><th>${tr('الرحلة', 'Trip')}</th><th>${tr('الإجمالي', 'Total')}</th><th>${tr('الحالة', 'Status')}</th></tr></thead><tbody>${rec.map((b) => `<tr><td><button class="btn-link ref" data-a="co-bk" data-id="${b.id}">${b.ref}</button></td><td>${esc(userById(b.customerId).name)}</td><td class="small">${esc(L(tripById(b.tripId).title)).slice(0, 34)}…</td><td class="num">${money(b.total)}</td><td>${badge(BSTAT, b.status)}</td></tr>`).join('')}</tbody></table></div></div>
      <div class="card"><div class="card-h"><h3>${tr('المواعيد القادمة', 'Upcoming departures')}</h3></div><div class="card-pad stack">${upDeps.slice(0, 6).map((d) => { const si = seatInfo(d), t = tripById(d.tripId), pct = Math.round((si.booked / si.seats) * 100); return `<a href="#/co/trip/${t.id}/departures" style="display:block"><div class="row between small"><b style="color:var(--navy);overflow:hidden;text-overflow:ellipsis;white-space:nowrap;max-width:70%">${esc(L(t.title)).slice(0, 36)}</b><span class="muted">${fmtDS(d.start)}</span></div><div class="progress ${pct >= 90 ? 'hot' : ''}" style="margin-top:6px"><b style="width:${pct}%"></b></div><div class="xs muted" style="margin-top:3px">${tr(`${si.booked} من ${si.seats} مقعد · متبقي ${si.remaining}`, `${si.booked}/${si.seats} sold · ${si.remaining} left`)}</div></a>`; }).join('') || `<p class="muted">${tr('لا توجد مواعيد قادمة. أضف موعدًا لرحلاتك.', 'No upcoming dates. Add one to your trips.')}</p>`}</div></div>
    </div><style>@media(max-width:1100px){#co-grid,#co-grid2{grid-template-columns:1fr!important}}</style>`, `<a class="btn btn-primary btn-sm" href="#/co/trip/new">${ic('plus')}${tr('رحلة جديدة', 'New trip')}</a>`);
}
function viewCoTrips() {
  const g = coGate(); if (g) return g;
  const rows = coTrips().map((t) => { const deps = db.departures.filter((d) => d.tripId === t.id); const up = deps.filter(isBookable); return { ...t, _t: t, up: up.length, next: up.sort((a, b) => a.start.localeCompare(b.start))[0], sold: sum(up, (d) => seatInfo(d).booked), cap: sum(up, (d) => d.seats) }; });
  return dashLayout('co', tr('الرحلات والمواعيد', 'Trips & departures'), `<div class="callout" style="margin-bottom:16px">${ic('info')}<div>${tr('الرحلة هي البرنامج والوصف والصور ومواعيد السفر والعودة، وكل موعد له سعره وعدد مقاعده. الرحلة بتتنشر للعملاء أول ما تحفظها.', 'A trip is the programme, description, photos and travel dates, each date with its own price and seats. Trips go live as soon as you save them.')}</div></div>` + dataTable({ id: 'cotrips', rows, defaultSort: 'createdAt', searchText: (r) => L(r.title) + ' ' + L(destById(r.destId).name), emptyIcon: 'map', emptyTitle: tr('لسه ما ضفتش رحلات', 'No trips yet'), emptyText: tr('ابدأ بإضافة أول رحلة وبعدين ضيف مواعيدها.', 'Add your first trip, then its departure dates.'),
    filters: [{ key: 'status', label: tr('كل الحالات', 'All statuses'), options: Object.entries(TSTAT).map(([k, v]) => [k, L(v.l)]), test: (r, v) => r.status === v }],
    cols: [{ key: 'title', label: tr('الرحلة', 'Trip'), sortVal: (r) => L(r.title), render: (r) => `<div class="row"><img src="${imgSrc(r.images[0])}" alt="" style="width:64px;height:44px;object-fit:cover;border-radius:8px;flex:none"><div style="min-width:0"><b style="color:var(--navy)">${esc(L(r.title)).slice(0, 44)}</b><div class="xs muted">${esc(L(destById(r.destId).name))} · ${nightsLabel(r.days)}</div></div></div>` },
      { key: 'status', label: tr('الحالة', 'Status'), render: (r) => badge(TSTAT, r.status) },
      { key: 'up', label: tr('مواعيد قادمة', 'Upcoming dates'), render: (r) => `<span class="num">${r.up}</span>${r.next ? `<div class="xs muted">${tr('أقربها', 'next')} ${fmtDS(r.next.start)}</div>` : ''}` },
      { key: 'sold', label: tr('المقاعد المباعة', 'Seats sold'), sortVal: (r) => r.cap ? r.sold / r.cap : 0, render: (r) => r.cap ? `<span class="num">${r.sold} / ${r.cap}</span><div class="progress" style="width:90px;margin-top:4px"><b style="width:${(r.sold / r.cap) * 100}%"></b></div>` : '—' },
      { key: '', label: '', sort: false, render: (r) => `<div class="row" style="gap:6px;justify-content:flex-end"><a class="btn btn-soft btn-sm" href="#/co/trip/${r.id}/departures">${ic('cal')}${tr('المواعيد', 'Dates')}</a><a class="icon-btn" href="#/co/trip/${r.id}/edit" aria-label="${tr('تعديل', 'Edit')}" title="${tr('تعديل', 'Edit')}">${ic('edit')}</a><a class="icon-btn" href="#/trip/${r.id}" aria-label="${tr('معاينة', 'Preview')}" title="${tr('معاينة', 'Preview')}">${ic('eye')}</a>${['active', 'inactive'].includes(r.status) ? `<button class="icon-btn" data-a="co-trip-toggle" data-id="${r.id}" title="${r.status === 'active' ? tr('إيقاف', 'Pause') : tr('تفعيل', 'Resume')}" aria-label="${r.status === 'active' ? tr('إيقاف', 'Pause') : tr('تفعيل', 'Resume')}">${ic(r.status === 'active' ? 'eyeoff' : 'play')}</button>` : ''}<button class="icon-btn" data-a="co-trip-del" data-id="${r.id}" aria-label="${tr('حذف', 'Delete')}" title="${tr('حذف', 'Delete')}" style="color:var(--bad)">${ic('trash')}</button></div>` }] }),
    `<a class="btn btn-primary btn-sm" href="#/co/trip/new">${ic('plus')}${tr('رحلة جديدة', 'New trip')}</a>`);
}
ACTIONS['co-trip-toggle'] = (el) => { tx((d) => { const t = byId(d.trips, el.dataset.id); assertCompanyOwns(d, t); t.status = t.status === 'active' ? 'inactive' : 'active'; }); toast(tripById(el.dataset.id).status === 'active' ? tr('الرحلة ظاهرة للعملاء الآن.', 'Trip is live again.') : tr('تم إيقاف الرحلة. مش هتظهر للعملاء.', 'Trip paused and hidden from customers.')); render(); };
ACTIONS['co-trip-del'] = async (el) => {
  const t = tripById(el.dataset.id); const hasB = db.bookings.some((b) => b.tripId === t.id && b.status !== 'cancelled');
  if (hasB) { if (await confirmDialog({ title: tr('الرحلة عليها حجوزات', 'This trip has bookings'), text: tr('مينفعش تتحذف لأن عليها حجوزات. تقدر توقفها بدل الحذف فتختفي من الموقع وتفضل حجوزاتها كما هي.', 'It can’t be deleted because it has bookings. You can pause it instead — it disappears from the site and its bookings stay intact.'), ok: tr('إيقاف الرحلة', 'Pause trip') })) { tx((d) => { const x = byId(d.trips, t.id); assertCompanyOwns(d, x); x.status = 'inactive'; }); toast(tr('تم إيقاف الرحلة.', 'Trip paused.')); render(); } return; }
  if (!(await confirmDialog({ title: tr('حذف الرحلة نهائيًا؟', 'Delete trip permanently?'), text: tr(`"${esc(L(t.title))}" ومواعيدها هتتحذف ومش هتقدر ترجعها.`, `“${esc(L(t.title))}” and its dates will be deleted. This can’t be undone.`), ok: tr('حذف نهائي', 'Delete'), danger: true }))) return;
  tx((d) => { const x = byId(d.trips, t.id); assertCompanyOwns(d, x); d.trips = d.trips.filter((y) => y.id !== t.id); d.departures = d.departures.filter((y) => y.tripId !== t.id); });
  toast(tr('تم حذف الرحلة.', 'Trip deleted.')); render();
};

/* trip form */
function viewCoTripForm(id) {
  const g = coGate(); if (g) return g;
  const t = id ? tripById(id) : null;
  if (id && (!t || t.companyId !== me().companyId)) return dashLayout('co', tr('غير مسموح', 'Not allowed'), `<div class="card">${empty('lock', tr('الرحلة دي مش تبع شركتك', 'This trip doesn’t belong to your company'), '')}</div>`);
  UI.tf = UI.tf && UI.tf.id === (id || 'new') ? UI.tf : { id: id || 'new', images: t ? t.images.slice() : [], itinerary: t ? t.itinerary.map((x) => ({ ...x, place: x.place ? { ...x.place } : null })) : [{ day: 1, title: { ar: '', en: '' }, text: { ar: '', en: '' } }],
    meet: t && t.meet ? JSON.parse(JSON.stringify(t.meet)) : { mode: 'bus', point: {}, airport: {} }, bands: t && t.childBands ? t.childBands.map((b) => ({ ...b })) : [], notes: t && t.ticketNotes ? L(t.ticketNotes) : '',
    deps: t ? [] : [{ start: '', end: '', price: '', seats: '', time: '', flightNo: '', arriveH: 3 }] };
  const f = UI.tf, lines = (arr) => (arr || []).map((x) => L(x)).join('\n');
  return dashLayout('co', t ? tr('تعديل الرحلة', 'Edit trip') : tr('رحلة جديدة', 'New trip'), `<form data-f="co-trip" novalidate class="stack" data-id="${id || ''}">
    <div class="card card-pad"><h3 style="margin-bottom:14px">${tr('المعلومات الأساسية', 'Basics')}</h3><div class="form-grid">
      ${inp('title_ar', tr('عنوان الرحلة (عربي)', 'Title (Arabic)'), t ? t.title.ar : '', { full: true, ph: tr('مثال: الغردقة ٤ أيام في منتجع شامل', 'e.g. Hurghada 4 days all‑inclusive') })}${inp('title_en', tr('عنوان الرحلة (إنجليزي – اختياري)', 'Title (English – optional)'), t ? t.title.en : '', { full: true, attrs: 'dir="ltr"' })}
      ${sel('destId', tr('الوجهة', 'Destination'), [['', tr('اختر', 'Choose')], ...db.destinations.map((d) => [d.id, L(d.name)])], t ? t.destId : '')}${sel('catId', tr('نوع الرحلة', 'Trip type'), [['', tr('اختر', 'Choose')], ...db.categories.map((c) => [c.id, L(c.name)])], t ? t.catId : '')}
      ${inp('days', tr('عدد الأيام', 'Number of days'), t ? t.days : '', { type: 'number', attrs: 'min="1" max="21"' })}${inp('basePrice', tr('السعر الاسترشادي للفرد (ج.م)', 'Reference price per person (EGP)'), t ? t.basePrice : '', { type: 'number', attrs: 'min="0" step="50"', hint: tr('السعر الفعلي بيتحدد في كل موعد', 'The real price is set per departure') })}
      ${txa('summary', tr('ملخص قصير (يظهر في كارت الرحلة)', 'Short summary (shown on the trip card)'), t ? L(t.summary) : '', { full: true, rows: 2 })}${txa('desc', tr('الوصف التفصيلي', 'Full description'), t ? L(t.desc) : '', { full: true, rows: 5 })}
    </div></div>
    <div class="card card-pad"><div class="row between"><h3>${tr('صور الرحلة', 'Trip photos')}</h3><span class="hint">${tr('الصورة الأولى هي الغلاف', 'The first photo is the cover')}</span></div>
      <label class="upload" style="margin-top:12px">${ic('upload', 'lg')}<div style="margin-top:6px">${tr('اسحب الصور هنا أو اضغط للاختيار (JPG/PNG، أكثر من صورة)', 'Drop photos here or click to choose (JPG/PNG, multiple)')}</div><input type="file" accept="image/*" multiple class="sr" data-ch="tf-img"></label>
      <div class="thumbs" id="tf-thumbs">${f.images.map((im, i) => `<div class="th"><img src="${imgSrc(im)}" alt=""><button type="button" data-a="tf-img-del" data-i="${i}" aria-label="${tr('حذف الصورة', 'Remove photo')}">×</button></div>`).join('')}</div>
      <span class="hint" style="display:block;margin-top:6px">${tr('لو ما رفعتش صور هنستخدم الرسم الخاص بالوجهة.', 'If you don’t upload photos, the destination artwork is used.')}</span></div>
    <div class="card card-pad"><div class="row between"><h3>${tr('البرنامج اليومي', 'Daily itinerary')}</h3><button type="button" class="btn btn-soft btn-sm" data-a="tf-day-add">${ic('plus')}${tr('إضافة يوم', 'Add day')}</button></div><div style="margin-top:12px" id="tf-days">${f.itinerary.map((x, i) => `<div class="rep-row"><b style="color:var(--teal-700);padding-top:10px">${tr('اليوم', 'Day')} ${i + 1}</b><input class="input" name="it_title_${i}" value="${esc(L(x.title))}" placeholder="${tr('عنوان اليوم', 'Day title')}" aria-label="${tr('عنوان اليوم', 'Day title')}"><textarea class="textarea" name="it_text_${i}" rows="2" style="min-height:44px" placeholder="${tr('تفاصيل اليوم', 'What happens')}" aria-label="${tr('تفاصيل اليوم', 'Details')}">${esc(L(x.text))}</textarea><button type="button" class="icon-btn" data-a="tf-day-del" data-i="${i}" aria-label="${tr('حذف اليوم', 'Remove day')}" ${f.itinerary.length < 2 ? 'disabled' : ''}>${ic('trash')}</button>
      <div class="rep-place">${ic('pin')}<input class="input" name="it_place_${i}" value="${esc(x.place && x.place.name || '')}" placeholder="${tr('مكان اليوم على الخريطة (اختياري) – مثال: جزيرة الجفتون', 'Place for this day on the map (optional)')}" aria-label="${tr('مكان اليوم', 'Place for this day')}"><input class="input" name="it_ll_${i}" dir="ltr" value="${hasLL(x.place) ? llStr(x.place) : ''}" placeholder="${tr('لينك جوجل ماب أو إحداثيات', 'Google Maps link or coordinates')}" aria-label="${tr('موقع اليوم', 'Location for this day')}"></div></div>`).join('')}</div>
      ${routePoints({ meet: f.meet, itinerary: f.itinerary }).length ? `<h4 style="margin:16px 0 8px">${tr('معاينة خط السير', 'Route preview')}</h4>${mapBlock(routePoints({ meet: f.meet, itinerary: f.itinerary }), { height: 260, title: tr('معاينة خط السير', 'Route preview') })}` : `<p class="hint" style="margin-top:10px">${tr('لو حددت مكان لكل يوم، العميل هيشوف خريطة تفاعلية بخط سير الرحلة.', 'Add a place for each day and customers get an interactive route map.')}</p>`}</div>
    ${tripMeetCard(f)}
    ${tripDatesCard(f, t)}
    ${tripBandsCard(f)}
    <div class="card card-pad"><h3 style="margin-bottom:14px">${tr('الإقامة والخدمات والسياسة', 'Stay, services & policy')}</h3><div class="form-grid">
      ${inp('accommodation', tr('تفاصيل الإقامة', 'Accommodation'), t ? L(t.accommodation) : '', { full: true })}${inp('transport', tr('تفاصيل الانتقالات', 'Transport'), t ? L(t.transport) : '', { full: true })}
      ${txa('included', tr('يشمل (كل بند في سطر)', 'Included (one per line)'), t ? lines(t.included) : '', { rows: 5 })}${txa('excluded', tr('لا يشمل (كل بند في سطر)', 'Not included (one per line)'), t ? lines(t.excluded) : '', { rows: 5 })}
      ${txa('ticket_notes', tr('تعليمات وملاحظات للعميل (بتتطبع على ظهر التذكرة)', 'Instructions & notes for the traveller (printed on the back of the ticket)'), f.notes, { full: true, rows: 3, hint: tr('مثال: الشنطة المسموحة، اللبس المناسب، رقم المشرف…', 'e.g. luggage allowance, what to wear, the host’s number…') })}
      ${txa('policy', tr('سياسة الحجز والإلغاء', 'Booking & cancellation policy'), t ? L(t.policy) : tr('إلغاء مجاني حتى ١٤ يومًا قبل السفر واسترداد كامل المبلغ. من ١٤ إلى ٧ أيام يُسترد ٥٠٪. أقل من ٧ أيام لا يوجد استرداد.', 'Free cancellation up to 14 days before with a full refund. 50% between 14 and 7 days. No refund within 7 days.'), { full: true, rows: 3 })}
    </div></div>
    <div class="row" style="justify-content:flex-end;position:sticky;bottom:0;background:var(--bg);padding:12px 0"><a class="btn btn-ghost" href="#/co/trips">${tr('إلغاء', 'Cancel')}</a><button class="btn btn-primary btn-lg" type="submit">${t ? tr('حفظ التعديلات', 'Save changes') : tr('حفظ ونشر الرحلة', 'Save & publish trip')}</button></div>
  </form>`);
}
function captureDays(form) {
  UI.tf.itinerary = UI.tf.itinerary.map((x, i) => {
    const pn = (form.elements['it_place_' + i] || {}).value?.trim() || '', ll = parseLatLng((form.elements['it_ll_' + i] || {}).value);
    return { day: i + 1, title: { ar: form.elements['it_title_' + i].value, en: LANG === 'en' ? form.elements['it_title_' + i].value : (x.title.en || '') }, text: { ar: form.elements['it_text_' + i].value, en: LANG === 'en' ? form.elements['it_text_' + i].value : (x.text.en || '') }, place: ll ? { name: pn || form.elements['it_title_' + i].value, lat: ll.lat, lng: ll.lng } : null };
  });
  captureMeet(form);
}
function captureMeet(form) {
  const v = (n) => (form.elements[n] ? String(form.elements[n].value).trim() : null), m = UI.tf.meet;
  if (v('meet_name') !== null) m.point = Object.assign({}, m.point, { name: v('meet_name'), address: v('meet_address') || '', lat: v('meet_lat') === '' ? null : +v('meet_lat'), lng: v('meet_lng') === '' ? null : +v('meet_lng') });
  if (v('airport_code') !== null) { const code = v('airport_code'), ap = AIRPORTS.find((a) => a[0] === code); m.airport = ap ? { code: ap[0], name: LANG === 'en' ? ap[2] : ap[1], terminal: v('airport_terminal') || '', lat: ap[3], lng: ap[4] } : { code: '', name: v('airport_name') || '', terminal: v('airport_terminal') || '', lat: null, lng: null }; m.airportOther = code === 'OTHER'; }
  UI.tf.bands = UI.tf.bands.map((b, i) => ({ from: v('band_from_' + i), to: v('band_to_' + i), price: v('band_price_' + i) }));
  if (v('ticket_notes') !== null) UI.tf.notes = v('ticket_notes');
  UI.tf.deps = UI.tf.deps.map((x, i) => v('dep_start_' + i) === null ? x : { start: v('dep_start_' + i), end: v('dep_end_' + i), price: v('dep_price_' + i), seats: v('dep_seats_' + i), time: v('dep_time_' + i) || '', flightNo: v('dep_fno_' + i) || '', arriveH: +(v('dep_arr_' + i) || 3) });
}
/* travel dates inside the trip form: departure + return date, price, seats, and the meeting / flight time */
const depTimes = (mode, start, row) => {
  if (mode === 'flight') { const fl = `${start}T${row.time}`, h = Math.max(3, +row.arriveH || 3); return { flightAt: fl, meetAt: localStamp(new Date(new Date(fl).getTime() - h * 36e5)), flightNo: String(row.flightNo || '').trim().toUpperCase() }; }
  return { meetAt: row.time ? `${start}T${row.time}` : '', flightAt: '', flightNo: '' };
};
function tripDatesCard(f, t) {
  const mode = f.meet.mode || 'bus', min = iso(addDays(TODAY, 1));
  const existing = t ? upcomingDeps(t.id) : [];
  const timeLbl = mode === 'flight' ? tr('ميعاد إقلاع الطيارة', 'Take‑off time') : mode === 'bus' ? tr('ميعاد التجمع', 'Meeting time') : tr('ميعاد الاستقبال (اختياري)', 'Check‑in time (optional)');
  const row = (x, i) => `<div class="dep-row" data-i="${i}"><div class="dep-row-h"><b>${tr('موعد', 'Date')} ${existing.length + i + 1}</b>${(UI.tf.deps.length > 1 || t) ? `<button type="button" class="icon-btn" data-a="tf-dep-del" data-i="${i}" aria-label="${tr('حذف الموعد', 'Remove date')}">${ic('trash')}</button>` : ''}</div>
    <div class="dep-grid">${inp('dep_start_' + i, tr('تاريخ السفر', 'Departure date'), x.start, { type: 'date', attrs: `min="${min}" data-on="tf-dep-start" data-i="${i}"` })}${inp('dep_end_' + i, tr('تاريخ العودة', 'Return date'), x.end, { type: 'date', attrs: `min="${min}"` })}
    ${inp('dep_price_' + i, tr('السعر للفرد (ج.م)', 'Price per person (EGP)'), x.price, { type: 'number', attrs: 'min="0" step="50"' })}${inp('dep_seats_' + i, tr('عدد المقاعد', 'Seats'), x.seats, { type: 'number', attrs: 'min="1" max="500"' })}
    ${inp('dep_time_' + i, timeLbl, x.time, { type: 'time' })}${mode === 'flight' ? inp('dep_fno_' + i, tr('رقم الرحلة (اختياري)', 'Flight no. (optional)'), x.flightNo, { ph: 'MS 123', attrs: 'dir="ltr" maxlength="12"' }) + sel('dep_arr_' + i, tr('الوصول للمطار قبلها بـ', 'At the airport before take‑off'), [[3, tr('٣ ساعات', '3 hours')], [3.5, tr('٣ ساعات ونص', '3½ hours')], [4, tr('٤ ساعات', '4 hours')], [5, tr('٥ ساعات', '5 hours')]], x.arriveH || 3) : ''}</div></div>`;
  return `<div class="card card-pad" id="tf-dates"><div class="row between wrapx"><h3>${tr('مواعيد السفر والعودة', 'Travel dates')}</h3><button type="button" class="btn btn-soft btn-sm" data-a="tf-dep-add">${ic('plus')}${tr('إضافة موعد', 'Add a date')}</button></div>
    <p class="hint" style="margin:4px 0 12px">${tr('كل موعد ليه تاريخ سفر وعودة وسعر وعدد مقاعد. الرحلة بتظهر للعملاء أول ما تحفظها.', 'Each date has its own departure and return, price and seats. The trip is visible to customers as soon as you save it.')}${mode === 'flight' ? ' ' + tr('ميعاد وصول العميل للمطار بيتحسب تلقائيًا (٣ ساعات على الأقل قبل الطيارة).', 'Airport arrival is worked out for you (at least 3 hours before take‑off).') : ''}</p>
    ${existing.length ? `<div class="dep-existing"><span class="lbl">${tr('المواعيد الحالية', 'Current dates')}</span>${existing.map((d) => `<span class="chip">${fmtDS(d.start)} – ${fmtDS(d.end)} · ${money(d.price)}</span>`).join('')}<a class="btn-link small" href="#/co/trip/${t.id}/departures">${tr('تعديل المواعيد الحالية', 'Edit current dates')}</a></div>` : ''}
    <div class="dep-rows">${UI.tf.deps.map(row).join('')}</div>${UI.tf.deps.length ? '' : `<p class="muted small">${tr('اضغط "إضافة موعد" لو عايز تضيف مواعيد جديدة.', 'Press “Add a date” to add new dates.')}</p>`}<span class="err-msg" id="dates-err" role="alert"></span></div>`;
}
ACTIONS['tf-dep-add'] = () => keepForm(() => { const last = UI.tf.deps[UI.tf.deps.length - 1]; const bp = ($('form[data-f="co-trip"]').elements.basePrice || {}).value || ''; UI.tf.deps.push({ start: '', end: '', price: last && last.price || bp, seats: last && last.seats || '', time: last && last.time || '', flightNo: '', arriveH: last && last.arriveH || 3 }); });
ACTIONS['tf-dep-del'] = (el) => keepForm(() => UI.tf.deps.splice(+el.dataset.i, 1));
CHANGES['tf-dep-start'] = (el) => { const f = el.form, i = el.dataset.i, days = +(f.elements.days || {}).value || 1, end = f.elements['dep_end_' + i]; if (el.value && end) { end.value = iso(addDays(el.value, days - 1)); end.dispatchEvent(new Event('input')); } const pr = f.elements['dep_price_' + i]; if (pr && !pr.value && f.elements.basePrice.value) pr.value = f.elements.basePrice.value; };
function checkDates(rows, mode, existing, isNew) {
  const filled = rows.filter((x) => x.start || x.end || x.time);
  if (isNew && !filled.length) return { err: tr('أضف موعد سفر واحد على الأقل (تاريخ السفر والعودة والسعر والمقاعد).', 'Add at least one date (departure, return, price and seats).') };
  const seen = new Set(existing.map((d) => d.start));
  for (const [k, x] of filled.entries()) {
    const n = tr(`الموعد ${k + 1}`, `Date ${k + 1}`);
    if (!x.start || x.start <= iso(TODAY)) return { err: tr(`${n}: تاريخ السفر لازم يكون من بكرة أو بعد كده.`, `${n}: the departure must be tomorrow or later.`) };
    if (!x.end || x.end < x.start) return { err: tr(`${n}: تاريخ العودة لازم يكون بعد تاريخ السفر.`, `${n}: the return must be after the departure.`) };
    if (!(+x.price > 0)) return { err: tr(`${n}: اكتب السعر للفرد.`, `${n}: enter the price per person.`) };
    if (!(Number.isInteger(+x.seats) && +x.seats >= 1)) return { err: tr(`${n}: اكتب عدد المقاعد.`, `${n}: enter the number of seats.`) };
    if (mode !== 'self' && !x.time) return { err: mode === 'flight' ? tr(`${n}: اكتب ميعاد الطيارة.`, `${n}: enter the take‑off time.`) : tr(`${n}: اكتب ميعاد التجمع.`, `${n}: enter the meeting time.`) };
    if (mode === 'flight' && x.flightNo && !/^[A-Za-z0-9 ]{2,12}$/.test(x.flightNo)) return { err: tr(`${n}: رقم الرحلة حروف وأرقام بس.`, `${n}: flight number is letters and digits only.`) };
    if (seen.has(x.start)) return { err: tr(`${n}: فيه موعد بنفس التاريخ.`, `${n}: there is already a date on this day.`) };
    seen.add(x.start);
  }
  return { rows: filled };
}
/* meeting point / flight */
function tripMeetCard(f) {
  const m = f.meet, mode = m.mode || 'bus', ap = m.airport || {}, code = m.airportOther ? 'OTHER' : (ap.code || (ap.name ? 'OTHER' : 'CAI'));
  const seg = [['bus', 'bus', tr('أتوبيس من نقطة تجمع', 'Coach from a meeting point')], ['flight', 'flag', tr('طيران', 'Flight')], ['self', 'pin', tr('وصول ذاتي للمكان', 'Travellers get there themselves')]];
  const body = mode === 'flight'
    ? `<div class="form-grid">${sel('airport_code', tr('مطار السفر', 'Departure airport'), [...AIRPORTS.map((a) => [a[0], (LANG === 'en' ? a[2] : a[1]) + ' (' + a[0] + ')']), ['OTHER', tr('مطار تاني…', 'Another airport…')]], code, { attrs: 'data-ch="tf-airport"' })}${inp('airport_terminal', tr('رقم الصالة', 'Terminal'), ap.terminal || '', { ph: tr('مثال: 3', 'e.g. 3') })}${code === 'OTHER' ? inp('airport_name', tr('اسم المطار', 'Airport name'), ap.name || '', { full: true }) : ''}</div>
       <div class="callout" style="margin-top:12px">${ic('clock')}<div>${tr('ميعاد الطيارة ورقم الرحلة بتحددهم لكل موعد في صفحة المواعيد. ميعاد وصول العميل للمطار لازم يكون قبل الطيارة بـ<b>٣ ساعات على الأقل</b>، والمنصة بتحسبه تلقائيًا.', 'Flight time and number are set per departure. Travellers must reach the airport <b>at least 3 hours</b> before take‑off; we work that time out for you.')}</div></div>`
    : `<div class="form-grid">${inp('meet_name', mode === 'self' ? tr('مكان الاستقبال (اختياري)', 'Reception point (optional)') : tr('اسم نقطة تجمع الأتوبيس', 'Coach meeting point'), (m.point || {}).name || '', { ph: tr('مثال: ميدان التحرير – أمام المتحف المصري', 'e.g. Tahrir Square – outside the Egyptian Museum') })}${inp('meet_address', tr('العنوان أو علامة مميزة', 'Address or landmark'), (m.point || {}).address || '')}
       ${mapPicker('meet', m.point, { label: mode === 'self' ? tr('مكان الاستقبال على الخريطة', 'Reception point on the map') : tr('نقطة التجمع على الخريطة', 'Meeting point on the map'), required: mode === 'bus' })}</div>
       ${mode === 'bus' ? `<p class="hint" style="margin-top:8px">${ic('clock')} ${tr('ميعاد التجمع بتحدده لكل موعد في صفحة المواعيد.', 'The meeting time is set per departure on the Departures page.')}</p>` : ''}`;
  return `<div class="card card-pad" id="tf-meet"><h3>${tr('التجمع والسفر', 'Meeting & travel')}</h3><p class="hint" style="margin:4px 0 12px">${tr('بيظهر للعميل في صفحة الرحلة وعلى التذكرة وفي التذكير قبل الرحلة بيوم ويومها.', 'Shown on the trip page, on the ticket and in the reminders the day before and on the day.')}</p>
    <div class="seg seg-block" role="radiogroup" aria-label="${tr('طريقة السفر', 'How travellers get there')}" style="margin-bottom:14px">${seg.map(([v, i, l]) => `<button type="button" role="radio" aria-checked="${mode === v}" class="${mode === v ? 'on' : ''}" data-a="tf-mode" data-v="${v}">${ic(i)}${l}</button>`).join('')}</div>${body}</div>`;
}
ACTIONS['tf-mode'] = (el) => keepForm(() => { UI.tf.meet.mode = el.dataset.v; });
CHANGES['tf-airport'] = () => keepForm(() => {});
/* child prices by age */
function tripBandsCard(f) {
  return `<div class="card card-pad" id="tf-bands"><div class="row between wrapx"><h3>${tr('أسعار الأطفال حسب السن', 'Child prices by age')}</h3>${f.bands.length < 5 ? `<button type="button" class="btn btn-soft btn-sm" data-a="tf-band-add">${ic('plus')}${tr('إضافة شريحة', 'Add age band')}</button>` : ''}</div>
    <p class="hint" style="margin:4px 0 12px">${tr('حدد كل شريحة سن والسعر بالجنيه للطفل فيها. أي حد سنه برا الشرائح بيدفع سعر الفرد العادي، وسعر الطفل عمره ما يزيد عن سعر الفرد في الموعد.', 'Set each age band and its price in EGP. Anyone outside the bands pays the normal per‑person price, and a child is never charged more than an adult.')}</p>
    ${f.bands.length ? `<div class="bands">${f.bands.map((b, i) => `<div class="band-row"><span class="lbl">${tr('من سن', 'From age')}</span><input class="input" type="number" min="0" max="17" name="band_from_${i}" value="${esc(b.from ?? '')}" aria-label="${tr('من سن', 'From age')}"><span class="lbl">${tr('لحد سن', 'To age')}</span><input class="input" type="number" min="0" max="17" name="band_to_${i}" value="${esc(b.to ?? '')}" aria-label="${tr('لحد سن', 'To age')}"><span class="lbl">${tr('السعر (ج.م)', 'Price (EGP)')}</span><input class="input" type="number" min="0" step="50" name="band_price_${i}" value="${esc(b.price ?? '')}" aria-label="${tr('سعر الطفل', 'Child price')}"><button type="button" class="icon-btn" data-a="tf-band-del" data-i="${i}" aria-label="${tr('حذف الشريحة', 'Remove band')}">${ic('trash')}</button></div>`).join('')}</div><span class="err-msg" id="bands-err" role="alert"></span>`
      : `<p class="muted small">${tr('مفيش أسعار أطفال. كل المسافرين بيدفعوا نفس السعر.', 'No child prices — everyone pays the same.')} <button type="button" class="btn-link" data-a="tf-band-preset">${tr('استخدم شرائح جاهزة (تحت ٢ مجانًا، ٢–٥، ٦–١١)', 'Use a starter set (under 2 free, 2–5, 6–11)')}</button></p>`}</div>`;
}
ACTIONS['tf-band-add'] = () => keepForm(() => { const last = UI.tf.bands[UI.tf.bands.length - 1]; const from = last && last.to !== '' && last.to != null ? Math.min(17, +last.to + 1) : 0; UI.tf.bands.push({ from, to: Math.min(17, from + 3), price: '' }); });
ACTIONS['tf-band-del'] = (el) => keepForm(() => UI.tf.bands.splice(+el.dataset.i, 1));
ACTIONS['tf-band-preset'] = () => keepForm(() => { const bp = +(($('form[data-f="co-trip"]').elements.basePrice || {}).value) || 0; UI.tf.bands = [{ from: 0, to: 1, price: 0 }, { from: 2, to: 5, price: Math.round(bp * 0.5 / 50) * 50 }, { from: 6, to: 11, price: Math.round(bp * 0.75 / 50) * 50 }]; });
function checkBands(bands) {
  const bs = bands.map((b) => ({ from: b.from === '' || b.from == null ? NaN : +b.from, to: b.to === '' || b.to == null ? NaN : +b.to, price: b.price === '' || b.price == null ? NaN : +b.price }));
  for (const b of bs) { if (![b.from, b.to, b.price].every(Number.isFinite)) return { err: tr('كمّل كل خانات الشرائح (من، لحد، السعر).', 'Fill every band (from, to, price).') }; if (!Number.isInteger(b.from) || !Number.isInteger(b.to) || b.from < 0 || b.to > 17 || b.from > b.to) return { err: tr('السن من ٠ لـ ١٧، و"من" قبل "لحد".', 'Ages run 0–17, and “from” must not be after “to”.') }; if (b.price < 0) return { err: tr('السعر مينفعش يكون بالسالب.', 'Price can’t be negative.') }; }
  const s = bs.slice().sort((a, b) => a.from - b.from); for (let i = 1; i < s.length; i++) if (s[i].from <= s[i - 1].to) return { err: tr('الشرائح متداخلة. كل سن يكون في شريحة واحدة بس.', 'Bands overlap — each age belongs to one band only.') };
  return { bands: s };
}
const keepForm = (fn) => { const f = $('form[data-f="co-trip"]'); const vals = formData(f); captureDays(f); fn(); render(); const nf = $('form[data-f="co-trip"]'); Object.entries(vals).forEach(([k, v]) => { if (nf.elements[k] && !/^(it_|band_|meet_|airport_|ticket_notes|dep_)/.test(k) && typeof v === 'string') nf.elements[k].value = v; }); };
ACTIONS['tf-day-add'] = () => keepForm(() => UI.tf.itinerary.push({ day: UI.tf.itinerary.length + 1, title: { ar: '', en: '' }, text: { ar: '', en: '' } }));
ACTIONS['tf-day-del'] = (el) => keepForm(() => UI.tf.itinerary.splice(+el.dataset.i, 1));
ACTIONS['tf-img-del'] = (el) => keepForm(() => UI.tf.images.splice(+el.dataset.i, 1));
CHANGES['tf-img'] = async (el) => { const files = Array.from(el.files).slice(0, 6); try { const imgs = []; for (const fl of files) imgs.push(await readImage(fl, 1280)); keepForm(() => UI.tf.images.push(...imgs)); toast(tr(`تمت إضافة ${imgs.length} صورة.`, `${imgs.length} photo(s) added.`)); } catch (e) { handleErr(e); } };
FORMS['co-trip'] = (f) => {
  captureDays(f);
  const d = validate(f, { title_ar: ['req', (v) => v.length >= 10 || tr('العنوان قصير جدًا.', 'Title is too short.')], destId: ['req'], catId: ['req'], days: ['req', 'int', (v) => (+v >= 1 && +v <= 21) || tr('من ١ إلى ٢١ يوم.', '1 to 21 days.')], basePrice: ['req', 'pos'], summary: ['req'], desc: ['req', (v) => v.length >= 40 || tr('اكتب وصفًا أوضح (٤٠ حرف على الأقل).', 'Write a fuller description (40+ characters).')], accommodation: ['req'], transport: ['req'], included: ['req'], policy: ['req'] }); if (!d) return;
  if (UI.tf.itinerary.some((x) => !x.title.ar.trim())) return toast(tr('اكتب عنوان لكل يوم في البرنامج.', 'Give every itinerary day a title.'), 'bad');
  const badLL = UI.tf.itinerary.findIndex((x, i) => (f.elements['it_ll_' + i] || {}).value?.trim() && !x.place);
  if (badLL >= 0) { toast(tr(`مش قادرين نقرا موقع اليوم ${badLL + 1}. الصق اللينك الطويل أو الإحداثيات.`, `Couldn’t read the location for day ${badLL + 1}. Paste the long link or coordinates.`), 'bad'); f.elements['it_ll_' + badLL].focus(); return; }
  const m = UI.tf.meet, fieldErr = (name, msg) => { const fe = (f.elements[name] || {}).closest ? f.elements[name].closest('.field') : null; if (fe) { fe.classList.add('err'); $('.err-msg', fe).textContent = msg; fe.scrollIntoView({ block: 'center' }); } else toast(msg, 'bad'); };
  if (m.mode === 'bus') {
    if (!(m.point && m.point.name)) return fieldErr('meet_name', tr('اكتب اسم نقطة التجمع.', 'Name the meeting point.'));
    if (!hasLL(m.point)) return fieldErr('meet_link', tr('حدد نقطة التجمع على الخريطة أو الصق لينك جوجل ماب.', 'Pin the meeting point on the map or paste a Google Maps link.'));
  }
  if (m.mode === 'flight') {
    if (!(m.airport && m.airport.name)) return fieldErr('airport_name', tr('اكتب اسم المطار.', 'Enter the airport name.'));
    if (!(m.airport.terminal || '').trim()) return fieldErr('airport_terminal', tr('اكتب رقم الصالة.', 'Enter the terminal.'));
  }
  const id0 = f.dataset.id, datesOk = checkDates(UI.tf.deps, m.mode || 'bus', id0 ? upcomingDeps(id0) : [], !id0);
  if (datesOk.err) { const e = $('#dates-err'); if (e) { e.textContent = datesOk.err; e.closest('.card').scrollIntoView({ block: 'center' }); } return; }
  const bandsOk = checkBands(UI.tf.bands); if (bandsOk.err) { const e = $('#bands-err'); if (e) { e.textContent = bandsOk.err; e.closest('.card').scrollIntoView({ block: 'center' }); } return; }
  const meetOut = m.mode === 'flight' ? { mode: 'flight', airport: { code: m.airport.code || '', name: m.airport.name, terminal: m.airport.terminal, lat: m.airport.lat ?? null, lng: m.airport.lng ?? null } }
    : { mode: m.mode, point: hasLL(m.point) || (m.point && m.point.name) ? { name: m.point.name || '', address: m.point.address || '', lat: hasLL(m.point) ? +m.point.lat : null, lng: hasLL(m.point) ? +m.point.lng : null } : null };
  const P2 = (v, old) => (LANG === 'en' ? { ar: (old && old.ar) || v, en: v } : { ar: v, en: (old && old.en) || '' });
  const split = (s) => s.split('\n').map((x) => x.trim()).filter(Boolean).map((x) => ({ ar: x, en: LANG === 'en' ? x : '' }));
  const id = f.dataset.id; const destArt = destById(d.destId).art;
  const saved = tx((x) => {
    let t = id && byId(x.trips, id);
    if (t) assertCompanyOwns(x, t);
    const data = { title: { ar: d.title_ar, en: d.title_en }, destId: d.destId, catId: d.catId, days: +d.days, basePrice: +d.basePrice, summary: P2(d.summary, t && t.summary), desc: P2(d.desc, t && t.desc), accommodation: P2(d.accommodation, t && t.accommodation), transport: P2(d.transport, t && t.transport), included: split(d.included), excluded: split(d.excluded || ''), policy: P2(d.policy, t && t.policy), itinerary: UI.tf.itinerary, meet: meetOut, childBands: bandsOk.bands, ticketNotes: P2(UI.tf.notes || '', t && t.ticketNotes), images: UI.tf.images.length ? UI.tf.images : ['art:' + destArt + ':0', 'art:' + destArt + ':1', 'art:' + destArt + ':2'] };
    const addDeps = (tt) => datesOk.rows.forEach((r) => x.departures.push({ id: uid('d'), tripId: tt.id, start: r.start, end: r.end, price: +r.price, seats: +r.seats, status: 'open', ...depTimes(meetOut.mode, r.start, r) }));
    if (t) { const was = t.status; Object.assign(t, data); if (was === 'rejected') t.status = 'pending'; else if (was === 'pending') t.status = 'active'; addDeps(t); return t; } // an admin-rejected trip goes back for review; an old pending one goes live
    t = { id: uid('t'), companyId: me().companyId, status: 'active', createdAt: new Date().toISOString(), popular: 0, seats: +(datesOk.rows[0] || {}).seats || 30, ...data };
    x.trips.push(t); addDeps(t);
    notify(x, 'admin', { ar: 'رحلة جديدة اتنشرت', en: 'New trip published' }, { ar: `${L(myCompany().name)} نشرت "${t.title.ar}".`, en: `${L(myCompany().name)} published “${t.title.en || t.title.ar}”.` }, '#/admin/trips');
    logAct(x, `${myCompany().name.ar} نشرت رحلة جديدة`, `${myCompany().name.en} published a new trip`);
    return t;
  });
  UI.tf = null;
  const nd = datesOk.rows.length;
  toast(id ? (nd ? tr(`تم حفظ التعديلات وإضافة ${nd} موعد.`, `Changes saved and ${nd} date(s) added.`) : tr('تم حفظ التعديلات.', 'Changes saved.')) : tr('تم نشر الرحلة وظهرت للعملاء.', 'Trip published — customers can see it now.'));
  go(saved.status === 'active' && !id ? '#/co/trips' : `#/co/trip/${saved.id}/departures`);
};

/* departures */
function viewCoDepartures(id) {
  const g = coGate(); if (g) return g;
  const t = tripById(id);
  if (!t || t.companyId !== me().companyId) return dashLayout('co', tr('غير مسموح', 'Not allowed'), `<div class="card">${empty('lock', tr('الرحلة دي مش تبع شركتك', 'This trip doesn’t belong to your company'), '')}</div>`);
  const rows = db.departures.filter((d) => d.tripId === id).map((d) => ({ ...d, si: seatInfo(d) }));
  return dashLayout('co', tr('مواعيد الرحلة', 'Trip departures'), `
    <div class="card card-pad row wrapx between" style="margin-bottom:16px"><div class="row"><img src="${imgSrc(t.images[0])}" alt="" style="width:84px;height:58px;object-fit:cover;border-radius:10px"><div><h3>${esc(L(t.title))}</h3><div class="small muted row" style="gap:10px">${badge(TSTAT, t.status)} ${nightsLabel(t.days)}</div></div></div><div class="row"><a class="btn btn-ghost btn-sm" href="#/co/trip/${t.id}/edit">${ic('edit')}${tr('تعديل الرحلة', 'Edit trip')}</a><button class="btn btn-primary btn-sm" data-a="dep-open" data-trip="${t.id}">${ic('plus')}${tr('موعد جديد', 'New departure')}</button></div></div>
    ${t.status === 'pending' ? `<div class="callout warn" style="margin-bottom:16px">${ic('clock')}<div>${tr('الرحلة دي اترفضت قبل كده من الإدارة واتعدلت، فهي بتتراجع تاني قبل ما تظهر للعملاء.', 'This trip was rejected by Travel U and has been edited, so it’s being reviewed again before it goes live.')}</div></div>` : ''}
    ${dataTable({ id: 'codeps-' + id, rows, defaultSort: 'start', defaultDir: 'asc', search: false, emptyIcon: 'cal', emptyTitle: tr('مفيش مواعيد لسه', 'No departures yet'), emptyText: tr('أضف أول موعد بسعره وعدد مقاعده علشان العملاء يقدروا يحجزوا.', 'Add the first date with its price and seats so customers can book.'),
      filters: [{ key: 'when', label: tr('كل المواعيد', 'All dates'), options: [['up', tr('القادمة', 'Upcoming')], ['past', tr('السابقة', 'Past')]], test: (r, v) => (v === 'up' ? new Date(r.start) > TODAY : new Date(r.start) <= TODAY) }],
      cols: [{ key: 'start', label: tr('السفر', 'Departs'), render: (r) => `<b style="color:var(--navy)">${fmtD(r.start, { weekday: 'short', day: 'numeric', month: 'short', year: 'numeric' })}</b>` }, { key: 'end', label: tr('العودة', 'Returns'), render: (r) => fmtD(r.end) }, { key: 'price', label: tr('السعر للفرد', 'Per person'), render: (r) => `<span class="num">${money(r.price)}</span>` }, { key: 'meetAt', label: (t.meet && t.meet.mode) === 'flight' ? tr('الطيارة / الوصول للمطار', 'Flight / at airport') : tr('التجمع', 'Meeting'), render: (r) => r.flightAt ? `<span class="num">${fmtTime(new Date(r.flightAt))}</span>${r.flightNo ? ` <small class="faint" dir="ltr">${esc(r.flightNo)}</small>` : ''}<div class="xs muted">${tr('في المطار', 'at airport')} ${fmtTime(new Date(r.meetAt))}</div>` : r.meetAt ? `<span class="num">${fmtTime(new Date(r.meetAt))}</span>` : `<span class="xs" style="color:var(--warn)">${tr('لسه متحددش', 'Not set')}</span>` }, { key: 'seats', label: tr('الإجمالي', 'Total seats'), render: (r) => `<span class="num">${r.seats}</span>` }, { key: 'booked', label: tr('محجوز', 'Booked'), sortVal: (r) => r.si.booked, render: (r) => `<span class="num">${r.si.booked}</span>${r.si.held ? `<div class="xs" style="color:var(--warn)">+${r.si.held} ${tr('معلق', 'on hold')}</div>` : ''}` }, { key: 'remaining', label: tr('متبقي', 'Left'), sortVal: (r) => r.si.remaining, render: (r) => `<b class="num" style="color:${r.si.remaining <= 3 ? 'var(--bad)' : 'var(--teal-700)'}">${r.si.remaining}</b>` }, { key: 'status', label: tr('حالة الحجز', 'Booking status'), render: (r) => badge(DSTAT, r.status === 'open' && r.si.remaining === 0 ? 'full' : r.status) },
        { key: '', label: '', sort: false, render: (r) => r.status === 'open' ? `<div class="row" style="gap:6px;justify-content:flex-end"><button class="icon-btn" data-a="dep-open" data-trip="${t.id}" data-id="${r.id}" aria-label="${tr('تعديل', 'Edit')}">${ic('edit')}</button><button class="icon-btn" style="color:var(--bad)" data-a="dep-cancel" data-id="${r.id}" aria-label="${tr('إلغاء الموعد', 'Cancel departure')}">${ic(r.si.booked ? 'ban' : 'trash')}</button></div>` : '' }] })}`,
    `<a class="btn btn-ghost btn-sm" href="#/co/trips">${tr('كل الرحلات', 'All trips')}</a>`);
}
ACTIONS['dep-open'] = (el) => {
  const t = tripById(el.dataset.trip), d = el.dataset.id ? depById(el.dataset.id) : null, si = d ? seatInfo(d) : null;
  modal({ title: d ? tr('تعديل الموعد', 'Edit departure') : tr('موعد جديد', 'New departure'), body: `<form data-f="dep" id="dep-form" data-trip="${t.id}" data-id="${d ? d.id : ''}" novalidate class="form-grid">
    ${inp('start', tr('تاريخ السفر', 'Departure date'), d ? d.start : '', { type: 'date', attrs: `min="${iso(addDays(TODAY, 1))}" data-on="dep-start" data-days="${t.days}"` })}${inp('end', tr('تاريخ العودة', 'Return date'), d ? d.end : '', { type: 'date', hint: tr(`بيتحسب تلقائيًا (${t.days} أيام)`, `Auto‑filled (${t.days} days)`) })}
    ${inp('price', tr('السعر للفرد (ج.م)', 'Price per person (EGP)'), d ? d.price : t.basePrice, { type: 'number', attrs: 'min="0" step="50"' })}${inp('seats', tr('إجمالي المقاعد', 'Total seats'), d ? d.seats : (t.seats || 30), { type: 'number', attrs: 'min="1" max="500"', hint: si ? tr(`محجوز حاليًا ${si.booked + si.held}`, `${si.booked + si.held} currently booked`) : '' })}
    ${depMeetFields(t, d)}
    ${d && si.booked ? `<div class="full callout warn">${ic('info')}<div>${tr(`على الموعد ده ${si.booked} مقعد محجوز. لو غيّرت التاريخ هنبعت إشعار لكل العملاء.`, `${si.booked} seats are booked. If you change the date, every customer will be notified.`)}</div></div>` : ''}</form>`,
    foot: `<button class="btn btn-ghost" data-a="close-modal">${tr('إلغاء', 'Cancel')}</button><button class="btn btn-primary" data-a="dep-save">${tr('حفظ الموعد', 'Save departure')}</button>` });
};
/* time parts of a departure: coach meeting time, or flight time + airport arrival (>= 3 h before) */
const hhmm = (s) => (s ? String(s).slice(11, 16) : '');
const localStamp = (dt) => `${iso(dt)}T${String(dt.getHours()).padStart(2, '0')}:${String(dt.getMinutes()).padStart(2, '0')}`;
function depMeetFields(t, d) {
  const mode = (t.meet && t.meet.mode) || 'bus';
  if (mode === 'flight') {
    const h = d && d.flightAt && d.meetAt ? Math.round((new Date(d.flightAt) - new Date(d.meetAt)) / 36e5 * 2) / 2 : 3;
    return `<div class="full callout">${ic('flag')}<div>${tr(`السفر بالطيران من ${esc((t.meet.airport || {}).name || '')}${t.meet.airport && t.meet.airport.terminal ? ' – صالة ' + esc(t.meet.airport.terminal) : ''}.`, `Flying from ${esc((t.meet.airport || {}).name || '')}${t.meet.airport && t.meet.airport.terminal ? ', terminal ' + esc(t.meet.airport.terminal) : ''}.`)}</div></div>
      ${inp('flight_time', tr('ميعاد إقلاع الطيارة (يوم السفر)', 'Take‑off time (on the departure date)'), hhmm(d && d.flightAt), { type: 'time', attrs: 'data-on="dep-arrive"' })}${inp('flight_no', tr('رقم الرحلة (اختياري)', 'Flight number (optional)'), (d && d.flightNo) || '', { ph: 'MS 123', attrs: 'dir="ltr" maxlength="12"' })}
      ${sel('arrive_h', tr('العميل يوصل المطار قبل الطيارة بـ', 'Travellers reach the airport before take‑off'), [[3, tr('٣ ساعات (الحد الأدنى)', '3 hours (minimum)')], [3.5, tr('٣ ساعات ونص', '3½ hours')], [4, tr('٤ ساعات', '4 hours')], [5, tr('٥ ساعات', '5 hours')]], Math.max(3, h), { attrs: 'data-ch="dep-arrive"' })}
      <p class="full hint" id="arrive-hint" aria-live="polite">${d && d.meetAt ? tr(`العميل لازم يوصل المطار الساعة ${fmtTime(new Date(d.meetAt))}.`, `Travellers must be at the airport by ${fmtTime(new Date(d.meetAt))}.`) : ''}</p>`;
  }
  return inp('meet_time', mode === 'bus' ? tr('ميعاد تجمع الأتوبيس (يوم السفر)', 'Coach meeting time (on the departure date)') : tr('ميعاد الوصول أو الاستقبال (اختياري)', 'Arrival / check‑in time (optional)'), hhmm(d && d.meetAt), { type: 'time', hint: mode === 'bus' && t.meet && t.meet.point ? tr(`في ${esc(t.meet.point.name || '')}`, `At ${esc(t.meet.point.name || '')}`) : '' });
}
CHANGES['dep-arrive'] = () => { const f = $('#dep-form'); if (!f || !f.elements.flight_time || !f.elements.arrive_h) return; const st = f.elements.start.value, ft = f.elements.flight_time.value, h = +f.elements.arrive_h.value || 3; const el = $('#arrive-hint'); if (!el) return; if (!st || !ft) { el.textContent = ''; return; } const at = new Date(new Date(`${st}T${ft}`).getTime() - h * 36e5); el.textContent = tr(`العميل لازم يوصل المطار ${iso(at) !== st ? 'يوم ' + fmtDS(iso(at)) + ' ' : ''}الساعة ${fmtTime(at)}.`, `Travellers must be at the airport ${iso(at) !== st ? 'on ' + fmtDS(iso(at)) + ' ' : ''}by ${fmtTime(at)}.`); };
CHANGES['dep-start'] = (el) => { if (el.value) $('#f-end').value = iso(addDays(el.value, +el.dataset.days - 1)); CHANGES['dep-arrive'](); };
ACTIONS['dep-save'] = () => $('#dep-form').requestSubmit();
FORMS.dep = (f) => {
  const id = f.dataset.id, old = id ? depById(id) : null, si = old ? seatInfo(old) : { booked: 0, held: 0 };
  const d = validate(f, { start: ['req', 'future'], end: ['req', (v, a) => v >= a.start || tr('العودة لازم تكون بعد السفر.', 'Return must be after departure.')], price: ['req', 'pos'], seats: ['req', 'int', 'pos', (v) => +v >= si.booked + si.held || tr(`مينفعش أقل من المحجوز (${si.booked + si.held}).`, `Can’t be below seats booked (${si.booked + si.held}).`)] }); if (!d) return;
  const t = tripById(f.dataset.trip), mode = (t.meet && t.meet.mode) || 'bus'; let times = {};
  if (mode === 'flight') {
    if (!validate(f, { flight_time: ['req'], flight_no: [(v) => !v || /^[A-Za-z0-9 ]{2,12}$/.test(v) || tr('حروف وأرقام بس (مثال MS 123).', 'Letters and numbers only (e.g. MS 123).')] })) return;
    const fl = `${d.start}T${f.elements.flight_time.value}`, h = Math.max(3, +f.elements.arrive_h.value || 3);
    times = { flightAt: fl, meetAt: localStamp(new Date(new Date(fl).getTime() - h * 36e5)), flightNo: f.elements.flight_no.value.trim().toUpperCase() };
  } else {
    if (mode === 'bus' && !validate(f, { meet_time: ['req'] })) return;
    times = { meetAt: f.elements.meet_time.value ? `${d.start}T${f.elements.meet_time.value}` : '', flightAt: '', flightNo: '' };
  }
  tx((x) => {
    const tt = byId(x.trips, t.id); assertCompanyOwns(x, tt);
    if (x.departures.some((y) => y.tripId === t.id && y.start === d.start && y.id !== id && y.status !== 'cancelled')) throw new AppError('DUP_DATE', tr('فيه موعد بنفس التاريخ بالفعل.', 'A departure on this date already exists.'));
    if (old) {
      const dep = byId(x.departures, id); const moved = dep.start !== d.start;
      Object.assign(dep, { start: d.start, end: d.end, price: +d.price, seats: +d.seats }, times);
      if (moved) x.bookings.filter((b) => b.departureId === id && b.status === 'confirmed').forEach((b) => notify(x, b.customerId, { ar: 'تغيير موعد الرحلة', en: 'Trip date changed' }, { ar: `موعد ${tt.title.ar} اتغير إلى ${d.start}. لو الموعد الجديد مش مناسب تقدر تطلب إلغاء.`, en: `${tt.title.en || tt.title.ar} moved to ${d.start}. You can request cancellation if it doesn’t suit you.` }, '#/me/booking/' + b.ref));
    } else x.departures.push({ id: uid('d'), tripId: t.id, start: d.start, end: d.end, price: +d.price, seats: +d.seats, status: 'open', ...times });
  });
  closeModal(); toast(old ? tr('تم تحديث الموعد.', 'Departure updated.') : tr('تمت إضافة الموعد.', 'Departure added.')); render();
};
ACTIONS['dep-cancel'] = async (el) => {
  const dep = depById(el.dataset.id), si = seatInfo(dep), t = tripById(dep.tripId);
  if (!si.booked && !si.held) { if (!(await confirmDialog({ title: tr('حذف الموعد؟', 'Delete departure?'), text: tr(`موعد ${fmtD(dep.start)} مفيش عليه حجوزات وهيتحذف.`, `${fmtD(dep.start)} has no bookings and will be deleted.`), ok: tr('حذف', 'Delete'), danger: true }))) return; tx((x) => { assertCompanyOwns(x, byId(x.trips, t.id)); x.departures = x.departures.filter((y) => y.id !== dep.id); }); toast(tr('تم حذف الموعد.', 'Departure deleted.')); return render(); }
  if (!(await confirmDialog({ title: tr('إلغاء موعد عليه حجوزات', 'Cancel a booked departure'), text: tr(`فيه ${si.booked} مقعد محجوز. الإلغاء هيرجّع للعملاء فلوسهم كاملة ويبعتلهم إشعار. الإجراء ده مينفعش يترجع.`, `${si.booked} seats are booked. Cancelling refunds every customer in full and notifies them. This can’t be undone.`), ok: tr('إلغاء الموعد ورد المبالغ', 'Cancel & refund everyone'), danger: true }))) return;
  await cancelDeparture(dep.id);
  toast(tr('تم إلغاء الموعد ورد المبالغ للعملاء.', 'Departure cancelled and customers refunded.')); render();
};

function cancelDeparture(depId) {
  const dep = depById(depId), t = tripById(dep.tripId);
  tx((x) => {
    assertCompanyOwns(x, byId(x.trips, t.id));
    const d = byId(x.departures, dep.id); d.status = 'cancelled';
    x.bookings.filter((b) => b.departureId === dep.id).forEach((b) => {
      if (b.status === 'pending_payment') { b.status = 'cancelled'; b.paymentStatus = 'failed'; return; }
      if (!['confirmed', 'refund_pending'].includes(b.status)) return;
      x.refunds.filter((r) => r.bookingId === b.id && r.status === 'pending').forEach((r) => { r.status = 'approved'; r.amount = retained(b); r.processedAt = new Date().toISOString(); });
      const amt = retained(b); x.refunds.push({ id: uid('rf'), bookingId: b.id, amount: amt, pct: 100, status: 'approved', reason: 'departure_cancelled_by_company', createdAt: new Date().toISOString(), processedAt: new Date().toISOString() });
      b.refunded = b.total; b.status = 'refunded'; b.paymentStatus = 'refunded'; b.commission = 0;
      x.payments.push({ id: uid('p'), bookingId: b.id, method: (x.payments.find((p) => p.bookingId === b.id && p.status === 'paid') || {}).method || 'card', amount: -amt, status: 'refund', idemKey: 'cxl_' + b.id, txn: 'RF' + Math.floor(1e6 + Math.random() * 9e6), createdAt: new Date().toISOString() });
      notify(x, b.customerId, { ar: 'تم إلغاء الرحلة', en: 'Trip cancelled' }, { ar: `الشركة ألغت موعد ${t.title.ar} يوم ${dep.start}. هيرجعلك ${fmtN(amt)} ج.م بالكامل.`, en: `The operator cancelled ${t.title.en} on ${dep.start}. EGP ${fmtN(amt)} will be refunded in full.` }, '#/me/booking/' + b.ref);
    });
    notify(x, 'admin', { ar: 'إلغاء موعد', en: 'Departure cancelled' }, { ar: `${myCompany().name.ar} ألغت موعد ${dep.start} لرحلة ${t.title.ar}.`, en: `${myCompany().name.en} cancelled ${dep.start} of ${t.title.en}.` }, '#/admin/bookings');
  });
}

/* company bookings */
function viewCoBookings() {
  const g = coGate(); if (g) return g;
  const rows = coBookings().map((b) => ({ ...b, cust: userById(b.customerId).name, trip: L(tripById(b.tripId).title), dep: depById(b.departureId).start }));
  return dashLayout('co', tr('الحجوزات', 'Bookings'), dataTable({ id: 'cobk', rows, defaultSort: 'createdAt', export: true, exportName: 'bookings', searchPh: tr('ابحث برقم الحجز أو اسم العميل', 'Search by ref or customer'), searchText: (r) => r.ref + ' ' + r.cust + ' ' + r.trip, emptyIcon: 'ticket', emptyTitle: tr('لا توجد حجوزات', 'No bookings'), emptyText: tr('الحجوزات الجديدة بتظهر هنا فورًا بعد الدفع.', 'New bookings appear here as soon as they’re paid.'),
    filters: [{ key: 'status', label: tr('حالة الحجز', 'Booking status'), options: Object.entries(BSTAT).map(([k, v]) => [k, L(v.l)]), test: (r, v) => r.status === v }, { key: 'pay', label: tr('حالة الدفع', 'Payment'), options: Object.entries(PSTAT).filter(([k]) => k !== 'refund').map(([k, v]) => [k, L(v.l)]), test: (r, v) => r.paymentStatus === v }, { key: 'trip', label: tr('كل الرحلات', 'All trips'), options: coTrips().map((t) => [t.id, L(t.title).slice(0, 40)]), test: (r, v) => r.tripId === v }],
    csvCols: [{ label: 'Ref', csv: (r) => r.ref }, { label: tr('العميل', 'Customer'), csv: (r) => r.cust }, { label: tr('الرحلة', 'Trip'), csv: (r) => r.trip }, { label: tr('الموعد', 'Departure'), csv: (r) => r.dep }, { label: tr('المسافرون', 'Travellers'), csv: (r) => r.count }, { label: tr('الإجمالي', 'Total'), csv: (r) => r.total }, { label: tr('العمولة', 'Commission'), csv: (r) => r.commission }, { label: tr('حالة الدفع', 'Payment'), csv: (r) => L(PSTAT[r.paymentStatus].l) }, { label: tr('حالة الحجز', 'Status'), csv: (r) => L(BSTAT[r.status].l) }, { label: tr('تاريخ الإنشاء', 'Created'), csv: (r) => r.createdAt.slice(0, 10) }],
    cols: [{ key: 'ref', label: tr('رقم الحجز', 'Ref'), render: (r) => `<button class="btn-link ref" data-a="co-bk" data-id="${r.id}">${r.ref}</button>` }, { key: 'cust', label: tr('العميل', 'Customer') }, { key: 'trip', label: tr('الرحلة', 'Trip'), render: (r) => `<span class="small">${esc(r.trip).slice(0, 36)}…</span>` }, { key: 'dep', label: tr('الموعد', 'Departure'), render: (r) => fmtD(r.dep) }, { key: 'count', label: tr('مسافرون', 'Pax'), render: (r) => `<span class="num">${r.count}</span>` }, { key: 'total', label: tr('الإجمالي', 'Total'), render: (r) => `<span class="num">${money(r.total)}</span>` }, { key: 'paymentStatus', label: tr('الدفع', 'Payment'), render: (r) => badge(PSTAT, r.paymentStatus) }, { key: 'status', label: tr('الحالة', 'Status'), render: (r) => badge(BSTAT, r.status) }, { key: 'createdAt', label: tr('تاريخ الحجز', 'Booked on'), render: (r) => `<span class="small">${fmtD(r.createdAt)}</span>` }] }));
}
ACTIONS['co-bk'] = (el) => bookingModal(byId(db.bookings, el.dataset.id), role());
function bookingModal(b, as) {
  if (as === 'company' && b.companyId !== me().companyId) return toast(tr('غير مسموح.', 'Not allowed.'), 'bad');
  const t = tripById(b.tripId), d = depById(b.departureId), u = userById(b.customerId), pays = db.payments.filter((p) => p.bookingId === b.id), rf = db.refunds.filter((r) => r.bookingId === b.id);
  modal({ wide: true, title: `${tr('حجز', 'Booking')} <span class="ref" dir="ltr">${b.ref}</span>`, body: `<div class="row wrapx" style="gap:8px;margin-bottom:14px">${badge(BSTAT, b.status)}${badge(PSTAT, b.paymentStatus)}</div>
    <div class="grid g2"><dl class="dl"><dt>${tr('الرحلة', 'Trip')}</dt><dd>${esc(L(t.title))}</dd><dt>${tr('الموعد', 'Departure')}</dt><dd>${fmtD(d.start)} → ${fmtD(d.end)}</dd>${as === 'admin' ? `<dt>${tr('الشركة', 'Company')}</dt><dd>${esc(L(compById(b.companyId).name))}</dd>` : ''}<dt>${tr('العميل', 'Customer')}</dt><dd>${esc(u.name)}<div class="xs muted" dir="ltr" style="text-align:start">${esc(u.phone)} · ${esc(u.email)}</div></dd><dt>${tr('تاريخ الحجز', 'Booked')}</dt><dd>${fmtDT(b.createdAt)}</dd></dl>
    <dl class="dl"><dt>${tr('سعر الفرد', 'Unit price')}</dt><dd class="num">${money(b.unitPrice)}</dd><dt>${tr('الإجمالي', 'Total')}</dt><dd class="num">${money(b.total)}${b.discount ? ` <span class="xs muted">(${tr('خصم', 'disc.')} ${money(b.discount)})</span>` : ''}</dd>${b.refunded ? `<dt>${tr('مسترد', 'Refunded')}</dt><dd class="num">${money(b.refunded)}</dd>` : ''}<dt>${tr('عمولة المنصة', 'Platform commission')}</dt><dd class="num">${money(b.commission)} (${b.commissionRate}٪)</dd><dt>${tr('صافي الشركة', 'Company net')}</dt><dd class="num"><b>${money(retained(b) - b.commission)}</b></dd></dl></div>
    <h4 style="margin:18px 0 8px">${tr('المسافرون', 'Travellers')}</h4><div class="tbl-wrap card"><table class="tbl"><tbody>${b.travelers.map((x, i) => `<tr><td class="faint">${i + 1}</td><td>${esc(x.name)}</td><td class="num">${esc(x.age)}</td><td dir="ltr">${esc(x.phone || '')}</td></tr>`).join('')}</tbody></table></div>
    ${pays.length ? `<h4 style="margin:18px 0 8px">${tr('حركات الدفع', 'Payment activity')}</h4>${pays.map((p) => `<div class="row between small" style="padding:5px 0;border-bottom:1px solid var(--line-2)"><span>${fmtDT(p.createdAt)} · ${esc(L(GATEWAYS[p.method].name))} · <span dir="ltr">${p.txn || '—'}</span></span><span class="row">${badge(PSTAT, p.status)}<b class="num">${money(p.amount)}</b></span></div>`).join('')}` : ''}
    ${rf.length ? `<h4 style="margin:18px 0 8px">${tr('الاسترداد', 'Refunds')}</h4>${rf.map((r) => `<div class="row between small" style="padding:5px 0"><span>${fmtD(r.createdAt)} · ${esc(r.reason || '')}</span><span class="row"><span class="badge ${r.status === 'pending' ? 'b-warn' : r.status === 'approved' ? 'b-ok' : 'b-bad'}">${r.status === 'pending' ? tr('قيد المراجعة', 'Pending') : r.status === 'approved' ? tr('تمت الموافقة', 'Approved') : tr('مرفوض', 'Declined')}</span><b class="num">${money(r.amount)}</b></span></div>`).join('')}` : ''}`,
    foot: `${as === 'admin' && rf.some((r) => r.status === 'pending') ? `<button class="btn btn-danger-soft" data-a="rf-dec" data-id="${rf.find((r) => r.status === 'pending').id}">${tr('رفض الاسترداد', 'Decline refund')}</button><button class="btn btn-ok-soft" data-a="rf-ok" data-id="${rf.find((r) => r.status === 'pending').id}">${tr('الموافقة على الاسترداد', 'Approve refund')}</button>` : ''}<button class="btn btn-ghost" data-a="close-modal">${tr('إغلاق', 'Close')}</button>` });
}

/* company finance */
function viewCoFinance() {
  const g = coGate(); if (g) return g;
  const c = myCompany(), f = companyFinance(c.id), sts = db.settlements.filter((s) => s.companyId === c.id);
  const rows = coBookings().filter((b) => ['paid', 'partially_refunded', 'refunded'].includes(b.paymentStatus) && retained(b) > 0).map((b) => ({ ...b, net: retained(b) - b.commission, dep: depById(b.departureId).start }));
  return dashLayout('co', tr('المستحقات', 'Earnings'), `<div class="kpis">${kpi(tr('مستحق للتحويل', 'Payable to you'), money(f.payable), tr('من رحلات انتهت ولم تُسوَّ بعد', 'From finished trips not yet settled'), 'wallet', true)}${kpi(tr('محجوز لحين السفر', 'Held until travel'), money(f.escrow), tr('صافي حجوزات رحلات لم تتم بعد', 'Net of trips that haven’t happened yet'), 'lock')}${kpi(tr('تم تحويله', 'Paid out'), money(f.settled), tr(`${sts.length} تسوية`, `${sts.length} settlements`), 'check')}${kpi(tr('عمولة المنصة', 'Platform commission'), money(f.commission), tr(`نسبة ${effectiveRate(c)}٪ ${c.commission != null ? '(نسبة خاصة)' : ''}`, `${effectiveRate(c)}% rate ${c.commission != null ? '(custom)' : ''}`), 'money')}</div>
  <div class="grid g2" style="margin-top:20px;align-items:start"><div class="card"><div class="card-h"><h3>${tr('التسويات', 'Settlements')}</h3></div>${sts.length ? `<div class="tbl-wrap"><table class="tbl"><thead><tr><th>${tr('التاريخ', 'Date')}</th><th>${tr('البيان', 'Note')}</th><th>${tr('الطريقة', 'Method')}</th><th>${tr('المبلغ', 'Amount')}</th></tr></thead><tbody>${sts.map((s) => `<tr><td>${fmtD(s.createdAt)}</td><td>${esc(s.note)}</td><td>${esc(s.method)}</td><td class="num"><b>${money(s.amount)}</b></td></tr>`).join('')}</tbody></table></div>` : `<p class="card-pad muted">${tr('لا توجد تسويات بعد.', 'No settlements yet.')}</p>`}</div>
  <div class="card card-pad"><h3>${tr('إزاي بتتحسب المستحقات؟', 'How earnings work')}</h3><ul class="ticklist tick-ok small" style="margin-top:10px"><li>${ic('check')}${tr('العميل بيدفع للمنصة، والمبلغ بيفضل محجوز لحد انتهاء الرحلة.', 'Customers pay the platform; the money is held until the trip ends.')}</li><li>${ic('check')}${tr(`المنصة بتخصم عمولة ${effectiveRate(c)}٪ من قيمة الحجز بعد أي استرداد.`, `Travel U deducts ${effectiveRate(c)}% from the booking value after any refund.`)}</li><li>${ic('check')}${tr('الصافي بيتحوّل لحساب الشركة في تسوية دورية.', 'The net amount is paid to you in periodic settlements.')}</li></ul></div></div>
  <div style="margin-top:20px">${dataTable({ id: 'cofin', title: tr('العمولة لكل حجز', 'Commission per booking'), rows, defaultSort: 'createdAt', export: true, exportName: 'earnings', searchText: (r) => r.ref, cols: [{ key: 'ref', label: tr('الحجز', 'Ref'), render: (r) => `<span class="ref">${r.ref}</span>` }, { key: 'dep', label: tr('الموعد', 'Departure'), render: (r) => fmtD(r.dep) }, { key: 'total', label: tr('القيمة', 'Value'), sortVal: retained, render: (r) => `<span class="num">${money(retained(r))}</span>`, csv: retained }, { key: 'commission', label: tr('العمولة', 'Commission'), render: (r) => `<span class="num">${money(r.commission)}</span> <span class="xs faint">${r.commissionRate}٪</span>` }, { key: 'net', label: tr('الصافي', 'Net'), render: (r) => `<b class="num">${money(r.net)}</b>` }, { key: 'status', label: tr('الحالة', 'Status'), render: (r) => badge(BSTAT, r.status) }] })}</div>`);
}

/* company reviews */
function viewCoReviews() {
  const g = coGate(); if (g) return g;
  const revs = companyReviews(me().companyId); const f = UI.revF || 'all';
  const list = f === 'unanswered' ? revs.filter((r) => !r.reply) : f === 'low' ? revs.filter((r) => r.ratings.overall <= 3) : revs;
  const avgs = ['overall', 'organization', 'service', 'punctuality', 'company'].map((k) => avg(revs.map((r) => r.ratings[k])));
  return dashLayout('co', tr('التقييمات', 'Reviews'), `<div class="kpis">${kpi(tr('متوسط التقييم', 'Average rating'), revs.length ? r1(avgs[0]) + ' ★' : '—', tr(`${revs.length} تقييم`, `${revs.length} reviews`), 'star', true)}${kpi(tr('التنظيم', 'Organization'), r1(avgs[1]), '', 'layers')}${kpi(tr('الخدمة', 'Service'), r1(avgs[2]), '', 'sparkle')}${kpi(tr('الالتزام بالمواعيد', 'Punctuality'), r1(avgs[3]), '', 'clock')}</div>
  <div class="card" style="margin-top:20px"><div class="card-h"><div class="seg">${[['all', tr('الكل', 'All')], ['unanswered', tr('بدون رد', 'Unanswered')], ['low', tr('٣ نجوم أو أقل', '3★ or less')]].map(([k, l]) => `<button class="${k === f ? 'on' : ''}" data-a="rev-f" data-k="${k}">${l}</button>`).join('')}</div></div><div class="card-pad">${list.length ? list.map((r) => { const u = userById(r.customerId); return `<div class="rev"><div class="row between wrapx"><div><b style="color:var(--navy)">${esc(u.name)}</b> <span class="xs faint">· ${esc(L(tripById(r.tripId).title)).slice(0, 40)} · ${fmtD(r.createdAt)}</span></div>${starsHTML(r.ratings.overall)}</div><p style="margin-top:6px">${esc(r.text)}</p>${r.reply ? `<div class="reply"><b class="small">${tr('ردك', 'Your reply')}</b><p class="small">${esc(r.reply.text)}</p></div>` : `<form data-f="rev-reply" data-id="${r.id}" class="row" style="margin-top:10px;align-items:flex-start" novalidate><div class="field grow"><textarea class="textarea" name="reply" rows="2" style="min-height:44px" placeholder="${tr('اكتب ردًا مهذبًا يظهر للعملاء…', 'Write a public reply…')}" aria-label="${tr('الرد', 'Reply')}"></textarea><span class="err-msg"></span></div><button class="btn btn-soft" type="submit">${ic('reply')}${tr('رد', 'Reply')}</button></form>`}</div>`; }).join('') : `<p class="muted">${tr('لا توجد تقييمات هنا.', 'No reviews here.')}</p>`}</div></div>`);
}
ACTIONS['rev-f'] = (el) => { UI.revF = el.dataset.k; render(); };
FORMS['rev-reply'] = (f) => { const d = validate(f, { reply: ['req', (v) => v.length >= 5 || tr('الرد قصير جدًا.', 'Reply is too short.')] }); if (!d) return; tx((x) => { const r = byId(x.reviews, f.dataset.id); assertCompanyOwns(x, r); r.reply = { text: d.reply, at: new Date().toISOString() }; notify(x, r.customerId, { ar: 'رد على تقييمك', en: 'Reply to your review' }, { ar: 'الشركة ردت على تقييمك.', en: 'The company replied to your review.' }, '#/me/reviews'); }); toast(tr('تم نشر الرد.', 'Reply published.')); render(); };

/* company profile */
function viewCoProfile() {
  const c = myCompany();
  return dashLayout('co', tr('ملف الشركة', 'Company profile'), `<form data-f="co-profile" novalidate class="stack">
    <div class="card" style="overflow:hidden"><div style="height:160px;position:relative;background:var(--navy)"><img src="${imgSrc(UI.coCover || c.cover)}" alt="" style="width:100%;height:100%;object-fit:cover"><label class="btn btn-sand btn-sm" style="position:absolute;bottom:12px;inset-inline-end:12px">${ic('upload')}${tr('تغيير الغلاف', 'Change cover')}<input type="file" accept="image/*" class="sr" data-ch="co-cover"></label></div>
      <div class="card-pad row wrapx" style="gap:16px">${coLogo({ ...c, logo: UI.coLogo || c.logo }, 'lg')}<div class="grow"><h3>${esc(L(c.name))}</h3><div class="small muted">${badge(CSTAT, c.status)}</div></div><label class="btn btn-ghost btn-sm">${ic('upload')}${tr('رفع الشعار', 'Upload logo')}<input type="file" accept="image/*" class="sr" data-ch="co-logo"></label></div></div>
    <div class="card card-pad"><h3 style="margin-bottom:14px">${tr('المعلومات', 'Information')}</h3><div class="form-grid">
      ${inp('name_ar', tr('اسم الشركة (عربي)', 'Name (Arabic)'), c.name.ar)}${inp('name_en', tr('اسم الشركة (إنجليزي)', 'Name (English)'), c.name.en, { attrs: 'dir="ltr"' })}
      ${inp('phone', tr('الموبايل', 'Mobile'), c.phone, { type: 'tel', attrs: 'dir="ltr"' })}${inp('email', tr('البريد', 'Email'), c.email, { type: 'email', attrs: 'dir="ltr"' })}
      ${inp('website', tr('الموقع الإلكتروني', 'Website'), c.website, { attrs: 'dir="ltr"' })}${inp('city', tr('العنوان', 'Address'), L(c.city))}
      ${inp('license', tr('رقم الترخيص', 'Licence'), c.license)}${inp('founded', tr('سنة التأسيس', 'Founded'), c.founded, { type: 'number' })}
      ${txa('desc', tr('نبذة عن الشركة', 'About the company'), L(c.desc), { full: true, rows: 4 })}
    </div></div><div class="row" style="justify-content:flex-end"><button class="btn btn-primary btn-lg" type="submit">${tr('حفظ الملف', 'Save profile')}</button></div></form>
    <div style="margin-top:20px;max-width:520px">${passwordCard()}</div>`, c.status === 'approved' ? `<a class="btn btn-ghost btn-sm" href="#/company/${c.id}">${ic('eye')}${tr('الصفحة العامة', 'Public page')}</a>` : '');
}
CHANGES['co-logo'] = async (el) => { try { UI.coLogo = await readImage(el.files[0], 300); render(); toast(tr('اضغط "حفظ الملف" لتثبيت الشعار.', 'Press “Save profile” to keep the logo.'), 'info'); } catch (e) { handleErr(e); } };
CHANGES['co-cover'] = async (el) => { try { UI.coCover = await readImage(el.files[0], 1600); render(); toast(tr('اضغط "حفظ الملف" لتثبيت الغلاف.', 'Press “Save profile” to keep the cover.'), 'info'); } catch (e) { handleErr(e); } };
FORMS['co-profile'] = (f) => {
  const d = validate(f, { name_ar: ['req'], phone: ['req', 'phone'], email: ['req', 'email'], city: ['req'], license: ['req'] }); if (!d) return;
  tx((x) => { const c = byId(x.companies, me().companyId); const P2 = (v, o) => (LANG === 'en' ? { ar: o.ar || v, en: v } : { ar: v, en: o.en || '' }); Object.assign(c, { name: { ar: d.name_ar, en: d.name_en || d.name_ar }, phone: d.phone, email: d.email, website: d.website, city: P2(d.city, c.city), license: d.license, founded: +d.founded || c.founded, desc: P2(d.desc, c.desc) }); if (UI.coLogo) c.logo = UI.coLogo; if (UI.coCover) c.cover = UI.coCover; });
  UI.coLogo = UI.coCover = null; toast(tr('تم حفظ ملف الشركة.', 'Company profile saved.')); render();
};
