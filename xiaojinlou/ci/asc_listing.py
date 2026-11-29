#!/usr/bin/env python3
"""Fill the 宵禁楼 App Store Connect 1.0 listing from store/asc_metadata.json.

Never submits for review. Never changes price, availability, IAP, or review contact.
Secrets: ASC_KEY_ID, ASC_ISSUER_ID, ASC_KEY_PATH. Do not print or commit them.
"""
import hashlib, json, os, re, sys, time, traceback, urllib.error, urllib.request
import jwt

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
CFG = json.load(open(os.path.join(ROOT, 'store/asc_metadata.json'), encoding='utf8'))
KEY_ID = os.environ['ASC_KEY_ID']; ISSUER = os.environ['ASC_ISSUER_ID']
KEY = open(os.environ['ASC_KEY_PATH']).read()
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

class ApiError(Exception):
    def __init__(self, code, body):
        self.code = code; self.body = body
        super().__init__(f'HTTP {code}: {body[:1500]}')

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
            if e.code in (429, 500, 502, 503) and attempt < 3:
                time.sleep(3 * (attempt + 1)); continue
            raise ApiError(e.code, txt)

def get_all(path):
    out = []; url = path
    while url:
        r = api('GET', url); out += r.get('data', []); url = (r.get('links') or {}).get('next')
    return out

def log(*a): print(' '.join(str(x) for x in a), flush=True)

RESULTS = []
def step(name):
    def deco(fn):
        def run(*a, **k):
            if ONLY and name.split()[0] not in ONLY: return None
            log(f'\n=== {name}')
            try:
                r = fn(*a, **k); RESULTS.append((name, 'OK', r or '')); log('  ->', r or 'ok'); return r
            except Exception as e:
                msg = str(e) if isinstance(e, ApiError) else traceback.format_exc()
                RESULTS.append((name, 'FAILED', msg[:800])); log('  FAILED:', msg[:3000])
        return run
    return deco

app_list = api('GET', f"/v1/apps?filter[bundleId]={CFG['bundleId']}")['data']
app = [a for a in app_list if a['attributes']['bundleId'] == CFG['bundleId']][0]
APP = app['id']
log('App', APP, app['attributes']['name'], 'primaryLocale=', app['attributes'].get('primaryLocale'))
if app['attributes']['bundleId'] != 'com.fhao.xiaojinlou':
    raise SystemExit('Refusing to run: bundle is not com.fhao.xiaojinlou')

def edit_app_info():
    infos = api('GET', f'/v1/apps/{APP}/appInfos')['data']
    for st in ('PREPARE_FOR_SUBMISSION', 'DEVELOPER_REJECTED', 'REJECTED', 'METADATA_REJECTED', 'WAITING_FOR_REVIEW'):
        for i in infos:
            if i['attributes'].get('appStoreState') == st or i['attributes'].get('state') in (st, 'PREPARE_FOR_SUBMISSION'):
                return i
    return infos[0]

VERSION = None
def get_version():
    vs = api('GET', f'/v1/apps/{APP}/appStoreVersions?filter[platform]=IOS&limit=50')['data']
    editable = [v for v in vs if v['attributes'].get('appStoreState') in ('PREPARE_FOR_SUBMISSION', 'DEVELOPER_REJECTED', 'REJECTED', 'METADATA_REJECTED')
                or v['attributes'].get('appVersionState') in ('PREPARE_FOR_SUBMISSION', 'DEVELOPER_REJECTED', 'REJECTED', 'METADATA_REJECTED')]
    # prefer the configured version string if several drafts exist
    want = [v for v in editable if v['attributes'].get('versionString') == CFG['version']]
    if want: return want[0]
    if editable: return editable[0]
    log('  no editable version -> creating', CFG['version'])
    return api('POST', '/v1/appStoreVersions', {'data': {'type': 'appStoreVersions',
        'attributes': {'platform': 'IOS', 'versionString': CFG['version']},
        'relationships': {'app': {'data': {'type': 'apps', 'id': APP}}}}})['data']

def version():
    global VERSION
    if not VERSION: VERSION = get_version()
    return VERSION

def version_locs():
    return {l['attributes']['locale']: l for l in get_all(f"/v1/appStoreVersions/{version()['id']}/appStoreVersionLocalizations")}

@step('1 app (content rights, primary locale)')
def s_app():
    attrs = {'contentRightsDeclaration': 'DOES_NOT_USE_THIRD_PARTY_CONTENT'}
    if app['attributes'].get('primaryLocale') != CFG['primaryLocale']:
        attrs['primaryLocale'] = CFG['primaryLocale']
    api('PATCH', f'/v1/apps/{APP}', {'data': {'type': 'apps', 'id': APP, 'attributes': attrs}})
    return attrs

@step('2 app info (category, names, subtitles, privacy URL)')
def s_appinfo():
    info = edit_app_info(); iid = info['id']; done = []
    c = CFG['category']
    api('PATCH', f'/v1/appInfos/{iid}', {'data': {'type': 'appInfos', 'id': iid, 'relationships': {
        'primaryCategory': {'data': {'type': 'appCategories', 'id': c['primary']}},
        'primarySubcategoryOne': {'data': {'type': 'appCategories', 'id': c['sub1']}},
        'primarySubcategoryTwo': {'data': {'type': 'appCategories', 'id': c['sub2']}}}}})
    done.append('category GAMES/STRATEGY+CASUAL')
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
    decl = None
    try:
        info = edit_app_info()
        decl = api('GET', f"/v1/appInfos/{info['id']}/ageRatingDeclaration")['data']
    except Exception:
        v = get_version()
        decl = api('GET', f"/v1/appStoreVersions/{v['id']}/ageRatingDeclaration")['data']
    known = set((decl.get('attributes') or {}).keys())
    want = {k: v for k, v in CFG['ageRating'].items() if (not known) or k in known}
    skipped = sorted(set(CFG['ageRating']) - set(want))
    # Apple sometimes requires newly added yes/no fields on every PATCH.
    for attempt in range(6):
        try:
            api('PATCH', f"/v1/ageRatingDeclarations/{decl['id']}", {'data': {'type': 'ageRatingDeclarations', 'id': decl['id'], 'attributes': want}})
            return f'patched {sorted(want)} skipped {skipped}'
        except ApiError as e:
            m = re.search(r"attribute '([A-Za-z]+)'", str(e) or '')
            if e.code == 409 and m and 'REQUIRED' in str(e):
                attr = m.group(1)
                if attr not in want:
                    # Boolean-style questions default to no; string scales default to NONE.
                    cur = (decl.get('attributes') or {}).get(attr)
                    if isinstance(cur, bool) or attr in ('socialMedia', 'advertising', 'gambling', 'lootBox',
                                                         'unrestrictedWebAccess', 'userGeneratedContent',
                                                         'messagingAndChat', 'parentalControls', 'ageAssurance',
                                                         'healthOrWellnessTopics'):
                        want[attr] = False
                    else:
                        want[attr] = 'NONE'
                    log(f'  retry with required {attr}={want[attr]}')
                    continue
            raise

@step('4 version (copyright, release type MANUAL)')
def s_version():
    global VERSION
    v = get_version(); VERSION = v
    attrs = {'copyright': CFG['copyright'], 'releaseType': CFG['releaseType']}
    if v['attributes'].get('versionString') != CFG['version']:
        attrs['versionString'] = CFG['version']
    api('PATCH', f"/v1/appStoreVersions/{v['id']}", {'data': {'type': 'appStoreVersions', 'id': v['id'], 'attributes': attrs}})
    return f"version {v['id']} ({v['attributes'].get('versionString')}, state {v['attributes'].get('appStoreState') or v['attributes'].get('appVersionState')}) {attrs}"

@step('5 version localizations (description, keywords, promo text, support URL)')
def s_vloc():
    locs = version_locs(); done = []; errs = []
    for loc, d in CFG['locales'].items():
        attrs = {'description': d['description'], 'keywords': d['keywords'],
                 'promotionalText': d['promotionalText'], 'supportUrl': CFG['urls']['support']}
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
    return ', '.join(done) + " (What's New skipped on a first version)"

def upload_ops(ops, path):
    blob = open(path, 'rb').read()
    for op in ops:
        chunk = blob[op['offset']:op['offset'] + op['length']]
        req = urllib.request.Request(op['url'], method=op['method'], data=chunk,
                                     headers={h['name']: h['value'] for h in op.get('requestHeaders', [])})
        with urllib.request.urlopen(req, timeout=300) as r: r.read()
    return hashlib.md5(blob).hexdigest()

def ensure_set(lid, display_type, fallback=None):
    sets = get_all(f'/v1/appStoreVersionLocalizations/{lid}/appScreenshotSets')
    st = next((s for s in sets if s['attributes']['screenshotDisplayType'] == display_type), None)
    if st: return st, display_type
    try:
        st = api('POST', '/v1/appScreenshotSets', {'data': {'type': 'appScreenshotSets', 'attributes': {'screenshotDisplayType': display_type},
            'relationships': {'appStoreVersionLocalization': {'data': {'type': 'appStoreVersionLocalizations', 'id': lid}}}}})['data']
        return st, display_type
    except ApiError as e:
        if fallback and ('ENUM' in str(e) or 'is not a valid' in str(e) or e.code in (400, 409)):
            log(f'  {display_type} not available, falling back to {fallback}')
            st = next((s for s in sets if s['attributes']['screenshotDisplayType'] == fallback), None)
            if st: return st, fallback
            st = api('POST', '/v1/appScreenshotSets', {'data': {'type': 'appScreenshotSets', 'attributes': {'screenshotDisplayType': fallback},
                'relationships': {'appStoreVersionLocalization': {'data': {'type': 'appStoreVersionLocalizations', 'id': lid}}}}})['data']
            return st, fallback
        raise

def upload_set(lid, display_type, directory, loc, fallback=None):
    files = sorted(f for f in os.listdir(directory) if f.endswith('.png') and not f.startswith('contact'))
    if not files:
        raise Exception(f'no pngs in {directory}')
    st, used = ensure_set(lid, display_type, fallback)
    for old in get_all(f"/v1/appScreenshotSets/{st['id']}/appScreenshots"):
        api('DELETE', f"/v1/appScreenshots/{old['id']}")
    ids = []
    for f in files:
        p = os.path.join(directory, f)
        r = api('POST', '/v1/appScreenshots', {'data': {'type': 'appScreenshots', 'attributes': {'fileName': f'{loc}_{used}_{f}', 'fileSize': os.path.getsize(p)},
            'relationships': {'appScreenshotSet': {'data': {'type': 'appScreenshotSets', 'id': st['id']}}}}})['data']
        md5 = upload_ops(r['attributes']['uploadOperations'], p)
        api('PATCH', f"/v1/appScreenshots/{r['id']}", {'data': {'type': 'appScreenshots', 'id': r['id'], 'attributes': {'uploaded': True, 'sourceFileChecksum': md5}}})
        ids.append(r['id'])
    api('PATCH', f"/v1/appScreenshotSets/{st['id']}/relationships/appScreenshots", {'data': [{'type': 'appScreenshots', 'id': i} for i in ids]})
    states = {}
    for _ in range(48):
        states = {i: (api('GET', f'/v1/appScreenshots/{i}')['data']['attributes'].get('assetDeliveryState') or {}).get('state') for i in ids}
        if all(s in ('COMPLETE', 'FAILED') for s in states.values()): break
        time.sleep(5)
    bad = [i for i, s in states.items() if s != 'COMPLETE']
    if bad:
        errs = [api('GET', f'/v1/appScreenshots/{i}')['data']['attributes'].get('assetDeliveryState') for i in bad]
        raise Exception(f'{loc} {used}: {len(bad)} screenshots not processed: {errs}')
    return f'{used} x{len(ids)}'

@step('6 screenshots (iPhone 6.9" and 6.5")')
def s_shots():
    locs = version_locs(); summary = []
    for loc in CFG['screenshotLocales']:
        if loc not in locs:
            raise Exception(f'missing version localization {loc}')
        lid = locs[loc]['id']
        parts = []
        for spec in CFG['screenshotSets']:
            d = os.path.join(ROOT, spec['dir'])
            # Prefer the official 6.9 type when asking for 67 with a 69 fallback swapped:
            display = spec['displayType']
            fallback = spec.get('fallbackType')
            # If 6.9 type exists, try it first for the 6.9 folder
            if 'iphone_69' in spec['dir'] and fallback == 'APP_IPHONE_69':
                display, fallback = 'APP_IPHONE_69', 'APP_IPHONE_67'
            parts.append(upload_set(lid, display, d, loc, fallback))
        summary.append(f'{loc}: ' + ', '.join(parts))
    return '; '.join(summary)

@step('7 attach build to the 1.0.0 draft')
def s_attach():
    num = os.environ.get('BUILD_NUMBER', '').strip()
    if not num:
        return 'skipped (no BUILD_NUMBER)' 
    ver = CFG['version']
    b = None
    last = 'none'
    # Apple often needs several minutes after a TestFlight upload before processingState=VALID.
    for i in range(60):
        found = api('GET', f"/v1/builds?filter[app]={APP}&filter[version]={num}&filter[preReleaseVersion.version]={ver}&limit=10")['data']
        # fall back: some queries miss preReleaseVersion; filter by version only then match
        if not found:
            found = [x for x in api('GET', f"/v1/builds?filter[app]={APP}&filter[version]={num}&limit=20")['data']
                     if True]
        if found:
            b = found[0]
            st = (b['attributes'] or {}).get('processingState')
            last = f"{b['id']} processingState={st} expired={b['attributes'].get('expired')}"
            log('  ', last)
            if st == 'VALID':
                break
            if st == 'FAILED' or st == 'INVALID':
                raise Exception(f'build {num} is {st}')
        else:
            last = 'not found yet'
            log('  ', last)
        time.sleep(20)
    if not b or (b['attributes'] or {}).get('processingState') != 'VALID':
        raise Exception(f'build {num} for {ver} not VALID after waiting ({last})')
    a = b['attributes']
    if a.get('usesNonExemptEncryption') is None:
        api('PATCH', f"/v1/builds/{b['id']}", {'data': {'type': 'builds', 'id': b['id'], 'attributes': {'usesNonExemptEncryption': False}}})
    v = version()
    api('PATCH', f"/v1/appStoreVersions/{v['id']}/relationships/build", {'data': {'type': 'builds', 'id': b['id']}})
    # confirm
    rel = api('GET', f"/v1/appStoreVersions/{v['id']}/build").get('data') or {}
    got = rel.get('id')
    return f"build {num} ({b['id']}) attached to {v['attributes'].get('versionString')} ({v['id']}); link={got}"

# run
s_app(); s_appinfo(); s_age(); s_version(); s_vloc(); s_shots(); s_attach()

log('\n========== SUMMARY ==========')
failed = 0
for name, st, detail in RESULTS:
    log(f'{st:6} {name}  {detail}')
    if st != 'OK': failed += 1
log('Never submitted for review.')
sys.exit(1 if failed else 0)
