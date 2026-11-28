#!/usr/bin/env python3
"""宵禁楼: create the 3 non-consumable IAPs + the Game Center leaderboard in App Store Connect (idempotent).
Never submits anything for review. Secrets from env: ASC_KEY_ID, ASC_ISSUER_ID, ASC_KEY_PATH."""
import hashlib, json, os, sys, time, traceback, urllib.error, urllib.request
import jwt

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
KEY_ID = os.environ['ASC_KEY_ID']; ISSUER = os.environ['ASC_ISSUER_ID']
KEY = open(os.environ['ASC_KEY_PATH']).read()
API = 'https://api.appstoreconnect.apple.com'
BUNDLE = 'com.fhao.xiaojinlou'
ONLY = set(filter(None, os.environ.get('ONLY_STEPS', '').split(',')))

REVIEW_NOTE = ("Non-consumable in-app purchase. In the game: main menu > shop (香火商店) > the 'No ads' tab "
               "(免广告). Restore Purchases button is at the bottom of that tab. No account or login is required.")
IAPS = [
    dict(productId='com.fhao.xiaojinlou.noads', ref='NoAds', price=1000, loc={
        'ja': ('永久広告なし', '全ての広告を非表示に。動画視聴の報酬も、その場で受け取れます。'),
        'zh-Hans': ('永久免广告', '永久去掉所有广告，所有「看视频」都改为直接领取。'),
        'en-US': ('Remove Ads Forever', 'Removes all ads; rewarded videos are claimed instantly.')}),
    dict(productId='com.fhao.xiaojinlou.skin_yukata', ref='SkinYukata', price=240, loc={
        'ja': ('スキン 夏祭り・浴衣', 'キャラスキン。寝床で寝ている間、コイン +1/秒。'),
        'zh-Hans': ('皮肤 夏祭·浴衣', '角色皮肤。躺床时金币 +1/秒。'),
        'en-US': ('Skin: Summer Festival Yukata', 'Character skin. +1 coin/sec while lying in bed.')}),
    dict(productId='com.fhao.xiaojinlou.skin_fox', ref='SkinFox', price=240, loc={
        'ja': ('スキン 狐面・夜行', 'キャラスキン。寝床で寝ている間、霊力 +1/5秒。'),
        'zh-Hans': ('皮肤 狐面·夜行', '角色皮肤。躺床时灵力 +1/5 秒。'),
        'en-US': ('Skin: Fox Mask Night Walker', 'Character skin. +1 spirit power/5 sec in bed.')}),
]
LEADERBOARD = dict(vid='xiaojinlou.longest_survival', ref='Longest Survival', loc={
    'ja': '最長生存', 'zh-Hans': '最长存活', 'en-US': 'Longest Survival'})

_tok = {'t': None, 'exp': 0}
def token():
    if time.time() > _tok['exp'] - 60:
        now = int(time.time())
        _tok['t'] = jwt.encode({'iss': ISSUER, 'iat': now, 'exp': now + 1100, 'aud': 'appstoreconnect-v1'}, KEY,
                               algorithm='ES256', headers={'kid': KEY_ID, 'typ': 'JWT'})
        _tok['exp'] = now + 1100
    return _tok['t']

class ApiError(Exception):
    def __init__(self, code, body): self.code = code; self.body = body; super().__init__(f'HTTP {code}: {body[:1800]}')

def api(method, path, body=None):
    url = path if path.startswith('http') else API + path
    data = json.dumps(body).encode() if body is not None else None
    for attempt in range(4):
        req = urllib.request.Request(url, method=method, data=data,
                                     headers={'Authorization': 'Bearer ' + token(), 'Content-Type': 'application/json'})
        try:
            with urllib.request.urlopen(req, timeout=120) as r:
                raw = r.read(); return json.loads(raw) if raw else {}
        except urllib.error.HTTPError as e:
            txt = e.read().decode(errors='replace')
            if e.code in (429, 500, 502, 503) and attempt < 3: time.sleep(3 * (attempt + 1)); continue
            raise ApiError(e.code, txt)

def get_all(path):
    out = []; url = path
    while url:
        r = api('GET', url); out += r.get('data', []); url = (r.get('links') or {}).get('next')
    return out

def try_get(path):
    try: return api('GET', path)
    except ApiError as e:
        if e.code == 404: return None
        raise

def log(*a): print(' '.join(str(x) for x in a), flush=True)
RESULTS = []
def step(name):
    def deco(fn):
        def run(*a, **k):
            if ONLY and name.split()[0] not in ONLY: return None
            log(f'\n=== {name}')
            try:
                r = fn(*a, **k); RESULTS.append((name, 'OK', r or '')); log('  ->', r or 'ok')
            except Exception as e:
                msg = str(e) if isinstance(e, ApiError) else traceback.format_exc()
                RESULTS.append((name, 'FAILED', msg[:600])); log('  FAILED:', msg[:3500])
        return run
    return deco

app = [a for a in api('GET', f'/v1/apps?filter[bundleId]={BUNDLE}')['data'] if a['attributes']['bundleId'] == BUNDLE][0]
APP = app['id']
log('App', APP, app['attributes']['name'], 'primaryLocale=', app['attributes'].get('primaryLocale'))
TERR = [t['id'] for t in get_all('/v1/territories?limit=200')]

def upload_ops(ops, path):
    blob = open(path, 'rb').read()
    for op in ops:
        chunk = blob[op['offset']:op['offset'] + op['length']]
        req = urllib.request.Request(op['url'], method=op['method'], data=chunk,
                                     headers={h['name']: h['value'] for h in op.get('requestHeaders', [])})
        with urllib.request.urlopen(req, timeout=300) as r: r.read()
    return hashlib.md5(blob).hexdigest()

def one_iap(c):
    out = []
    iaps = get_all(f'/v1/apps/{APP}/inAppPurchasesV2?limit=200')
    iap = next((i for i in iaps if i['attributes'].get('productId') == c['productId']), None)
    if iap:
        out.append('exists')
    else:
        iap = api('POST', '/v2/inAppPurchases', {'data': {'type': 'inAppPurchases', 'attributes': {
            'name': c['ref'], 'productId': c['productId'], 'inAppPurchaseType': 'NON_CONSUMABLE',
            'reviewNote': REVIEW_NOTE, 'familySharable': False},
            'relationships': {'app': {'data': {'type': 'apps', 'id': APP}}}}})['data']
        out.append('created')
    iid = iap['id']
    # localizations
    locs = {l['attributes']['locale']: l for l in get_all(f'/v2/inAppPurchases/{iid}/inAppPurchaseLocalizations')}
    for loc, (name, desc) in c['loc'].items():
        if loc in locs:
            api('PATCH', f"/v1/inAppPurchaseLocalizations/{locs[loc]['id']}", {'data': {'type': 'inAppPurchaseLocalizations', 'id': locs[loc]['id'], 'attributes': {'name': name, 'description': desc}}})
        else:
            api('POST', '/v1/inAppPurchaseLocalizations', {'data': {'type': 'inAppPurchaseLocalizations', 'attributes': {'locale': loc, 'name': name, 'description': desc},
                'relationships': {'inAppPurchaseV2': {'data': {'type': 'inAppPurchases', 'id': iid}}}}})
    out.append('loc ja/zh-Hans/en-US')
    # price
    ps = try_get(f'/v2/inAppPurchases/{iid}/iapPriceSchedule?include=manualPrices')
    if ps and (ps.get('data') or {}).get('relationships', {}).get('manualPrices', {}).get('data'):
        out.append('price already set')
    else:
        pts = get_all(f'/v2/inAppPurchases/{iid}/pricePoints?filter[territory]=JPN&limit=200')
        pp = next(p for p in pts if float(p['attributes']['customerPrice']) == float(c['price']))
        api('POST', '/v1/inAppPurchasePriceSchedules', {'data': {'type': 'inAppPurchasePriceSchedules', 'relationships': {
            'inAppPurchase': {'data': {'type': 'inAppPurchases', 'id': iid}},
            'baseTerritory': {'data': {'type': 'territories', 'id': 'JPN'}},
            'manualPrices': {'data': [{'type': 'inAppPurchasePrices', 'id': '${p0}'}]}}},
            'included': [{'type': 'inAppPurchasePrices', 'id': '${p0}', 'attributes': {'startDate': None},
                          'relationships': {'inAppPurchaseV2': {'data': {'type': 'inAppPurchases', 'id': iid}},
                                            'inAppPurchasePricePoint': {'data': {'type': 'inAppPurchasePricePoints', 'id': pp['id']}}}}]})
        out.append(f"price JPN {c['price']}")
    # availability: all territories
    av = try_get(f'/v2/inAppPurchases/{iid}/inAppPurchaseAvailability')
    if av and av.get('data'):
        out.append('availability already set')
    else:
        api('POST', '/v1/inAppPurchaseAvailabilities', {'data': {'type': 'inAppPurchaseAvailabilities', 'attributes': {'availableInNewTerritories': True},
            'relationships': {'inAppPurchase': {'data': {'type': 'inAppPurchases', 'id': iid}},
                              'availableTerritories': {'data': [{'type': 'territories', 'id': t} for t in TERR]}}}})
        out.append(f'availability all ({len(TERR)} territories)')
    # review screenshot
    cur = try_get(f'/v2/inAppPurchases/{iid}/appStoreReviewScreenshot')
    if cur and cur.get('data'):
        out.append('review screenshot already present')
    else:
        p = os.path.join(ROOT, 'store/iap_review_screenshot.png')
        r = api('POST', '/v1/inAppPurchaseAppStoreReviewScreenshots', {'data': {'type': 'inAppPurchaseAppStoreReviewScreenshots',
            'attributes': {'fileName': os.path.basename(p), 'fileSize': os.path.getsize(p)},
            'relationships': {'inAppPurchaseV2': {'data': {'type': 'inAppPurchases', 'id': iid}}}}})['data']
        md5 = upload_ops(r['attributes']['uploadOperations'], p)
        api('PATCH', f"/v1/inAppPurchaseAppStoreReviewScreenshots/{r['id']}", {'data': {'type': 'inAppPurchaseAppStoreReviewScreenshots', 'id': r['id'],
            'attributes': {'uploaded': True, 'sourceFileChecksum': md5}}})
        ss = {}
        for _ in range(30):
            ss = api('GET', f"/v1/inAppPurchaseAppStoreReviewScreenshots/{r['id']}")['data']['attributes'].get('assetDeliveryState') or {}
            if ss.get('state') in ('COMPLETE', 'FAILED'): break
            time.sleep(4)
        out.append(f"screenshot {ss.get('state')} {ss.get('errors') or ''}")
    st = api('GET', f'/v2/inAppPurchases/{iid}')['data']['attributes'].get('state')
    out.append(f'state={st}')
    return '; '.join(out)

@step('1 in-app purchases')
def s_iaps():
    res = []
    for c in IAPS:
        try: res.append(f"{c['productId']}: {one_iap(c)}")
        except Exception as e:
            res.append(f"{c['productId']}: FAILED {e if isinstance(e, ApiError) else traceback.format_exc()[-600:]}")
            log('  !!', res[-1])
    if any('FAILED' in r for r in res): raise Exception(' | '.join(res))
    return ' | '.join(res)

@step('2 Game Center leaderboard')
def s_gc():
    out = []
    gcd = try_get(f'/v1/apps/{APP}/gameCenterDetail')
    gcd = (gcd or {}).get('data')
    if not gcd:
        gcd = api('POST', '/v1/gameCenterDetails', {'data': {'type': 'gameCenterDetails', 'attributes': {},
            'relationships': {'app': {'data': {'type': 'apps', 'id': APP}}}}})['data']
        out.append('gameCenterDetail created')
    gid = gcd['id']
    lbs = get_all(f'/v1/gameCenterDetails/{gid}/gameCenterLeaderboards?limit=200')
    lb = next((l for l in lbs if l['attributes'].get('vendorIdentifier') == LEADERBOARD['vid']), None)
    if lb: out.append('leaderboard exists')
    else:
        lb = api('POST', '/v1/gameCenterLeaderboards', {'data': {'type': 'gameCenterLeaderboards', 'attributes': {
            'defaultFormatter': 'ELAPSED_TIME_SECOND', 'referenceName': LEADERBOARD['ref'],
            'vendorIdentifier': LEADERBOARD['vid'], 'submissionType': 'BEST_SCORE', 'scoreSortType': 'DESC'},
            'relationships': {'gameCenterDetail': {'data': {'type': 'gameCenterDetails', 'id': gid}}}}})['data']
        out.append('leaderboard created')
    lid = lb['id']
    locs = {l['attributes']['locale']: l for l in get_all(f'/v1/gameCenterLeaderboards/{lid}/localizations?limit=50')}
    for loc, name in LEADERBOARD['loc'].items():
        if loc in locs:
            api('PATCH', f"/v1/gameCenterLeaderboardLocalizations/{locs[loc]['id']}", {'data': {'type': 'gameCenterLeaderboardLocalizations', 'id': locs[loc]['id'], 'attributes': {'name': name}}})
        else:
            api('POST', '/v1/gameCenterLeaderboardLocalizations', {'data': {'type': 'gameCenterLeaderboardLocalizations',
                'attributes': {'locale': loc, 'name': name},
                'relationships': {'gameCenterLeaderboard': {'data': {'type': 'gameCenterLeaderboards', 'id': lid}}}}})
    a = api('GET', f'/v1/gameCenterLeaderboards/{lid}')['data']['attributes']
    out.append('attrs ' + json.dumps({k: a.get(k) for k in ('referenceName', 'vendorIdentifier', 'defaultFormatter', 'submissionType', 'scoreSortType', 'recurrenceDuration')}))
    out.append('locs ' + ','.join(sorted(l['attributes']['locale'] for l in get_all(f'/v1/gameCenterLeaderboards/{lid}/localizations?limit=50'))))
    return '; '.join(out)

@step('3 builds (processing status)')
def s_builds():
    bs = api('GET', f'/v1/builds?filter[app]={APP}&sort=-uploadedDate&limit=5')['data']
    return ' | '.join(f"build {b['attributes'].get('version')} state={b['attributes'].get('processingState')} expired={b['attributes'].get('expired')} uploaded={b['attributes'].get('uploadedDate')}" for b in bs) or 'no builds yet'

s_iaps(); s_gc(); s_builds()
log('\n================ SUMMARY (nothing submitted for review)')
for n, s, m in RESULTS: log(f'{s:7} {n} :: {m}')
sys.exit(1 if any(s != 'OK' for _, s, _ in RESULTS) else 0)
