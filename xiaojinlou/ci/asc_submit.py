#!/usr/bin/env python3
"""Submit 宵禁楼 1.0.0 (build 13) for App Review.

Fills review contact from ASC_REVIEW_PHONE / ASC_REVIEW_EMAIL (never printed or committed),
confirms build 13 + MANUAL release, adds the three IAPs and the Game Center leaderboard
to a review submission, then submits. Never creates a second submission if one is already
in flight. Stops with a clear click list if a simple metadata fix is not enough.
"""
import json, os, sys, time, traceback, urllib.error, urllib.parse, urllib.request
import jwt

KEY_ID = os.environ['ASC_KEY_ID']; ISSUER = os.environ['ASC_ISSUER_ID']
KEY = open(os.environ['ASC_KEY_PATH']).read()
API = 'https://api.appstoreconnect.apple.com'
BUNDLE = 'com.fhao.xiaojinlou'
VERSION = '1.0.0'
BUILD_NUMBER = os.environ.get('BUILD_NUMBER', '13').strip() or '13'
PHONE = os.environ.get('ASC_REVIEW_PHONE', '').strip()
EMAIL = os.environ.get('ASC_REVIEW_EMAIL', '').strip()
SECRETS = [s for s in (PHONE, EMAIL) if s]

IAP_IDS = [
    'com.fhao.xiaojinlou.noads',
    'com.fhao.xiaojinlou.skin_yukata',
    'com.fhao.xiaojinlou.skin_fox',
]
LEADERBOARD_VID = 'xiaojinlou.longest_survival'

NOTES = (
    "No account or login is required. The game can be played immediately; progress is saved on "
    "the device (and with a save code the player keeps). There is no Sign in with Apple or Google.\n\n"
    "In-app purchases (all non-consumable): from the title screen open Shop (香火商店 / Incense Shop), "
    "then the Ad-Free tab (免广告).\n"
    "- Remove Ads Forever (com.fhao.xiaojinlou.noads)\n"
    "- Outfit “Summer Festival · Yukata” (com.fhao.xiaojinlou.skin_yukata)\n"
    "- Outfit “Fox Mask · Nightwalker” (com.fhao.xiaojinlou.skin_fox)\n"
    "Restore Purchases is at the bottom of the same Ad-Free tab.\n\n"
    "Game Center: the “Longest Survival” leaderboard (xiaojinlou.longest_survival). The game "
    "quietly authenticates at launch and submits the run’s survival time when a match ends. "
    "The Leaderboard button on the title screen opens it.\n\n"
    "Ads: Google AdMob rewarded video and interstitial ads. The App Tracking Transparency prompt "
    "appears once at first launch; declining does not change gameplay. Buying Remove Ads Forever "
    "turns off all ads and grants every “watch video” reward instantly.\n\n"
    "Languages: Japanese (primary), Simplified Chinese, and English. Single-player cartoon / "
    "fantasy door-defense only. No chat, user-generated content, or gambling."
)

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
    for x in sorted(SECRETS, key=len, reverse=True):
        s = s.replace(x, '***')
        s = s.replace(urllib.parse.quote(x), '***')
    return s

class ApiError(Exception):
    def __init__(self, code, body):
        self.code = code; self.body = body
        super().__init__(f'HTTP {code}: {scrub(body)[:2000]}')

def api(method, path, body=None):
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

def log(*a): print(scrub(' '.join(str(x) for x in a)), flush=True)

def try_get(path):
    try:
        return api('GET', path)
    except ApiError as e:
        if e.code in (404, 400):
            return None
        raise

STOPS = []
def stop(msg):
    STOPS.append(msg); log('  STOP:', msg)

# ------------------------------------------------------------------ lookup
apps = [a for a in api('GET', f'/v1/apps?filter[bundleId]={BUNDLE}')['data'] if a['attributes']['bundleId'] == BUNDLE]
if not apps:
    raise SystemExit(f'app {BUNDLE} not found')
APP = apps[0]
APP_ID = APP['id']
log('App', APP_ID, APP['attributes'].get('name'), 'primaryLocale=', APP['attributes'].get('primaryLocale'))

vs = api('GET', f'/v1/apps/{APP_ID}/appStoreVersions?filter[platform]=IOS&limit=50')['data']
ver = next((v for v in vs if v['attributes'].get('versionString') == VERSION), None)
if not ver:
    raise SystemExit(f'version {VERSION} not found')
VID = ver['id']
vstate = ver['attributes'].get('appStoreState') or ver['attributes'].get('appVersionState')
log('Version', VID, VERSION, 'state=', vstate, 'releaseType=', ver['attributes'].get('releaseType'))

if vstate in ('WAITING_FOR_REVIEW', 'IN_REVIEW', 'PENDING_DEVELOPER_RELEASE', 'PENDING_APPLE_RELEASE', 'READY_FOR_SALE'):
    log('Already past submission:', vstate)
    print('\nFINAL_STATE', vstate)
    sys.exit(0)
if vstate not in ('PREPARE_FOR_SUBMISSION', 'DEVELOPER_REJECTED', 'REJECTED', 'METADATA_REJECTED', 'READY_FOR_REVIEW'):
    stop(f'version {VERSION} is in state {vstate}; cannot submit from here. Check App Store Connect.')
    print('\nBLOCKED')
    sys.exit(1)

# ------------------------------------------------------------------ 1 build 13
log('\n=== 1 attach / confirm build', BUILD_NUMBER)
bs = [b for b in api('GET', f'/v1/builds?filter[app]={APP_ID}&filter[version]={BUILD_NUMBER}&limit=20')['data']
      if str(b['attributes'].get('version')) == BUILD_NUMBER]
if not bs:
    stop(f'build {BUILD_NUMBER} not found on the app. Re-upload TestFlight or pick the build in App Store Connect → 1.0.0 → 构建版本.')
    print('\nBLOCKED'); sys.exit(1)
build = bs[0]
ba = build['attributes']
log('  build', build['id'], 'processingState=', ba.get('processingState'), 'expired=', ba.get('expired'))
if ba.get('processingState') != 'VALID':
    stop(f'build {BUILD_NUMBER} processingState={ba.get("processingState")} (need VALID). Wait for processing, then retry.')
    print('\nBLOCKED'); sys.exit(1)
if ba.get('usesNonExemptEncryption') is None:
    api('PATCH', f"/v1/builds/{build['id']}", {'data': {'type': 'builds', 'id': build['id'],
        'attributes': {'usesNonExemptEncryption': False}}})
    log('  set usesNonExemptEncryption=false')
cur_build = (try_get(f'/v1/appStoreVersions/{VID}/build') or {}).get('data') or {}
if cur_build.get('id') != build['id']:
    api('PATCH', f'/v1/appStoreVersions/{VID}/relationships/build', {'data': {'type': 'builds', 'id': build['id']}})
    log('  attached build', BUILD_NUMBER, 'to', VERSION)
else:
    log('  already attached')

# ------------------------------------------------------------------ 2 MANUAL
log('\n=== 2 release type MANUAL')
if ver['attributes'].get('releaseType') != 'MANUAL' or ver['attributes'].get('versionString') != VERSION:
    api('PATCH', f'/v1/appStoreVersions/{VID}', {'data': {'type': 'appStoreVersions', 'id': VID,
        'attributes': {'releaseType': 'MANUAL', 'versionString': VERSION}}})
    log('  patched MANUAL')
else:
    log('  already MANUAL')

# ------------------------------------------------------------------ 3 review details
log('\n=== 3 App Review details')
if not PHONE or not EMAIL:
    stop('ASC_REVIEW_PHONE / ASC_REVIEW_EMAIL secrets are missing. Add them in the GitHub repo secrets (do not put them in the repo), then re-run.')
    print('\nBLOCKED'); sys.exit(1)
attrs = {
    'contactFirstName': 'HAO', 'contactLastName': 'FENG',
    'contactPhone': PHONE, 'contactEmail': EMAIL,
    'demoAccountRequired': False, 'notes': NOTES,
}
try:
    cur = api('GET', f'/v1/appStoreVersions/{VID}/appStoreReviewDetail').get('data')
except ApiError as e:
    if e.code != 404: raise
    cur = None
if cur:
    api('PATCH', f"/v1/appStoreReviewDetails/{cur['id']}", {'data': {'type': 'appStoreReviewDetails', 'id': cur['id'], 'attributes': attrs}})
    log('  patched review details (HAO FENG, demo account not required, notes set; phone/email from secrets)')
else:
    api('POST', '/v1/appStoreReviewDetails', {'data': {'type': 'appStoreReviewDetails', 'attributes': attrs,
        'relationships': {'appStoreVersion': {'data': {'type': 'appStoreVersions', 'id': VID}}}}})
    log('  created review details (HAO FENG, demo account not required, notes set; phone/email from secrets)')

# ------------------------------------------------------------------ 3b price (Free) — required even for a free app; do not change availability
log('\n=== 3b app price (Free)')
price_ok = False
try:
    sched = api('GET', f'/v1/apps/{APP_ID}/appPriceSchedule?include=manualPrices')
    manuals = (((sched.get('data') or {}).get('relationships') or {}).get('manualPrices') or {}).get('data') or []
    inc_prices = [x for x in (sched.get('included') or []) if x.get('type') == 'appPrices']
    price_ok = bool(manuals or inc_prices)
except ApiError as e:
    if e.code != 404:
        raise
if price_ok:
    log('  price schedule already has a manual price; left as is')
else:
    pts = api('GET', f'/v1/apps/{APP_ID}/appPricePoints?filter[territory]=USA&limit=200')['data']
    free = next((pt for pt in pts if float((pt.get('attributes') or {}).get('customerPrice') or '1') == 0), None)
    if not free:
        stop('Could not find the USA Free (0) price point. In App Store Connect: 宵禁楼 → Monetization (货币化) → Pricing and Availability (价格与销售范围) → Price → choose Free (免费 / $0.00) → Save, then retry.')
    else:
        payloads = [
            {'data': {'type': 'appPriceSchedules', 'relationships': {
                'app': {'data': {'type': 'apps', 'id': APP_ID}},
                'baseTerritory': {'data': {'type': 'territories', 'id': 'USA'}},
                'manualPrices': {'data': [{'type': 'appPrices', 'id': '${p0}'}]}}},
             'included': [{'type': 'appPrices', 'id': '${p0}', 'attributes': {},
                           'relationships': {'appPricePoint': {'data': {'type': 'appPricePoints', 'id': free['id']}}}}]},
            {'data': {'type': 'appPriceSchedules', 'relationships': {
                'app': {'data': {'type': 'apps', 'id': APP_ID}},
                'baseTerritory': {'data': {'type': 'territories', 'id': 'USA'}},
                'manualPrices': {'data': [{'type': 'appPrices', 'id': '${p0}'}]}}},
             'included': [{'type': 'appPrices', 'id': '${p0}', 'attributes': {'startDate': None},
                           'relationships': {'appPricePoint': {'data': {'type': 'appPricePoints', 'id': free['id']}}}}]},
        ]
        last = None
        set_ok = False
        for body in payloads:
            try:
                api('POST', '/v1/appPriceSchedules', body)
                set_ok = True
                log('  price set to Free (USD 0, base territory USA); availability was not changed')
                break
            except ApiError as e:
                last = e
                log('  price POST attempt failed:', e)
        if not set_ok:
            stop(f'Could not set the Free price via the API: {last}. In App Store Connect: 宵禁楼 → Monetization (货币化) → Pricing and Availability (价格与销售范围) → Price → choose Free (免费 / $0.00) → Save. Do not change countries. Then retry this workflow.')

# ------------------------------------------------------------------ 4 IAP versions
log('\n=== 4 In-app purchases')
iaps = get_all(f'/v1/apps/{APP_ID}/inAppPurchasesV2?limit=200')
iap_versions = []  # (productId, iap_id, version_id, iap_state)
for pid in IAP_IDS:
    iap = next((i for i in iaps if i['attributes'].get('productId') == pid), None)
    if not iap:
        stop(f'IAP {pid} not found in App Store Connect. Open Monetization → In-App Purchases and confirm the product exists.')
        continue
    iid = iap['id']
    st = iap['attributes'].get('state')
    log(f'  {pid} id={iid} state={st}')
    if st not in ('READY_TO_SUBMIT', 'WAITING_FOR_REVIEW', 'IN_REVIEW', 'READY_FOR_REVIEW', 'APPROVED', 'ACCEPTED', 'PENDING_BINARY_APPROVAL'):
        shot = try_get(f'/v2/inAppPurchases/{iid}/appStoreReviewScreenshot')
        shot_st = ((shot or {}).get('data') or {}).get('attributes', {}).get('assetDeliveryState', {}) if shot else None
        stop(f'IAP {pid} is {st}, not ready to submit (screenshot={shot_st}). In App Store Connect open the IAP, confirm localizations, price, and review screenshot, wait until the status is “Ready to Submit”, then retry. If the API cannot attach a first-time IAP, on version 1.0.0 scroll to “In-App Purchases and Subscriptions”, click +, and check this product.')
        continue
    vers = []
    for path in (f'/v2/inAppPurchases/{iid}/versions?limit=50', f'/v2/inAppPurchases/{iid}/inAppPurchaseVersions?limit=50'):
        r = try_get(path)
        if r and r.get('data'):
            vers = r['data']; break
    draft = next((v for v in vers if (v['attributes'] or {}).get('state') in (
        'PREPARE_FOR_SUBMISSION', 'READY_FOR_REVIEW', 'WAITING_FOR_REVIEW', 'IN_REVIEW', None, '')), None)
    if not draft and vers:
        draft = vers[0]
    if not draft:
        try:
            draft = api('POST', '/v1/inAppPurchaseVersions', {'data': {'type': 'inAppPurchaseVersions',
                'relationships': {'inAppPurchase': {'data': {'type': 'inAppPurchases', 'id': iid}}}}})['data']
            log(f'    created inAppPurchaseVersion {draft["id"]}')
        except ApiError as e:
            stop(f'Could not create an inAppPurchaseVersion for {pid}: {e}. If this is the first IAP of this type, you may need to add it on the 1.0.0 version page: “In-App Purchases and Subscriptions” → + → check {pid}, then Submit for Review together with the app.')
            continue
    iap_versions.append((pid, iid, draft['id'], st, (draft['attributes'] or {}).get('state')))
    log(f'    version {draft["id"]} state={(draft["attributes"] or {}).get("state")}')

# ------------------------------------------------------------------ 5 Game Center leaderboard version
log('\n=== 5 Game Center leaderboard')
gc_ver_id = None
gcd = (try_get(f'/v1/apps/{APP_ID}/gameCenterDetail') or {}).get('data')
if not gcd:
    stop('No Game Center detail on this app. Open App Store Connect → Game Center and confirm the “Longest Survival” leaderboard exists, or re-run the 宵禁楼 ASC setup workflow.')
else:
    lbs = get_all(f"/v1/gameCenterDetails/{gcd['id']}/gameCenterLeaderboards?limit=200")
    lb = next((l for l in lbs if l['attributes'].get('vendorIdentifier') == LEADERBOARD_VID), None)
    if not lb:
        stop(f'Leaderboard {LEADERBOARD_VID} not found. Open App Store Connect → Game Center and confirm it, or re-run ASC setup.')
    else:
        lid = lb['id']
        log(f'  leaderboard {lid} vendor={LEADERBOARD_VID}')
        # Ensure a Game Center app version is tied to this App Store version (first-time requirement).
        # CREATE cannot include the `enabled` attribute; set it with a later PATCH.
        try:
            gavs = []
            for path in (f"/v1/gameCenterDetails/{gcd['id']}/gameCenterAppVersions?include=appStoreVersion&limit=50",
                         f"/v1/gameCenterDetails/{gcd['id']}/gameCenterAppVersions?limit=50",
                         f"/v1/apps/{APP_ID}/gameCenterAppVersions?include=appStoreVersion&limit=50"):
                r = try_get(path)
                if r and r.get('data'):
                    gavs = r['data']
                    # Resolve appStoreVersion ids when the list payload omits relationship data.
                    for g in gavs:
                        rel = ((g.get('relationships') or {}).get('appStoreVersion') or {}).get('data') or {}
                        if not rel.get('id'):
                            r2 = try_get(f"/v1/gameCenterAppVersions/{g['id']}/appStoreVersion")
                            if r2 and r2.get('data'):
                                g.setdefault('relationships', {})['appStoreVersion'] = {'data': r2['data']}
                    break
            def _asv_id(g):
                return (((g.get('relationships') or {}).get('appStoreVersion') or {}).get('data') or {}).get('id')
            has = any(_asv_id(g) == VID for g in gavs)
            if not has:
                rel = try_get(f'/v1/appStoreVersions/{VID}/gameCenterAppVersion')
                if rel and rel.get('data'):
                    has = True
                    gavs = [rel['data']]
            gav = next((g for g in gavs if _asv_id(g) == VID), gavs[0] if has and gavs else None)
            if not gav:
                try:
                    gav = api('POST', '/v1/gameCenterAppVersions', {'data': {
                        'type': 'gameCenterAppVersions',
                        'relationships': {
                            'appStoreVersion': {'data': {'type': 'appStoreVersions', 'id': VID}},
                        }}})['data']
                    log('  created gameCenterAppVersion', gav['id'])
                except ApiError as e:
                    # A 409 may mean it already exists; try to re-read the relationship.
                    rel = try_get(f'/v1/appStoreVersions/{VID}/gameCenterAppVersion')
                    if rel and rel.get('data'):
                        gav = rel['data']
                        log('  found existing gameCenterAppVersion after create conflict', gav['id'])
                    else:
                        stop(f'Could not enable Game Center on version 1.0.0 via the API: {e}. In App Store Connect: 宵禁楼 → iOS 1.0.0 → scroll to Game Center → enable Game Center for this version, then retry.')
            if gav:
                log('  gameCenterAppVersion', gav.get('id'), 'enabled=', (gav.get('attributes') or {}).get('enabled'))
                if (gav.get('attributes') or {}).get('enabled') is not True:
                    try:
                        api('PATCH', f"/v1/gameCenterAppVersions/{gav['id']}", {'data': {
                            'type': 'gameCenterAppVersions', 'id': gav['id'],
                            'attributes': {'enabled': True}}})
                        log('  enabled Game Center on this version')
                    except ApiError as e:
                        stop(f'Game Center is linked but could not be enabled via the API: {e}. In App Store Connect: 宵禁楼 → iOS 1.0.0 → Game Center → turn it on for this version.')
        except Exception as e:
            if not isinstance(e, SystemExit):
                stop(f'Game Center app-version check failed: {e}. In App Store Connect: 宵禁楼 → iOS 1.0.0 → Game Center → enable Game Center for this version.')
            else:
                raise
        vers = []
        for path in (f'/v1/gameCenterLeaderboards/{lid}/gameCenterLeaderboardVersions?limit=50',
                     f'/v1/gameCenterLeaderboards/{lid}/versions?limit=50',
                     f'/v2/gameCenterLeaderboards/{lid}/versions?limit=50',
                     f'/v1/gameCenterLeaderboards/{lid}/releases?limit=50'):
            r = try_get(path)
            if r and r.get('data'):
                vers = r['data']; log('  listed versions via', path.split('?')[0]); break
        if not vers:
            inc = try_get(f'/v1/gameCenterLeaderboards/{lid}?include=gameCenterLeaderboardVersions,versions,releases')
            if inc and inc.get('included'):
                vers = [x for x in inc['included'] if 'leaderboardVersion' in x.get('type', '').lower() or x.get('type', '').endswith('Versions')]
        draft = vers[0] if vers else None
        if not draft:
            for typ, url in (('gameCenterLeaderboardVersions', '/v2/gameCenterLeaderboardVersions'),
                             ('gameCenterLeaderboardVersions', '/v1/gameCenterLeaderboardVersions')):
                try:
                    draft = api('POST', url, {'data': {'type': typ, 'relationships': {
                        'gameCenterLeaderboard': {'data': {'type': 'gameCenterLeaderboards', 'id': lid}}}}})['data']
                    log('  created leaderboard version', draft['id'], 'via', url)
                    break
                except ApiError as e:
                    log('  create', url, 'failed:', e)
        if not draft:
            stop('Could not find or create a Game Center leaderboard version for “Longest Survival”. In App Store Connect go to Game Center → the 最长存活 / Longest Survival leaderboard → Add for Review, add it to the same submission as version 1.0.0, then Submit for Review (or retry this workflow).')
        else:
            gc_ver_id = draft['id']
            log('  leaderboard version', gc_ver_id, 'state=', (draft['attributes'] or {}).get('state'))

if STOPS:
    log('\n=== stopped before creating a review submission ===')
    for s in STOPS:
        log('-', s)
    print('\nBLOCKED')
    sys.exit(1)

# ------------------------------------------------------------------ 6 assemble review submission
log('\n=== 6 review submission (assemble, do not submit yet)')
subs = get_all(f'/v1/apps/{APP_ID}/reviewSubmissions?filter[platform]=IOS&limit=50')
active_states = ('READY_FOR_REVIEW', 'WAITING_FOR_REVIEW', 'IN_REVIEW', 'UNRESOLVED_ISSUES')
active = [s for s in subs if (s['attributes'] or {}).get('state') in active_states]
drafts = [s for s in active if (s['attributes'] or {}).get('state') == 'READY_FOR_REVIEW']
inflight = [s for s in active if (s['attributes'] or {}).get('state') in ('WAITING_FOR_REVIEW', 'IN_REVIEW')]
if inflight:
    st = inflight[0]['attributes'].get('state')
    log('  a submission is already', st, inflight[0]['id'])
    print('\nFINAL_STATE', st)
    sys.exit(0)

sub = drafts[0] if len(drafts) == 1 else None
if len(drafts) > 1:
    stop(f'More than one READY_FOR_REVIEW draft exists ({[d["id"] for d in drafts]}). Open App Store Connect → the 1.0.0 submission, keep the intended draft, cancel extras, then retry.')
    print('\nBLOCKED'); sys.exit(1)
if not sub:
    sub = api('POST', '/v1/reviewSubmissions', {'data': {'type': 'reviewSubmissions',
        'attributes': {'platform': 'IOS'},
        'relationships': {'app': {'data': {'type': 'apps', 'id': APP_ID}}}}})['data']
    log('  created reviewSubmission', sub['id'])
else:
    log('  reusing draft reviewSubmission', sub['id'])
SID = sub['id']

item_paths = (
    f'/v1/reviewSubmissions/{SID}/items?include=appStoreVersion,inAppPurchaseVersion,gameCenterLeaderboardVersion,gameCenterAppVersion&limit=200',
    f'/v1/reviewSubmissions/{SID}/items?limit=200',
)
items = []
for path in item_paths:
    try:
        items = get_all(path)
        break
    except ApiError:
        continue

def item_target(it):
    rels = it.get('relationships') or {}
    out = []
    for key in ('appStoreVersion', 'inAppPurchaseVersion', 'gameCenterLeaderboardVersion',
                'gameCenterAppVersion', 'subscriptionVersion', 'subscriptionGroupVersion'):
        d = (rels.get(key) or {}).get('data') or {}
        if d.get('id'):
            out.append((key, d['id'], d.get('type')))
    if not out:
        # List payloads sometimes omit relationship data; fetch the item.
        full = try_get(f"/v1/reviewSubmissionItems/{it['id']}?include=appStoreVersion,inAppPurchaseVersion,gameCenterLeaderboardVersion,gameCenterAppVersion")
        if full and full.get('data'):
            rels = full['data'].get('relationships') or {}
            for key in ('appStoreVersion', 'inAppPurchaseVersion', 'gameCenterLeaderboardVersion',
                        'gameCenterAppVersion', 'subscriptionVersion', 'subscriptionGroupVersion'):
                d = (rels.get(key) or {}).get('data') or {}
                if d.get('id'):
                    out.append((key, d['id'], d.get('type')))
    return out

have = set()
for it in items:
    for key, iid, typ in item_target(it):
        have.add((key, iid))
        log('  already has', key, iid)

def add_item(rel_name, typ, iid, label):
    if (rel_name, iid) in have:
        log('  skip, already attached:', label, iid)
        return True
    try:
        api('POST', '/v1/reviewSubmissionItems', {'data': {'type': 'reviewSubmissionItems', 'relationships': {
            'reviewSubmission': {'data': {'type': 'reviewSubmissions', 'id': SID}},
            rel_name: {'data': {'type': typ, 'id': iid}},
        }}})
        have.add((rel_name, iid))
        log('  added', label, typ, iid)
        return True
    except ApiError as e:
        # Already on this draft is success, not a blocker.
        if e.code == 409 and 'already added' in str(e).lower():
            have.add((rel_name, iid))
            log('  already attached:', label, iid)
            return True
        stop(f'Could not add {label} ({typ} {iid}) to the review submission: {e}')
        return False

ok = add_item('appStoreVersion', 'appStoreVersions', VID, f'app version {VERSION}')
for pid, iid, verid, st, vst in iap_versions:
    ok = add_item('inAppPurchaseVersion', 'inAppPurchaseVersions', verid, f'IAP {pid}') and ok
if gc_ver_id:
    ok = add_item('gameCenterLeaderboardVersion', 'gameCenterLeaderboardVersions', gc_ver_id,
                  f'leaderboard {LEADERBOARD_VID}') and ok

if STOPS or not ok:
    log('\n=== assembled draft but some items could not be attached; NOT submitting ===')
    log('Draft submission id:', SID)
    blob = ' '.join(STOPS).lower()
    log('Please finish in App Store Connect, then you can either submit there or re-run this workflow:')
    if 'pricing' in blob or 'app_pricing' in blob or 'price' in blob:
        log('  • Monetization (货币化) → Pricing and Availability (价格与销售范围) → Price → Free (免费 / $0.00) → Save')
    if 'game center' in blob or 'gamecenter' in blob or 'game-center' in blob or 'gamecenterconfigurations' in blob:
        log('  • Version 1.0.0 → Game Center section → enable Game Center for this version')
    if 'in-app' in blob or 'inapppurchase' in blob or 'iap ' in blob:
        log('  • Version 1.0.0 → In-App Purchases and Subscriptions → + → check')
        for pid in IAP_IDS:
            log('      ', pid)
    if 'leaderboard' in blob:
        log('  • Game Center → Longest Survival / 最长存活 → Add for Review (same submission as 1.0.0)')
    log('  • Then Submit for Review. Leave the release as Manual (you release after approval).')
    for msg in STOPS:
        log('-', msg)
    print('\nBLOCKED')
    sys.exit(1)

# confirm items
items = get_all(f'/v1/reviewSubmissions/{SID}/items?limit=200')
log('  submission items:', len(items))
for it in items:
    log('   ', item_target(it) or it.get('id'))

# ------------------------------------------------------------------ 7 submit
log('\n=== 7 submit for review')
try:
    api('PATCH', f'/v1/reviewSubmissions/{SID}', {'data': {'type': 'reviewSubmissions', 'id': SID,
        'attributes': {'submitted': True}}})
except ApiError as e:
    body = str(e)
    log('  submit failed:', body)
    hint = []
    low = body.lower()
    if 'privacy' in low:
        hint.append('App Privacy: confirm the nutrition label is Published (App Store Connect → App 隐私 → 发布). Then retry.')
    if 'encrypt' in low or 'export' in low or 'itsappusesnonexemptencryption' in low:
        hint.append('Export compliance: on the 1.0.0 version / build, answer that the app does not use non-exempt encryption (ITSAppUsesNonExemptEncryption is already NO).')
    if 'advertising' in low or 'idfa' in low or 'tracking' in low:
        hint.append('Advertising identifier: confirm the age-rating “Advertising” answer is Yes and the ATT usage description is set.')
    if 'in-app purchase' in low or 'inapppurchase' in low or 'iap' in low:
        hint.append('IAPs: on version 1.0.0, “In-App Purchases and Subscriptions” → + → add the three products, then Submit for Review.')
    if 'pricing' in low or 'app_pricing' in low or 'appprices' in low:
        hint.append('Pricing: 宵禁楼 → Monetization (货币化) → Pricing and Availability (价格与销售范围) → set Price to Free (免费 / $0.00) → Save, then retry.')
    if 'game center' in low or 'leaderboard' in low or 'gamecenterconfigurations' in low or 'game-center' in low:
        hint.append('Game Center: on version 1.0.0, enable Game Center for this version; then open the Longest Survival leaderboard → Add for Review (same submission as 1.0.0).')
    if not hint:
        hint.append('Open App Store Connect → 宵禁楼 → iOS 1.0.0 and read the error at the top of the page; fix the highlighted required items, then click Submit for Review (release type: Manual).')
    log('\n=== NOT submitted ===')
    for h in hint:
        log('-', h)
    print('\nBLOCKED')
    sys.exit(1)

# ------------------------------------------------------------------ 8 confirm state
time.sleep(2)
ver2 = api('GET', f'/v1/appStoreVersions/{VID}')['data']
vstate2 = ver2['attributes'].get('appStoreState') or ver2['attributes'].get('appVersionState')
sub2 = api('GET', f'/v1/reviewSubmissions/{SID}')['data']
sstate = (sub2.get('attributes') or {}).get('state')
log('\n========== SUBMITTED ==========')
log('version', VERSION, 'build', BUILD_NUMBER, 'appState=', vstate2)
log('reviewSubmission', SID, 'state=', sstate)
log('releaseType=MANUAL; nothing was auto-released')
print('\nFINAL_STATE', vstate2 or sstate)
