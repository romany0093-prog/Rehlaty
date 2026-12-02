"""'Exclusive offers for you' side drawer for travellers: slides out from the side on the home page and dashboard,
cycles through offers, slides back in and out again by itself, holds on hover, the × stops it for the visit; hidden for guests/companies and when there are no offers."""
import os
ROOT = os.environ.get('REHLATI_URL', 'file://' + os.path.abspath(os.path.join(os.path.dirname(__file__), '..', '..')))
CHROME = os.environ.get('CHROME', '/usr/bin/google-chrome')
from playwright.sync_api import sync_playwright
U = ROOT + '/index.html?demo=1'
res = []; err = []
def ok(n, c, x=''):
    res.append(bool(c)); print(('PASS ' if c else 'FAIL ') + n + (' :: ' + str(x) if x != '' else ''))
def login(pg, who):
    pg.evaluate("setSession(null)"); pg.goto(U + '#/login'); pg.wait_for_timeout(250); pg.click(f'[data-a=demo-login][data-e="{who}"]'); pg.wait_for_timeout(400)
cur = "document.querySelector('.ofc-slide.on').dataset.k"
with sync_playwright() as p:
    b = p.chromium.launch(executable_path=CHROME, args=['--no-sandbox'])
    for vw, size in {'desktop': (1440, 900), 'phone': (390, 844)}.items():
        ctx = b.new_context(viewport={'width': size[0], 'height': size[1]}, permissions=['clipboard-read', 'clipboard-write'])
        pg = ctx.new_page(); pg.on('pageerror', lambda e: err.append(str(e)[:160]))
        pg.goto(U); pg.evaluate('localStorage.clear(); sessionStorage.clear()'); pg.reload(); pg.wait_for_timeout(2400)
        ok(f'{vw}: visitors who are not signed in get the drawer too', pg.locator('.ofd').count() == 1 and pg.locator('.ofc.in').count() == 1 and pg.locator('.camp').count() >= 1)
        pg.evaluate('sessionStorage.clear()')
        login(pg, 'mariam')
        ok(f'{vw}: dashboard no longer has the big block', pg.locator('.cust-offers').count() == 0)
        pg.mouse.move(5, 5); pg.goto(U + '#/'); pg.wait_for_timeout(300)
        ok(f'{vw}: card waits a moment before appearing', pg.locator('.ofc.in').count() == 0 and pg.locator('.ofc').count() == 1)
        pg.wait_for_timeout(2000)
        ok(f'{vw}: card slides in', pg.locator('.ofc.in').count() == 1 and pg.evaluate("getComputedStyle(document.querySelector('.ofc')).opacity") == '1')
        ok(f'{vw}: titled "عروض حصرية ليك"', pg.inner_text('.ofc-h b') == 'عروض حصرية ليك')
        bb = pg.locator('.ofc').bounding_box()
        if vw == 'desktop':
            ok('desktop home: card in the top corner under the header', 84 <= bb['y'] <= 130 and bb['x'] < 60, bb)
        else:
            ok('phone: card in the bottom corner, inside the screen', bb['y'] + bb['height'] <= size[1] - 10 and bb['x'] >= 0 and bb['x'] + bb['width'] <= size[0], bb)
        if vw == 'phone':
            tb = pg.locator('.tabbar').bounding_box(); ok('phone: card sits above the tab bar', bb['y'] + bb['height'] <= tb['y'], (bb, tb))
        ok(f'{vw}: home page back to its normal order (hero first)', pg.evaluate("document.querySelector('#main').firstElementChild.className.split(' ')[0]") == 'hero')
        n = pg.locator('.ofc-slide').count()
        ok(f'{vw}: seasonal offers and promo codes in the card', n >= 3 and pg.locator('.ofc-promo').count() >= 1, n)
        ok(f'{vw}: counter reads 1 / n', pg.inner_text('.ofc-n') == f'1 / {n}', pg.inner_text('.ofc-n'))
        pg.wait_for_timeout(4800)
        ok(f'{vw}: rotates to the next offer by itself', pg.evaluate(cur) == '1' and pg.inner_text('.ofc-n') == f'2 / {n}')
        ok(f'{vw}: only the shown offer is reachable (others inert)', pg.locator('.ofc-slide[inert]').count() == n - 1)
        if vw == 'desktop':
            pg.hover('.ofc'); pg.wait_for_timeout(5000)
            ok('desktop: pauses while the mouse is on it', pg.evaluate(cur) == '1')
            pg.wait_for_timeout(16000); ok('desktop: stays open while the mouse is on it', pg.locator('.ofd.open').count() == 1)
        else:
            pass  # phones: no hover; taps must not pause the rotation
        pg.mouse.move(5, 5)
        pg.click('.ofc-dots button[data-k="%d"]' % (n - 1)); pg.wait_for_timeout(700)
        ok(f'{vw}: dots jump to an offer', pg.evaluate(cur) == str(n - 1))
        pg.locator('.ofc-slide.on [data-a=copy-code]').click(); pg.wait_for_timeout(300)
        code = pg.locator('.ofc-slide.on [data-a=copy-code]').get_attribute('data-code')
        ok(f'{vw}: copy-code copies the promo code', pg.evaluate('navigator.clipboard.readText()') == code)
        pg.click('[data-a=ofc-close]'); pg.wait_for_timeout(900)
        off = pg.evaluate("(()=>{const r=document.querySelector('.ofc').getBoundingClientRect();return r.right<=1||r.left>=innerWidth-1})()")
        ok(f'{vw}: × slides the card back into the side, the tab stays', pg.locator('.ofd.open').count() == 0 and off and pg.locator('.ofd-tab').is_visible() and pg.locator('.ofc[inert]').count() == 1)
        pg.goto(U + '#/me'); pg.wait_for_timeout(2400)
        ok(f'{vw}: no automatic opening for the rest of the visit (dashboard too)', pg.locator('.ofd.open').count() == 0 and pg.locator('.ofd-tab').is_visible())
        pg.click('.ofd-tab'); pg.wait_for_timeout(900)
        ok(f'{vw}: the side tab opens the card again', pg.locator('.ofc.in').count() == 1 and pg.get_attribute('.ofd-tab', 'aria-expanded') == 'true')
        pg.evaluate('sessionStorage.clear()')
        pg.goto(U + '#/trips'); pg.wait_for_timeout(500)
        ok(f'{vw}: not shown on other pages', pg.locator('.ofd, .ofc').count() == 0)
        pg.goto(U + '#/'); pg.wait_for_timeout(2400)
        pg.locator('.ofc-slide.on').first.wait_for()
        if pg.evaluate("document.querySelector('.ofc-slide.on').tagName") == 'A':
            pg.click('.ofc-slide.on'); pg.wait_for_timeout(400); ok(f'{vw}: offer opens its trips', '#/trips?offer=' in pg.url, pg.url)
        else:
            pg.evaluate("ofcGo(0)"); pg.wait_for_timeout(700); pg.click('.ofc-slide.on .btn'); pg.wait_for_timeout(400); ok(f'{vw}: offer opens its trips', '#/trips?offer=' in pg.url, pg.url)
        ok(f'{vw}: no sideways scroll', pg.evaluate('document.documentElement.scrollWidth') <= size[0] + 1)
        login(pg, 'bahr'); pg.goto(U + '#/'); pg.wait_for_timeout(2400)
        ok(f'{vw}: companies don\'t get the card', pg.locator('.ofd, .ofc').count() == 0)
        login(pg, 'mariam'); pg.evaluate("sessionStorage.clear(); tx(d => { d.settings.campaigns = []; d.settings.offers = []; }); render()"); pg.wait_for_timeout(2400)
        ok(f'{vw}: no offers → no card', pg.locator('.ofd, .ofc').count() == 0)
        ctx.close()
    # the drawer goes back into the side by itself and comes out again later with another offer
    pg = b.new_page(viewport={'width': 1366, 'height': 768}); pg.goto(U); pg.evaluate('localStorage.clear(); sessionStorage.clear()'); pg.reload(); pg.wait_for_timeout(300)
    login(pg, 'mariam'); pg.mouse.move(700, 700); pg.goto(U + '#/'); pg.wait_for_timeout(2600)
    first = pg.evaluate(cur); ok('auto: opens by itself', pg.locator('.ofd.open').count() == 1)
    pg.wait_for_timeout(15000); ok('auto: still open after 15 s', pg.locator('.ofd.open').count() == 1)
    pg.wait_for_timeout(5600)
    ok('auto: slides back into the side after a while, the tab stays', pg.locator('.ofd.open').count() == 0 and pg.locator('.ofd-tab').is_visible())
    tab = pg.locator('.ofd-tab').bounding_box(); ok('auto: closed tab sits on the screen edge', tab['x'] <= 1, tab)
    pg.wait_for_timeout(15000); ok('auto: still closed after 15 s', pg.locator('.ofd.open').count() == 0)
    pg.wait_for_timeout(5600)
    ok('auto: comes out again 20 s later', pg.locator('.ofd.open').count() == 1)
    pg.click('.ofd-tab'); pg.wait_for_timeout(20800)
    ok('auto: closing from the tab does not stop the cycle', pg.locator('.ofd.open').count() == 1)
    pg.close()
    # 'reduce motion' turned on in the system: it still opens and closes every 20 s
    ctx = b.new_context(viewport={'width': 1366, 'height': 768}, reduced_motion='reduce'); pg = ctx.new_page(); pg.goto(U); pg.evaluate('localStorage.clear(); sessionStorage.clear()'); pg.reload(); pg.wait_for_timeout(2400)
    ok('reduced motion: opens by itself', pg.locator('.ofd.open').count() == 1)
    pg.wait_for_timeout(20600); ok('reduced motion: closes by itself after 20 s', pg.locator('.ofd.open').count() == 0)
    ctx.close()
    # desktop: never covers the headline, search box or plan link, at common laptop sizes
    COVER = """(c)=>{const out=[];for(const sel of ['.hero h1','.hero .lead','.hero-kicker','form.ticket','.hero-plan']){const el=document.querySelector(sel);if(!el)continue;const r=document.createRange();r.selectNodeContents(el);const rects=sel==='form.ticket'?[el.getBoundingClientRect()]:[...r.getClientRects()];if(rects.some(x=>!(x.right<=c.x||x.left>=c.x+c.width||x.bottom<=c.y||x.top>=c.y+c.height)))out.push(sel)}return out}"""
    bad = {}
    for w, h in [(1024, 700), (1280, 800), (1366, 768), (1440, 900), (1920, 1080)]:
        pg = b.new_page(viewport={'width': w, 'height': h}); pg.goto(U); pg.evaluate('localStorage.clear(); sessionStorage.clear()'); pg.reload(); pg.wait_for_timeout(300)
        login(pg, 'mariam'); pg.mouse.move(5, 5); pg.goto(U + '#/'); pg.wait_for_timeout(2500)
        hit = pg.evaluate(COVER, pg.locator('.ofc').bounding_box())
        if hit: bad[f'{w}x{h}'] = hit
        if (w, h) == (1366, 768):
            pg.focus('#hs-dest'); pg.wait_for_timeout(450); away = pg.evaluate("getComputedStyle(document.querySelector('.ofd')).opacity")
            pg.locator('#hs-dest').blur(); pg.wait_for_timeout(450); back = pg.evaluate("getComputedStyle(document.querySelector('.ofd')).opacity")
            ok('card steps aside while the search box is in use, then returns', away == '0' and back == '1', (away, back))
        pg.close()
    ok('desktop: card never covers the hero headline, search or plan link', not bad, bad)
    b.close()
print('errors:', err[:5]); print(f'{sum(res)}/{len(res)} passed')
