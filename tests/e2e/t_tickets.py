"""Trip logistics, child prices, maps, tickets (QR + verify page) and trip reminders.
Maps: the real Leaflet can't load offline, so a recording stand-in checks the wiring, plus the offline fallback."""
import os, re, json
ROOT = os.environ.get('REHLATI_URL', 'file://' + os.path.abspath(os.path.join(os.path.dirname(__file__), '..', '..')))
CHROME = os.environ.get('CHROME', '/usr/bin/google-chrome')
SHOTS = os.path.join(os.path.dirname(__file__), 'shots'); os.makedirs(SHOTS, exist_ok=True)
from playwright.sync_api import sync_playwright
U = ROOT + '/index.html?demo=1'
res = []; err = []
def ok(n, c, x=''):
    res.append(bool(c)); print(('PASS ' if c else 'FAIL ') + n + (' :: ' + str(x) if x != '' else ''))
def login(pg, who):
    pg.evaluate("setSession(null)"); pg.goto(U + '#/login'); pg.wait_for_timeout(250); pg.click(f'[data-a=demo-login][data-e="{who}"]'); pg.wait_for_timeout(450)

# a recording stand-in for Leaflet (window.L) – must not clobber the app's own L() translation helper
FAKE_LEAFLET = """
window.__lf = { maps: 0, tiles: [], markers: [], lines: 0, fit: 0, view: [], clicks: [] };
(function () {
  const chain = (o) => Object.assign(o, { addTo() { return o; } });
  window.L = {
    map(el) { __lf.maps++; const m = { _h: {}, on(ev, fn) { m._h[ev] = fn; __lf.clicks.push(fn); return m; }, fitBounds(b) { __lf.fit++; return m; }, setView(c, z) { __lf.view.push([c, z]); return m; }, getZoom() { return 12; }, eachLayer() {}, invalidateSize() {} }; el.__map = m; return m; },
    tileLayer(url, o) { __lf.tiles.push(url); return chain({}); },
    marker(ll, o) { const mk = chain({ ll, setLatLng(x) { mk.ll = x; }, bindTooltip(t) { mk.tip = t; return mk; } }); __lf.markers.push(mk); return mk; },
    polyline(pts, o) { __lf.lines++; __lf.linePts = pts; return chain({}); },
    divIcon(o) { return o; }, Marker: function () {}
  };
})();
"""
with sync_playwright() as p:
    b = p.chromium.launch(executable_path=CHROME, args=['--no-sandbox'])
    ctx = b.new_context(viewport={'width': 1360, 'height': 900}, accept_downloads=True); pg = ctx.new_page(); pg.on('pageerror', lambda e: err.append((getattr(e, 'stack', None) or str(e))[:400]))
    pg.goto(U); pg.evaluate('localStorage.clear()'); pg.reload(); pg.wait_for_timeout(500)

    # ---------- trip page ----------
    pg.goto(U + '#/trip/t1'); pg.wait_for_timeout(500)
    ok('trip page: meeting point section with name', 'ميدان التحرير' in pg.inner_text('#meet'))
    ok('trip page: next meeting time shown', re.search(r'التجمع الساعة', pg.inner_text('#meet')) is not None)
    ok('trip page: interactive route map section', pg.locator('#route .map-box').count() == 1 and pg.locator('#route .map-stops li').count() >= 3)
    ok('trip page: every stop has a Google Maps link', all('google.com/maps' in h for h in pg.eval_on_selector_all('#route .map-stops a', 'a => a.map(x => x.href)')))
    ok('trip page: child prices listed', pg.locator('#kids .kid-prices > div').count() == 4 and 'مجانًا' in pg.inner_text('#kids') and 'من 2 لـ 5 سنين' in pg.inner_text('#kids'))
    ok('trip page: departures table has meeting times', 'التجمع' in pg.inner_text('.dsec .tbl thead'))
    pg.wait_for_timeout(9500)
    ok('maps offline: clear fallback message, links still there', pg.locator('#route .map-box.map-off').count() == 1 and 'خرائط جوجل' in pg.inner_text('#route'))
    pg.goto(U + '#/trip/t2'); pg.wait_for_timeout(500)
    ok('flight trip: airport, terminal and the 3-hour rule', 'مطار القاهرة الدولي' in pg.inner_text('#meet') and 'صالة 3' in pg.inner_text('#meet') and '٣ ساعات' in pg.inner_text('#meet'))

    # ---------- checkout with children ----------
    login(pg, 'mariam')
    dep = pg.evaluate("upcomingDeps('t1').find(d => seatInfo(d).remaining > 4 && !myBookings().some(b => b.departureId === d.id && ['confirmed','pending_payment'].includes(b.status))).id")
    pg.goto(U + f'#/book/t1?dep={dep}&n=3'); pg.wait_for_timeout(500)
    for i, (n, a) in enumerate([('مريم عادل حسن', '34'), ('ليلى أحمد سامي', '4'), ('يوسف أحمد سامي', '1')]):
        pg.fill(f'#f-name_{i}', n); pg.fill(f'#f-age_{i}', a)
    pg.fill('#f-phone_0', '01020000000'); pg.click('form[data-f=co-1] button[type=submit]'); pg.wait_for_timeout(500)
    rev = pg.inner_text('form[data-f=co-2] table')
    ok('review: each traveller priced by age (adult / child bands)', 'بالغ' in rev and 'من 2 لـ 5 سنين' in rev and 'مجانًا' in rev, rev[:200])
    side = pg.inner_text('aside.card .calc')
    ok('summary groups adults and children', 'بالغ' in side and 'طفل' in side, side)
    pg.check('input[name=terms]'); pg.click('form[data-f=co-2] button[type=submit]'); pg.wait_for_timeout(1200)
    q = pg.evaluate("(() => { const b = byId(db.bookings, UI.co.bookingId); return { lines: b.lines, total: b.total, sub: b.subtotal, disc: b.discount, unit: b.unitPrice, tok: b.ticketToken, ref: b.ref, id: b.id } })()")
    exp = q['unit'] + min(q['unit'], 4900) + 0
    ok('booking stores per-traveller prices; subtotal = adult + child + free baby', q['sub'] == exp and [x['kind'] for x in q['lines']] == ['adult', 'child', 'child'], q)
    ok('booking gets a ticket token', isinstance(q['tok'], str) and len(q['tok']) == 18)
    pg.evaluate(f"payBooking({{ bookingId: '{q['id']}', method: 'card', idemKey: 'idem-t-1', details: {{ card: '4242424242424242' }} }})"); pg.wait_for_timeout(300)
    ref = q['ref']; pg.goto(U + '#/me/booking/' + ref); pg.wait_for_timeout(900)

    # ---------- ticket ----------
    tk = pg.inner_text('.tk-front')
    ok('ticket: platform + company + trip', 'Travel U' in pg.inner_html('.tk-front .tk-h') and 'بحر وصحرا' in tk and 'الغردقة' in tk)
    ok('ticket: booking code + lead traveller details', ref in tk and 'مريم عادل حسن' in tk and '01020000000' in tk)
    ok('ticket: count with adults/children', '3 (1 بالغ، 2 طفل)' in tk, re.findall(r'\d \(.*?\)', tk))
    ok('ticket: every traveller with fare + price', pg.locator('.tk-front tbody tr').count() == 3 and 'طفل من 2 لـ 5 سنين' in tk and 'مجانًا' in tk)
    ok('ticket: per-person price, total and nothing left to pay', 'السعر للفرد' in tk and 'إجمالي الحجز' in tk and 'مدفوع بالكامل' in tk)
    ok('ticket: meeting point and time', 'تجمع الأتوبيس' in tk and 'ميدان التحرير' in tk)
    ok('ticket: watermark carries the booking code', ref in pg.eval_on_selector('.tk-front .tk-wm', 'e => decodeURIComponent(e.style.backgroundImage)'))
    ok('ticket: micro-text border', ref in pg.inner_text('.tk-front .tk-micro.t'))
    bk = pg.inner_text('.tk-back')
    ok('ticket back: instructions, company notes, short policy, proof', 'قبل السفر' in bk and 'ممنوع اصطحاب الحيوانات' in bk and 'سياسة الإلغاء' in bk and 'إثبات الحجز' in bk)
    url = pg.evaluate(f"ticketUrl(bookingByRef('{ref}'))")
    ok('ticket back: verify link printed', url in bk and url.endswith(f'#/verify/{ref}.{q["tok"]}'), url)
    pg.locator('.tk-front').screenshot(path=SHOTS + '/ticket-front.png'); pg.locator('.tk-back').screenshot(path=SHOTS + '/ticket-back.png')
    try:
        import cv2
        pg.set_viewport_size({'width': 1360, 'height': 900}); el = pg.locator('.tk-front .tk-stub .qr'); el.screenshot(path='/tmp/qr-ticket.png')
        img = cv2.imread('/tmp/qr-ticket.png'); img = cv2.resize(img, None, fx=3, fy=3, interpolation=cv2.INTER_NEAREST)
        val, _, _ = cv2.QRCodeDetector().detectAndDecode(img)
        ok('QR on the ticket decodes to the verify link', val == url, val)
    except ImportError:
        print('SKIP QR decode (opencv missing)')
    with pg.expect_download() as dl:
        pg.click('[data-a=tk-download]')
    f = dl.value; path = f.path(); html = open(path, encoding='utf-8').read()
    ok('download: standalone ticket file with QR and both sides', f.suggested_filename == f'TravelU-ticket-{ref}.html' and 'class="qr"' in html and 'tk-back' in html and ref in html)
    pg.evaluate("window.print = () => { window.__printed = document.body.classList.contains('print-ticket'); }")
    pg.click('[data-a=tk-print]'); ok('print: only the ticket is printed (print mode on during print)', pg.evaluate('window.__printed') is True)
    m = ctx.new_page(); m.set_viewport_size({'width': 390, 'height': 844}); m.goto(U + '#/me/booking/' + ref); m.wait_for_timeout(800)
    ok('phone: ticket fits the screen', m.evaluate('document.documentElement.scrollWidth') <= 391)
    m.locator('.tk-front').screenshot(path=SHOTS + '/ticket-front-phone.png'); m.close()

    # ---------- verify page ----------
    code = f'{ref}.{q["tok"]}'
    pg.evaluate("setSession(null)"); pg.goto(U + '#/verify/' + code); pg.wait_for_timeout(600)
    v = pg.inner_text('.vf-box')
    ok('verify (guest): genuine & confirmed', 'حجز صحيح ومؤكد' in v and ref in v)
    ok('verify (guest): name masked, no traveller list', 'مريم ع.' in v and pg.locator('.vf-box table').count() == 0, v[:300])
    pg.screenshot(path=SHOTS + '/verify-ok.png')
    pg.goto(U + '#/verify/' + ref + '.0000000000deadbeef'); pg.wait_for_timeout(600)
    ok('verify: wrong token = not genuine', 'مش صحيحة' in pg.inner_text('.vf-box'))
    login(pg, 'bahr'); pg.goto(U + '#/verify/' + code); pg.wait_for_timeout(600)
    ok('verify (operator): full names listed', pg.locator('.vf-box table tbody tr').count() == 3 and 'مريم عادل حسن' in pg.inner_text('.vf-box'))

    # ---------- company: meeting point, flight, child bands ----------
    pg.goto(U + '#/co/trip/t1/edit'); pg.wait_for_timeout(700)
    ok('company form: meeting & travel card', pg.locator('#tf-meet').count() == 1 and pg.input_value('#f-meet_name').startswith('ميدان التحرير'))
    pg.fill('#f-meet_link', 'https://maps.app.goo.gl/abc'); pg.dispatch_event('#f-meet_link', 'change'); pg.wait_for_timeout(100)
    ok('company form: unreadable short link is explained', 'اللينك الطويل' in pg.inner_text('#tf-meet'))
    pg.fill('#f-meet_link', 'https://www.google.com/maps/place/Ramses/@30.0626,31.2497,17z'); pg.dispatch_event('#f-meet_link', 'change'); pg.wait_for_timeout(100)
    ok('company form: Google Maps link → coordinates', pg.eval_on_selector('[name=meet_lat]', 'e => e.value') == '30.0626' and pg.eval_on_selector('[name=meet_lng]', 'e => e.value') == '31.2497')
    pg.fill('#f-meet_name', 'محطة رمسيس'); pg.fill('[name=band_from_1]', '1')
    pg.click('form[data-f="co-trip"] button[type=submit]'); pg.wait_for_timeout(400)
    ok('company form: overlapping child bands refused', 'متداخلة' in pg.inner_text('#bands-err'))
    pg.fill('[name=band_from_1]', '2'); pg.fill('[name=band_price_1]', '3000')
    pg.fill('[name=it_ll_1]', '27.2100, 33.9500'); pg.fill('[name=it_place_1]', 'جزيرة الجفتون')
    pg.click('form[data-f="co-trip"] button[type=submit]'); pg.wait_for_timeout(600)
    t1 = pg.evaluate("tripById('t1')")
    ok('company form: saved meeting point + bands + day place', t1['meet']['point']['name'] == 'محطة رمسيس' and t1['meet']['point']['lat'] == 30.0626 and t1['childBands'][1]['price'] == 3000 and t1['itinerary'][1]['place']['lat'] == 27.21, (t1['meet'], t1['childBands']))
    pg.goto(U + '#/co/trip/t1/edit'); pg.wait_for_timeout(500)
    pg.click('[data-a=tf-mode][data-v=flight]'); pg.wait_for_timeout(300)
    ok('company form: flight mode asks airport + terminal', pg.locator('#f-airport_code').count() == 1 and pg.locator('#f-airport_terminal').count() == 1 and '٣ ساعات' in pg.inner_text('#tf-meet'))
    pg.goto(U + '#/co/trip/t1/departures'); pg.wait_for_timeout(500)
    pg.click('[data-a=dep-open][data-trip]:not([data-id])'); pg.wait_for_timeout(300)
    pg.fill('#f-start', pg.evaluate("iso(addDays(TODAY, 40))")); pg.dispatch_event('#f-start', 'change'); pg.fill('#f-price', '9000'); pg.fill('#f-seats', '20')
    pg.click('[data-a=dep-save]'); pg.wait_for_timeout(300)
    ok('coach departure needs a meeting time', pg.locator('#dep-form .field.err #f-meet_time').count() == 1)
    pg.fill('#f-meet_time', '06:45'); pg.click('[data-a=dep-save]'); pg.wait_for_timeout(400)
    nd = pg.evaluate("db.departures.find(d => d.tripId === 't1' && d.start === iso(addDays(TODAY, 40)))")
    ok('coach departure saved with meeting time', nd['meetAt'].endswith('T06:45'), nd)
    pg.goto(U + '#/co/trip/t2/departures'); pg.wait_for_timeout(500)
    pg.click('[data-a=dep-open][data-trip]:not([data-id])'); pg.wait_for_timeout(300)
    st = pg.evaluate("iso(addDays(TODAY, 41))")
    pg.fill('#f-start', st); pg.dispatch_event('#f-start', 'change'); pg.fill('#f-price', '12000'); pg.fill('#f-seats', '20')
    pg.fill('#f-flight_time', '02:00'); pg.fill('#f-flight_no', 'ms 777'); pg.dispatch_event('#f-flight_time', 'input'); pg.wait_for_timeout(100)
    ok('flight: live hint shows airport arrival (previous day when needed)', 'يوم' in pg.inner_text('#arrive-hint') and '11:00' in pg.inner_text('#arrive-hint'), pg.inner_text('#arrive-hint'))
    pg.select_option('#f-arrive_h', '4'); pg.click('[data-a=dep-save]'); pg.wait_for_timeout(400)
    fd = pg.evaluate(f"db.departures.find(d => d.tripId === 't2' && d.start === '{st}')")
    ok('flight departure: flight time, number, arrival 4 h before', fd['flightAt'] == f'{st}T02:00' and fd['flightNo'] == 'MS 777' and fd['meetAt'].endswith('T22:00') and fd['meetAt'] < fd['flightAt'], fd)

    # ---------- reminders ----------
    login(pg, 'mariam')
    pg.evaluate(f"""tx(d => {{ const b = d.bookings.find(x => x.ref === '{ref}'); const dep = byId(d.departures, b.departureId); const now = new Date(); dep.start = iso(now); dep.meetAt = iso(now) + 'T' + String(Math.min(23, now.getHours() + 1)).padStart(2, '0') + ':30'; delete b.rem0; delete b.rem1; }})""")
    n = pg.evaluate("tx(d => runLocalReminders(d))")
    n2 = pg.evaluate("tx(d => runLocalReminders(d))")
    ok('reminder on the day is sent once', n >= 1 and n2 == 0, (n, n2))
    note = pg.evaluate(f"db.notifications.filter(x => x.link === '#/me/booking/{ref}').map(x => x.title.ar + ' | ' + x.body.ar).pop()")
    ok('reminder text has the meeting time and place', note and 'النهارده رحلتك' in note and 'التجمع الساعة' in note, note)
    pg.goto(U + '#/me'); pg.evaluate('render()'); pg.wait_for_timeout(600)
    ok('dashboard: trip-day card first, with map and directions', pg.evaluate("document.querySelector('#main').firstElementChild.querySelector('.trip-remind') !== null") and pg.locator('.trip-remind .map-box').count() == 1 and pg.locator('.trip-remind a[href*="google.com/maps/dir"]').count() == 1)
    pg.screenshot(path=SHOTS + '/reminder-dashboard.png')
    pg.evaluate(f"""tx(d => {{ const b = d.bookings.find(x => x.ref === '{ref}'); const dep = byId(d.departures, b.departureId); dep.start = iso(addDays(new Date(), 1)); }})""")
    pg.goto(U + '#/me/booking/' + ref); pg.wait_for_timeout(500)
    ok('booking page: "your trip is tomorrow" banner', 'رحلتك بكرة' in pg.inner_text('.trip-remind'))
    ctx.close()

    # ---------- maps wiring with a stand-in Leaflet ----------
    c2 = b.new_context(viewport={'width': 1360, 'height': 900}); c2.add_init_script(FAKE_LEAFLET); m2 = c2.new_page(); m2.on('pageerror', lambda e: err.append('fake ' + str(e)[:200]))
    m2.goto(U); m2.evaluate('localStorage.clear()'); m2.reload(); m2.wait_for_timeout(500)
    m2.goto(U + '#/trip/t1'); m2.wait_for_timeout(800)
    lf = m2.evaluate('window.__lf')
    stops = m2.locator('#route .map-stops li').count()
    ok('map: OpenStreetMap tiles, one pin per stop, dashed route, fitted', lf['tiles'] and 'tile.openstreetmap.org' in lf['tiles'][0] and len(lf['markers']) >= stops + 1 and lf['lines'] == 1 and lf['fit'] >= 1, {k: (v if k != 'markers' else len(v)) for k, v in lf.items() if k != 'clicks'})
    ok('app translations still work with Leaflet loaded (L clash check)', m2.evaluate("typeof L === 'function' && L({ ar: 'تمام', en: 'ok' }) === 'تمام'"))
    ok('map pin tooltips are escaped text', all('<' not in (mk.get('tip') or '') for mk in m2.evaluate('window.__lf.markers.map(m => ({ tip: m.tip }))')))
    login(m2, 'bahr'); m2.goto(U + '#/co/trip/t1/edit'); m2.wait_for_timeout(800)
    m2.evaluate("document.querySelector('.map-pick .map-box').__map._h.click({ latlng: { lat: 30.0611111, lng: 31.2466666 } })")
    ok('picker: clicking the map fills the coordinates', m2.eval_on_selector('[name=meet_lat]', 'e => e.value') == '30.061111' and m2.input_value('#f-meet_link') == '30.061111,31.246667')
    c2.close()

    # ---------- live mode: verify goes to the server ----------
    FAKE = """window.__calls = []; const q = () => { const o = { select: () => o, range: () => Promise.resolve({ data: [], error: null }), eq: () => o, update: () => o, insert: () => Promise.resolve({ error: null }) }; return o; };
    window.supabase = { createClient: () => ({ from: q, rpc: (n, a) => { window.__calls.push([n, a]); return Promise.resolve(n === 'verify_ticket' ? { data: { valid: true, ref: 'RH-2612-1', count: 2, lead: 'Romany M.', full: false, trip: { ar: 'رحلة تجربة' }, company: { ar: 'الفهد' }, start: '2026-12-20', end: '2026-12-22', status: 'confirmed' }, error: null } : { data: [], error: null }); },
      auth: { getSession: () => Promise.resolve({ data: { session: null } }), onAuthStateChange: () => ({ data: { subscription: {} } }) }, functions: { invoke: () => Promise.resolve({}) } }) };"""
    c3 = b.new_context(); c3.add_init_script(FAKE); m3 = c3.new_page()
    m3.goto(ROOT + '/index.html#/verify/RH-2612-1.abcdef0123456789ab'); m3.wait_for_timeout(1500)
    call = m3.evaluate("window.__calls.find(c => c[0] === 'verify_ticket')")
    ok('live: verify page asks the server with ref + token', call and call[1] == {'p_ref': 'RH-2612-1', 'p_token': 'abcdef0123456789ab'}, call)
    ok('live: server answer shown', 'حجز صحيح ومؤكد' in m3.inner_text('.vf-box') and 'Romany M.' in m3.inner_text('.vf-box'))
    c3.close()
    b.close()
print('errors:', err[:5]); print(f'{sum(res)}/{len(res)} passed')
