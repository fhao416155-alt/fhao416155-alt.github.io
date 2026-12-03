#!/usr/bin/env python3
"""宵禁楼 1.0.2 (rating prompt on days 2/4/6 + marketing URL) — create the App Store version, attach the build, submit for App Review.

MODE=status : read-only report (versions, states, builds, localizations, screenshots). Changes nothing.
MODE=submit : only if 1.0.1 is READY_FOR_SALE: create 1.0.2 (MANUAL release), copy 1.0.1 store text, set marketingUrl on ja / zh-Hans / en-US, set What's New
              (ja / zh-Hans / en-US), attach the build, review details (phone / email from secrets, never printed),
              make sure Game Center is enabled on the version, then submit for review.
Price, territories, IAPs and the leaderboard are app-level and already approved with 1.0.1: not touched.
Never creates a second submission if one is already in flight. Never releases.
"""
import json, os, sys, time, traceback, urllib.error, urllib.parse, urllib.request
import jwt

KEY_ID = os.environ['ASC_KEY_ID']; ISSUER = os.environ['ASC_ISSUER_ID']
KEY = open(os.environ['ASC_KEY_PATH']).read()
API = 'https://api.appstoreconnect.apple.com'
BUNDLE = 'com.fhao.xiaojinlou'
VERSION = '1.0.2'
PREV_VERSION = '1.0.1'
MODE = (os.environ.get('MODE', 'status').strip() or 'status').lower()
BUILD_NUMBER = os.environ.get('BUILD_NUMBER', '').strip()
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
        if e.code in (404, 400, 403):
            return None
        raise

STOPS = []
def stop(msg):
    STOPS.append(msg); log('  STOP:', msg)


WHATS_NEW = {
    'ja': "・App Storeでの評価のお願いを、遊び始めて2日目・4日目・6日目の夜が終わったあとに、最大3回表示するようにしました。すでに評価済みの方には表示されないことがあります。",
    'zh-Hans': "· 调整 App Store 评分邀请：从开始玩的第 2、4、6 天，在打完一晚之后最多邀请你 3 次。已经评过分的玩家可能不会再看到。",
    'en-US': "• Adjusted the App Store rating request: it can now appear up to 3 times, after you finish a night on your 2nd, 4th and 6th day of playing. If you have already rated, you may not see it.",
}
# Marketing URL for every locale of this version (read from store/asc_metadata.json urls.marketing). Support / privacy URLs are not changed here.
_META = json.load(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'store', 'asc_metadata.json')))
MARKETING_URL = _META['urls']['marketing']
assert MARKETING_URL == 'https://fhao416155-alt.github.io/', MARKETING_URL
STOPS = []
def stop(msg):
    STOPS.append(msg); log('  STOP:', msg)

def vstate(v):
    a = v['attributes']; return a.get('appStoreState') or a.get('appVersionState')

# ------------------------------------------------------------------ lookup
apps = [a for a in api('GET', f'/v1/apps?filter[bundleId]={BUNDLE}')['data'] if a['attributes']['bundleId'] == BUNDLE]
if not apps:
    raise SystemExit(f'app {BUNDLE} not found')
APP_ID = apps[0]['id']
log('App', APP_ID, apps[0]['attributes'].get('name'), 'MODE=', MODE)
vs = api('GET', f'/v1/apps/{APP_ID}/appStoreVersions?filter[platform]=IOS&limit=50')['data']
for v in vs:
    log('  version', v['id'], v['attributes'].get('versionString'), 'state=', vstate(v), 'releaseType=', v['attributes'].get('releaseType'))
prev = next((v for v in vs if v['attributes'].get('versionString') == PREV_VERSION), None)
cur = next((v for v in vs if v['attributes'].get('versionString') == VERSION), None)
prev_state = vstate(prev) if prev else None
log('1.0.1 state =', prev_state)

# builds (always listed, read-only)
bl = api('GET', f'/v1/builds?filter[app]={APP_ID}&sort=-uploadedDate&limit=10')['data']
for b in bl:
    log('  build', b['attributes'].get('version'), 'processingState=', b['attributes'].get('processingState'), 'uploaded=', b['attributes'].get('uploadedDate'))

def loc_report(v):
    locs = get_all(f"/v1/appStoreVersions/{v['id']}/appStoreVersionLocalizations")
    for l in locs:
        a = l['attributes']
        sets = get_all(f"/v1/appStoreVersionLocalizations/{l['id']}/appScreenshotSets")
        n = 0
        for s in sets:
            n += len(get_all(f"/v1/appScreenshotSets/{s['id']}/appScreenshots"))
        log(f"   {a['locale']}: desc={len(a.get('description') or '')} kw={len(a.get('keywords') or '')} promo={len(a.get('promotionalText') or '')} whatsNew={len(a.get('whatsNew') or '')} support={a.get('supportUrl')} marketing={a.get('marketingUrl')} sets={len(sets)} screenshots={n}")
    return locs

if prev:
    log('1.0.1 localizations:'); loc_report(prev)
if cur:
    log('1.0.2 localizations:'); loc_report(cur)
    try:
        b = (try_get(f"/v1/appStoreVersions/{cur['id']}/build") or {}).get('data')
        log('1.0.2 attached build =', (b or {}).get('attributes', {}).get('version'))
    except Exception as e:
        log('build lookup failed', e)

if MODE == 'withdraw':
    if not cur:
        raise SystemExit('no 1.0.2 version')
    log('1.0.2 state before withdraw =', vstate(cur))
    subs = get_all(f'/v1/apps/{APP_ID}/reviewSubmissions?filter[platform]=IOS&limit=50')
    act = [x for x in subs if x['attributes'].get('state') in ('WAITING_FOR_REVIEW', 'IN_REVIEW', 'READY_FOR_REVIEW')]
    for x in act:
        log('  submission', x['id'], x['attributes'].get('state'))
    waiting = [x for x in act if x['attributes'].get('state') in ('WAITING_FOR_REVIEW', 'IN_REVIEW')]
    if not waiting:
        log('  nothing to withdraw'); print('\nWITHDRAW_NOOP', vstate(cur)); sys.exit(0)
    for x in waiting:
        api('PATCH', f"/v1/reviewSubmissions/{x['id']}", {'data': {'type': 'reviewSubmissions', 'id': x['id'], 'attributes': {'canceled': True}}})
        log('  canceled submission', x['id'], 'at', time.strftime('%Y-%m-%d %H:%M:%S UTC', time.gmtime()))
    for _ in range(10):
        time.sleep(4)
        v2 = api('GET', f"/v1/appStoreVersions/{cur['id']}")['data']
        log('  1.0.2 state =', vstate(v2))
        if vstate(v2) not in ('WAITING_FOR_REVIEW', 'IN_REVIEW'): break
    for x in get_all(f'/v1/apps/{APP_ID}/reviewSubmissions?filter[platform]=IOS&limit=50')[:4]:
        log('  submission', x['id'], x['attributes'].get('state'))
    print('\nWITHDRAWN', vstate(v2)); sys.exit(0)

if MODE == 'status':
    print('\nSTATUS 1.0.1=%s 1.0.2=%s' % (prev_state, vstate(cur) if cur else None))
    sys.exit(0)
if MODE != 'submit':
    raise SystemExit('MODE must be status, withdraw or submit')

# ------------------------------------------------------------------ guards
if not prev or prev_state != 'READY_FOR_SALE':
    log('1.0.1 is not READY_FOR_SALE yet (%s). Not creating 1.0.2.' % prev_state)
    print('\nNOT_RELEASED', prev_state)
    sys.exit(3)
if not BUILD_NUMBER:
    raise SystemExit('BUILD_NUMBER is required for MODE=submit')
if cur and vstate(cur) in ('WAITING_FOR_REVIEW', 'IN_REVIEW', 'PENDING_DEVELOPER_RELEASE', 'PENDING_APPLE_RELEASE', 'READY_FOR_SALE'):
    log('1.0.2 is already past submission:', vstate(cur))
    print('\nFINAL_STATE', vstate(cur))
    sys.exit(0)

# ------------------------------------------------------------------ 1 build
log('\n=== 1 build', BUILD_NUMBER)
bs = [b for b in api('GET', f'/v1/builds?filter[app]={APP_ID}&filter[version]={BUILD_NUMBER}&limit=20')['data']
      if str(b['attributes'].get('version')) == BUILD_NUMBER]
if not bs:
    log('build not found'); print('\nBLOCKED'); sys.exit(1)
build = bs[0]; ba = build['attributes']
pre = (try_get(f"/v1/builds/{build['id']}/preReleaseVersion") or {}).get('data') or {}
pre_v = (pre.get('attributes') or {}).get('version')
log('  build', build['id'], 'processingState=', ba.get('processingState'), 'marketingVersion=', pre_v, 'expired=', ba.get('expired'))
if ba.get('processingState') != 'VALID':
    log('  build is not VALID yet'); print('\nBLOCKED'); sys.exit(1)
if pre_v != VERSION:
    log(f'  build marketing version is {pre_v}, expected {VERSION}'); print('\nBLOCKED'); sys.exit(1)
if ba.get('usesNonExemptEncryption') is None:
    api('PATCH', f"/v1/builds/{build['id']}", {'data': {'type': 'builds', 'id': build['id'], 'attributes': {'usesNonExemptEncryption': False}}})
    log('  set usesNonExemptEncryption=false')

# ------------------------------------------------------------------ 2 version
log('\n=== 2 App Store version', VERSION)
if not cur:
    cur = api('POST', '/v1/appStoreVersions', {'data': {'type': 'appStoreVersions',
        'attributes': {'platform': 'IOS', 'versionString': VERSION, 'releaseType': 'MANUAL', 'copyright': '2026 HAO FENG'},
        'relationships': {'app': {'data': {'type': 'apps', 'id': APP_ID}}}}})['data']
    log('  created', cur['id'])
VID = cur['id']
api('PATCH', f'/v1/appStoreVersions/{VID}', {'data': {'type': 'appStoreVersions', 'id': VID,
    'attributes': {'releaseType': 'MANUAL', 'copyright': '2026 HAO FENG'}}})
log('  releaseType=MANUAL')
api('PATCH', f'/v1/appStoreVersions/{VID}/relationships/build', {'data': {'type': 'builds', 'id': build['id']}})
log('  attached build', BUILD_NUMBER)

# ------------------------------------------------------------------ 3 localizations (copy 1.0.1 text, set What's New)
log('\n=== 3 localizations + What\'s New')
plocs = {l['attributes']['locale']: l for l in get_all(f"/v1/appStoreVersions/{prev['id']}/appStoreVersionLocalizations")}
clocs = {l['attributes']['locale']: l for l in get_all(f"/v1/appStoreVersions/{VID}/appStoreVersionLocalizations")}
for loc, wn in WHATS_NEW.items():
    if loc not in plocs:
        stop(f'1.0.1 has no {loc} localization to copy'); continue
    pa = plocs[loc]['attributes']
    keep = {k: pa.get(k) for k in ('description', 'keywords', 'promotionalText', 'supportUrl', 'marketingUrl') if pa.get(k)}
    if loc in clocs:
        ca = clocs[loc]['attributes']
        attrs = {k: v for k, v in keep.items() if not ca.get(k)}   # fill only what is missing
        attrs['whatsNew'] = wn
        attrs['marketingUrl'] = MARKETING_URL                       # always set (1.0.1 had none)
        api('PATCH', f"/v1/appStoreVersionLocalizations/{clocs[loc]['id']}", {'data': {'type': 'appStoreVersionLocalizations', 'id': clocs[loc]['id'], 'attributes': attrs}})
        log(f'  {loc}: updated (filled {sorted(k for k in attrs if k != "whatsNew")}) + whatsNew')
    else:
        attrs = dict(keep, locale=loc, whatsNew=wn, marketingUrl=MARKETING_URL)
        api('POST', '/v1/appStoreVersionLocalizations', {'data': {'type': 'appStoreVersionLocalizations', 'attributes': attrs,
            'relationships': {'appStoreVersion': {'data': {'type': 'appStoreVersions', 'id': VID}}}}})
        log(f'  {loc}: created from 1.0.1 text + whatsNew')
log('1.0.2 localizations now:'); loc_report(cur)
# marketingUrl must be exactly MARKETING_URL on all three locales; supportUrl must still be present (and is never changed here)
for l in get_all(f"/v1/appStoreVersions/{VID}/appStoreVersionLocalizations"):
    la = l['attributes']
    if la['locale'] in WHATS_NEW:
        if la.get('marketingUrl') != MARKETING_URL:
            stop(f"locale {la['locale']} marketingUrl is {la.get('marketingUrl')!r}, expected {MARKETING_URL!r}")
        if not la.get('supportUrl'):
            stop(f"locale {la['locale']} has no supportUrl")
# screenshots must exist for every locale (the API normally carries them over from 1.0.1)
for l in get_all(f"/v1/appStoreVersions/{VID}/appStoreVersionLocalizations"):
    n = sum(len(get_all(f"/v1/appScreenshotSets/{s['id']}/appScreenshots")) for s in get_all(f"/v1/appStoreVersionLocalizations/{l['id']}/appScreenshotSets"))
    if n == 0:
        stop(f"locale {l['attributes']['locale']} has no screenshots on 1.0.2 (they were not carried over from 1.0.1)")

# ------------------------------------------------------------------ 4 review details
log('\n=== 4 App Review details')
if not PHONE or not EMAIL:
    stop('ASC_REVIEW_PHONE / ASC_REVIEW_EMAIL secrets missing')
else:
    attrs = {'contactFirstName': 'HAO', 'contactLastName': 'FENG', 'contactPhone': PHONE, 'contactEmail': EMAIL,
             'demoAccountRequired': False, 'notes': NOTES}
    try:
        rd = api('GET', f'/v1/appStoreVersions/{VID}/appStoreReviewDetail').get('data')
    except ApiError as e:
        if e.code != 404: raise
        rd = None
    if rd:
        api('PATCH', f"/v1/appStoreReviewDetails/{rd['id']}", {'data': {'type': 'appStoreReviewDetails', 'id': rd['id'], 'attributes': attrs}})
        log('  patched review details (phone/email from secrets)')
    else:
        api('POST', '/v1/appStoreReviewDetails', {'data': {'type': 'appStoreReviewDetails', 'attributes': attrs,
            'relationships': {'appStoreVersion': {'data': {'type': 'appStoreVersions', 'id': VID}}}}})
        log('  created review details (phone/email from secrets)')

# ------------------------------------------------------------------ 5 Game Center on this version
log('\n=== 5 Game Center on this version')
try:
    gav = (try_get(f'/v1/appStoreVersions/{VID}/gameCenterAppVersion') or {}).get('data')
    if not gav:
        try:
            gav = api('POST', '/v1/gameCenterAppVersions', {'data': {'type': 'gameCenterAppVersions', 'relationships': {
                'appStoreVersion': {'data': {'type': 'appStoreVersions', 'id': VID}}}}})['data']
            log('  created gameCenterAppVersion', gav['id'])
        except ApiError as e:
            gav = (try_get(f'/v1/appStoreVersions/{VID}/gameCenterAppVersion') or {}).get('data')
            if not gav:
                stop(f'Could not enable Game Center on 1.0.2: {e}')
    if gav:
        en = (gav.get('attributes') or {}).get('enabled')
        log('  gameCenterAppVersion', gav['id'], 'enabled=', en)
        if en is not True:
            api('PATCH', f"/v1/gameCenterAppVersions/{gav['id']}", {'data': {'type': 'gameCenterAppVersions', 'id': gav['id'], 'attributes': {'enabled': True}}})
            log('  enabled Game Center on this version')
except ApiError as e:
    stop(f'Game Center check failed: {e}')

# ------------------------------------------------------------------ 6 report app-level items we deliberately do not touch
log('\n=== 6 unchanged app-level items')
try:
    for i in get_all(f'/v1/apps/{APP_ID}/inAppPurchasesV2?limit=200'):
        log('  IAP', i['attributes'].get('productId'), i['attributes'].get('state'))
except ApiError as e:
    log('  IAP list failed', e)

if STOPS:
    log('\n=== NOT submitting: blockers ===')
    for s in STOPS: log('-', s)
    print('\nBLOCKED'); sys.exit(1)

# ------------------------------------------------------------------ 7 review submission
log('\n=== 7 review submission')
subs = get_all(f'/v1/apps/{APP_ID}/reviewSubmissions?filter[platform]=IOS&limit=50')
for s in subs:
    log('  existing submission', s['id'], s['attributes'].get('state'))
inflight = [s for s in subs if s['attributes'].get('state') in ('WAITING_FOR_REVIEW', 'IN_REVIEW')]
if inflight:
    log('  a submission is already', inflight[0]['attributes'].get('state')); print('\nFINAL_STATE', inflight[0]['attributes'].get('state')); sys.exit(0)
drafts = [s for s in subs if s['attributes'].get('state') == 'READY_FOR_REVIEW']
if len(drafts) > 1:
    log('  more than one draft submission', [d['id'] for d in drafts]); print('\nBLOCKED'); sys.exit(1)
sub = drafts[0] if drafts else api('POST', '/v1/reviewSubmissions', {'data': {'type': 'reviewSubmissions', 'attributes': {'platform': 'IOS'},
    'relationships': {'app': {'data': {'type': 'apps', 'id': APP_ID}}}}})['data']
SID = sub['id']
log('  submission', SID)
try:
    api('POST', '/v1/reviewSubmissionItems', {'data': {'type': 'reviewSubmissionItems', 'relationships': {
        'reviewSubmission': {'data': {'type': 'reviewSubmissions', 'id': SID}},
        'appStoreVersion': {'data': {'type': 'appStoreVersions', 'id': VID}}}}})
    log('  added app version 1.0.2')
except ApiError as e:
    if e.code == 409 and 'already added' in str(e).lower():
        log('  app version already on the draft')
    else:
        log('  could not add the version:', e); print('\nBLOCKED'); sys.exit(1)
try:
    api('PATCH', f'/v1/reviewSubmissions/{SID}', {'data': {'type': 'reviewSubmissions', 'id': SID, 'attributes': {'submitted': True}}})
    log('  SUBMITTED at', time.strftime('%Y-%m-%d %H:%M:%S UTC', time.gmtime()))
except ApiError as e:
    log('  submit failed:', e)
    log('  Open App Store Connect → 宵禁楼 → iOS 1.0.2, read the error at the top, fix it, then submit (release: Manual).')
    print('\nBLOCKED'); sys.exit(1)

time.sleep(3)
v2 = api('GET', f'/v1/appStoreVersions/{VID}')['data']
s2 = api('GET', f'/v1/reviewSubmissions/{SID}')['data']
log('  version state =', vstate(v2), 'releaseType =', v2['attributes'].get('releaseType'), '| submission state =', s2['attributes'].get('state'), 'submittedDate =', s2['attributes'].get('submittedDate'))
print('\nFINAL_STATE', vstate(v2))
