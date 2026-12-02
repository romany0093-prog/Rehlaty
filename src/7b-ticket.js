
/* ---------- 7b. Trip ticket (front + back), QR verification page, trip-day reminders card ----------
   The ticket is proof of a booking made through Travel U. Anti-forgery: a QR with the booking's secret
   token that opens #/verify/<ref>.<token> (checked on the server), a watermark built from the booking
   code, and micro-text along the edges. */
const TICKET_CSS = `
.tk-wrap{display:grid;gap:18px;justify-items:center}
.tk{position:relative;width:100%;max-width:820px;background:#FFFDF8;border-radius:22px;overflow:hidden;color:#23303D;box-shadow:0 10px 34px rgba(20,31,42,.14),0 0 0 1px #E7DFCD;isolation:isolate;font-size:14px;line-height:1.55}
.tk-wm{position:absolute;inset:0;z-index:-1;opacity:1;pointer-events:none;background-repeat:repeat}
.tk-emb{position:absolute;inset-inline-start:50%;top:52%;width:300px;height:300px;transform:translate(-50%,-50%);opacity:.05;z-index:-1;pointer-events:none}
[dir=rtl] .tk-emb{transform:translate(50%,-50%)}
.tk-emb svg{width:100%;height:100%}
.tk-micro{position:absolute;inset-inline:0;height:12px;font:600 7px/12px ui-monospace,Menlo,monospace;letter-spacing:.18em;color:#9B8656;white-space:nowrap;overflow:hidden;opacity:.85;direction:ltr;text-align:left}
.tk-micro.t{top:0}.tk-micro.b{bottom:0}
.tk-h{display:flex;align-items:center;justify-content:space-between;gap:16px;padding:18px 24px 16px;background:linear-gradient(120deg,#14212D,#1E3F5B 62%,#2B5A80);color:#fff;margin-top:12px}
.tk-h .ut-logo{display:inline-flex;line-height:1}.tk-h .ut-word{display:inline-flex;font-size:28px}.tk-h .ut-word svg{display:block}.tk .ut-dark{--ut-navy:#F7F5F0;--ut-cream:#1E3F5B;--ut-tag:#EBD9B3}
.tk-kind{text-align:center;font-size:12px;letter-spacing:.14em;color:#E5D3A8;text-transform:uppercase}
.tk-kind b{display:block;font-size:18px;letter-spacing:0;color:#fff;text-transform:none}
.tk-co{display:flex;align-items:center;gap:10px;font-weight:700;font-size:14px;text-align:end}
.tk-co small{display:block;font-weight:500;color:#C9D6E2;font-size:11.5px}
.tk-body{display:grid;grid-template-columns:1fr 210px}
.tk-main{padding:18px 24px 16px}
.tk-stub{position:relative;border-inline-start:2px dashed #D9CDB2;padding:18px 18px 16px;display:flex;flex-direction:column;align-items:center;gap:8px;text-align:center;background:rgba(246,238,221,.45)}
.tk-stub::before,.tk-stub::after{content:"";position:absolute;inset-inline-start:-13px;width:24px;height:24px;border-radius:50%;background:var(--tk-bg,#F7F5F0);box-shadow:inset 0 0 0 1px #E7DFCD}
.tk-stub::before{top:-12px}.tk-stub::after{bottom:-12px}
.tk-ref{font:700 19px/1.2 ui-monospace,Menlo,monospace;color:#1E3F5B;letter-spacing:.04em;direction:ltr}
.tk-stub .qr{width:150px;height:150px;border-radius:10px;box-shadow:0 0 0 1px #E7DFCD}
.tk-lbl{font-size:11px;color:#6B7580;font-weight:600;letter-spacing:.02em}
.tk-title{font-size:20px;font-weight:800;color:#1E3F5B;line-height:1.4;margin:0}
.tk-grid{display:grid;grid-template-columns:repeat(3,minmax(0,1fr));gap:10px 16px;margin:14px 0}
.tk-grid b{display:block;color:#1E3F5B;font-size:14.5px}
.tk-meet{display:flex;gap:12px;align-items:flex-start;background:#F2F6FA;border:1px solid #DCE6EF;border-radius:14px;padding:10px 14px;margin:4px 0 14px}
.tk-meet .tk-ic{width:34px;height:34px;border-radius:10px;background:#1E3F5B;color:#fff;display:grid;place-items:center;flex:none}
.tk-meet .tk-ic svg{width:18px;height:18px}
.tk-meet b{color:#1E3F5B}.tk-meet .warn{color:#8F6420;font-weight:700;font-size:12.5px}
.tk-lead{display:flex;flex-wrap:wrap;gap:4px 18px;font-size:13px;margin-bottom:8px}
.tk-lead b{color:#1E3F5B}
.tk table{width:100%;border-collapse:collapse;font-size:13px;margin:6px 0 10px}
.tk th{font-size:11.5px;color:#6B7580;font-weight:600;text-align:start;padding:6px 8px;border-bottom:1px solid #E3DAC6;background:rgba(246,238,221,.6)}
.tk td{padding:6px 8px;border-bottom:1px solid #EFE8D9;text-align:start}
.tk .num{font-variant-numeric:tabular-nums;white-space:nowrap}
.tk-kid{display:inline-block;background:#E8F2EE;color:#2C7560;border-radius:6px;padding:0 6px;font-size:11.5px;font-weight:700}
.tk-sum{display:grid;grid-template-columns:repeat(4,minmax(0,1fr));gap:8px;margin-top:6px}
.tk-sum div{background:#fff;border:1px solid #E7DFCD;border-radius:12px;padding:8px 10px}
.tk-sum b{display:block;color:#1E3F5B;font-size:15px}
.tk-sum .tot{background:#1E3F5B;border-color:#1E3F5B}.tk-sum .tot .tk-lbl{color:#C9D6E2}.tk-sum .tot b{color:#fff}
.tk-sum .due b{color:#2C7560}.tk-sum .due.owed b{color:#A8443F}
.tk-seal{display:inline-flex;align-items:center;gap:6px;border:1.5px solid #2C7560;color:#2C7560;border-radius:999px;padding:3px 10px;font-weight:800;font-size:11.5px;transform:rotate(-3deg)}
.tk-seal svg{width:14px;height:14px}
.tk-f{display:flex;justify-content:space-between;gap:12px;align-items:center;padding:10px 24px 22px;border-top:1px dashed #E3DAC6;font-size:11.5px;color:#6B7580}
.tk-back .tk-main{padding:22px 28px 18px}
.tk-back h3{font-size:15px;color:#1E3F5B;margin:14px 0 6px;display:flex;gap:8px;align-items:center}
.tk-back h3 svg{width:17px;height:17px;color:#C8A96E}
.tk-back ul{margin:0;padding-inline-start:20px}
.tk-back li{margin:3px 0}
.tk-proof{margin-top:16px;border:1.5px solid #C8A96E;border-radius:14px;padding:12px 14px;background:rgba(246,238,221,.55);display:flex;gap:12px;align-items:center}
.tk-proof .qr{width:84px;height:84px;flex:none}
.tk-url{font:11px ui-monospace,Menlo,monospace;color:#3D6C93;word-break:break-all;direction:ltr;display:block;text-align:left}
.tk-void{position:absolute;inset:0;display:grid;place-items:center;z-index:3;pointer-events:none}
.tk-void span{border:4px solid #A8443F;color:#A8443F;font-weight:900;font-size:40px;padding:6px 22px;border-radius:14px;transform:rotate(-14deg);background:rgba(255,255,255,.75)}
@media (max-width:640px){.tk{font-size:13px;border-radius:18px}.tk-body{grid-template-columns:1fr}.tk-stub{border-inline-start:0;border-top:2px dashed #D9CDB2;flex-direction:row;flex-wrap:wrap;justify-content:center}.tk-stub::before,.tk-stub::after{display:none}.tk-grid{grid-template-columns:1fr 1fr}.tk-sum{grid-template-columns:1fr 1fr}.tk-h{flex-wrap:wrap;padding:14px 16px}.tk-h .ut-word{font-size:24px}.tk-main{padding:14px 14px 12px}.tk-co{text-align:start}.tk table{font-size:12px}.tk-f{flex-direction:column;align-items:flex-start;padding:10px 14px 20px}}
@media print{.tk{box-shadow:none;border:1px solid #D9CDB2;break-inside:avoid}.tk-back{break-before:page}.tk-h,.tk-sum .tot,.tk-meet .tk-ic{-webkit-print-color-adjust:exact;print-color-adjust:exact}}
`;
/** background watermark: the booking code + Travel U repeated diagonally (unique to each ticket) */
function tkWatermark(b) {
  const txt = `Travel U · ${b.ref} · Travel U`;
  const svg = `<svg xmlns="http://www.w3.org/2000/svg" width="360" height="150"><defs><pattern id="g" width="24" height="24" patternUnits="userSpaceOnUse"><path d="M0 12 Q6 0 12 12 T24 12" fill="none" stroke="#C8A96E" stroke-opacity=".16" stroke-width=".7"/></pattern></defs><rect width="360" height="150" fill="url(#g)"/><text x="10" y="92" transform="rotate(-16 180 75)" font-family="Georgia,serif" font-size="17" font-weight="700" fill="#1E3F5B" fill-opacity=".055" letter-spacing="2">${txt}</text></svg>`;
  return `background-image:url('data:image/svg+xml;utf8,${encodeURIComponent(svg).replace(/'/g, '%27')}')`;
}
const tkMicro = (b) => Array(14).fill(`TRAVEL U · VERIFIED BOOKING · ${b.ref} · `).join('');
function tkMeetBlock(t, d) {
  const mi = meetInfo(t, d);
  if (mi.mode === 'flight') {
    const a = mi.airport || {};
    return `<div class="tk-meet"><span class="tk-ic">${ic('flag')}</span><div><b>${tr('الطيارة', 'Flight')} ${mi.flightNo ? `<span dir="ltr">${esc(mi.flightNo)}</span> ` : ''}${mi.flightAt ? tr('الساعة ', 'at ') + fmtTime(mi.flightAt) : ''}</b><div>${esc(a.name || '')}${a.terminal ? ` – ${tr('صالة', 'Terminal')} ${esc(a.terminal)}` : ''}</div>
      ${mi.meetAt ? `<div class="warn">${tr(`لازم توصل المطار قبل الساعة ${fmtTime(mi.meetAt)} (٣ ساعات على الأقل قبل الطيارة).`, `Be at the airport by ${fmtTime(mi.meetAt)} (at least 3 hours before take‑off).`)}</div>` : ''}</div></div>`;
  }
  const p = mi.point || {};
  if (!p.name && !mi.meetAt) return '';
  return `<div class="tk-meet"><span class="tk-ic">${ic(mi.mode === 'self' ? 'pin' : 'bus')}</span><div><b>${mi.mode === 'self' ? tr('الاستقبال', 'Check‑in') : tr('تجمع الأتوبيس', 'Coach meeting')}${mi.meetAt ? ' ' + tr('الساعة ', 'at ') + fmtTime(mi.meetAt) : ''}</b><div>${esc(p.name || '')}${p.address ? ` – ${esc(p.address)}` : ''}</div>${mi.meetAt ? `<div class="warn">${tr('اوصل قبل الميعاد بربع ساعة. الأتوبيس مش بيستنى.', 'Arrive 15 minutes early — the coach won’t wait.')}</div>` : ''}</div></div>`;
}
/** front + back of the ticket */
function ticketHTML(b) {
  const t = tripById(b.tripId), d = depById(b.departureId), c = compById(b.companyId), u = userById(b.customerId) || {};
  const lines = bookingLines(b), lead = b.travelers[0] || {}, kids = lines.filter((x) => x.kind === 'child').length, adults = lines.length - kids;
  const paidAmt = ['paid', 'partially_refunded', 'refunded'].includes(b.paymentStatus) ? b.total : 0, due = Math.max(0, (b.total || 0) - paidAmt), valid = ['confirmed', 'completed'].includes(b.status);
  const url = ticketUrl(b), qr = qrSVG(url), wm = tkWatermark(b), emb = `<div class="tk-emb" aria-hidden="true">${brandT()}</div>`, micro = `<div class="tk-micro t" aria-hidden="true">${tkMicro(b)}</div><div class="tk-micro b" aria-hidden="true">${tkMicro(b)}</div>`;
  const voidStamp = valid ? '' : `<div class="tk-void"><span>${b.status === 'cancelled' || b.status === 'refunded' ? tr('ملغاة', 'CANCELLED') : tr('غير سارية', 'NOT VALID')}</span></div>`;
  const pol = L(t.policy), polShort = pol.length > 260 ? pol.slice(0, 257) + '…' : pol;
  const notes = L(t.ticketNotes || {}), mi = meetInfo(t, d);
  const steps = mi.mode === 'flight'
    ? [tr('اوصل المطار قبل ميعاد الطيارة بـ٣ ساعات على الأقل، ومعاك بطاقة الرقم القومي أو جواز السفر لكل مسافر.', 'Reach the airport at least 3 hours before take‑off with ID or passport for every traveller.'), tr('اتوجه لصالة السفر المكتوبة على التذكرة، ومندوب الشركة هيقابلك عند كاونتر السفر.', 'Go to the terminal on your ticket; the company rep meets you at check‑in.')]
    : [tr('اوصل نقطة التجمع قبل الميعاد بربع ساعة على الأقل. الأتوبيس بيتحرك في ميعاده.', 'Be at the meeting point at least 15 minutes early. The coach leaves on time.'), tr('خلي معاك بطاقة الرقم القومي لكل مسافر بالغ، وشهادة ميلاد أو صورة منها للأطفال.', 'Carry ID for every adult and a birth certificate (or copy) for children.')];
  steps.push(tr('اعرض التذكرة (مطبوعة أو على الموبايل) على مشرف الرحلة علشان يمسح الكود.', 'Show this ticket (printed or on your phone) so the host can scan the code.'), tr('أي تغيير في الميعاد بيوصلك كإشعار على المنصة. التذكير بيوصلك قبل الرحلة بيوم ويوم الرحلة.', 'Any change is sent to you on Travel U; you’re reminded the day before and on the day.'));
  const front = `<article class="tk tk-front" aria-label="${tr('التذكرة – الوجه', 'Ticket – front')}"><div class="tk-wm" style="${wm}"></div>${emb}${micro}${voidStamp}
    <header class="tk-h">${brandLogo({ variant: 'dark', tagline: true })}<div class="tk-kind">${tr('تذكرة رحلة', 'Trip ticket')}<b>${tr('إثبات حجز', 'Booking proof')}</b></div><div class="tk-co">${coLogo(c)}<div>${esc(L(c.name))}<small>${tr('الشركة المنظمة', 'Tour operator')} · <span dir="ltr">${esc(c.phone || '')}</span></small></div></div></header>
    <div class="tk-body"><div class="tk-main">
      <h2 class="tk-title">${esc(L(t.title))}</h2>
      <div class="tk-grid"><div><span class="tk-lbl">${tr('السفر', 'Departs')}</span><b>${fmtD(d.start, { weekday: 'long', day: 'numeric', month: 'long', year: 'numeric' })}</b></div><div><span class="tk-lbl">${tr('العودة', 'Returns')}</span><b>${fmtD(d.end, { weekday: 'long', day: 'numeric', month: 'long' })}</b></div><div><span class="tk-lbl">${tr('الوجهة والمدة', 'Destination & length')}</span><b>${esc(L(destById(t.destId).name))} · ${nightsLabel(t.days)}</b></div>
        <div><span class="tk-lbl">${tr('الإقامة', 'Stay')}</span><b class="small">${esc(L(t.accommodation)).slice(0, 70)}</b></div><div><span class="tk-lbl">${tr('الانتقالات', 'Transport')}</span><b class="small">${esc(L(t.transport)).slice(0, 70)}</b></div><div><span class="tk-lbl">${tr('عدد الأفراد', 'Travellers')}</span><b>${tr(`${lines.length} (${adults} بالغ${kids ? '، ' + kids + ' طفل' : ''})`, `${lines.length} (${adults} adult${adults === 1 ? '' : 's'}${kids ? ', ' + kids + ' child' + (kids === 1 ? '' : 'ren') : ''})`)}</b></div></div>
      ${tkMeetBlock(t, d)}
      <div class="tk-lead"><span class="tk-lbl">${tr('صاحب الحجز', 'Booked by')}:</span><b>${esc(lead.name || u.name || '')}</b>${lead.phone || u.phone ? `<span dir="ltr">${esc(lead.phone || u.phone)}</span>` : ''}${u.email ? `<span dir="ltr">${esc(u.email)}</span>` : ''}</div>
      <table><thead><tr><th>#</th><th>${tr('الاسم', 'Name')}</th><th>${tr('السن', 'Age')}</th><th>${tr('الفئة', 'Fare')}</th><th>${tr('السعر', 'Price')}</th></tr></thead><tbody>${lines.map((x, i) => `<tr><td>${i + 1}</td><td><b>${esc(x.name)}</b>${i === 0 ? ` <small>(${tr('الأساسي', 'lead')})</small>` : ''}</td><td class="num">${esc(x.age)}</td><td>${x.kind === 'child' ? `<span class="tk-kid">${tr('طفل', 'Child')} ${bandLabel(x.band)}</span>` : tr('بالغ', 'Adult')}</td><td class="num">${x.price ? money(x.price) : tr('مجانًا', 'Free')}</td></tr>`).join('')}</tbody></table>
      <div class="tk-sum"><div><span class="tk-lbl">${tr('السعر للفرد (بالغ)', 'Per adult')}</span><b class="num">${money(b.unitPrice)}</b></div><div><span class="tk-lbl">${b.discount ? tr('الخصم', 'Discount') : tr('قبل الخصم', 'Subtotal')}</span><b class="num">${b.discount ? '− ' + money(b.discount) : money(b.subtotal || b.total)}</b></div><div class="tot"><span class="tk-lbl">${tr('إجمالي الحجز', 'Booking total')}</span><b class="num">${money(b.total)}</b></div><div class="due ${due ? 'owed' : ''}"><span class="tk-lbl">${tr('المتبقي على العميل', 'Balance due')}</span><b class="num">${due ? money(due) : tr('٠ – مدفوع بالكامل', '0 – paid in full')}</b></div></div>
      ${b.refunded ? `<p class="tk-lbl" style="margin-top:6px">${tr(`تم رد ${money(b.refunded)} للعميل.`, `${money(b.refunded)} refunded.`)}</p>` : ''}
    </div>
    <aside class="tk-stub"><span class="tk-lbl">${tr('كود الحجز', 'Booking code')}</span><span class="tk-ref">${esc(b.ref)}</span>${qr}<span class="tk-lbl">${tr('امسح الكود للتحقق من الحجز', 'Scan to verify this booking')}</span>${valid ? `<span class="tk-seal">${ic('check')}${tr('عميل Travel U – حجز مؤكد', 'Travel U customer – confirmed')}</span>` : ''}</aside></div>
    <footer class="tk-f"><span>${tr('صادرة من منصة Travel U', 'Issued by Travel U')} · ${fmtD(b.paidAt || b.createdAt)}</span><span>${tr('التذكرة دي إثبات إن الحجز اتعمل ودُفع عن طريق المنصة.', 'This ticket proves the booking was made and paid through Travel U.')}</span></footer></article>`;
  const back = `<article class="tk tk-back" aria-label="${tr('التذكرة – الظهر', 'Ticket – back')}"><div class="tk-wm" style="${wm}"></div>${emb}${micro}
    <div class="tk-main">
      <div class="row between"><b style="color:#1E3F5B;font-size:16px">${tr('تعليمات وملاحظات', 'Instructions & notes')}</b><span class="tk-ref" style="font-size:14px">${esc(b.ref)}</span></div>
      <h3>${ic('info')}${tr('قبل السفر', 'Before you go')}</h3><ul>${steps.map((x) => `<li>${x}</li>`).join('')}</ul>
      ${notes ? `<h3>${ic('doc')}${tr('ملاحظات من الشركة', 'Notes from the company')}</h3><p>${esc(notes)}</p>` : ''}
      <h3>${ic('refund')}${tr('سياسة الإلغاء (مختصرة)', 'Cancellation policy (short)')}</h3><p>${esc(polShort)}</p><p class="tk-lbl">${tr('طلب الإلغاء بيتعمل من حسابك على Travel U (حجوزاتي ← الحجز ← طلب إلغاء)، والمبلغ بيرجع بنفس طريقة الدفع.', 'Cancel from your Travel U account (My bookings → booking → Request cancellation); refunds go back to the original payment method.')}</p>
      <div class="tk-proof">${qr}<div><b style="color:#1E3F5B">${tr('إثبات الحجز عن طريق المنصة', 'Proof of booking through Travel U')}</b><p style="margin:2px 0 4px">${tr('الحجز ده اتعمل واتدفع عن طريق منصة Travel U. لأي شك، امسح الكود أو افتح الرابط: هيظهر لك إذا كان الحجز صحيح وساري. أي تذكرة الكود بتاعها مش بيفتح صفحة التحقق على Travel U تعتبر غير صحيحة.', 'This booking was made and paid through Travel U. Scan the code or open the link to check it’s genuine and valid. A ticket whose code doesn’t open the Travel U verification page is not valid.')}</p><span class="tk-url">${esc(url)}</span></div></div>
      <h3>${ic('phone')}${tr('للتواصل', 'Contacts')}</h3><p>${esc(L(c.name))}: <span dir="ltr">${esc(c.phone || '')}</span> · Travel U: <span dir="ltr">16xxx</span> · <span dir="ltr">support@utravel.eg</span></p>
    </div></article>`;
  return `<style>${TICKET_CSS}</style><div class="tk-wrap" id="ticket">${front}${back}</div>`;
}
ACTIONS['tk-print'] = () => { document.body.classList.add('print-ticket'); const off = () => { document.body.classList.remove('print-ticket'); window.removeEventListener('afterprint', off); }; window.addEventListener('afterprint', off); window.print(); setTimeout(off, 1500); };
ACTIONS['tk-download'] = (el) => {
  const b = byId(db.bookings, el.dataset.id);
  const html = `<!doctype html><html lang="${LANG}" dir="${LANG === 'ar' ? 'rtl' : 'ltr'}"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>${esc(tr('تذكرة', 'Ticket') + ' ' + b.ref)}</title>
    <link rel="stylesheet" href="https://fonts.googleapis.com/css2?family=IBM+Plex+Sans+Arabic:wght@400;600;700&family=Marcellus&display=swap">
    <style>:root{--f-brand:"Marcellus",Georgia,serif}body{margin:24px;background:#F7F5F0;font-family:"IBM Plex Sans Arabic",Tahoma,sans-serif}.row{display:flex;gap:8px;align-items:center}.between{justify-content:space-between}.small{font-size:13px}svg.i{width:18px;height:18px;fill:none;stroke:currentColor;stroke-width:2;stroke-linecap:round;stroke-linejoin:round}.ut-logo{display:inline-flex;flex-direction:column;line-height:1}.ut-word{font-family:var(--f-brand);color:#fff;display:inline-flex;align-items:baseline}.ut-t{height:.97em}.ut-tag{font-family:var(--f-brand);color:#E5D3A8;margin-top:.35em;white-space:nowrap}.co-logo{width:34px;height:34px;border-radius:9px;display:grid;place-items:center;color:#fff;font-weight:700;overflow:hidden}.co-logo img{width:100%;height:100%;object-fit:cover}@media print{body{margin:0;background:#fff}@page{size:A4;margin:12mm}}</style>
    </head><body>${ticketHTML(b)}<script>window.onload=()=>setTimeout(()=>window.print(),400)<\/script></body></html>`;
  download(`TravelU-ticket-${b.ref}.html`, html, 'text/html;charset=utf-8');
  toast(tr('تم تنزيل التذكرة. افتحها واطبعها أو احفظها PDF.', 'Ticket downloaded. Open it to print or save as PDF.'));
};

/* ---- trip-day reminder (dashboard + booking page) ---- */
function soonTrips() {
  if (role() !== 'customer') return [];
  const today = iso(new Date()), tomorrow = iso(addDays(new Date(), 1));
  return myBookings().filter((b) => b.status === 'confirmed').map((b) => ({ b, d: depById(b.departureId), t: tripById(b.tripId) })).filter((x) => x.d && x.t && (x.d.start === today || x.d.start === tomorrow)).sort((a, c) => a.d.start.localeCompare(c.d.start));
}
function reminderCard(x, withMap) {
  const { b, d, t } = x, mi = meetInfo(t, d), isToday = d.start === iso(new Date()), place = mi.place || {};
  const what = mi.mode === 'flight' && mi.flightAt ? tr(`الطيارة ${mi.flightNo ? esc(mi.flightNo) + ' ' : ''}الساعة ${fmtTime(mi.flightAt)} – اوصل ${esc(place.name || 'المطار')}${place.terminal ? ' صالة ' + esc(place.terminal) : ''} قبل الساعة ${fmtTime(mi.meetAt)}`, `Flight ${mi.flightNo ? esc(mi.flightNo) + ' ' : ''}at ${fmtTime(mi.flightAt)} — be at ${esc(place.name || 'the airport')}${place.terminal ? ' terminal ' + esc(place.terminal) : ''} by ${fmtTime(mi.meetAt)}`)
    : mi.meetAt ? tr(`التجمع الساعة ${fmtTime(mi.meetAt)}${place.name ? ' في ' + esc(place.name) : ''}`, `Meet at ${fmtTime(mi.meetAt)}${place.name ? ' – ' + esc(place.name) : ''}`) : tr('شوف تفاصيل التجمع في الحجز.', 'See the meeting details in your booking.');
  return `<div class="trip-remind ${isToday ? 'today' : ''}" role="status"><div class="tr-h"><span class="tr-ic">${ic('clock')}</span><div class="grow"><b>${isToday ? tr('النهارده رحلتك!', 'Your trip is today!') : tr('رحلتك بكرة!', 'Your trip is tomorrow!')}</b><div class="small">${esc(L(t.title))}</div></div></div>
    <p class="tr-what">${what}</p>
    ${withMap && hasLL(place) ? mapBlock([{ name: place.name, lat: place.lat, lng: place.lng, tag: mi.mode === 'flight' ? tr('المطار', 'Airport') : tr('التجمع', 'Meeting') }], { height: 200, route: false, title: tr('مكان التجمع', 'Meeting place') }) : ''}
    <div class="row wrapx">${hasLL(place) && !withMap ? `<a class="btn btn-sand btn-sm" href="${gmapsDirections(place)}" target="_blank" rel="noopener">${ic('compass')}${tr('الاتجاهات للمكان', 'Directions')}</a>` : ''}<a class="btn btn-ghost btn-sm" href="#/me/booking/${b.ref}">${ic('ticket')}${tr('التذكرة', 'Ticket')}</a></div></div>`;
}

/* ---- public QR check: #/verify/<ref>.<token> ---- */
function verifyTicket(code) {
  const [ref, token] = String(code || '').split('.');
  const b = db.bookings.find((x) => x.ref === String(ref || '').toUpperCase());
  if (!b || !b.ticketToken || b.ticketToken !== token) return Promise.resolve({ valid: false });
  const t = tripById(b.tripId), d = depById(b.departureId), c = compById(b.companyId), u = me();
  const full = !!u && (u.role === 'admin' || u.id === b.customerId || (u.role === 'company' && u.companyId === b.companyId));
  const leadFull = (b.travelers[0] || {}).name || '', parts = leadFull.split(' ');
  return Promise.resolve({ valid: ['confirmed', 'completed'].includes(b.status) && ['paid', 'partially_refunded'].includes(b.paymentStatus), status: b.status, paymentStatus: b.paymentStatus, ref: b.ref, count: b.count, lead: full ? leadFull : parts[0] + (parts[1] ? ' ' + parts[1][0] + '.' : ''), full, trip: t.title, company: c.name, start: d.start, end: d.end, travelers: full ? bookingLines(b) : null });
}
function viewVerify(code) {
  UI.verify = UI.verify && UI.verify.code === code ? UI.verify : { code, res: null, err: null };
  if (!UI.verify.res && !UI.verify.err && !UI.verify.loading) { UI.verify.loading = true; verifyTicket(code).then((r) => { UI.verify.res = r; }).catch((e) => { UI.verify.err = e; }).finally(() => { UI.verify.loading = false; if (location.hash.startsWith('#/verify/')) render(); }); }
  const v = UI.verify, r = v.res;
  const body = !r && !v.err ? `<div class="vf-box"><span class="spin" style="color:var(--teal)"></span><p class="muted">${tr('بنتحقق من الحجز…', 'Checking the booking…')}</p></div>`
    : v.err ? `<div class="vf-box bad">${ic('alert', 'lg')}<h1>${tr('مش قادرين نتحقق دلوقتي', 'Can’t check right now')}</h1><p>${esc(v.err.message || '')}</p></div>`
    : !r.valid && !r.ref ? `<div class="vf-box bad"><span class="vf-ic">${ic('x', 'lg')}</span><h1>${tr('التذكرة دي مش صحيحة', 'This ticket is not genuine')}</h1><p>${tr('الكود مش مطابق لأي حجز على Travel U. ممكن تكون التذكرة مزوّرة أو الكود اتنسخ غلط. اطلب من العميل يفتح الحجز من حسابه.', 'The code doesn’t match any Travel U booking. The ticket may be forged or the code copied wrongly. Ask the traveller to open the booking in their account.')}</p></div>`
    : `<div class="vf-box ${r.valid ? 'ok' : 'warn'}"><span class="vf-ic">${ic(r.valid ? 'check' : 'alert', 'lg')}</span><h1>${r.valid ? tr('حجز صحيح ومؤكد على Travel U', 'Genuine, confirmed Travel U booking') : tr('الحجز موجود بس مش ساري', 'Booking found but not valid')}</h1>
        ${r.valid ? '' : `<p>${tr('حالة الحجز', 'Status')}: <b>${esc(L((BSTAT[r.status] || {}).l || { ar: r.status, en: r.status }))}</b></p>`}
        <dl class="dl vf-dl"><dt>${tr('كود الحجز', 'Booking code')}</dt><dd dir="ltr">${esc(r.ref)}</dd><dt>${tr('الرحلة', 'Trip')}</dt><dd>${esc(L(r.trip))}</dd><dt>${tr('الشركة', 'Operator')}</dt><dd>${esc(L(r.company))}</dd><dt>${tr('السفر', 'Departs')}</dt><dd>${fmtD(r.start, { weekday: 'long', day: 'numeric', month: 'long', year: 'numeric' })}</dd><dt>${tr('صاحب الحجز', 'Booked by')}</dt><dd>${esc(r.lead)}</dd><dt>${tr('عدد الأفراد', 'Travellers')}</dt><dd>${r.count}</dd></dl>
        ${r.full && r.travelers ? `<table class="tbl" style="margin-top:10px"><thead><tr><th>#</th><th>${tr('الاسم', 'Name')}</th><th>${tr('السن', 'Age')}</th><th>${tr('الفئة', 'Fare')}</th></tr></thead><tbody>${r.travelers.map((x, i) => `<tr><td>${i + 1}</td><td>${esc(x.name)}</td><td class="num">${esc(x.age)}</td><td>${x.kind === 'child' ? tr('طفل', 'Child') : tr('بالغ', 'Adult')}</td></tr>`).join('')}</tbody></table>` : `<p class="xs muted" style="margin-top:10px">${tr('الأسماء الكاملة بتظهر لصاحب الحجز والشركة المنظمة بس بعد تسجيل الدخول.', 'Full names are shown only to the traveller and the operator when logged in.')}</p>`}</div>`;
  return publicLayout(`<div class="wrap sec" style="max-width:640px">${body}<p class="small muted" style="text-align:center;margin-top:16px">${tr('صفحة التحقق الرسمية من تذاكر Travel U.', 'The official Travel U ticket check.')}</p></div>`);
}
