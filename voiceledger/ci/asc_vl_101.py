#!/usr/bin/env python3
"""喵喵爱记账 (6841965047) 1.0.1 build 35 -> App Review. MODE=status: GET only. MODE=prepare: create 1.0.1 / attach 35 / MANUAL / whatsNew / review detail, NO submit.
MODE=submit: prepare + submit for review. Never releases. Never touches price, subscription, territories, screenshots, names, privacy."""
import json, os, sys, time, urllib.error, urllib.parse, urllib.request
import jwt

KEY_ID = os.environ['ASC_KEY_ID']; ISSUER = os.environ['ASC_ISSUER_ID']
KEY = open(os.environ['ASC_KEY_PATH']).read()
API = 'https://api.appstoreconnect.apple.com'
APP_ID = '6841965047'; BUNDLE = 'com.fhao.voiceledger'
V10_ID = '53d5c18e-042e-47a6-a5df-98ad1098a108'
VERSION = '1.0.1'; BUILD_NUMBER = '35'
MODE = (os.environ.get('MODE', 'status').strip() or 'status').lower()
PHONE = os.environ.get('ASC_REVIEW_PHONE', '').strip(); EMAIL = os.environ.get('ASC_REVIEW_EMAIL', '').strip()
SECRETS = [s for s in (PHONE, EMAIL) if s]

WHATS_NEW = {
    'ja': (
        '・新しく「メモ」タブを追加しました。話すか入力するだけで予定をメモでき、時間になるとお知らせします。\n'
        '・記録・メモ・お知らせのときに、ずんだもんボイスがランダムでしゃべるようになりました（設定でオフにできます）。\n'
        '・言語の選択を、一覧から選ぶ形にしました。\n'
        '・着せかえを6種類用意しました。背景・ねこ・カード・ボタンをまとめて変えられます。\n'
        '・好きな写真を背景にできるようにしました。写真はこの端末の中だけに保存されます。写真を背景にしたときは、真ん中の記録カードが少し透けて見えます。'
    ),
    'zh-Hans': (
        '· 新增「备忘」：说话或打字就能记下待办，到时间会提醒。\n'
        '· 新增搞怪语音：记账、备忘和提醒时会随机播一句（可在设置里关闭）。\n'
        '· 语言选择改成下拉选择。\n'
        '· 新增 6 套主题皮肤，背景、小猫、卡片和按钮可以整套更换。\n'
        '· 可以用自己的照片做背景，照片只保存在这台手机上。使用照片背景时，中间的记账卡片会更透明。'
    ),
}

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
        s = s.replace(x, '***').replace(urllib.parse.quote(x), '***')
    return s

class ApiError(Exception):
    def __init__(self, code, body):
        self.code = code; self.body = body
        super().__init__(f'HTTP {code}: {scrub(body)[:3000]}')

def api(method, path, body=None):
    if MODE == 'status' and method != 'GET':
        raise SystemExit('status mode is GET only')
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

def try_get(path):
    try:
        return api('GET', path)
    except ApiError as e:
        if e.code in (404, 400, 403):
            log('  (GET', path, '->', e.code, ')'); return None
        raise

def log(*a): print(scrub(' '.join(str(x) for x in a)), flush=True)
STOPS = []
def stop(msg): STOPS.append(msg); log('  STOP:', msg)
def vstate(v):
    a = v['attributes']; return f"{a.get('appStoreState')}/{a.get('appVersionState')}"

def versions():
    return get_all(f'/v1/apps/{APP_ID}/appStoreVersions?filter[platform]=IOS&limit=50')

def report():
    app = api('GET', f'/v1/apps/{APP_ID}')['data']
    log('APP', app['id'], app['attributes'].get('bundleId'), app['attributes'].get('name'), 'MODE=', MODE)
    if app['id'] != APP_ID or app['attributes'].get('bundleId') != BUNDLE:
        raise SystemExit('wrong app')
    vs = versions()
    log('\n=== versions')
    for v in vs:
        a = v['attributes']
        b = (try_get(f"/v1/appStoreVersions/{v['id']}/build") or {}).get('data')
        log('  version', v['id'], a.get('versionString'), 'state=', vstate(v), 'releaseType=', a.get('releaseType'),
            'copyright=', a.get('copyright'), 'created=', a.get('createdDate'), 'build=', (b or {}).get('attributes', {}).get('version'))
        for l in get_all(f"/v1/appStoreVersions/{v['id']}/appStoreVersionLocalizations"):
            la = l['attributes']
            sets = get_all(f"/v1/appStoreVersionLocalizations/{l['id']}/appScreenshotSets")
            n = sum(len(get_all(f"/v1/appScreenshotSets/{s['id']}/appScreenshots")) for s in sets)
            log(f"     loc {la['locale']} {l['id']}: desc={len(la.get('description') or '')} kw={len(la.get('keywords') or '')} promo={len(la.get('promotionalText') or '')} "
                f"whatsNew={la.get('whatsNew')!r} support={la.get('supportUrl')} marketing={la.get('marketingUrl')} screenshotSets={len(sets)} screenshots={n}")
        rd = (try_get(f"/v1/appStoreVersions/{v['id']}/appStoreReviewDetail") or {}).get('data')
        if rd:
            ra = rd['attributes']
            log('     reviewDetail', rd['id'], 'contact=', ra.get('contactFirstName'), ra.get('contactLastName'),
                'phone_set=', bool(ra.get('contactPhone')), 'email_set=', bool(ra.get('contactEmail')),
                'demoRequired=', ra.get('demoAccountRequired'), 'notes=', repr(ra.get('notes')))
        else:
            log('     reviewDetail: none')
    log('\n=== builds (newest first)')
    prv = {p['id']: p['attributes'].get('version') for p in get_all(f'/v1/preReleaseVersions?filter[app]={APP_ID}&limit=200')}
    for b in get_all(f'/v1/builds?filter[app]={APP_ID}&sort=-uploadedDate&limit=200&include=preReleaseVersion'):
        ba = b['attributes']
        pid = (((b.get('relationships') or {}).get('preReleaseVersion') or {}).get('data') or {}).get('id')
        log('  build', ba.get('version'), b['id'], 'preReleaseVersion=', prv.get(pid), 'processingState=', ba.get('processingState'),
            'expired=', ba.get('expired'), 'audience=', ba.get('buildAudienceType'), 'usesNonExemptEncryption=', ba.get('usesNonExemptEncryption'),
            'uploaded=', ba.get('uploadedDate'))
    log('\n=== reviewSubmissions')
    for s in get_all(f'/v1/apps/{APP_ID}/reviewSubmissions?filter[platform]=IOS&limit=50'):
        sa = s['attributes']
        items = get_all(f"/v1/reviewSubmissions/{s['id']}/items")
        desc = []
        for it in items:
            rel = it.get('relationships') or {}
            kinds = [k for k, v in rel.items() if (v or {}).get('data')]
            desc.append((it['id'], it['attributes'].get('state'), kinds))
        log('  submission', s['id'], 'state=', sa.get('state'), 'submittedDate=', sa.get('submittedDate'), 'items=', desc)
    log('\n=== territories')
    tas = get_all(f'/v2/appAvailabilities/{APP_ID}/territoryAvailabilities?limit=200')
    avail = [t for t in tas if t['attributes'].get('available')]
    unavail = []
    for t in tas:
        if not t['attributes'].get('available'):
            tid = ((t.get('relationships') or {}).get('territory') or {}).get('data') or {}
            unavail.append(tid.get('id'))
    log('  total=', len(tas), 'available=', len(avail), 'unavailable=', len(tas) - len(avail), 'CHN unavailable=', 'CHN' in unavail)
    log('\n=== subscription')
    for g in get_all(f'/v1/apps/{APP_ID}/subscriptionGroups'):
        for s in get_all(f"/v1/subscriptionGroups/{g['id']}/subscriptions"):
            log('  sub', s['attributes'].get('productId'), s['attributes'].get('state'))
    return vs

vs = report()
if MODE == 'status':
    print('\nSTATUS_DONE'); sys.exit(0)
if MODE not in ('prepare', 'submit'):
    raise SystemExit('MODE must be status, prepare or submit')

# ---------------- guards
v10 = next((v for v in vs if v['id'] == V10_ID), None)
if not v10 or v10['attributes'].get('versionString') != '1.0' or v10['attributes'].get('appStoreState') != 'READY_FOR_SALE':
    log('1.0 is not READY_FOR_SALE'); print('\nBLOCKED'); sys.exit(1)
cur = next((v for v in vs if v['attributes'].get('versionString') == VERSION), None)
if cur and cur['attributes'].get('appStoreState') not in ('PREPARE_FOR_SUBMISSION', 'DEVELOPER_REJECTED', 'REJECTED', 'METADATA_REJECTED', 'INVALID_BINARY'):
    log('1.0.1 already past editing:', vstate(cur)); print('\nFINAL_STATE', vstate(cur)); sys.exit(0)

log('\n=== 1 build', BUILD_NUMBER)
bs = [b for b in get_all(f'/v1/builds?filter[app]={APP_ID}&filter[version]={BUILD_NUMBER}&limit=20') if str(b['attributes'].get('version')) == BUILD_NUMBER]
if len(bs) != 1:
    log('build 35 matches:', len(bs)); print('\nBLOCKED'); sys.exit(1)
build = bs[0]; ba = build['attributes']
pre = (try_get(f"/v1/builds/{build['id']}/preReleaseVersion") or {}).get('data') or {}
pre_v = (pre.get('attributes') or {}).get('version')
log('  build', build['id'], 'processingState=', ba.get('processingState'), 'marketingVersion=', pre_v, 'expired=', ba.get('expired'), 'enc=', ba.get('usesNonExemptEncryption'))
if ba.get('processingState') != 'VALID' or ba.get('expired'):
    log('  build not VALID'); print('\nBLOCKED'); sys.exit(1)
if pre_v != VERSION:
    log('  marketing version mismatch'); print('\nBLOCKED'); sys.exit(1)
if ba.get('usesNonExemptEncryption') is None:
    stop('build 35 has no export compliance answer (usesNonExemptEncryption is null); not guessing')

log('\n=== 2 version', VERSION)
if not cur:
    cur = api('POST', '/v1/appStoreVersions', {'data': {'type': 'appStoreVersions',
        'attributes': {'platform': 'IOS', 'versionString': VERSION, 'releaseType': 'MANUAL', 'copyright': v10['attributes'].get('copyright') or '2026 HAO FENG'},
        'relationships': {'app': {'data': {'type': 'apps', 'id': APP_ID}}}}})['data']
    log('  created', cur['id'])
VID = cur['id']
if VID == V10_ID:
    raise SystemExit('refusing to touch 1.0')
api('PATCH', f'/v1/appStoreVersions/{VID}', {'data': {'type': 'appStoreVersions', 'id': VID, 'attributes': {'releaseType': 'MANUAL'}}})
log('  releaseType=MANUAL')
api('PATCH', f'/v1/appStoreVersions/{VID}/relationships/build', {'data': {'type': 'builds', 'id': build['id']}})
log('  attached build', BUILD_NUMBER)

log('\n=== 3 localizations + What\'s New')
time.sleep(2)
plocs = {l['attributes']['locale']: l for l in get_all(f'/v1/appStoreVersions/{V10_ID}/appStoreVersionLocalizations')}
clocs = {l['attributes']['locale']: l for l in get_all(f'/v1/appStoreVersions/{VID}/appStoreVersionLocalizations')}
log('  1.0 locales:', sorted(plocs), ' 1.0.1 locales:', sorted(clocs))
for loc, p in plocs.items():
    pa = p['attributes']
    if loc in clocs:
        ca = clocs[loc]['attributes']
        attrs = {k: pa.get(k) for k in ('description', 'keywords', 'promotionalText', 'supportUrl', 'marketingUrl') if pa.get(k) and not ca.get(k)}
        if loc in WHATS_NEW and not (ca.get('whatsNew') or '').strip():
            attrs['whatsNew'] = WHATS_NEW[loc]
        elif loc in WHATS_NEW:
            log(f'  {loc}: whatsNew already present, kept as is')
        if attrs:
            api('PATCH', f"/v1/appStoreVersionLocalizations/{clocs[loc]['id']}", {'data': {'type': 'appStoreVersionLocalizations', 'id': clocs[loc]['id'], 'attributes': attrs}})
        log(f'  {loc}: patched {sorted(attrs)}')
    else:
        attrs = {k: pa.get(k) for k in ('description', 'keywords', 'promotionalText', 'supportUrl', 'marketingUrl') if pa.get(k)}
        attrs['locale'] = loc
        if loc in WHATS_NEW:
            attrs['whatsNew'] = WHATS_NEW[loc]
        api('POST', '/v1/appStoreVersionLocalizations', {'data': {'type': 'appStoreVersionLocalizations', 'attributes': attrs,
            'relationships': {'appStoreVersion': {'data': {'type': 'appStoreVersions', 'id': VID}}}}})
        log(f'  {loc}: created from 1.0 text')
for l in get_all(f'/v1/appStoreVersions/{VID}/appStoreVersionLocalizations'):
    la = l['attributes']
    log(f"   now {la['locale']}: whatsNew={la.get('whatsNew')!r}")
    if not (la.get('whatsNew') or '').strip():
        stop(f"locale {la['locale']} has empty whatsNew")
    if not la.get('description'):
        stop(f"locale {la['locale']} has no description")
    n = sum(len(get_all(f"/v1/appScreenshotSets/{s['id']}/appScreenshots")) for s in get_all(f"/v1/appStoreVersionLocalizations/{l['id']}/appScreenshotSets"))
    if n == 0:
        stop(f"locale {la['locale']} has no screenshots on 1.0.1")

log('\n=== 4 review details')
rd = (try_get(f'/v1/appStoreVersions/{VID}/appStoreReviewDetail') or {}).get('data')
prd = (try_get(f'/v1/appStoreVersions/{V10_ID}/appStoreReviewDetail') or {}).get('data')
if rd and rd['attributes'].get('contactPhone') and rd['attributes'].get('contactEmail'):
    log('  1.0.1 review detail already has contact; left as is')
else:
    src = (prd or {}).get('attributes') or {}
    attrs = {k: src.get(k) for k in ('contactFirstName', 'contactLastName', 'contactPhone', 'contactEmail', 'demoAccountRequired', 'notes') if src.get(k) is not None}
    if not attrs.get('contactPhone') and PHONE: attrs['contactPhone'] = PHONE
    if not attrs.get('contactEmail') and EMAIL: attrs['contactEmail'] = EMAIL
    if not attrs.get('contactPhone') or not attrs.get('contactEmail'):
        stop('no review contact phone/email available from 1.0 or secrets')
    elif rd:
        api('PATCH', f"/v1/appStoreReviewDetails/{rd['id']}", {'data': {'type': 'appStoreReviewDetails', 'id': rd['id'], 'attributes': attrs}})
        log('  patched review detail from 1.0 values')
    else:
        api('POST', '/v1/appStoreReviewDetails', {'data': {'type': 'appStoreReviewDetails', 'attributes': attrs,
            'relationships': {'appStoreVersion': {'data': {'type': 'appStoreVersions', 'id': VID}}}}})
        log('  created review detail from 1.0 values')

if STOPS:
    log('\n=== NOT submitting: blockers ==='); [log('-', s) for s in STOPS]; print('\nBLOCKED'); sys.exit(1)

if MODE == 'prepare':
    log('\n=== prepare done; not submitting')
    report(); print('\nPREPARED'); sys.exit(0)

log('\n=== 5 review submission')
subs = get_all(f'/v1/apps/{APP_ID}/reviewSubmissions?filter[platform]=IOS&limit=50')
inflight = [s for s in subs if s['attributes'].get('state') in ('WAITING_FOR_REVIEW', 'IN_REVIEW', 'UNRESOLVED_ISSUES')]
if inflight:
    log('  a submission is already', inflight[0]['attributes'].get('state')); print('\nBLOCKED'); sys.exit(1)
drafts = [s for s in subs if s['attributes'].get('state') == 'READY_FOR_REVIEW']
if len(drafts) > 1:
    log('  more than one draft', [d['id'] for d in drafts]); print('\nBLOCKED'); sys.exit(1)
sub = drafts[0] if drafts else api('POST', '/v1/reviewSubmissions', {'data': {'type': 'reviewSubmissions', 'attributes': {'platform': 'IOS'},
    'relationships': {'app': {'data': {'type': 'apps', 'id': APP_ID}}}}})['data']
SID = sub['id']; log('  submission', SID)
try:
    api('POST', '/v1/reviewSubmissionItems', {'data': {'type': 'reviewSubmissionItems', 'relationships': {
        'reviewSubmission': {'data': {'type': 'reviewSubmissions', 'id': SID}},
        'appStoreVersion': {'data': {'type': 'appStoreVersions', 'id': VID}}}}})
    log('  added app version 1.0.1')
except ApiError as e:
    if e.code == 409 and 'already' in str(e).lower():
        log('  version already on the draft')
    else:
        log('  could not add the version:', e); print('\nBLOCKED'); sys.exit(1)
try:
    api('PATCH', f'/v1/reviewSubmissions/{SID}', {'data': {'type': 'reviewSubmissions', 'id': SID, 'attributes': {'submitted': True}}})
    log('  SUBMITTED at', time.strftime('%Y-%m-%d %H:%M:%S UTC', time.gmtime()))
except ApiError as e:
    log('  submit failed:', e); print('\nBLOCKED'); sys.exit(1)
time.sleep(5)
log('\n=== 6 verify after submit')
report()
print('\nSUBMIT_DONE')
