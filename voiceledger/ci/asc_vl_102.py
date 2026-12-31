#!/usr/bin/env python3
import json, os, sys, time, urllib.error, urllib.parse, urllib.request
import jwt
sys.stdout.reconfigure(line_buffering=True)
KEY_ID=os.environ['ASC_KEY_ID']; ISSUER=os.environ['ASC_ISSUER_ID']
KEY=open(os.environ['ASC_KEY_PATH']).read()
API='https://api.appstoreconnect.apple.com'
APP_ID='6841965047'; BUNDLE='com.fhao.voiceledger'

def token():
 now=int(time.time())
 return jwt.encode({'iss':ISSUER,'iat':now,'exp':now+1100,'aud':'appstoreconnect-v1'},KEY,algorithm='ES256',headers={'kid':KEY_ID,'typ':'JWT'})

class ApiError(Exception):
 def __init__(self,code,body):
  self.code=code; self.body=body
  super().__init__(f'HTTP {code}: {body[:3000]}')

def api(method,path,body=None):
 url=path if path.startswith('http') else API+path
 payload=json.dumps(body).encode() if body is not None else None
 for attempt in range(4):
  req=urllib.request.Request(url,method=method,data=payload,headers={'Authorization':'Bearer '+token(),'Content-Type':'application/json'})
  try:
   with urllib.request.urlopen(req,timeout=120) as r:
    raw=r.read()
    return json.loads(raw) if raw else {}
  except urllib.error.HTTPError as e:
   txt=e.read().decode(errors='replace')
   if attempt<3 and (e.code==429 or (method=='GET' and e.code in (500,502,503))):
    time.sleep(3*(attempt+1)); continue
   print('API ERROR',method,path,e.code,flush=True)
   raise ApiError(e.code,txt)

VERSION = '1.0.2'
BUILD_NUMBER = '39'
BUILD_ID = '3bca3744-b76f-408e-9215-df403c3252c3'
WHATS_NEW = {
 'zh-Hans': '· 提醒通知会先响约 5 秒铃声，再播放小猫语音；打开 App 时收到提醒还会持续震动。\n· 邀请码可以生成图片分享到微信等应用，卡片上标有 App 名称。',
 'ja': '・お知らせは、約5秒のチャイムのあとにねこのボイスが流れるようになりました。アプリを開いているときに受け取ると、チャイムに合わせて振動します。\n・招待コードを、アプリ名入りの画像として WeChat などのアプリに共有できるようになりました。',
 'en': "• Reminders now play a chime for about 5 seconds, followed by the cat's voice, and vibrate repeatedly if the app is open.\n• Invite codes can be shared as an image showing the app name to WeChat and other apps.",
}
def note(loc):
    if loc in WHATS_NEW: return WHATS_NEW[loc]
    if loc == 'en' or loc.startswith('en-'): return WHATS_NEW['en']
    return None

def halt(msg):
    print('BLOCKED:', msg, flush=True); sys.exit(1)

def data(path):
    try:
        return api('GET', path).get('data')
    except ApiError as e:
        if e.code == 404: return None
        raise

def get_all(path):
    out=[]; url=path
    while url:
        r=api('GET',url); out += r.get('data') or []; url=(r.get('links') or {}).get('next')
    return out

def versions(): return get_all(f'/v1/apps/{APP_ID}/appStoreVersions?filter[platform]=IOS&limit=50')
def locs(vid): return {l['attributes']['locale']:l for l in get_all(f'/v1/appStoreVersions/{vid}/appStoreVersionLocalizations')}
def shots(vid):
    result={}
    for loc,l in locs(vid).items():
        result[loc]=sum(len(get_all(f"/v1/appScreenshotSets/{s['id']}/appScreenshots")) for s in get_all(f"/v1/appStoreVersionLocalizations/{l['id']}/appScreenshotSets"))
    return result

app=api('GET',f'/v1/apps/{APP_ID}')['data']
if app['id']!=APP_ID or app['attributes'].get('bundleId')!=BUNDLE: halt('wrong app')
vs=versions()
for v in vs:
    a=v['attributes']
    print('VERSION',v['id'],a.get('versionString'),a.get('appStoreState'),a.get('appVersionState'),a.get('releaseType'))
prev=next((v for v in vs if v['attributes'].get('versionString')=='1.0.1'),None)
cur=next((v for v in vs if v['attributes'].get('versionString')==VERSION),None)
if not prev: halt('previous version 1.0.1 not found')

build=api('GET',f'/v1/builds/{BUILD_ID}')['data']; ba=build['attributes']
pre=data(f'/v1/builds/{BUILD_ID}/preReleaseVersion') or {}
bapp=data(f'/v1/builds/{BUILD_ID}/app') or {}
pb=data(f"/v1/appStoreVersions/{prev['id']}/build") or {}
print('BUILD',ba.get('version'),ba.get('processingState'),'version',(pre.get('attributes') or {}).get('version'),
      'encryption',ba.get('usesNonExemptEncryption'),'previous encryption',(pb.get('attributes') or {}).get('usesNonExemptEncryption'))
if str(ba.get('version'))!=BUILD_NUMBER or ba.get('processingState')!='VALID' or ba.get('expired'): halt('build 39 not valid')
if (pre.get('attributes') or {}).get('version')!=VERSION or bapp.get('id')!=APP_ID: halt('build does not belong to this app/version')
if ba.get('usesNonExemptEncryption') is None: halt('build has no export compliance answer')
if ba.get('usesNonExemptEncryption') != (pb.get('attributes') or {}).get('usesNonExemptEncryption'): halt('export compliance differs from previous version')

subs=get_all(f'/v1/apps/{APP_ID}/reviewSubmissions?filter[platform]=IOS&limit=50')
for s in subs: print('SUBMISSION',s['id'],s['attributes'])
active=[s for s in subs if s['attributes'].get('state') in ('WAITING_FOR_REVIEW','IN_REVIEW','UNRESOLVED_ISSUES','COMPLETING','CANCELING')]
if active:
    if cur and len(active)==1 and cur['attributes'].get('appStoreState') in ('WAITING_FOR_REVIEW','IN_REVIEW'):
        items=get_all(f"/v1/reviewSubmissions/{active[0]['id']}/items?include=appStoreVersion")
        matched=any((((i.get('relationships') or {}).get('appStoreVersion') or {}).get('data') or {}).get('id')==cur['id'] for i in items)
        attached=data(f"/v1/appStoreVersions/{cur['id']}/build") or {}
        if matched and attached.get('id')==BUILD_ID:
            if cur['attributes'].get('releaseType')!='AFTER_APPROVAL':
                api('PATCH',f"/v1/appStoreVersions/{cur['id']}",{'data':{'type':'appStoreVersions','id':cur['id'],'attributes':{'releaseType':'AFTER_APPROVAL'}}})
            print('ALREADY SUBMITTED',active[0]['id'])
            print('FINAL',api('GET',f"/v1/appStoreVersions/{cur['id']}")['data']['attributes'])
            for loc,l in locs(cur['id']).items(): print('WHATSNEW',loc,repr(l['attributes'].get('whatsNew')))
            sys.exit(0)
    halt('another review submission is active')

drafts=[s for s in subs if s['attributes'].get('state')=='READY_FOR_REVIEW']
if drafts: halt('an existing draft review submission exists; not changing it: '+str([d['id'] for d in drafts]))
others=[v for v in vs if v['attributes'].get('versionString') not in ('1.0','1.0.1',VERSION) and v['attributes'].get('appStoreState') not in ('READY_FOR_SALE','REPLACED_WITH_NEW_VERSION','REMOVED_FROM_SALE')]
if others: halt('another editable or pending version exists: '+str([v['attributes'].get('versionString') for v in others]))
if cur and cur['attributes'].get('appStoreState') not in ('PREPARE_FOR_SUBMISSION',):
    halt('1.0.2 is in unexpected state '+str(cur['attributes'].get('appStoreState')))

pl=locs(prev['id'])
cl=locs(cur['id']) if cur else {}
all_locales=set(pl)|set(cl)
print('LOCALES previous',sorted(pl),'current',sorted(cl))
unknown=[l for l in all_locales if note(l) is None]
if unknown: halt('unsupported locales '+str(unknown))

review_keys=('contactFirstName','contactLastName','contactPhone','contactEmail','demoAccountName','demoAccountPassword','demoAccountRequired','notes')
prd=data(f"/v1/appStoreVersions/{prev['id']}/appStoreReviewDetail")
if not prd: halt('previous review details missing')
pra={k:prd['attributes'][k] for k in review_keys if prd['attributes'].get(k) is not None}
if not (pra.get('contactPhone') and pra.get('contactEmail') and pra.get('contactFirstName') and pra.get('contactLastName')):
    halt('previous review contact incomplete')
cr=data(f"/v1/appStoreVersions/{cur['id']}/appStoreReviewDetail") if cur else None
if cr:
    diffs=[k for k in review_keys if cr['attributes'].get(k) is not None and pra.get(k) is not None and cr['attributes'].get(k)!=pra.get(k)]
    if diffs: halt('existing 1.0.2 review details differ from previous version: '+str(diffs))

if not cur:
    attrs={'platform':'IOS','versionString':VERSION,'releaseType':'AFTER_APPROVAL'}
    if prev['attributes'].get('copyright'): attrs['copyright']=prev['attributes']['copyright']
    cur=api('POST','/v1/appStoreVersions',{'data':{'type':'appStoreVersions','attributes':attrs,
        'relationships':{'app':{'data':{'type':'apps','id':APP_ID}}}}})['data']
    print('CREATED',cur['id'])
    time.sleep(3)
VID=cur['id']
if VID==prev['id']: halt('refusing to change previous version')
api('PATCH',f'/v1/appStoreVersions/{VID}',{'data':{'type':'appStoreVersions','id':VID,'attributes':{'releaseType':'AFTER_APPROVAL'}}})
api('PATCH',f'/v1/appStoreVersions/{VID}/relationships/build',{'data':{'type':'builds','id':BUILD_ID}})
print('ATTACHED build 39; releaseType AFTER_APPROVAL')

cl=locs(VID)
for attempt in range(5):
    if set(pl).issubset(set(cl)): break
    time.sleep(3); cl=locs(VID)

metadata=('description','keywords','promotionalText','supportUrl','marketingUrl')
for loc in sorted(set(pl)|set(cl)):
    if note(loc) is None: halt('unsupported locale '+loc)
    if loc in cl:
        api('PATCH',f"/v1/appStoreVersionLocalizations/{cl[loc]['id']}",{'data':{'type':'appStoreVersionLocalizations','id':cl[loc]['id'],'attributes':{'whatsNew':note(loc)}}})
    else:
        # Apple did not copy this locale automatically. Copy the same existing listing text so it is not lost.
        attrs={k:pl[loc]['attributes'][k] for k in metadata if pl[loc]['attributes'].get(k)}
        attrs.update({'locale':loc,'whatsNew':note(loc)})
        api('POST','/v1/appStoreVersionLocalizations',{'data':{'type':'appStoreVersionLocalizations','attributes':attrs,
            'relationships':{'appStoreVersion':{'data':{'type':'appStoreVersions','id':VID}}}}})
        print('Created missing localization from previous version:',loc)

cr=data(f'/v1/appStoreVersions/{VID}/appStoreReviewDetail')
if not cr:
    api('POST','/v1/appStoreReviewDetails',{'data':{'type':'appStoreReviewDetails','attributes':pra,
        'relationships':{'appStoreVersion':{'data':{'type':'appStoreVersions','id':VID}}}}})
    print('Review details copied from 1.0.1')
else:
    missing={k:v for k,v in pra.items() if cr['attributes'].get(k) is None or cr['attributes'].get(k)==''}
    if missing:
        api('PATCH',f"/v1/appStoreReviewDetails/{cr['id']}",{'data':{'type':'appStoreReviewDetails','id':cr['id'],'attributes':missing}})
        print('Filled missing review detail fields:',sorted(missing))
    else: print('Existing review details retained')
cr=data(f'/v1/appStoreVersions/{VID}/appStoreReviewDetail')
prev_att=get_all(f"/v1/appStoreReviewDetails/{prd['id']}/appStoreReviewAttachments")
cur_att=get_all(f"/v1/appStoreReviewDetails/{cr['id']}/appStoreReviewAttachments") if cr else []
print('Review attachments previous/current:',len(prev_att),len(cur_att))
if prev_att and not cur_att: halt('previous version has review attachments that were not copied')

problems=[]
va=api('GET',f'/v1/appStoreVersions/{VID}')['data']['attributes']
attached=data(f'/v1/appStoreVersions/{VID}/build') or {}
if va.get('releaseType')!='AFTER_APPROVAL': problems.append('release type mismatch')
if attached.get('id')!=BUILD_ID: problems.append('attached build mismatch')
final_locs=locs(VID); ps=shots(prev['id']); cs={}
for attempt in range(4):
    cs=shots(VID)
    if all(cs.get(l)==ps.get(l) for l in set(ps)|set(cs)): break
    time.sleep(5)
print('SCREENSHOTS previous',ps,'current',cs)
if ps!=cs: problems.append('screenshot counts differ from previous version')
for loc,l in final_locs.items():
    a=l['attributes']
    if a.get('whatsNew')!=note(loc): problems.append(loc+' whatsNew mismatch')
    if loc in pl:
        for k in metadata:
            if (a.get(k) or '') != (pl[loc]['attributes'].get(k) or ''):
                problems.append(loc+' metadata differs from previous version: '+k)
    print('WHATSNEW',loc,repr(a.get('whatsNew')))
if not cr: problems.append('review details missing')
else:
    for k in review_keys:
        if pra.get(k) is not None and cr['attributes'].get(k)!=pra.get(k): problems.append('review detail differs: '+k)
if problems: halt('; '.join(problems))

sub=api('POST','/v1/reviewSubmissions',{'data':{'type':'reviewSubmissions','attributes':{'platform':'IOS'},
 'relationships':{'app':{'data':{'type':'apps','id':APP_ID}}}}})['data']
SID=sub['id']; print('CREATED SUBMISSION',SID)
api('POST','/v1/reviewSubmissionItems',{'data':{'type':'reviewSubmissionItems','relationships':{
 'reviewSubmission':{'data':{'type':'reviewSubmissions','id':SID}},
 'appStoreVersion':{'data':{'type':'appStoreVersions','id':VID}}}}})
api('PATCH',f'/v1/reviewSubmissions/{SID}',{'data':{'type':'reviewSubmissions','id':SID,'attributes':{'submitted':True}}})

for i in range(12):
    va=api('GET',f'/v1/appStoreVersions/{VID}')['data']['attributes']
    sa=api('GET',f'/v1/reviewSubmissions/{SID}')['data']['attributes']
    if va.get('appStoreState')=='WAITING_FOR_REVIEW' or va.get('appVersionState')=='WAITING_FOR_REVIEW': break
    time.sleep(5)
attached=data(f'/v1/appStoreVersions/{VID}/build') or {}
print('FINAL VERSION',VID,json.dumps(va,ensure_ascii=False))
print('FINAL BUILD',(attached.get('attributes') or {}).get('version'))
print('FINAL SUBMISSION',SID,json.dumps(sa,ensure_ascii=False))
if not (va.get('appStoreState')=='WAITING_FOR_REVIEW' or va.get('appVersionState')=='WAITING_FOR_REVIEW'):
    halt('submitted, but WAITING_FOR_REVIEW not confirmed')
print('SUBMIT_DONE')
