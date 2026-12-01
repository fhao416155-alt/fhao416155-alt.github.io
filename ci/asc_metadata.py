#!/usr/bin/env python3
"""Fill the App Store Connect listing from store/asc_metadata.json (run in CI).

Each step is independent; a summary is printed at the end and the script exits 1 if any
step failed (so the workflow can be re-run after a fix).
Set SUBMIT=SUBMIT to also send the version for App Review (release type stays MANUAL;
nothing is auto-released). Any other value only fills the listing.
Secrets come from env: ASC_KEY_ID, ASC_ISSUER_ID, ASC_KEY_PATH, ASC_REVIEW_PHONE, ASC_REVIEW_EMAIL.
The phone / email are never printed.
"""
import hashlib, json, os, sys, time, traceback, urllib.error, urllib.request
import jwt

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
CFG = json.load(open(os.path.join(ROOT, 'store/asc_metadata.json'), encoding='utf8'))
KEY_ID = os.environ['ASC_KEY_ID']; ISSUER = os.environ['ASC_ISSUER_ID']
KEY = open(os.environ['ASC_KEY_PATH']).read()
PHONE = os.environ.get('ASC_REVIEW_PHONE', '').strip(); EMAIL = os.environ.get('ASC_REVIEW_EMAIL', '').strip()
SECRETS = [s for s in (PHONE, EMAIL) if s]
API = 'https://api.appstoreconnect.apple.com'
ONLY = set(filter(None, os.environ.get('ONLY_STEPS', '').split(',')))

_tok = {'t': None, 'exp': 0}
def token():
    if time.time() > _tok['exp'] - 60:
        now = int(time.time())
        _tok['t'] = jwt.encode({'iss': ISSUER, 'iat': now, 'exp': now + 1100, 'aud': 'appstoreconnect-v1'}, KEY,
                               algorithm='ES256', headers={'kid': KEY_ID, 'typ': 'JWT'})
        _tok['exp'] = now + 1100
    return _tok['t']

def scrub(s):
    s = str(s)
    for x in SECRETS: s = s.replace(x, '***')
    return s

class ApiError(Exception):
    def __init__(self, code, body): self.code = code; self.body = body; super().__init__(f'HTTP {code}: {scrub(body)[:1500]}')

def api(method, path, body=None, ok=(200, 201, 204)):
    url = path if path.startswith('http') else API + path
    data = json.dumps(body).encode() if body is not None else None
    for attempt in range(4):
        req = urllib.request.Request(url, method=method, data=data,
                                     headers={'Authorization': 'Bearer ' + token(), 'Content-Type': 'application/json'})
        try:
            with urllib.request.urlopen(req, timeout=120) as r:
                raw = r.read()
                return json.loads(raw) if raw else {}
        except urllib.error.HTTPError as e:
            txt = e.read().decode(errors='replace')
            if e.code in (429, 500, 502, 503) and attempt < 3: time.sleep(3 * (attempt + 1)); continue
            raise ApiError(e.code, txt)

def get_all(path):
    out = []; url = path
    while url:
        r = api('GET', url); out += r.get('data', []); url = (r.get('links') or {}).get('next')
    return out

def log(*a): print(scrub(' '.join(str(x) for x in a)), flush=True)

RESULTS = []
def step(name):
    def deco(fn):
        def run(*a, **k):
            if ONLY and name.split()[0] not in ONLY: return None
            log(f'\n=== {name}')
            try:
                r = fn(*a, **k); RESULTS.append((name, 'OK', r or '')); log('  ->', r or 'ok'); return r
            except Exception as e:
                msg = str(e) if isinstance(e, ApiError) else scrub(traceback.format_exc())
                RESULTS.append((name, 'FAILED', msg[:600])); log('  FAILED:', msg[:3000])
        return run
    return deco

# ------------------------------------------------------------------ app / version lookup
app = api('GET', f"/v1/apps?filter[bundleId]={CFG['bundleId']}")['data']
app = [a for a in app if a['attributes']['bundleId'] == CFG['bundleId']][0]
APP = app['id']
log('App', APP, app['attributes']['name'], 'primaryLocale=', app['attributes'].get('primaryLocale'))

def edit_app_info():
    infos = api('GET', f'/v1/apps/{APP}/appInfos')['data']
    for st in ('PREPARE_FOR_SUBMISSION', 'DEVELOPER_REJECTED', 'REJECTED', 'METADATA_REJECTED', 'WAITING_FOR_REVIEW'):
        for i in infos:
            if i['attributes'].get('appStoreState') == st or i['attributes'].get('state') in (st, 'PREPARE_FOR_SUBMISSION'):
                return i
    return infos[0]

def get_version():
    vs = api('GET', f'/v1/apps/{APP}/appStoreVersions?filter[platform]=IOS&limit=50')['data']
    editable = [v for v in vs if v['attributes'].get('appStoreState') in ('PREPARE_FOR_SUBMISSION', 'DEVELOPER_REJECTED', 'REJECTED', 'METADATA_REJECTED')
                or v['attributes'].get('appVersionState') in ('PREPARE_FOR_SUBMISSION', 'DEVELOPER_REJECTED', 'REJECTED', 'METADATA_REJECTED')]
    if editable: return editable[0]
    log('  no editable version -> creating', CFG['version'])
    return api('POST', '/v1/appStoreVersions', {'data': {'type': 'appStoreVersions',
        'attributes': {'platform': 'IOS', 'versionString': CFG['version']},
        'relationships': {'app': {'data': {'type': 'apps', 'id': APP}}}}})['data']

@step('1 app (content rights, primary locale)')
def s_app():
    attrs = {'contentRightsDeclaration': 'DOES_NOT_USE_THIRD_PARTY_CONTENT'}
    if app['attributes'].get('primaryLocale') != CFG['primaryLocale']: attrs['primaryLocale'] = CFG['primaryLocale']
    api('PATCH', f'/v1/apps/{APP}', {'data': {'type': 'apps', 'id': APP, 'attributes': attrs}})
    return attrs

@step('2 app info (category, names, subtitles, privacy URL)')
def s_appinfo():
    info = edit_app_info(); iid = info['id']; done = []
    c = CFG['category']
    try:
        api('PATCH', f'/v1/appInfos/{iid}', {'data': {'type': 'appInfos', 'id': iid, 'relationships': {
            'primaryCategory': {'data': {'type': 'appCategories', 'id': c['primary']}},
            'primarySubcategoryOne': {'data': {'type': 'appCategories', 'id': c['sub1']}},
            'primarySubcategoryTwo': {'data': {'type': 'appCategories', 'id': c['sub2']}}}}})
        done.append('category GAMES/PUZZLE+ADVENTURE')
    except ApiError as e:
        # Live 1.0.0 App Info is locked; a new version's App Info is editable after step 4.
        if e.code != 409:
            raise
        done.append(f'category left unchanged (HTTP 409, appInfo state={info["attributes"].get("appStoreState") or info["attributes"].get("state")})')
    locs = {l['attributes']['locale']: l for l in get_all(f'/v1/appInfos/{iid}/appInfoLocalizations')}
    errs = []
    for loc, d in CFG['locales'].items():
        attrs = {'name': d['name'], 'subtitle': d['subtitle'], 'privacyPolicyUrl': CFG['urls']['privacy']}
        try:
            if loc in locs:
                api('PATCH', f"/v1/appInfoLocalizations/{locs[loc]['id']}", {'data': {'type': 'appInfoLocalizations', 'id': locs[loc]['id'], 'attributes': attrs}})
            else:
                attrs['locale'] = loc
                api('POST', '/v1/appInfoLocalizations', {'data': {'type': 'appInfoLocalizations', 'attributes': attrs,
                    'relationships': {'appInfo': {'data': {'type': 'appInfos', 'id': iid}}}}})
            done.append(loc)
        except ApiError as e:
            errs.append(f'{loc}: {e}')
    if errs: raise Exception('; '.join(errs) + ' | done: ' + ', '.join(done))
    return ', '.join(done)

@step('3 age rating')
def s_age():
    info = edit_app_info()
    try:
        decl = api('GET', f"/v1/appInfos/{info['id']}/ageRatingDeclaration")['data']
    except ApiError:
        v = get_version(); decl = api('GET', f"/v1/appStoreVersions/{v['id']}/ageRatingDeclaration")['data']
    known = set(decl['attributes'].keys())
    want = {k: v for k, v in CFG['ageRating'].items() if k in known}
    skipped = sorted(set(CFG['ageRating']) - known)
    defaulted = {}
    for _ in range(20):
        try:
            api('PATCH', f"/v1/ageRatingDeclarations/{decl['id']}", {'data': {'type': 'ageRatingDeclarations', 'id': decl['id'], 'attributes': want}})
            break
        except ApiError as e:
            if e.code == 409 and 'not editable' in (e.body or '').lower():
                return 'age rating already locked on the live app info; left unchanged (same as 1.0.0)'
            errs = json.loads(e.body).get('errors', [])
            progressed = False
            for er in errs:
                attr = er.get('source', {}).get('pointer', '').split('/')[-1]; code = er.get('code', '')
                if not attr: continue
                if 'REQUIRED' in code and attr not in want:
                    want[attr] = False; defaulted[attr] = False; progressed = True      # every extra question: "No"
                elif attr in defaulted and defaulted[attr] is False:
                    want[attr] = 'NONE'; defaulted[attr] = 'NONE'; progressed = True    # enum question: "None"
                elif attr in want and attr not in defaulted:
                    want.pop(attr); skipped.append(attr); progressed = True
            if not progressed: raise
    got = api('GET', f"/v1/ageRatingDeclarations/{decl['id']}")['data']['attributes'] if False else {}
    return f'set {len(want)} answers; extra questions answered No/None: {defaulted}; not in API: {skipped}'

VERSION = None
@step('4 version (copyright, release type MANUAL)')
def s_version():
    global VERSION
    v = get_version(); VERSION = v
    attrs = {'copyright': CFG['copyright'], 'releaseType': CFG['releaseType']}
    if v['attributes'].get('versionString') != CFG['version']: attrs['versionString'] = CFG['version']
    api('PATCH', f"/v1/appStoreVersions/{v['id']}", {'data': {'type': 'appStoreVersions', 'id': v['id'], 'attributes': attrs}})
    return f"version {v['id']} ({v['attributes'].get('versionString')}, state {v['attributes'].get('appStoreState')}) {attrs}"

def version():
    global VERSION
    if not VERSION: VERSION = get_version()
    return VERSION

def version_locs():
    return {l['attributes']['locale']: l for l in get_all(f"/v1/appStoreVersions/{version()['id']}/appStoreVersionLocalizations")}

@step('5 version localizations (description, keywords, promo text, URLs)')
def s_vloc():
    locs = version_locs(); done = []; errs = []
    # what's New is allowed from the second version onward (1.0.0 could not set it).
    set_whats_new = CFG.get('version') != '1.0.0'
    for loc, d in CFG['locales'].items():
        attrs = {'description': d['description'], 'keywords': d['keywords'], 'promotionalText': d['promotionalText'],
                 'supportUrl': CFG['urls']['support'], 'marketingUrl': CFG['urls']['marketing']}
        if set_whats_new and d.get('whatsNew'):
            attrs['whatsNew'] = d['whatsNew']
        try:
            if loc in locs:
                api('PATCH', f"/v1/appStoreVersionLocalizations/{locs[loc]['id']}", {'data': {'type': 'appStoreVersionLocalizations', 'id': locs[loc]['id'], 'attributes': attrs}})
            else:
                attrs['locale'] = loc
                api('POST', '/v1/appStoreVersionLocalizations', {'data': {'type': 'appStoreVersionLocalizations', 'attributes': attrs,
                    'relationships': {'appStoreVersion': {'data': {'type': 'appStoreVersions', 'id': version()['id']}}}}})
            done.append(loc)
        except ApiError as e:
            errs.append(f'{loc}: {e}')
    if errs: raise Exception('; '.join(errs) + ' | done: ' + ', '.join(done))
    return ', '.join(done) + (" + What's New" if set_whats_new else " (What's New is not editable on a first version)")

def upload_ops(ops, path):
    blob = open(path, 'rb').read()
    for op in ops:
        chunk = blob[op['offset']:op['offset'] + op['length']]
        req = urllib.request.Request(op['url'], method=op['method'], data=chunk,
                                     headers={h['name']: h['value'] for h in op.get('requestHeaders', [])})
        with urllib.request.urlopen(req, timeout=300) as r: r.read()
    return hashlib.md5(blob).hexdigest()

@step('6 screenshots (iPhone 6.9")')
def s_shots():
    locs = version_locs(); summary = []
    for loc, rel in CFG['screenshotDirs'].items():
        d = os.path.join(ROOT, rel)
        files = sorted(f for f in os.listdir(d) if f.endswith('.png'))
        lid = locs[loc]['id']
        sets = get_all(f'/v1/appStoreVersionLocalizations/{lid}/appScreenshotSets')
        st = next((s for s in sets if s['attributes']['screenshotDisplayType'] == 'APP_IPHONE_67'), None)
        if not st:
            st = api('POST', '/v1/appScreenshotSets', {'data': {'type': 'appScreenshotSets', 'attributes': {'screenshotDisplayType': 'APP_IPHONE_67'},
                'relationships': {'appStoreVersionLocalization': {'data': {'type': 'appStoreVersionLocalizations', 'id': lid}}}}})['data']
        for old in get_all(f"/v1/appScreenshotSets/{st['id']}/appScreenshots"):
            api('DELETE', f"/v1/appScreenshots/{old['id']}")
        ids = []
        for f in files:
            p = os.path.join(d, f)
            r = api('POST', '/v1/appScreenshots', {'data': {'type': 'appScreenshots', 'attributes': {'fileName': f'{loc}_{f}', 'fileSize': os.path.getsize(p)},
                'relationships': {'appScreenshotSet': {'data': {'type': 'appScreenshotSets', 'id': st['id']}}}}})['data']
            md5 = upload_ops(r['attributes']['uploadOperations'], p)
            api('PATCH', f"/v1/appScreenshots/{r['id']}", {'data': {'type': 'appScreenshots', 'id': r['id'], 'attributes': {'uploaded': True, 'sourceFileChecksum': md5}}})
            ids.append(r['id'])
        api('PATCH', f"/v1/appScreenshotSets/{st['id']}/relationships/appScreenshots", {'data': [{'type': 'appScreenshots', 'id': i} for i in ids]})
        # wait for Apple's processing
        states = {}
        for _ in range(40):
            states = {i: (api('GET', f'/v1/appScreenshots/{i}')['data']['attributes'].get('assetDeliveryState') or {}).get('state') for i in ids}
            if all(s in ('COMPLETE', 'FAILED') for s in states.values()): break
            time.sleep(5)
        bad = [i for i, s in states.items() if s != 'COMPLETE']
        if bad:
            errs = [api('GET', f'/v1/appScreenshots/{i}')['data']['attributes'].get('assetDeliveryState') for i in bad]
            raise Exception(f'{loc}: {len(bad)} screenshots not processed: {errs}')
        summary.append(f'{loc}: {len(ids)}')
    return ', '.join(summary)

@step('7 App Review details (contact, notes, no demo account)')
def s_review():
    if not PHONE or not EMAIL: raise Exception('ASC_REVIEW_PHONE / ASC_REVIEW_EMAIL secrets missing')
    r = CFG['review']
    attrs = {'contactFirstName': r['firstName'], 'contactLastName': r['lastName'], 'contactPhone': PHONE, 'contactEmail': EMAIL,
             'demoAccountRequired': r['demoAccountRequired'], 'notes': r['notes']}
    vid = version()['id']
    try:
        cur = api('GET', f'/v1/appStoreVersions/{vid}/appStoreReviewDetail').get('data')
    except ApiError as e:
        if e.code != 404: raise
        cur = None
    if cur:
        api('PATCH', f"/v1/appStoreReviewDetails/{cur['id']}", {'data': {'type': 'appStoreReviewDetails', 'id': cur['id'], 'attributes': attrs}})
    else:
        api('POST', '/v1/appStoreReviewDetails', {'data': {'type': 'appStoreReviewDetails', 'attributes': attrs,
            'relationships': {'appStoreVersion': {'data': {'type': 'appStoreVersions', 'id': vid}}}}})
    return 'contact HAO FENG, phone+email from secrets, demo account not required, notes set'

def find_build(must_exist=False):
    queries = [
        f"/v1/builds?filter[app]={APP}&filter[version]={CFG['build']}&filter[preReleaseVersion.version]={CFG['version']}&limit=10",
        f"/v1/builds?filter[app]={APP}&filter[version]={CFG['build']}&limit=20",
    ]
    seen = []
    for q in queries:
        for b in api('GET', q).get('data') or []:
            if str((b.get('attributes') or {}).get('version')) != str(CFG['build']):
                continue
            if b['id'] not in {x['id'] for x in seen}:
                seen.append(b)
    if not seen and must_exist:
        raise Exception(f"build {CFG['build']} not found")
    return seen[0] if seen else None

@step('8 attach build')
def s_build():
    # TestFlight processing can lag the upload by 5–30 min; wait until VALID.
    b = None; a = {}
    for i in range(40):
        b = find_build()
        a = (b or {}).get('attributes') or {}
        st = a.get('processingState')
        if b and st == 'VALID':
            break
        log(f'  waiting for build {CFG["build"]} (found={bool(b)} processingState={st or "missing"}) try {i+1}/40')
        time.sleep(30)
    if not b:
        raise Exception(f"build {CFG['build']} not found after waiting")
    if a.get('processingState') != 'VALID':
        raise Exception(f"build {CFG['build']} processingState={a.get('processingState')} (need VALID)")
    if a.get('usesNonExemptEncryption') is None:
        api('PATCH', f"/v1/builds/{b['id']}", {'data': {'type': 'builds', 'id': b['id'], 'attributes': {'usesNonExemptEncryption': False}}})
    api('PATCH', f"/v1/appStoreVersions/{version()['id']}/relationships/build", {'data': {'type': 'builds', 'id': b['id']}})
    return f"build {CFG['build']} ({b['id']}) attached, expired={a.get('expired')}"

def territories():
    return [t['id'] for t in get_all('/v1/territories?limit=200')]

@step('9 price (free) + availability (no CHN / EU-27)')
def s_avail():
    out = []
    # --- price: free
    try:
        sched = api('GET', f'/v1/apps/{APP}/appPriceSchedule?include=manualPrices')
        has = bool((sched.get('data') or {}).get('relationships', {}).get('manualPrices', {}).get('data'))
    except ApiError as e:
        if e.code != 404: raise
        has = False
    if has:
        out.append('price schedule already set (left as is)')
    else:
        pts = api('GET', f'/v1/apps/{APP}/appPricePoints?filter[territory]=USA&limit=200')['data']
        free = next(p for p in pts if float(p['attributes']['customerPrice']) == 0)
        api('POST', '/v1/appPriceSchedules', {'data': {'type': 'appPriceSchedules', 'relationships': {
            'app': {'data': {'type': 'apps', 'id': APP}},
            'baseTerritory': {'data': {'type': 'territories', 'id': 'USA'}},
            'manualPrices': {'data': [{'type': 'appPrices', 'id': '${p0}'}]}}},
            'included': [{'type': 'appPrices', 'id': '${p0}', 'attributes': {'startDate': None},
                          'relationships': {'appPricePoint': {'data': {'type': 'appPricePoints', 'id': free['id']}}}}]})
        out.append('price set to Free')
    # --- availability
    excl = set(CFG['excludeTerritories']); allt = territories()
    avail = None
    try:
        avail = api('GET', f'/v1/apps/{APP}/appAvailabilityV2').get('data')
    except ApiError as e:
        if e.code != 404: raise
    if avail:
        tas = get_all(f"/v2/appAvailabilities/{avail['id']}/territoryAvailabilities?include=territory&limit=200")
        changed = 0
        for ta in tas:
            tid = ta['relationships']['territory']['data']['id']
            want = tid not in excl
            if ta['attributes'].get('available') != want:
                api('PATCH', f"/v1/territoryAvailabilities/{ta['id']}", {'data': {'type': 'territoryAvailabilities', 'id': ta['id'], 'attributes': {'available': want}}})
                changed += 1
        out.append(f'availability updated ({changed} territories changed)')
    else:
        inc = [{'type': 'territoryAvailabilities', 'id': f'${{{t}}}', 'attributes': {'available': t not in excl},
                'relationships': {'territory': {'data': {'type': 'territories', 'id': t}}}} for t in allt]
        api('POST', '/v2/appAvailabilities', {'data': {'type': 'appAvailabilities', 'attributes': {'availableInNewTerritories': False},
            'relationships': {'app': {'data': {'type': 'apps', 'id': APP}},
                              'territoryAvailabilities': {'data': [{'type': 'territoryAvailabilities', 'id': i['id']} for i in inc]}}},
            'included': inc})
        out.append(f'availability created: {len(allt) - len(excl & set(allt))} of {len(allt)} territories')
    return '; '.join(out)

@step('10 in-app purchase (localizations, price, availability, review screenshot)')
def s_iap():
    c = CFG['iap']; out = []
    iaps = get_all(f'/v1/apps/{APP}/inAppPurchasesV2?limit=200')
    iap = next((i for i in iaps if i['attributes'].get('productId') == c['productId']), None)
    if not iap: raise Exception(f"IAP {c['productId']} not found in App Store Connect")
    iid = iap['id']; st0 = iap['attributes'].get('state'); out.append(f"IAP state {st0}")
    # Already-approved IAP must stay unchanged on a version update (do not re-upload the review screenshot).
    if st0 in ('APPROVED', 'READY_FOR_SALE', 'ACCEPTED', 'PENDING_BINARY_APPROVAL'):
        out.append('already approved; left unchanged')
        return '; '.join(out)
    api('PATCH', f'/v2/inAppPurchases/{iid}', {'data': {'type': 'inAppPurchases', 'id': iid, 'attributes': {'reviewNote': c['reviewNote']}}})
    locs = {l['attributes']['locale']: l for l in get_all(f'/v2/inAppPurchases/{iid}/inAppPurchaseLocalizations')}
    for loc, d in c['loc'].items():
        if loc in locs:
            api('PATCH', f"/v1/inAppPurchaseLocalizations/{locs[loc]['id']}", {'data': {'type': 'inAppPurchaseLocalizations', 'id': locs[loc]['id'], 'attributes': d}})
        else:
            api('POST', '/v1/inAppPurchaseLocalizations', {'data': {'type': 'inAppPurchaseLocalizations', 'attributes': dict(d, locale=loc),
                'relationships': {'inAppPurchaseV2': {'data': {'type': 'inAppPurchases', 'id': iid}}}}})
    out.append('localizations ja/zh-Hans/en-US')
    # price: keep if already set
    try:
        ps = api('GET', f'/v2/inAppPurchases/{iid}/iapPriceSchedule?include=manualPrices')
        has = bool((ps.get('data') or {}).get('relationships', {}).get('manualPrices', {}).get('data'))
    except ApiError as e:
        if e.code != 404: raise
        has = False
    if has:
        out.append('price already set (left as is)')
    else:
        pts = get_all(f"/v2/inAppPurchases/{iid}/pricePoints?filter[territory]={c['baseTerritory']}&limit=200")
        pp = next(p for p in pts if float(p['attributes']['customerPrice']) == float(c['basePrice']))
        api('POST', '/v1/inAppPurchasePriceSchedules', {'data': {'type': 'inAppPurchasePriceSchedules', 'relationships': {
            'inAppPurchase': {'data': {'type': 'inAppPurchases', 'id': iid}},
            'baseTerritory': {'data': {'type': 'territories', 'id': c['baseTerritory']}},
            'manualPrices': {'data': [{'type': 'inAppPurchasePrices', 'id': '${p0}'}]}}},
            'included': [{'type': 'inAppPurchasePrices', 'id': '${p0}', 'attributes': {'startDate': None},
                          'relationships': {'inAppPurchaseV2': {'data': {'type': 'inAppPurchases', 'id': iid}},
                                            'inAppPurchasePricePoint': {'data': {'type': 'inAppPurchasePricePoints', 'id': pp['id']}}}}]})
        out.append(f"price set: {c['baseTerritory']} {c['basePrice']}")
    # availability
    try:
        av = api('GET', f'/v2/inAppPurchases/{iid}/inAppPurchaseAvailability').get('data')
    except ApiError as e:
        if e.code != 404: raise
        av = None
    if av:
        out.append('availability already set (left as is)')
    else:
        excl = set(CFG['excludeTerritories'])
        terr = [t for t in territories() if t not in excl]
        api('POST', '/v1/inAppPurchaseAvailabilities', {'data': {'type': 'inAppPurchaseAvailabilities', 'attributes': {'availableInNewTerritories': False},
            'relationships': {'inAppPurchase': {'data': {'type': 'inAppPurchases', 'id': iid}},
                              'availableTerritories': {'data': [{'type': 'territories', 'id': t} for t in terr]}}}})
        out.append(f'availability set ({len(terr)} territories)')
    # review screenshot
    try:
        cur = api('GET', f'/v2/inAppPurchases/{iid}/appStoreReviewScreenshot').get('data')
    except ApiError as e:
        if e.code != 404: raise
        cur = None
    if cur: api('DELETE', f"/v1/inAppPurchaseAppStoreReviewScreenshots/{cur['id']}")
    p = os.path.join(ROOT, c['reviewScreenshot'])
    r = api('POST', '/v1/inAppPurchaseAppStoreReviewScreenshots', {'data': {'type': 'inAppPurchaseAppStoreReviewScreenshots',
        'attributes': {'fileName': os.path.basename(p), 'fileSize': os.path.getsize(p)},
        'relationships': {'inAppPurchaseV2': {'data': {'type': 'inAppPurchases', 'id': iid}}}}})['data']
    md5 = upload_ops(r['attributes']['uploadOperations'], p)
    api('PATCH', f"/v1/inAppPurchaseAppStoreReviewScreenshots/{r['id']}", {'data': {'type': 'inAppPurchaseAppStoreReviewScreenshots', 'id': r['id'],
        'attributes': {'uploaded': True, 'sourceFileChecksum': md5}}})
    out.append('review screenshot uploaded')
    ss = None
    for _ in range(30):
        ss = (api('GET', f"/v1/inAppPurchaseAppStoreReviewScreenshots/{r['id']}")['data']['attributes'].get('assetDeliveryState') or {})
        if ss.get('state') in ('COMPLETE', 'FAILED'): break
        time.sleep(4)
    out.append(f"screenshot {ss.get('state')} {ss.get('errors') or ''}")
    full = api('GET', f'/v2/inAppPurchases/{iid}')['data']['attributes']
    out.append('attrs ' + json.dumps({k: full.get(k) for k in ('name', 'productId', 'inAppPurchaseType', 'state', 'familySharable', 'contentHosting', 'reviewNote')}, ensure_ascii=False))
    out.append('locs ' + json.dumps({l['attributes']['locale']: l['attributes'].get('state') for l in get_all(f'/v2/inAppPurchases/{iid}/inAppPurchaseLocalizations')}))
    st = api('GET', f'/v2/inAppPurchases/{iid}')['data']['attributes'].get('state')
    out.append(f'state now {st}')
    return '; '.join(out)

@step('11 submit for review (MANUAL release, no auto-release)')
def s_submit():
    if os.environ.get('SUBMIT', '').strip() != 'SUBMIT':
        return 'skipped (SUBMIT was not SUBMIT); listing only, not sent for review'
    prior = [(n, s, m) for n, s, m in RESULTS if not n.startswith('11')]
    if any(s != 'OK' for _, s, _ in prior):
        raise Exception('not submitting because an earlier step failed')
    vid = version()['id']
    ver = api('GET', f'/v1/appStoreVersions/{vid}')['data']
    attrs = ver['attributes'] or {}
    vstate = attrs.get('appStoreState') or attrs.get('appVersionState')
    if attrs.get('releaseType') != 'MANUAL' or attrs.get('versionString') != CFG['version']:
        api('PATCH', f'/v1/appStoreVersions/{vid}', {'data': {'type': 'appStoreVersions', 'id': vid,
            'attributes': {'releaseType': 'MANUAL', 'versionString': CFG['version']}}})
    if vstate in ('WAITING_FOR_REVIEW', 'IN_REVIEW', 'PENDING_DEVELOPER_RELEASE', 'PENDING_APPLE_RELEASE', 'READY_FOR_SALE'):
        return f'already past submission: {vstate} (releaseType=MANUAL; nothing auto-released)'
    if vstate not in ('PREPARE_FOR_SUBMISSION', 'DEVELOPER_REJECTED', 'REJECTED', 'METADATA_REJECTED', 'READY_FOR_REVIEW'):
        raise Exception(f'version {CFG["version"]} is in state {vstate}; cannot submit from here')
    subs = get_all(f'/v1/apps/{APP}/reviewSubmissions?filter[platform]=IOS&limit=50')
    inflight = [s for s in subs if (s.get('attributes') or {}).get('state') in ('WAITING_FOR_REVIEW', 'IN_REVIEW')]
    if inflight:
        s = inflight[0]
        return f"already in flight reviewSubmission {s['id']} state={(s.get('attributes') or {}).get('state')}"
    draft = next((s for s in subs if (s.get('attributes') or {}).get('state') in ('READY_FOR_REVIEW', 'UNRESOLVED_ISSUES')), None)
    if not draft:
        draft = api('POST', '/v1/reviewSubmissions', {'data': {'type': 'reviewSubmissions',
            'attributes': {'platform': 'IOS'},
            'relationships': {'app': {'data': {'type': 'apps', 'id': APP}}}}})['data']
    sid = draft['id']
    items = get_all(f'/v1/reviewSubmissions/{sid}/items?limit=200')
    already = False
    for it in items:
        rel = ((it.get('relationships') or {}).get('appStoreVersion') or {}).get('data') or {}
        if rel.get('id') == vid:
            already = True
            break
    if not already:
        try:
            api('POST', '/v1/reviewSubmissionItems', {'data': {'type': 'reviewSubmissionItems', 'relationships': {
                'reviewSubmission': {'data': {'type': 'reviewSubmissions', 'id': sid}},
                'appStoreVersion': {'data': {'type': 'appStoreVersions', 'id': vid}}}}})
        except ApiError as e:
            body = (e.body or '').lower()
            if 'already' not in body and 'duplicate' not in body and e.code not in (409,):
                raise
    api('PATCH', f'/v1/reviewSubmissions/{sid}', {'data': {'type': 'reviewSubmissions', 'id': sid,
        'attributes': {'submitted': True}}})
    time.sleep(2)
    ver2 = api('GET', f'/v1/appStoreVersions/{vid}')['data']
    vstate2 = ver2['attributes'].get('appStoreState') or ver2['attributes'].get('appVersionState')
    sub2 = api('GET', f'/v1/reviewSubmissions/{sid}')['data']
    sstate = (sub2.get('attributes') or {}).get('state')
    return f"SUBMITTED version {CFG['version']} build {CFG['build']} appState={vstate2} reviewSubmission={sid} state={sstate} releaseType=MANUAL"

for fn in (s_app, s_version, s_appinfo, s_age, s_vloc, s_shots, s_review, s_build, s_avail, s_iap, s_submit):
    fn()

submitted = any('SUBMITTED' in str(m) for _, s, m in RESULTS if s == 'OK')
log('\n================ SUMMARY' + (' (submitted for review, MANUAL release, not released)' if submitted else ' (listing only; not submitted for review)'))
for n, s, m in RESULTS: log(f'{s:7} {n} :: {m}')
sys.exit(1 if any(s != 'OK' for _, s, _ in RESULTS) else 0)
