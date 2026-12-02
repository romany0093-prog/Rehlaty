/* =========================================================================
   Travel U (formerly Travel U / رحلاتي / Rehlati): Multi-vendor tourism marketplace (single-file prototype)
   Architecture (mirrors the target Next.js + Prisma design):
     1. Base: i18n (tr), formatting, icons, destination artwork
     2. Seed: realistic Egyptian demo data
     3. Data layer (store.js equivalent): transactional DB in localStorage,
        repositories, booking/payment/refund services, RBAC guards
     4. UI kit: toasts, modals, tables, charts, forms
     5. Views: public site, checkout, customer / company / admin dashboards
     6. Router: hash-based, role-guarded
   Everything below runs in the browser. There is NO real server, database,
   authentication or payment gateway in this file — see README.
   ========================================================================= */
'use strict';

/* ---------- 1. i18n ---------- */
const LANG_KEY = 'rehlati_lang';
let LANG = (() => { try { return localStorage.getItem(LANG_KEY) || 'ar'; } catch (e) { return 'ar'; } })();
/** tr(ar, en): every UI string goes through here, so a translation file can replace it later. */
const tr = (ar, en) => (LANG === 'en' && en ? en : ar);
/** L(obj): pick a bilingual data field {ar, en}. */
const L = (o) => (o == null ? '' : typeof o === 'string' ? o : (LANG === 'en' ? (o.en || o.ar) : (o.ar || o.en)) || '');
function applyLang() {
  document.documentElement.lang = LANG;
  document.documentElement.dir = LANG === 'ar' ? 'rtl' : 'ltr';
}
applyLang();

/* ---------- formatting ---------- */
const TODAY = (() => { const d = new Date(); d.setHours(0, 0, 0, 0); return d; })();
const iso = (d) => { const x = new Date(d); return x.getFullYear() + '-' + String(x.getMonth() + 1).padStart(2, '0') + '-' + String(x.getDate()).padStart(2, '0'); };
const addDays = (d, n) => { const x = new Date(d); x.setDate(x.getDate() + n); return x; };
const daysBetween = (a, b) => Math.round((new Date(b) - new Date(a)) / 864e5);
const locale = () => (LANG === 'ar' ? 'ar-EG-u-nu-latn' : 'en-GB');
const fmtN = (n) => new Intl.NumberFormat('en-US').format(Math.round(n || 0));
const money = (n) => (LANG === 'ar' ? fmtN(n) + ' ج.م' : 'EGP ' + fmtN(n));
const fmtD = (d, o) => d ? new Intl.DateTimeFormat(locale(), o || { day: 'numeric', month: 'short', year: 'numeric' }).format(new Date(d)) : '—';
const fmtDS = (d) => fmtD(d, { day: 'numeric', month: 'short' });
const fmtDT = (d) => fmtD(d, { day: 'numeric', month: 'short', hour: '2-digit', minute: '2-digit' });
const ago = (d) => {
  const m = Math.round((Date.now() - new Date(d)) / 6e4);
  if (m < 1) return tr('الآن', 'just now');
  if (m < 60) return tr(`منذ ${m} دقيقة`, `${m} min ago`);
  const h = Math.round(m / 60); if (h < 24) return tr(`منذ ${h} ساعة`, `${h} h ago`);
  const dd = Math.round(h / 24); if (dd < 30) return tr(`منذ ${dd} يوم`, `${dd} d ago`);
  return fmtD(d);
};
const nightsLabel = (days) => days <= 1 ? tr('يوم واحد', '1 day') : tr(`${days} أيام / ${days - 1} ليالٍ`, `${days} days / ${days - 1} nights`);
/* ---------- Travel U brand ----------
   Wordmark "TRAVEL" + the U mark (U, orbit swoosh, gold compass needle, plane), redrawn as vectors from
   the supplied logo artwork. Text is converted to outlines, so no font is needed and it prints the same
   everywhere. Colours come from CSS custom properties, so one mark serves light, dark and mono backgrounds. */
const BRAND = { name: 'Travel U', tagline: 'Your Choice. Your Journey.' };
const BRAND_WORD = 'M256.8 395.1V454.1H176.8V697H103.3V454.1H23.3V395.1ZM462.8 697 400 583H382.4V697H308.8V395.1H432.2Q467.9 395.1 493.1 407.6Q518.2 420.1 530.7 441.8Q543.2 463.5 543.2 490.2Q543.2 520.3 526.2 543.9Q509.2 567.6 476.1 577.5L545.8 697ZM382.4 531H428Q448.2 531 458.3 521.1Q468.4 511.2 468.4 493.2Q468.4 476 458.3 466.1Q448.2 456.2 428 456.2H382.4ZM792.2 643.7H679.5L661.4 697H584.5L693.7 395.1H778.8L888 697H810.2ZM773.2 586.9 735.8 476.4 698.9 586.9ZM1219.6 395.1 1112.5 697H1020.5L913.4 395.1H991.7L1066.5 623L1141.8 395.1ZM1338.7 454.1V515.1H1437.2V571.9H1338.7V638.1H1450.1V697H1265.2V395.1H1450.1V454.1ZM1586.4 640.2H1682.7V697H1512.8V395.1H1586.4Z';
const BRAND_TAG = 'M88.5 -104.2 54 -37.8V0H36.9V-37.8L2.2 -104.2H21.3L45.4 -53.1L69.6 -104.2ZM97.2 -41.4Q97.2 -54 102.8 -63.8Q108.3 -73.5 117.9 -78.8Q127.5 -84 139.3 -84Q151.2 -84 160.8 -78.8Q170.4 -73.5 175.9 -63.8Q181.5 -54 181.5 -41.4Q181.5 -28.8 175.8 -19Q170.1 -9.3 160.3 -4Q150.4 1.3 138.6 1.3Q126.9 1.3 117.5 -4Q108 -9.3 102.6 -19Q97.2 -28.6 97.2 -41.4ZM163.9 -41.4Q163.9 -50.4 160.5 -56.6Q157.1 -62.8 151.4 -66Q145.7 -69.1 139.1 -69.1Q132.4 -69.1 126.8 -66Q121.2 -62.8 117.9 -56.6Q114.6 -50.4 114.6 -41.4Q114.6 -28.1 121.4 -20.8Q128.2 -13.5 138.6 -13.5Q145.2 -13.5 151 -16.6Q156.8 -19.8 160.3 -26.1Q163.9 -32.4 163.9 -41.4ZM274 -82.6V0H256.9V-9.8Q252.9 -4.6 246.4 -1.7Q239.8 1.2 232.5 1.2Q222.8 1.2 215 -2.8Q207.3 -6.9 202.9 -14.8Q198.4 -22.8 198.4 -34V-82.6H215.4V-36.6Q215.4 -25.5 220.9 -19.6Q226.5 -13.7 236.1 -13.7Q245.7 -13.7 251.3 -19.6Q256.9 -25.5 256.9 -36.6V-82.6ZM339.1 -84V-66.3H334.8Q324.7 -66.3 319.6 -61.2Q314.4 -56.1 314.4 -43.5V0H297.3V-82.6H314.4V-70.6Q318.1 -77 324.4 -80.5Q330.6 -84 339.1 -84ZM442.9 -105.6Q459.6 -105.6 472.6 -97.4Q485.5 -89.2 491.4 -74.2H470.8Q466.8 -82.5 459.6 -86.5Q452.4 -90.6 442.9 -90.6Q432.6 -90.6 424.5 -85.9Q416.4 -81.3 411.8 -72.6Q407.2 -63.9 407.2 -52.4Q407.2 -40.8 411.8 -32.1Q416.4 -23.4 424.5 -18.7Q432.6 -13.9 442.9 -13.9Q452.4 -13.9 459.6 -18Q466.8 -22.1 470.8 -30.3H491.4Q485.5 -15.3 472.6 -7.2Q459.6 0.9 442.9 0.9Q428.2 0.9 416.1 -5.9Q403.9 -12.8 396.8 -24.9Q389.7 -37 389.7 -52.4Q389.7 -67.6 396.8 -79.8Q403.9 -92 416.2 -98.8Q428.4 -105.6 442.9 -105.6ZM587.7 -48.8V0H570.8V-46.2Q570.8 -57.3 565.2 -63.2Q559.6 -69.1 550 -69.1Q540.4 -69.1 534.8 -63.2Q529.2 -57.3 529.2 -46.2V0H512.1V-111H529.2V-73Q533.5 -78.3 540.2 -81.2Q546.9 -84 554.8 -84Q564.3 -84 571.7 -79.9Q579.1 -75.9 583.4 -67.9Q587.7 -60 587.7 -48.8ZM604.6 -41.4Q604.6 -54 610.2 -63.8Q615.7 -73.5 625.3 -78.8Q634.9 -84 646.8 -84Q658.6 -84 668.2 -78.8Q677.8 -73.5 683.4 -63.8Q688.9 -54 688.9 -41.4Q688.9 -28.8 683.2 -19Q677.5 -9.3 667.7 -4Q657.9 1.3 646 1.3Q634.3 1.3 624.9 -4Q615.4 -9.3 610 -19Q604.6 -28.6 604.6 -41.4ZM671.4 -41.4Q671.4 -50.4 667.9 -56.6Q664.5 -62.8 658.8 -66Q653.1 -69.1 646.5 -69.1Q639.9 -69.1 634.3 -66Q628.6 -62.8 625.3 -56.6Q622 -50.4 622 -41.4Q622 -28.1 628.9 -20.8Q635.7 -13.5 646 -13.5Q652.6 -13.5 658.4 -16.6Q664.2 -19.8 667.8 -26.1Q671.4 -32.4 671.4 -41.4ZM704.4 -104.5Q704.4 -109.2 707.5 -112.3Q710.7 -115.5 715.4 -115.5Q719.9 -115.5 723 -112.3Q726.1 -109.2 726.1 -104.5Q726.1 -99.9 723 -96.8Q719.9 -93.6 715.4 -93.6Q710.7 -93.6 707.5 -96.8Q704.4 -99.9 704.4 -104.5ZM723.8 -82.6V0H706.6V-82.6ZM781.8 -84Q796.8 -84 806.6 -76.9Q816.5 -69.8 819.9 -56.5H801.5Q799.2 -62.7 794.2 -66.1Q789.3 -69.6 781.8 -69.6Q771.3 -69.6 765.1 -62.2Q758.9 -54.8 758.9 -41.4Q758.9 -28.1 765.1 -20.6Q771.3 -13 781.8 -13Q796.6 -13 801.5 -26.1H819.9Q816.3 -13.5 806.4 -6.1Q796.5 1.3 781.8 1.3Q770 1.3 760.8 -4Q751.6 -9.3 746.5 -19Q741.3 -28.6 741.3 -41.4Q741.3 -54.1 746.5 -63.8Q751.6 -73.5 760.8 -78.8Q770 -84 781.8 -84ZM912.9 -34.9H849.8Q850.5 -25.1 857.1 -19.1Q863.7 -13 873.3 -13Q887.1 -13 892.8 -24.6H911.2Q907.5 -13.2 897.7 -5.9Q887.9 1.3 873.3 1.3Q861.5 1.3 852.1 -4Q842.7 -9.3 837.4 -19Q832 -28.6 832 -41.4Q832 -54.1 837.2 -63.8Q842.4 -73.5 851.8 -78.8Q861.1 -84 873.3 -84Q885 -84 894.1 -78.9Q903.3 -73.8 908.4 -64.6Q913.5 -55.4 913.5 -43.4Q913.5 -38.7 912.9 -34.9ZM895.6 -48.8Q895.5 -58.2 888.9 -63.9Q882.3 -69.6 872.5 -69.6Q863.7 -69.6 857.4 -64Q851.1 -58.3 849.9 -48.8ZM927 -9.9Q927 -14.5 930.1 -17.7Q933.3 -20.8 937.9 -20.8Q942.4 -20.8 945.6 -17.7Q948.8 -14.5 948.8 -9.9Q948.8 -5.2 945.6 -2.1Q942.4 1.1 937.9 1.1Q933.3 1.1 930.1 -2.1Q927 -5.2 927 -9.9ZM1084.9 -104.2 1050.4 -37.8V0H1033.3V-37.8L998.7 -104.2H1017.7L1041.9 -53.1L1066 -104.2ZM1093.6 -41.4Q1093.6 -54 1099.2 -63.8Q1104.7 -73.5 1114.3 -78.8Q1123.9 -84 1135.8 -84Q1147.6 -84 1157.2 -78.8Q1166.8 -73.5 1172.4 -63.8Q1177.9 -54 1177.9 -41.4Q1177.9 -28.8 1172.2 -19Q1166.5 -9.3 1156.7 -4Q1146.9 1.3 1135 1.3Q1123.3 1.3 1113.9 -4Q1104.4 -9.3 1099 -19Q1093.6 -28.6 1093.6 -41.4ZM1160.4 -41.4Q1160.4 -50.4 1156.9 -56.6Q1153.5 -62.8 1147.8 -66Q1142.1 -69.1 1135.5 -69.1Q1128.9 -69.1 1123.3 -66Q1117.6 -62.8 1114.3 -56.6Q1111 -50.4 1111 -41.4Q1111 -28.1 1117.9 -20.8Q1124.7 -13.5 1135 -13.5Q1141.6 -13.5 1147.4 -16.6Q1153.2 -19.8 1156.8 -26.1Q1160.4 -32.4 1160.4 -41.4ZM1270.5 -82.6V0H1253.4V-9.8Q1249.3 -4.6 1242.8 -1.7Q1236.3 1.2 1228.9 1.2Q1219.2 1.2 1211.5 -2.8Q1203.7 -6.9 1199.3 -14.8Q1194.9 -22.8 1194.9 -34V-82.6H1211.8V-36.6Q1211.8 -25.5 1217.4 -19.6Q1222.9 -13.7 1232.5 -13.7Q1242.1 -13.7 1247.8 -19.6Q1253.4 -25.5 1253.4 -36.6V-82.6ZM1335.6 -84V-66.3H1331.2Q1321.2 -66.3 1316 -61.2Q1310.8 -56.1 1310.8 -43.5V0H1293.7V-82.6H1310.8V-70.6Q1314.6 -77 1320.8 -80.5Q1327 -84 1335.6 -84ZM1448.7 -104.2V-29.1Q1448.7 -15.1 1440.2 -7Q1431.7 1.1 1417.9 1.1Q1404.1 1.1 1395.7 -7Q1387.2 -15.1 1387.2 -29.1H1404.4Q1404.6 -22.2 1408 -18.1Q1411.3 -14.1 1417.9 -14.1Q1424.5 -14.1 1428 -18.2Q1431.4 -22.3 1431.4 -29.1V-104.2ZM1471.6 -41.4Q1471.6 -54 1477.2 -63.8Q1482.7 -73.5 1492.3 -78.8Q1501.9 -84 1513.8 -84Q1525.6 -84 1535.2 -78.8Q1544.8 -73.5 1550.4 -63.8Q1555.9 -54 1555.9 -41.4Q1555.9 -28.8 1550.2 -19Q1544.5 -9.3 1534.7 -4Q1524.9 1.3 1513 1.3Q1501.3 1.3 1491.9 -4Q1482.4 -9.3 1477 -19Q1471.6 -28.6 1471.6 -41.4ZM1538.4 -41.4Q1538.4 -50.4 1534.9 -56.6Q1531.5 -62.8 1525.8 -66Q1520.1 -69.1 1513.5 -69.1Q1506.9 -69.1 1501.3 -66Q1495.6 -62.8 1492.3 -56.6Q1489 -50.4 1489 -41.4Q1489 -28.1 1495.9 -20.8Q1502.7 -13.5 1513 -13.5Q1519.6 -13.5 1525.4 -16.6Q1531.2 -19.8 1534.8 -26.1Q1538.4 -32.4 1538.4 -41.4ZM1648.5 -82.6V0H1631.4V-9.8Q1627.3 -4.6 1620.8 -1.7Q1614.3 1.2 1606.9 1.2Q1597.2 1.2 1589.5 -2.8Q1581.7 -6.9 1577.3 -14.8Q1572.9 -22.8 1572.9 -34V-82.6H1589.8V-36.6Q1589.8 -25.5 1595.4 -19.6Q1600.9 -13.7 1610.5 -13.7Q1620.1 -13.7 1625.8 -19.6Q1631.4 -25.5 1631.4 -36.6V-82.6ZM1713.6 -84V-66.3H1709.2Q1699.2 -66.3 1694 -61.2Q1688.8 -56.1 1688.8 -43.5V0H1671.7V-82.6H1688.8V-70.6Q1692.6 -77 1698.8 -80.5Q1705 -84 1713.6 -84ZM1805.7 -48.8V0H1788.7V-46.2Q1788.7 -57.3 1783.2 -63.2Q1777.6 -69.1 1768 -69.1Q1758.4 -69.1 1752.8 -63.2Q1747.2 -57.3 1747.2 -46.2V0H1730.1V-82.6H1747.2V-73.2Q1751.4 -78.3 1757.9 -81.2Q1764.4 -84 1771.8 -84Q1781.5 -84 1789.3 -79.9Q1797 -75.9 1801.3 -67.9Q1805.7 -60 1805.7 -48.8ZM1903.3 -34.9H1840.2Q1840.9 -25.1 1847.5 -19.1Q1854.1 -13 1863.7 -13Q1877.5 -13 1883.2 -24.6H1901.7Q1897.9 -13.2 1888.1 -5.9Q1878.3 1.3 1863.7 1.3Q1851.9 1.3 1842.5 -4Q1833.1 -9.3 1827.8 -19Q1822.5 -28.6 1822.5 -41.4Q1822.5 -54.1 1827.7 -63.8Q1832.8 -73.5 1842.2 -78.8Q1851.6 -84 1863.7 -84Q1875.4 -84 1884.6 -78.9Q1893.7 -73.8 1898.8 -64.6Q1903.9 -55.4 1903.9 -43.4Q1903.9 -38.7 1903.3 -34.9ZM1886.1 -48.8Q1885.9 -58.2 1879.3 -63.9Q1872.7 -69.6 1863 -69.6Q1854.1 -69.6 1847.8 -64Q1841.5 -58.3 1840.3 -48.8ZM1995.9 -82.6 1945.2 38.9H1927.5L1944.3 -1.3L1911.7 -82.6H1930.8L1954 -19.6L1978.2 -82.6ZM2005.5 -9.9Q2005.5 -14.5 2008.6 -17.7Q2011.8 -20.8 2016.4 -20.8Q2020.9 -20.8 2024.1 -17.7Q2027.2 -14.5 2027.2 -9.9Q2027.2 -5.2 2024.1 -2.1Q2020.9 1.1 2016.4 1.1Q2011.8 1.1 2008.6 -2.1Q2005.5 -5.2 2005.5 -9.9Z';
let brandSeq = 0;
/** the U mark only (800 x 760 drawing space); `uid` keeps the mask id unique on the page */
const brandMarkInner = (uid) => `<defs><mask id="${uid}" maskUnits="userSpaceOnUse" x="0" y="0" width="800" height="760"><rect width="800" height="760" fill="#fff"/><path d="M505 142C340 196 74 330 56 474C48 538 78 580 122 598C104 566 102 512 138 466C220 362 382 240 505 142Z" fill="#000" stroke="#000" stroke-width="30" stroke-linejoin="round"/><path d="M486 254L366 429L150 632L320 387Z" fill="#000" stroke="#000" stroke-width="30" stroke-linejoin="round"/><path d="M508 486C452 584 376 646 258 698" fill="none" stroke="#000" stroke-width="14" stroke-linecap="round"/></mask></defs><path d="M105 148C152 148 187 178 187 222V468C187 566 250 611 342 611C450 611 515 560 515 468V300C515 270 545 256 597 254V468C597 610 488 693 342 693C200 693 105 610 105 468Z" style="fill:var(--ut-navy,#1E3F5B)" mask="url(#${uid})"/><path d="M505 142C340 196 74 330 56 474C48 538 78 580 122 598C104 566 102 512 138 466C220 362 382 240 505 142Z" style="fill:var(--ut-navy,#1E3F5B)"/><path d="M486 254L320 387L150 632Z" style="fill:var(--ut-gold-1,#C9A55E)"/><path d="M486 254L366 429L150 632Z" style="fill:var(--ut-gold-2,#A8873F)"/><circle cx="343" cy="408" r="16" style="fill:var(--ut-cream,#F4ECDC)"/><circle cx="512" cy="214" r="18" style="fill:var(--ut-gold-1,#C9A55E)"/><path d="M0 -12C1.2 -12 1.7 -10.6 1.7 -9V-3.2L10.5 2V4.2L1.7 1.6V7L4.2 9V10.6L0 9.6L-4.2 10.6V9L-1.7 7V1.6L-10.5 4.2V2L-1.7 -3.2V-9C-1.7 -10.6 -1.2 -12 0 -12Z" transform="translate(592 112) rotate(58) scale(5.6)" style="fill:var(--ut-navy,#1E3F5B)"/>`;
/** the U symbol on its own (app icon, small badges, ticket emboss) */
const brandT = (cls) => `<svg class="ut-t ${cls || ''}" viewBox="40 60 640 650" aria-hidden="true" focusable="false">${brandMarkInner('utm' + (++brandSeq))}</svg>`;
/* variant: '' (light background) | 'dark' (reversed) | 'mono' (single colour = currentColor) */
const brandLogo = (opts) => {
  const o = opts || {}, t = !!o.tagline, vb = t ? '0 325 2084 609' : '0 325 2084 387';
  const h = vb.split(' ').map(Number); const em = (1.25 * h[3] / 387).toFixed(3);
  return `<span class="ut-logo ${o.variant ? 'ut-' + o.variant : ''} ${o.cls || ''}" dir="ltr"><span class="ut-word"><svg viewBox="${vb}" style="height:${em}em;width:auto" role="img" aria-label="${BRAND.name}${t ? ' – ' + BRAND.tagline : ''}" focusable="false"><path d="${BRAND_WORD}" style="fill:var(--ut-navy,#1E3F5B);stroke:var(--ut-navy,#1E3F5B)" stroke-width="26" stroke-linejoin="round"/><g transform="translate(1687.7 292.2) scale(0.6)">${brandMarkInner('utm' + (++brandSeq))}</g>${t ? `<g transform="translate(12 894.6) scale(1.0144)"><path d="${BRAND_TAG}" style="fill:var(--ut-tag,var(--ut-navy,#1E3F5B))"/></g>` : ''}</svg></span></span>`;
};
const esc = (s) => String(s == null ? '' : s).replace(/[&<>"']/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));
const uid = (p) => p + '_' + Math.random().toString(36).slice(2, 9) + Date.now().toString(36).slice(-3);
const initials = (n) => String(n || '?').trim().split(/\s+/).slice(0, 2).map((w) => w[0]).join('');
const clamp = (n, a, b) => Math.max(a, Math.min(b, n));
const avg = (arr) => (arr.length ? arr.reduce((a, b) => a + b, 0) / arr.length : 0);
const sum = (arr, f) => arr.reduce((a, x) => a + (f ? f(x) : x), 0);
const r1 = (n) => (Math.round(n * 10) / 10).toFixed(1);

/* ---------- icons (inline SVG, lucide-style) ---------- */
const IC = {
  search: '<circle cx="11" cy="11" r="7"/><path d="m20 20-3.5-3.5"/>',
  pin: '<path d="M12 21s-7-6.2-7-11.5A7 7 0 0 1 19 9.5C19 14.8 12 21 12 21z"/><circle cx="12" cy="9.5" r="2.5"/>',
  cal: '<rect x="3" y="5" width="18" height="16" rx="2"/><path d="M3 10h18M8 3v4M16 3v4"/>',
  clock: '<circle cx="12" cy="12" r="9"/><path d="M12 7v5l3 2"/>',
  users: '<circle cx="9" cy="8" r="3.5"/><path d="M2.5 20a6.5 6.5 0 0 1 13 0"/><path d="M16 4.5a3.5 3.5 0 0 1 0 7M21.5 20a6.5 6.5 0 0 0-4-6"/>',
  user: '<circle cx="12" cy="8" r="4"/><path d="M4 21a8 8 0 0 1 16 0"/>',
  heart: '<path d="M12 20s-7.5-4.6-9.2-9.3C1.6 7.3 4 4 7.4 4c2 0 3.6 1.2 4.6 2.7C13 5.2 14.6 4 16.6 4 20 4 22.4 7.3 21.2 10.7 19.5 15.4 12 20 12 20z"/>',
  star: '<path d="m12 3 2.7 5.6 6.1.9-4.4 4.3 1 6.1L12 17l-5.4 2.9 1-6.1L3.2 9.5l6.1-.9z"/>',
  bell: '<path d="M6 16V11a6 6 0 0 1 12 0v5l2 2H4z"/><path d="M10 20a2 2 0 0 0 4 0"/>',
  menu: '<path d="M4 7h16M4 12h16M4 17h16"/>',
  x: '<path d="M6 6l12 12M18 6 6 18"/>',
  check: '<path d="m5 12.5 4.5 4.5L19 7.5"/>',
  minus: '<path d="M5 12h14"/>',
  plus: '<path d="M12 5v14M5 12h14"/>',
  bus: '<rect x="4" y="3" width="16" height="15" rx="3"/><path d="M4 11h16M8 21v-3M16 21v-3"/><circle cx="8" cy="14.5" r=".6"/><circle cx="16" cy="14.5" r=".6"/>',
  bed: '<path d="M3 18V7M21 18v-5a3 3 0 0 0-3-3h-7v8M3 14h18"/><circle cx="7" cy="11" r="2"/>',
  shield: '<path d="M12 3 4 6v6c0 4.5 3.4 8 8 9 4.6-1 8-4.5 8-9V6z"/><path d="m9 12 2 2 4-4"/>',
  card: '<rect x="2.5" y="5" width="19" height="14" rx="2.5"/><path d="M2.5 10h19M6 15h4"/>',
  wallet: '<path d="M19 7V5a2 2 0 0 0-2-2H5a2 2 0 0 0-2 2v14a2 2 0 0 0 2 2h14a2 2 0 0 0 2-2v-3"/><path d="M21 8h-6a3 3 0 0 0 0 6h6z"/>',
  home: '<path d="M3 11 12 4l9 7"/><path d="M5 10v10h14V10"/>',
  grid: '<rect x="3" y="3" width="7" height="7" rx="1.5"/><rect x="14" y="3" width="7" height="7" rx="1.5"/><rect x="3" y="14" width="7" height="7" rx="1.5"/><rect x="14" y="14" width="7" height="7" rx="1.5"/>',
  map: '<path d="M9 4 3 6v14l6-2 6 2 6-2V4l-6 2z"/><path d="M9 4v14M15 6v14"/>',
  ticket: '<path d="M3 8a2 2 0 0 0 2-2h14a2 2 0 0 0 2 2v2a2 2 0 0 0 0 4v2a2 2 0 0 0-2 2H5a2 2 0 0 0-2-2v-2a2 2 0 0 0 0-4z"/><path d="M13 6v2M13 11v2M13 16v2"/>',
  money: '<rect x="2.5" y="6" width="19" height="12" rx="2"/><circle cx="12" cy="12" r="2.5"/><path d="M6 9v.01M18 15v.01"/>',
  chart: '<path d="M4 20V10M10 20V4M16 20v-7M22 20H2"/>',
  building: '<rect x="4" y="3" width="16" height="18" rx="1.5"/><path d="M9 7h.01M15 7h.01M9 11h.01M15 11h.01M9 15h.01M15 15h.01M10 21v-3h4v3"/>',
  cog: '<circle cx="12" cy="12" r="3"/><path d="M19.4 15a1.7 1.7 0 0 0 .3 1.8l.1.1a2 2 0 1 1-2.8 2.8l-.1-.1a1.7 1.7 0 0 0-1.8-.3 1.7 1.7 0 0 0-1 1.5V21a2 2 0 0 1-4 0v-.1a1.7 1.7 0 0 0-1.1-1.5 1.7 1.7 0 0 0-1.8.3l-.1.1A2 2 0 1 1 4.3 17l.1-.1a1.7 1.7 0 0 0 .3-1.8 1.7 1.7 0 0 0-1.5-1H3a2 2 0 0 1 0-4h.1a1.7 1.7 0 0 0 1.5-1.1 1.7 1.7 0 0 0-.3-1.8l-.1-.1A2 2 0 1 1 7 4.3l.1.1a1.7 1.7 0 0 0 1.8.3H9a1.7 1.7 0 0 0 1-1.5V3a2 2 0 0 1 4 0v.1a1.7 1.7 0 0 0 1 1.5 1.7 1.7 0 0 0 1.8-.3l.1-.1A2 2 0 1 1 19.7 7l-.1.1a1.7 1.7 0 0 0-.3 1.8V9a1.7 1.7 0 0 0 1.5 1H21a2 2 0 0 1 0 4h-.1a1.7 1.7 0 0 0-1.5 1z"/>',
  logout: '<path d="M15 4h3a2 2 0 0 1 2 2v12a2 2 0 0 1-2 2h-3M10 17l-5-5 5-5M5 12h11"/>',
  edit: '<path d="M4 20h4L19 9l-4-4L4 16z"/><path d="m13.5 6.5 4 4"/>',
  trash: '<path d="M4 7h16M9 7V4h6v3M6 7l1 13h10l1-13"/>',
  eye: '<path d="M2 12s3.5-7 10-7 10 7 10 7-3.5 7-10 7S2 12 2 12z"/><circle cx="12" cy="12" r="3"/>',
  eyeoff: '<path d="M3 3l18 18M10.6 5.1A10 10 0 0 1 12 5c6.5 0 10 7 10 7a17 17 0 0 1-3.3 4.2M6.6 6.6A17 17 0 0 0 2 12s3.5 7 10 7a9.7 9.7 0 0 0 5.4-1.6M9.9 9.9a3 3 0 0 0 4.2 4.2"/>',
  download: '<path d="M12 4v11M7 10l5 5 5-5M4 20h16"/>',
  upload: '<path d="M12 20V9M7 14l5-5 5 5M4 4h16"/>',
  filter: '<path d="M3 5h18l-7 8v6l-4 2v-8z"/>',
  chev: '<path d="m15 6-6 6 6 6"/>',
  chevr: '<path d="m9 6 6 6-6 6"/>',
  phone: '<path d="M5 4h4l2 5-2.5 1.5a11 11 0 0 0 5 5L15 13l5 2v4a2 2 0 0 1-2 2A16 16 0 0 1 3 6a2 2 0 0 1 2-2z"/>',
  mail: '<rect x="3" y="5" width="18" height="14" rx="2"/><path d="m3 7 9 6 9-6"/>',
  globe: '<circle cx="12" cy="12" r="9"/><path d="M3 12h18M12 3c2.5 2.5 3.8 5.5 3.8 9s-1.3 6.5-3.8 9c-2.5-2.5-3.8-5.5-3.8-9S9.5 5.5 12 3z"/>',
  refund: '<path d="M3 12a9 9 0 1 0 3-6.7L3 8"/><path d="M3 3v5h5"/><path d="M12 8v8M9.5 10.5c0-1 1-1.5 2.5-1.5s2.5.6 2.5 1.6c0 2.4-5 1.4-5 3.9 0 1 1 1.5 2.5 1.5s2.5-.5 2.5-1.5"/>',
  alert: '<path d="M12 3 2 20h20z"/><path d="M12 10v4M12 17v.01"/>',
  info: '<circle cx="12" cy="12" r="9"/><path d="M12 11v5M12 8v.01"/>',
  doc: '<path d="M14 3H6a2 2 0 0 0-2 2v14a2 2 0 0 0 2 2h12a2 2 0 0 0 2-2V9z"/><path d="M14 3v6h6M8 13h8M8 17h5"/>',
  layers: '<path d="m12 3 9 5-9 5-9-5z"/><path d="m3 13 9 5 9-5"/>',
  tag: '<path d="M3 12V4h8l10 10-8 8z"/><circle cx="7.5" cy="8.5" r="1.5"/>',
  sun: '<circle cx="12" cy="12" r="4"/><path d="M12 2v2M12 20v2M4.9 4.9l1.4 1.4M17.7 17.7l1.4 1.4M2 12h2M20 12h2M4.9 19.1l1.4-1.4M17.7 6.3l1.4-1.4"/>',
  compass: '<circle cx="12" cy="12" r="9"/><path d="m15.5 8.5-2 5-5 2 2-5z"/>',
  lock: '<rect x="4" y="11" width="16" height="10" rx="2"/><path d="M8 11V7a4 4 0 0 1 8 0v4"/>',
  reply: '<path d="M9 14 4 9l5-5"/><path d="M4 9h11a5 5 0 0 1 5 5v6"/>',
  ban: '<circle cx="12" cy="12" r="9"/><path d="m5.6 5.6 12.8 12.8"/>',
  play: '<path d="M7 4v16l13-8z"/>',
  print: '<path d="M6 9V3h12v6M6 18H4v-7a2 2 0 0 1 2-2h12a2 2 0 0 1 2 2v7h-2"/><rect x="6" y="14" width="12" height="7"/>',
  flag: '<path d="M5 21V4M5 4h11l-2 4 2 4H5"/>',
  sparkle: '<path d="M12 3v4M12 17v4M3 12h4M17 12h4M6 6l2.5 2.5M15.5 15.5 18 18M6 18l2.5-2.5M15.5 8.5 18 6"/>',
  undo: '<path d="M9 14 4 9l5-5"/><path d="M4 9h10a6 6 0 0 1 0 12h-3"/>'
};
const ic = (n, cls) => `<svg class="i ${cls || ''}" viewBox="0 0 24 24" aria-hidden="true">${IC[n] || ''}</svg>`;
const starIc = '<svg viewBox="0 0 24 24" aria-hidden="true"><path d="m12 3 2.7 5.6 6.1.9-4.4 4.3 1 6.1L12 17l-5.4 2.9 1-6.1L3.2 9.5l6.1-.9z"/></svg>';
const starsHTML = (v, count) => `<span class="stars">${starIc}${v ? r1(v) : tr('جديد', 'New')}${count != null ? `<span class="faint small" style="font-weight:400">(${count})</span>` : ''}</span>`;

/* ---------- 2. Destination artwork ----------
   Each destination has an illustrated scene (generated SVG), so the prototype
   never depends on third‑party photo hosting. Companies can upload real photos
   from their dashboard; those replace the artwork for their trips. */
const ART_CACHE = {};
function rng(seed) { let s = seed * 9301 + 49297; return () => ((s = (s * 9301 + 49297) % 233280) / 233280); }
const SKIES = [
  { top: '#7EC8E3', bot: '#E8F4F2', sun: '#FFF4D6', sunY: 70 },
  { top: '#F2A65A', bot: '#FCE1B5', sun: '#FFF1C9', sunY: 150 },
  { top: '#2B3F66', bot: '#E58F65', sun: '#FBD38D', sunY: 170 }
];
function palm(x, y, h, c, flip) {
  const s = flip ? -1 : 1, tx = x + s * h * 0.18, ty = y - h;
  let f = `<path d="M${x} ${y} Q${x + s * h * 0.05} ${y - h * 0.5} ${tx} ${ty}" stroke="${c}" stroke-width="${h * 0.06}" fill="none" stroke-linecap="round"/>`;
  const fr = [[-1, 0.15], [-0.6, -0.35], [0, -0.45], [0.6, -0.3], [1, 0.2], [0.35, 0.4], [-0.35, 0.45]];
  fr.forEach(([dx, dy]) => { const ex = tx + dx * h * 0.55, ey = ty + dy * h * 0.45 + h * 0.12; f += `<path d="M${tx} ${ty} Q${(tx + ex) / 2} ${Math.min(ty, ey) - h * 0.14} ${ex} ${ey} Q${(tx + ex) / 2} ${Math.min(ty, ey) - h * 0.05} ${tx} ${ty}z" fill="${c}"/>`; });
  return f;
}
function scene(kind, v) {
  const sk = SKIES[v % 3], R = rng(kind.length * 31 + v * 7), W = 800, H = 520;
  let s = `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 ${W} ${H}" preserveAspectRatio="xMidYMid slice"><defs><linearGradient id="sk" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="${sk.top}"/><stop offset="1" stop-color="${sk.bot}"/></linearGradient><linearGradient id="sea" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#1E8FA6"/><stop offset="1" stop-color="#0E4F6B"/></linearGradient><linearGradient id="tq" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#3FC7C4"/><stop offset="1" stop-color="#1B8EA0"/></linearGradient><linearGradient id="sand" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#EBC890"/><stop offset="1" stop-color="#C99A5B"/></linearGradient><radialGradient id="glow"><stop offset="0" stop-color="${sk.sun}" stop-opacity=".9"/><stop offset="1" stop-color="${sk.sun}" stop-opacity="0"/></radialGradient></defs><rect width="${W}" height="${H}" fill="url(#sk)"/>`;
  const sx = 120 + R() * 560, sy = sk.sunY;
  s += `<circle cx="${sx}" cy="${sy}" r="150" fill="url(#glow)"/><circle cx="${sx}" cy="${sy}" r="${38 + R() * 14}" fill="${sk.sun}"/>`;
  const dusk = v % 3 === 2, ink = dusk ? '#23304A' : '#3A2E2A';
  if (kind === 'sea' || kind === 'sinai') {
    if (kind === 'sinai') {
      const mc = dusk ? ['#5E3B4B', '#7A4552'] : ['#B8644A', '#9A4E3D'];
      s += `<path d="M0 300 L90 190 L160 240 L260 150 L360 250 L440 200 L560 120 L660 230 L800 170 L800 320 L0 320z" fill="${mc[0]}" opacity=".75"/><path d="M0 320 L120 230 L230 290 L340 210 L470 300 L600 220 L720 280 L800 240 L800 330 L0 330z" fill="${mc[1]}"/>`;
    }
    s += `<rect y="300" width="${W}" height="${H - 300}" fill="url(#sea)"/>`;
    for (let i = 0; i < 14; i++) { const y = 320 + R() * 170, x = R() * W; s += `<path d="M${x} ${y} h${30 + R() * 60}" stroke="#fff" stroke-opacity=".28" stroke-width="2" stroke-linecap="round"/>`; }
    s += `<path d="M${sx - 60} 300 L${sx + 60} 300 L${sx + 30} 470 L${sx - 30} 470z" fill="${sk.sun}" opacity=".12"/>`;
    const bx = 160 + R() * 420;
    s += `<g transform="translate(${bx} 330)"><path d="M0 0 h90 l-12 14 h-66z" fill="#F7F3EA"/><rect x="28" y="-16" width="34" height="16" rx="3" fill="#F7F3EA"/><rect x="34" y="-12" width="22" height="6" fill="#2C6E8F"/></g>`;
    s += `<path d="M0 440 Q120 400 250 430 T520 420 T800 440 V520 H0z" fill="#0B3F57" opacity=".7"/>`;
    for (let i = 0; i < 7; i++) { const x = 40 + i * 120 + R() * 40, h = 30 + R() * 40, c = ['#E9B872', '#E0584A', '#F28F6B', '#20A6A6'][i % 4]; s += `<path d="M${x} 520 q-14 -${h} 0 -${h + 10} q14 ${10} 0 ${h + 10}" fill="${c}" opacity=".85"/><circle cx="${x + 18}" cy="${520 - h * 0.6}" r="${8 + R() * 8}" fill="${c}" opacity=".7"/>`; }
  } else if (kind === 'coast') {
    s += `<rect y="250" width="${W}" height="80" fill="#1B8EA0"/><rect y="300" width="${W}" height="70" fill="url(#tq)"/><path d="M0 360 Q200 340 400 360 T800 350 V520 H0z" fill="#F8F1E3"/><path d="M0 352 Q200 332 400 352 T800 342" stroke="#fff" stroke-width="6" fill="none" opacity=".8"/>`;
    const ux = 520 + R() * 120;
    s += `<path d="M${ux} 470 L${ux + 8} 330" stroke="#7A5C3A" stroke-width="5"/><path d="M${ux - 80} 350 Q${ux + 8} 260 ${ux + 96} 340 Q${ux + 8} 318 ${ux - 80} 350z" fill="#E0584A"/><path d="M${ux - 40} 340 Q${ux + 8} 300 ${ux + 50} 336" stroke="#fff" stroke-width="10" fill="none" opacity=".9"/><rect x="${ux - 120}" y="452" width="90" height="10" rx="5" fill="#16324F" opacity=".8"/><path d="M${ux - 120} 452 l-16 -22" stroke="#16324F" stroke-width="8" stroke-linecap="round" opacity=".8"/>`;
    s += `<path d="M60 300 h170 v-60 h-40 v-20 h-90 v20 h-40z" fill="#FFFFFF" opacity=".85"/><rect x="80" y="255" width="16" height="16" fill="#9CC7D6"/><rect x="120" y="255" width="16" height="16" fill="#9CC7D6"/><rect x="160" y="255" width="16" height="16" fill="#9CC7D6"/>`;
  } else if (kind === 'temple') {
    s += `<path d="M0 360 Q400 330 800 360 V520 H0z" fill="url(#sand)"/>`;
    const col = dusk ? '#6B4A3A' : '#C28E57', shade = dusk ? '#4E3428' : '#A8743F';
    s += `<rect x="80" y="160" width="640" height="34" fill="${shade}"/><rect x="70" y="146" width="660" height="18" fill="${col}"/>`;
    for (let i = 0; i < 7; i++) { const x = 100 + i * 92; s += `<path d="M${x - 8} 194 h68 l-6 18 h-56z" fill="${col}"/><rect x="${x}" y="212" width="52" height="170" fill="${col}"/><rect x="${x + 34}" y="212" width="18" height="170" fill="${shade}"/>`; for (let k = 0; k < 5; k++) s += `<path d="M${x} ${240 + k * 28} h52" stroke="${shade}" stroke-width="1.5" opacity=".6"/>`; }
    s += `<path d="M0 380 Q400 360 800 385 V520 H0z" fill="#D9AE72"/>`;
    for (let i = 0; i < 6; i++) s += `<ellipse cx="${R() * W}" cy="${420 + R() * 80}" rx="${20 + R() * 40}" ry="6" fill="#C99A5B" opacity=".5"/>`;
    if (v % 3 !== 2) for (let i = 0; i < 2; i++) { const bx = 560 + i * 120 - R() * 60, by = 70 + R() * 50; s += `<g transform="translate(${bx} ${by})"><path d="M0 0 a26 30 0 1 1 1 0z" fill="${['#E0584A', '#20A6A6'][i]}" transform="translate(-26 0)"/><ellipse cx="0" cy="0" rx="26" ry="31" fill="${['#E0584A', '#20A6A6'][i]}"/><path d="M-26 0 a26 31 0 0 0 52 0" fill="#fff" opacity=".15"/><rect x="-7" y="38" width="14" height="10" fill="#7A5C3A"/><path d="M-12 28 L-6 38 M12 28 L6 38" stroke="#7A5C3A"/></g>`; }
  } else if (kind === 'nile') {
    s += `<path d="M0 250 Q200 230 400 250 T800 240 V300 H0z" fill="#D9AE72"/><path d="M0 262 q60 -30 120 0 q80 -40 160 0 q60 -24 140 0 q90 -36 180 0 q60 -26 200 0 V300 H0z" fill="#C99A5B"/>`;
    s += `<rect y="290" width="${W}" height="140" fill="url(#sea)"/>`;
    for (let i = 0; i < 10; i++) { const y = 305 + R() * 110, x = R() * W; s += `<path d="M${x} ${y} h${30 + R() * 50}" stroke="#fff" stroke-opacity=".3" stroke-width="2" stroke-linecap="round"/>`; }
    const fx = 300 + R() * 200;
    s += `<g transform="translate(${fx} 345)"><path d="M-60 0 Q0 22 60 0 z" fill="#5A3B23"/><path d="M-4 -2 L8 -150 L70 -8 z" fill="#FBF7EE"/><path d="M8 -150 L-4 -2" stroke="#5A3B23" stroke-width="3"/><path d="M8 -150 L-56 -40" stroke="#5A3B23" stroke-width="2"/></g>`;
    s += `<path d="M0 430 Q200 410 400 430 T800 420 V520 H0z" fill="${dusk ? '#2F4A3A' : '#3E7A4B'}"/>`;
    s += palm(70, 440, 150, ink) + palm(160, 450, 110, ink, true) + palm(690, 440, 160, ink, true) + palm(760, 455, 100, ink);
  } else if (kind === 'oasis') {
    s += `<path d="M0 300 Q200 280 400 300 T800 290 V330 H0z" fill="#D9AE72"/>`;
    s += `<path d="M460 300 l10 -40 h16 l6 -22 h20 l8 -28 h14 l6 28 h22 l4 26 h18 l10 36z" fill="${dusk ? '#6B4A3A' : '#B98A5A'}"/>`;
    s += `<rect y="318" width="${W}" height="70" fill="#8FD3D3"/><rect y="318" width="${W}" height="70" fill="url(#sk)" opacity=".35"/><path d="M0 330 h800" stroke="#fff" stroke-opacity=".6" stroke-width="3"/>`;
    s += `<path d="M0 380 Q200 360 400 384 T800 376 V520 H0z" fill="url(#sand)"/>`;
    for (let i = 0; i < 9; i++) { const x = 30 + i * 90 + R() * 30; s += palm(x, 400 + R() * 30, 90 + R() * 90, ink, i % 2 === 0); }
    s += `<path d="M0 470 Q300 440 800 480 V520 H0z" fill="#C99A5B"/>`;
  } else if (kind === 'desert') {
    s += `<path d="M0 300 Q160 250 320 300 T640 290 T800 280 V520 H0z" fill="#E7C08A"/><path d="M0 360 Q200 300 420 360 T800 340 V520 H0z" fill="#D9AE72"/><path d="M0 430 Q240 380 500 440 T800 420 V520 H0z" fill="#C99A5B"/>`;
    for (let i = 0; i < 4; i++) { const x = 90 + i * 180 + R() * 60, y = 370 + R() * 40, h = 60 + R() * 70, w = 50 + R() * 40; s += `<path d="M${x - w * 0.2} ${y} q-4 -${h * 0.5} ${-w * 0.35} -${h * 0.6} q${w * 0.1} -${h * 0.45} ${w * 0.55} -${h * 0.4} q${w * 0.45} 0 ${w * 0.5} ${h * 0.35} q-${w * 0.25} ${h * 0.2} -${w * 0.22} ${h * 0.65}z" fill="#FBF7EE"/><ellipse cx="${x}" cy="${y + 4}" rx="${w * 0.5}" ry="6" fill="#B9853A" opacity=".35"/>`; }
    if (v % 3 === 2) for (let i = 0; i < 40; i++) s += `<circle cx="${R() * W}" cy="${R() * 180}" r="${R() * 1.6}" fill="#fff"/>`;
    s += `<g transform="translate(${560 + R() * 120} 430)" fill="${ink}"><path d="M0 0 q10 -26 24 -26 q8 -18 22 -12 q10 4 10 18 q16 2 18 20 v8 h-6 v-10 q-30 6 -54 0 v10 h-6z"/><path d="M60 -20 q14 -20 18 -36 l6 2 q-4 20 -16 38z"/></g>`;
  } else if (kind === 'pyramids') {
    s += `<path d="M0 360 Q400 330 800 360 V520 H0z" fill="url(#sand)"/>`;
    const pc = dusk ? ['#8A5A3E', '#5E3B2A'] : ['#E2B677', '#B98A4E'];
    [[420, 360, 250, 210], [210, 362, 170, 140], [630, 362, 110, 90]].forEach(([x, y, w, h]) => { s += `<path d="M${x - w / 2} ${y} L${x} ${y - h} L${x + w / 2} ${y}z" fill="${pc[0]}"/><path d="M${x} ${y - h} L${x + w / 2} ${y} L${x + w * 0.12} ${y}z" fill="${pc[1]}"/>`; });
    s += `<path d="M0 400 Q300 380 800 410 V520 H0z" fill="#D9AE72"/>`;
    s += palm(60, 470, 120, ink) + palm(740, 470, 110, ink, true);
  }
  return s + '</svg>';
}
/** artURL(kind, variant) -> data URI of the destination scene */
function artURL(kind, v) {
  const k = kind + (v || 0);
  if (!ART_CACHE[k]) ART_CACHE[k] = 'data:image/svg+xml;charset=utf-8,' + encodeURIComponent(scene(kind, v || 0));
  return ART_CACHE[k];
}
/** Image entries are either "art:kind:variant" or uploaded data URLs. */
/* Only these image sources are ever put into src="": generated art, our own assets, or base64 raster data.
   Anything else (javascript:, quotes, SVG, remote URLs) falls back to neutral art. Mirrors _safe_img() on the server. */
const SAFE_IMG = /^(assets\/[A-Za-z0-9_./-]+|data:image\/(png|jpeg|jpg|webp|gif);base64,[A-Za-z0-9+/=]+)$/;
const imgSrc = (x) => (typeof x === 'string' && /^art:[a-z]+:[0-9]+$/.test(x)) ? artURL(x.split(':')[1], +x.split(':')[2] || 0) : (typeof x === 'string' && SAFE_IMG.test(x) ? x : artURL('sea', 0));
const safeColor = (c) => (/^#[0-9A-Fa-f]{3,8}$/.test(String(c || '')) ? c : '#3D6C93');
const safeLink = (l) => (/^#\/[A-Za-z0-9/_?=&.%,:-]{0,200}$/.test(String(l || '')) ? l : '#');
