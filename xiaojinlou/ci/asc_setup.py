#!/usr/bin/env python3
"""宵禁楼: IAPs, Game Center leaderboard, and TestFlight internal group in App Store Connect (idempotent).
Never submits anything for review.
Secrets / env: ASC_KEY_ID, ASC_ISSUER_ID, ASC_KEY_PATH, optional ASC_TESTER_EMAIL (workflow input) and ASC_REVIEW_EMAIL.
Emails are never written to the repo and are scrubbed from logs.
"""
import hashlib, json, os, sys, time, traceback, urllib.error, urllib.request, urllib.parse
import jwt

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
KEY_ID = os.environ['ASC_KEY_ID']; ISSUER = os.environ['ASC_ISSUER_ID']
KEY = open(os.environ['ASC_KEY_PATH']).read()
API = 'https://api.appstoreconnect.apple.com'
BUNDLE = 'com.fhao.xiaojinlou'
ONLY = set(filter(None, os.environ.get('ONLY_STEPS', '').split(',')))
# Tester Apple ID comes from the workflow input or secret — never hardcoded here.
TESTER_EMAIL = os.environ.get('ASC_TESTER_EMAIL', '').strip()
REVIEW_EMAIL = os.environ.get('ASC_REVIEW_EMAIL', '').strip()
SECRETS = [e for e in (TESTER_EMAIL, REVIEW_EMAIL) if e]

def scrub(text):
    text = str(text)
    for x in sorted(SECRETS, key=len, reverse=True):
        text = text.replace(x, '***')
        text = text.replace(x.lower(), '***')
        text = text.replace(urllib.parse.quote(x), '***')
        text = text.replace(urllib.parse.quote(x.lower()), '***')
    return text

def mask_email(e):
    if not e or '@' not in e:
        return '***'
    local, _, domain = e.partition('@')
    keep = local[:2] if len(local) >= 2 else local[:1]
    return f'{keep}***@{domain}'

REVIEW_NOTE = ("Non-consumable in-app purchase. In the game: main menu > shop (香火商店) > the 'No ads' tab "
               "(免广告). Restore Purchases button is at the bottom of that tab. No account or login is required.")
IAPS = [
    dict(productId='com.fhao.xiaojinlou.noads', ref='NoAds', price=1000, loc={
        'ja': ('永久広告なし', '全ての広告を非表示に。動画視聴の報酬も、その場で受け取れます。'),
        'zh-Hans': ('永久免广告', '永久去掉所有广告，所有「看视频」都改为直接领取。'),
        'en-US': ('Remove Ads Forever', 'Removes all ads; rewarded videos are claimed instantly.')}),
    dict(productId='com.fhao.xiaojinlou.skin_yukata', ref='SkinYukata', price=480, loc={
        'ja': ('スキン 夏祭り・浴衣', 'キャラスキン。寝床で寝ている間、コイン +1/秒。'),
        'zh-Hans': ('皮肤 夏祭·浴衣', '角色皮肤。躺床时金币 +1/秒。'),
        'en-US': ('Skin: Summer Festival Yukata', 'Character skin. +1 coin/sec while lying in bed.')}),
    dict(productId='com.fhao.xiaojinlou.skin_fox', ref='SkinFox', price=480, loc={
        'ja': ('スキン 狐面・夜行', 'キャラスキン。寝床で寝ている間、霊力 +1/3秒。'),
        'zh-Hans': ('皮肤 狐面·夜行', '角色皮肤。躺床时灵力 +1/3 秒。'),
        'en-US': ('Skin: Fox Mask Night Walker', 'Character skin. +1 spirit power/3 sec in bed.')}),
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
    def __init__(self, code, body): self.code = code; self.body = body; super().__init__(f'HTTP {code}: {scrub(body)[:1800]}')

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

def log(*a): print(scrub(' '.join(str(x) for x in a)), flush=True)
RESULTS = []
def step(name, opt_in=False):
    def deco(fn):
        def run(*a, **k):
            tag = name.split()[0]
            if ONLY:
                if tag not in ONLY: return None
            elif opt_in:
                return None
            log(f'\n=== {name}')
            try:
                r = fn(*a, **k); RESULTS.append((name, 'OK', r or '')); log('  ->', r or 'ok')
            except Exception as e:
                msg = scrub(str(e) if isinstance(e, ApiError) else traceback.format_exc())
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

REVIEW_SHOT = os.path.join(ROOT, 'store/iap_review_screenshot.png')

def png_size(path):
    import struct
    with open(path, 'rb') as f:
        if f.read(8) != b'\x89PNG\r\n\x1a\n':
            raise Exception(f'{path} is not a PNG')
        length, typ = struct.unpack('>I4s', f.read(8))
        if typ != b'IHDR':
            raise Exception(f'{path} has no IHDR')
        w, h = struct.unpack('>II', f.read(8))
        return w, h

def delete_review_screenshot(iid):
    cur = try_get(f'/v2/inAppPurchases/{iid}/appStoreReviewScreenshot')
    if not cur or not cur.get('data'):
        return 'none'
    sid = cur['data']['id']
    api('DELETE', f'/v1/inAppPurchaseAppStoreReviewScreenshots/{sid}')
    for _ in range(30):
        gone = try_get(f'/v2/inAppPurchases/{iid}/appStoreReviewScreenshot')
        if not gone or not gone.get('data'):
            return f'deleted {sid}'
        time.sleep(2)
    raise Exception(f'old screenshot {sid} still present after delete')

def upload_review_screenshot(iid, path):
    r = api('POST', '/v1/inAppPurchaseAppStoreReviewScreenshots', {'data': {'type': 'inAppPurchaseAppStoreReviewScreenshots',
        'attributes': {'fileName': os.path.basename(path), 'fileSize': os.path.getsize(path)},
        'relationships': {'inAppPurchaseV2': {'data': {'type': 'inAppPurchases', 'id': iid}}}}})['data']
    md5 = upload_ops(r['attributes']['uploadOperations'], path)
    api('PATCH', f"/v1/inAppPurchaseAppStoreReviewScreenshots/{r['id']}", {'data': {'type': 'inAppPurchaseAppStoreReviewScreenshots', 'id': r['id'],
        'attributes': {'uploaded': True, 'sourceFileChecksum': md5}}})
    ss = {}
    for _ in range(45):
        ss = api('GET', f"/v1/inAppPurchaseAppStoreReviewScreenshots/{r['id']}")['data']['attributes'].get('assetDeliveryState') or {}
        if ss.get('state') in ('COMPLETE', 'FAILED'):
            break
        time.sleep(4)
    if ss.get('state') != 'COMPLETE':
        raise Exception(f'screenshot not COMPLETE: {ss}')
    return r['id'], ss

def current_price(iid, territory='JPN'):
    """Return the current customerPrice in a territory, or None if unset/unreadable."""
    ps = try_get(f'/v2/inAppPurchases/{iid}/iapPriceSchedule')
    if not ps or not ps.get('data'):
        return None
    sid = ps['data']['id']
    for rel in ('manualPrices', 'automaticPrices'):
        try:
            resp = api('GET', f'/v1/inAppPurchasePriceSchedules/{sid}/{rel}?include=inAppPurchasePricePoint,territory&filter[territory]={territory}&limit=50')
        except ApiError:
            continue
        pts = {x['id']: x for x in (resp.get('included') or []) if x.get('type') == 'inAppPurchasePricePoints'}
        for price in resp.get('data') or []:
            tid = ((price.get('relationships') or {}).get('territory') or {}).get('data') or {}
            pid = ((price.get('relationships') or {}).get('inAppPurchasePricePoint') or {}).get('data') or {}
            if tid.get('id') and tid['id'] != territory:
                continue
            pp = pts.get(pid.get('id')) or {}
            cust = (pp.get('attributes') or {}).get('customerPrice')
            if cust is not None:
                return float(cust)
    return None

def set_base_price(iid, amount, territory='JPN'):
    pts = get_all(f'/v2/inAppPurchases/{iid}/pricePoints?filter[territory]={territory}&limit=200')
    pp = next((p for p in pts if abs(float(p['attributes']['customerPrice']) - float(amount)) < 0.01), None)
    if not pp:
        sample = sorted({float(p['attributes']['customerPrice']) for p in pts})[:12]
        raise Exception(f'no {territory} price point for {amount}; sample={sample}')
    api('POST', '/v1/inAppPurchasePriceSchedules', {'data': {'type': 'inAppPurchasePriceSchedules', 'relationships': {
        'inAppPurchase': {'data': {'type': 'inAppPurchases', 'id': iid}},
        'baseTerritory': {'data': {'type': 'territories', 'id': territory}},
        'manualPrices': {'data': [{'type': 'inAppPurchasePrices', 'id': '${p0}'}]}}},
        'included': [{'type': 'inAppPurchasePrices', 'id': '${p0}', 'attributes': {'startDate': None},
                      'relationships': {'inAppPurchaseV2': {'data': {'type': 'inAppPurchases', 'id': iid}},
                                        'inAppPurchasePricePoint': {'data': {'type': 'inAppPurchasePricePoints', 'id': pp['id']}}}}]})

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
    # price (Japan base, start immediately; other territories auto-equalized)
    want = float(c['price'])
    cur = current_price(iid, 'JPN')
    if cur is not None and abs(cur - want) < 0.01:
        out.append(f'price already JPN {cur:g}')
    else:
        set_base_price(iid, want)
        out.append(f'price JPN {cur if cur is not None else "unset"} -> {want:g}')
    confirmed = current_price(iid, 'JPN')
    usa = current_price(iid, 'USA')
    twn = current_price(iid, 'TWN')
    if confirmed is None or abs(confirmed - want) > 0.01:
        raise Exception(f'JPN price not confirmed (got {confirmed}, want {want:g})')
    out.append(f'confirmed JPN {confirmed:g} (USA={usa} TWN={twn})')
    # availability: all territories
    av = try_get(f'/v2/inAppPurchases/{iid}/inAppPurchaseAvailability')
    if av and av.get('data'):
        out.append('availability already set')
    else:
        api('POST', '/v1/inAppPurchaseAvailabilities', {'data': {'type': 'inAppPurchaseAvailabilities', 'attributes': {'availableInNewTerritories': True},
            'relationships': {'inAppPurchase': {'data': {'type': 'inAppPurchases', 'id': iid}},
                              'availableTerritories': {'data': [{'type': 'territories', 'id': t} for t in TERR]}}}})
        out.append(f'availability all ({len(TERR)} territories)')
    # review screenshot (create only if missing; use step 5 to replace an existing one)
    cur = try_get(f'/v2/inAppPurchases/{iid}/appStoreReviewScreenshot')
    if cur and cur.get('data'):
        out.append('review screenshot already present')
    else:
        _sid, ss = upload_review_screenshot(iid, REVIEW_SHOT)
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


def find_meow_internal_testers():
    apps = [a for a in api('GET', '/v1/apps?filter[bundleId]=com.fhao.meowtreasurehunt&limit=10')['data']
            if a['attributes'].get('bundleId') == 'com.fhao.meowtreasurehunt']
    if not apps:
        return [], '喵喵 app not found'
    notes = []
    testers = []
    for g in get_all(f"/v1/apps/{apps[0]['id']}/betaGroups?limit=50"):
        if not g['attributes'].get('isInternalGroup'):
            continue
        ts = get_all(f"/v1/betaGroups/{g['id']}/betaTesters?limit=50")
        notes.append(f"meow group '{g['attributes'].get('name')}' testers={len(ts)}")
        testers.extend(ts)
    uniq = {}
    for t in testers:
        uniq[t['id']] = t
    return list(uniq.values()), '; '.join(notes) or '喵喵 has no internal testers'

@step('4 TestFlight internal group + build 2')
def s_tf():
    out = []
    # --- build 2 + export compliance ---
    bs = [b for b in api('GET', f'/v1/builds?filter[app]={APP}&filter[version]=2&limit=20')['data']
          if str(b['attributes'].get('version')) == '2']
    if not bs:
        raise Exception('build 2 not found')
    b = bs[0]; bid = b['id']; ba = b['attributes']
    out.append(f"build 2 id={bid} processing={ba.get('processingState')} expired={ba.get('expired')} usesNonExemptEncryption={ba.get('usesNonExemptEncryption')}")
    if ba.get('usesNonExemptEncryption') is not False:
        api('PATCH', f'/v1/builds/{bid}', {'data': {'type': 'builds', 'id': bid, 'attributes': {'usesNonExemptEncryption': False}}})
        ba = api('GET', f'/v1/builds/{bid}')['data']['attributes']
        out.append(f"set usesNonExemptEncryption=false (now {ba.get('usesNonExemptEncryption')})")
    else:
        out.append('export compliance already false')

    def beta_detail():
        d = try_get(f'/v1/builds/{bid}/buildBetaDetail')
        return (d or {}).get('data') or {}

    # --- internal group (hasAccessToAllBuilds must be set at creation) ---
    groups = get_all(f'/v1/apps/{APP}/betaGroups?limit=50')
    internal = [g for g in groups if g['attributes'].get('isInternalGroup')]
    grp = next((g for g in internal if g['attributes'].get('name') == '内部测试'), None)
    if grp and not grp['attributes'].get('hasAccessToAllBuilds'):
        api('DELETE', f"/v1/betaGroups/{grp['id']}")
        out.append("deleted 内部测试 (had hasAccessToAllBuilds=false; can only be set at creation)")
        grp = None
    if not grp:
        grp = api('POST', '/v1/betaGroups', {'data': {'type': 'betaGroups', 'attributes': {
            'name': '内部测试', 'isInternalGroup': True, 'hasAccessToAllBuilds': True, 'feedbackEnabled': True},
            'relationships': {'app': {'data': {'type': 'apps', 'id': APP}}}}})['data']
        out.append(f"created group 内部测试 id={grp['id']} hasAccessToAllBuilds={grp['attributes'].get('hasAccessToAllBuilds')}")
    else:
        out.append(f"group 内部测试 exists id={grp['id']} hasAccessToAllBuilds={grp['attributes'].get('hasAccessToAllBuilds')}")
    gid = grp['id']

    # --- find the ASC user to add as internal tester ---
    users = get_all('/v1/users?limit=200')
    wanted = (TESTER_EMAIL or '').lower()
    picked = None
    source = None
    if wanted:
        picked = next((u for u in users if (u['attributes'].get('email') or '').lower() == wanted), None)
        if picked:
            source = 'ASC_TESTER_EMAIL matched /v1/users'
    meow_testers, meow_note = find_meow_internal_testers()
    out.append(meow_note)
    if not picked and wanted:
        # maybe already a beta tester with that email
        for t in meow_testers:
            if (t['attributes'].get('email') or '').lower() == wanted:
                picked = t; source = '喵喵 internal tester (email matches ASC_TESTER_EMAIL)'; break
    if not picked:
        raise Exception('target ASC user not found in /v1/users (pass tester_email workflow input)')

    pa = picked['attributes']
    email = pa.get('email') or TESTER_EMAIL
    first = pa.get('firstName') or 'HAO'
    last = pa.get('lastName') or 'FENG'
    roles = pa.get('roles') or []
    out.append(f"tester {first} {last} {mask_email(email)} roles={roles} source={source}")

    # existing testers in the 宵禁楼 group
    existing = {t['id']: t for t in get_all(f'/v1/betaGroups/{gid}/betaTesters?limit=50')}
    already = any((t['attributes'].get('email') or '').lower() == (email or '').lower() or t['id'] == picked['id'] for t in existing.values())

    # Prefer adding an existing betaTester record (same person on 喵喵) by id
    bt = None
    if wanted:
        try:
            found = api('GET', '/v1/betaTesters?filter[email]=' + urllib.parse.quote(email) + '&limit=10').get('data') or []
            found = [t for t in found if (t['attributes'].get('email') or '').lower() == email.lower()]
            if found:
                bt = found[0]
        except ApiError as e:
            out.append(f'betaTesters filter skipped ({e})')
    if not already:
        added = False
        if bt:
            try:
                api('POST', f'/v1/betaGroups/{gid}/relationships/betaTesters',
                    {'data': [{'type': 'betaTesters', 'id': bt['id']}]})
                added = True
                out.append(f"added existing betaTester {bt['id']} to group")
            except ApiError as e:
                out.append(f'add-by-id failed ({e}); will POST new assignment')
        if not added:
            try:
                r = api('POST', '/v1/betaTesters', {'data': {'type': 'betaTesters', 'attributes': {
                    'email': email, 'firstName': first, 'lastName': last},
                    'relationships': {'betaGroups': {'data': [{'type': 'betaGroups', 'id': gid}]}}}})
                bt = r.get('data') or bt
                out.append('created/assigned betaTester via POST /v1/betaTesters')
            except ApiError as e:
                raise Exception(f'failed to add tester: {e}')
    else:
        out.append('tester already in group')

    # confirm membership
    members = get_all(f'/v1/betaGroups/{gid}/betaTesters?limit=50')
    out.append('group testers: ' + ', '.join(f"{t['attributes'].get('firstName','')} {t['attributes'].get('lastName','')} {mask_email(t['attributes'].get('email'))}" for t in members) or '(none)')

    # assign build 2 (may be a no-op when hasAccessToAllBuilds is true)
    try:
        api('POST', f'/v1/betaGroups/{gid}/relationships/builds', {'data': [{'type': 'builds', 'id': bid}]})
        out.append('POST group/builds for build 2 returned ok')
    except ApiError as e:
        out.append(f'POST group/builds: {e}')

    state = None
    for i in range(18):
        d = beta_detail()
        attrs = d.get('attributes') or {}
        state = attrs.get('internalBuildState')
        enc = api('GET', f'/v1/builds/{bid}')['data']['attributes'].get('usesNonExemptEncryption')
        out.append(f"internalBuildState={state} external={attrs.get('externalBuildState')} encryption={enc} (poll {i})")
        if state == 'MISSING_EXPORT_COMPLIANCE':
            api('PATCH', f'/v1/builds/{bid}', {'data': {'type': 'builds', 'id': bid, 'attributes': {'usesNonExemptEncryption': False}}})
        if state == 'IN_BETA_TESTING':
            break
        if state in ('EXPIRED', 'PROCESSING_EXCEPTION') and i >= 2:
            break
        time.sleep(8)
    appear = state == 'IN_BETA_TESTING'
    maybe = state == 'READY_FOR_BETA_TESTING'
    out.append(
        'should appear in TestFlight: yes (IN_BETA_TESTING)' if appear else
        'may appear shortly (READY_FOR_BETA_TESTING; still distributing)' if maybe else
        f'not yet, state={state}')
    return '; '.join(out)


@step('5 replace IAP review screenshots', opt_in=True)
def s_replace_shots():
    """Delete each IAP's existing review screenshot and upload store/iap_review_screenshot.png.
    Does not touch prices, names, localizations, or availability. Opt-in: only_steps=5.
    """
    path = REVIEW_SHOT
    if not os.path.isfile(path):
        raise Exception(f'missing {path}')
    w, h = png_size(path)
    if (w, h) != (1320, 2868):
        raise Exception(f'review screenshot must be 1320x2868 (iPhone 6.9"), got {w}x{h}')
    iaps = get_all(f'/v1/apps/{APP}/inAppPurchasesV2?limit=200')
    res = []
    for c in IAPS:
        iap = next((i for i in iaps if i['attributes'].get('productId') == c['productId']), None)
        if not iap:
            res.append(f"{c['productId']}: FAILED not found")
            continue
        iid = iap['id']
        st_before = iap['attributes'].get('state')
        try:
            deleted = delete_review_screenshot(iid)
            sid, ss = upload_review_screenshot(iid, path)
            st = api('GET', f'/v2/inAppPurchases/{iid}')['data']['attributes'].get('state')
            # brief wait if Apple is still flipping out of MISSING_METADATA
            for _ in range(15):
                if st == 'READY_TO_SUBMIT':
                    break
                time.sleep(2)
                st = api('GET', f'/v2/inAppPurchases/{iid}')['data']['attributes'].get('state')
            shot = try_get(f'/v2/inAppPurchases/{iid}/appStoreReviewScreenshot')
            ads = ((shot or {}).get('data') or {}).get('attributes', {}).get('assetDeliveryState') or {}
            line = f"{c['productId']}: {deleted}; screenshot={ads.get('state')} id={sid}; state={st} (was {st_before})"
            if ads.get('state') != 'COMPLETE' or st != 'READY_TO_SUBMIT':
                res.append(f"{line} FAILED")
            else:
                res.append(line)
        except Exception as e:
            res.append(f"{c['productId']}: FAILED {e if isinstance(e, ApiError) else traceback.format_exc()[-600:]}")
            log('  !!', res[-1])
    if any('FAILED' in r for r in res):
        raise Exception(' | '.join(res))
    return ' | '.join(res)

s_iaps(); s_gc(); s_builds(); s_tf(); s_replace_shots()
log('\n================ SUMMARY (nothing submitted for review)')
for n, s, m in RESULTS: log(f'{s:7} {n} :: {m}')
sys.exit(1 if any(s != 'OK' for _, s, _ in RESULTS) else 0)
