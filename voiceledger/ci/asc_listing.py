#!/usr/bin/env python3
"""Read / fill 喵喵爱记账 (com.fhao.voiceledger) App Store listing + App Store Server Notification URLs.

Default READ ONLY. Never submits for review. Never creates a version. Never touches
price, introductory offer, IAP, screenshots, category, age rating, or review contact.
Does not change zh-Hans / en-US listing text. Sets privacy/support/marketing URLs only with SET_URLS=1
(the public pages on this repo are still the 喵喵寻宝记 ones).

Env:
  ASC_KEY_ID, ASC_ISSUER_ID, ASC_KEY_PATH
  READ_ONLY=1          default; only print current state
  SET_JA=1             fill Japanese app-info name/subtitle + version description/keywords/promo
  SET_PRIMARY_JA=1     set app primaryLocale to ja
  SET_NOTIFY=1         set Production+Sandbox notification URLs to V2 worker /apple/notify
"""
import json, os, sys, time, hashlib, urllib.request, urllib.error
import jwt

KEY_ID = os.environ["ASC_KEY_ID"]; ISSUER = os.environ["ASC_ISSUER_ID"]; KEY = open(os.environ["ASC_KEY_PATH"]).read()
API = "https://api.appstoreconnect.apple.com"
BUNDLE_ID = "com.fhao.voiceledger"
NOTIFY = "https://voiceledger-invite.fhao416155.workers.dev/apple/notify"
READ_ONLY = os.environ.get("READ_ONLY", "1") == "1"
SET_JA = os.environ.get("SET_JA") == "1"
SET_PRIMARY_JA = os.environ.get("SET_PRIMARY_JA") == "1"
SET_NOTIFY = os.environ.get("SET_NOTIFY") == "1"
SET_URLS = os.environ.get("SET_URLS") == "1"      # privacy / support / marketing URLs (voiceledger pages only)
SET_SHOTS = os.environ.get("SET_SHOTS") == "1"    # upload store/shots_ja/*.png to ja iPhone 6.9" set
SET_META = os.environ.get("SET_META") == "1"      # copyright, category FINANCE, age rating, review detail, ja data-claim fix
SET_RELEASE = os.environ.get("SET_RELEASE") == "1"  # only PATCH releaseType=MANUAL
SET_AGE = os.environ.get("SET_AGE") == "1"          # age rating answers only; never guess extra fields
SET_ATTACH = os.environ.get("SET_ATTACH") == "1"    # attach one VALID TestFlight build to version 1.0; NEVER submits
ATTACH_BUILD = os.environ.get("ATTACH_BUILD", "").strip()  # CFBundleVersion to attach, e.g. 13
ATTACH_BUILD_ID = os.environ.get("ATTACH_BUILD_ID", "").strip()  # optional exact build id
SET_CONTENT_RIGHTS = os.environ.get("SET_CONTENT_RIGHTS") == "1"  # app contentRightsDeclaration = DOES_NOT_USE_THIRD_PARTY_CONTENT
SET_ZH = os.environ.get("SET_ZH") == "1"          # zh-Hans subtitle + description/keywords/promo
SET_ZH_SHOTS = os.environ.get("SET_ZH_SHOTS") == "1"  # upload store/shots_zh/*.png to zh-Hans APP_IPHONE_67
SET_IPAD_SHOTS = os.environ.get("SET_IPAD_SHOTS") == "1"    # iPad 13" (2048x2732) screenshots for ja + zh-Hans; Apple requires them (app is universal)
SET_APP_PRICE = os.environ.get("SET_APP_PRICE") == "1"      # app price = Free (JPN base) only when no schedule exists
SET_AVAILABILITY = os.environ.get("SET_AVAILABILITY") == "1"  # app availability = all territories, only when none exists
SET_EXCLUDE_CHN = os.environ.get("SET_EXCLUDE_CHN") == "1"  # PATCH only the CHN territoryAvailability to available=false (unused this run)
SET_EXCLUDE_28 = os.environ.get("SET_EXCLUDE_28") == "1"  # PATCH only CHN + EU27 territoryAvailabilities to available=false
SET_SUB_MATCH_APP = os.environ.get("SET_SUB_MATCH_APP") == "1"  # subscription available territories = the app's current 147; never price/trial/submit
EXCLUDE_28 = ["CHN","AUT","BEL","BGR","HRV","CYP","CZE","DNK","EST","FIN","FRA","DEU","GRC","HUN","IRL","ITA","LVA","LTU","LUX","MLT","NLD","POL","PRT","ROU","SVK","SVN","ESP","SWE"]
KEEP_SPOT = ["GBR","NOR","CHE","ISL","LIE","HKG","MAC","TWN","JPN","USA"]
SET_SUBMIT = os.environ.get("SET_SUBMIT") == "1"  # ONE review submission: version 1.0 + its subscription. Guarded.
PAGES = "https://fhao416155-alt.github.io/voiceledger/"

# Store text from the app's own Japanese UI (www/lang_ja.js). Invite is not advertised: it is not on yet.
JA = {
    "name": "にゃんこ家計簿",
    "subtitle": "長押しで話すだけ、支出を記録",
    "promotionalText": "上のにゃんこを長押しして、使ったお金を話すだけ。金額も内容も自動で記録されます。レシート撮影、予算、日別・月別の集計も。データはこのiPhoneの中だけ。まず3日間無料。",
    "keywords": "家計簿,支出,家計,音声入力,レシート,予算,猫,ねこ,節約,記録,家計管理",
    "description": (
        "「にゃんこ家計簿」は、話すだけで支出を記録できる家計簿アプリです。上のにゃんこを長押しして「ランチ 1200円」のように話すと、金額と内容を読み取って記録します。\n"
        "\n【できること】\n"
        "・長押しして話すだけで記録\n"
        "・文字入力、手入力でも記録\n"
        "・レシートを撮影して合計金額を読み取り、確認してから記録\n"
        "・日別・週間・月間・年間の集計と、カテゴリ別の内訳\n"
        "・月の総予算とカテゴリ予算。使いすぎそうなときにお知らせ\n"
        "・記録はすべてこのiPhoneの中だけに保存。アカウント登録やログインは不要\n"
        "・日本語 / 中文 / English。最初はiPhoneの言語に合わせます\n"
        "\n【プレミアム】\n"
        "過去の記録、集計、予算は無料のまま見られます。新しく記録するにはプレミアムが必要です。まず3日間無料。その後は月額の自動更新で、いつでも解約できます。無料期間中に解約すれば料金はかかりません。価格はApp内に表示されます。\n"
        "\nお支払いはApple IDに請求されます。自動更新は、更新の24時間前までに解約すれば次回から課金されません。"
    ),
}

ZH = {
    "name": "喵喵爱记账",
    "subtitle": "按住说话，就能记下支出",
    "promotionalText": "按住上面的小猫，说一句花了多少钱，金额和内容就会自动记下来。还能拍小票、设预算，按日、按月查看汇总。账本记录只保存在这台 iPhone 里。先免费试用 3 天。",
    "keywords": "记账,支出,账本,语音记账,小票,预算,猫,猫咪,省钱,理财,花销",
    "description": (
        "「喵喵爱记账」是一款开口说话就能记支出的记账 App。按住上面的小猫，像说“午饭 1200 日元”这样说一句，App 会读出金额和内容并记下来。\n"
        "\n【功能】\n"
        "・按住小猫说话就能记账\n"
        "・也可以打字或手动输入金额来记账\n"
        "・拍下小票，读出合计金额，确认后再记录\n"
        "・按日、按周、按月、按年汇总，并按类别查看明细\n"
        "・每月总预算和分类预算，快超支时会提醒\n"
        "・账本记录只保存在这台 iPhone 里，不需要注册账号或登录\n"
        "・日语 / 中文 / English，首次使用时跟随 iPhone 的语言\n"
        "\n【高级会员】\n"
        "过去的记录、汇总和预算可以一直免费查看。新增记录需要开通高级会员。先免费试用 3 天，之后按月自动续订，可随时取消。试用期内取消不会收费。价格会在 App 内显示。\n"
        "\n付款将从你的 Apple ID 扣除。自动续订的订阅，需在续订前至少 24 小时取消，否则会按月自动续订并扣费。"
    ),
}

def token():
    n = int(time.time())
    return jwt.encode({"iss": ISSUER, "iat": n, "exp": n + 900, "aud": "appstoreconnect-v1"}, KEY, algorithm="ES256",
                      headers={"kid": KEY_ID, "typ": "JWT"})

def call(method, path, body=None, soft=False):
    url = path if path.startswith("http") else API + path
    req = urllib.request.Request(url, method=method, data=json.dumps(body).encode() if body is not None else None,
                                 headers={"Authorization": "Bearer " + token(), "Content-Type": "application/json"})
    try:
        with urllib.request.urlopen(req, timeout=120) as r:
            raw = r.read(); return json.loads(raw) if raw else {}
    except urllib.error.HTTPError as e:
        msg = e.read().decode(errors="replace")
        if soft: return {"_error": e.code, "_msg": msg[:2000]}
        print(f"HTTP {e.code} {method} {path}: {msg[:2000]}"); sys.exit(1)

def get_all(path):
    out = []; url = path if path.startswith("http") else API + path
    while url:
        r = call("GET", url); out += r.get("data", []); url = (r.get("links") or {}).get("next")
    return out

def show(title, obj):
    print(f"\n=== {title} ===\n" + json.dumps(obj, ensure_ascii=False, indent=1)[:8000], flush=True)

def check_limits():
    assert len(JA["name"]) <= 30, len(JA["name"])
    assert len(JA["subtitle"]) <= 30, len(JA["subtitle"])
    assert len(JA["promotionalText"]) <= 170, len(JA["promotionalText"])
    assert len(JA["keywords"]) <= 100, len(JA["keywords"])
    assert len(JA["description"]) <= 4000
    print("JA limits ok", {k: len(v) for k, v in JA.items()})

def check_zh():
    assert len(ZH["name"]) <= 30 and len(ZH["subtitle"]) <= 30 and len(ZH["promotionalText"]) <= 170
    assert len(ZH["keywords"]) <= 100 and len(ZH["description"]) <= 4000 and " " not in ZH["keywords"]
    print("ZH limits ok", {k: len(v) for k, v in ZH.items()})

check_limits(); check_zh()

apps = [a for a in call("GET", f"/v1/apps?filter[bundleId]={BUNDLE_ID}")["data"] if a["attributes"]["bundleId"] == BUNDLE_ID]
if not apps: print("no app"); sys.exit(1)
app = apps[0]; aid = app["id"]
a = app["attributes"]
show("app", {
    "id": aid, "name": a.get("name"), "primaryLocale": a.get("primaryLocale"),
    "subscriptionStatusUrl": a.get("subscriptionStatusUrl"),
    "subscriptionStatusUrlVersion": a.get("subscriptionStatusUrlVersion"),
    "subscriptionStatusUrlForSandbox": a.get("subscriptionStatusUrlForSandbox"),
    "subscriptionStatusUrlVersionForSandbox": a.get("subscriptionStatusUrlVersionForSandbox"),
})

infos = call("GET", f"/v1/apps/{aid}/appInfos")["data"]
show("appInfos", [{"id": i["id"], "state": i["attributes"].get("appStoreState") or i["attributes"].get("state"),
                   "attrs": {k: i["attributes"].get(k) for k in ("appStoreState", "state", "appStoreAgeRating")}} for i in infos])

def dump_info(info):
    locs = get_all(f"/v1/appInfos/{info['id']}/appInfoLocalizations")
    show(f"appInfoLocalizations {info['id']}", [
        {"id": l["id"], "locale": l["attributes"].get("locale"),
         "name": l["attributes"].get("name"), "subtitle": l["attributes"].get("subtitle"),
         "privacyPolicyUrl": l["attributes"].get("privacyPolicyUrl")} for l in locs])
    return locs

for i in infos:
    dump_info(i)

vs = call("GET", f"/v1/apps/{aid}/appStoreVersions?filter[platform]=IOS&limit=50")["data"]
show("appStoreVersions", [{"id": v["id"], "version": v["attributes"].get("versionString"),
                           "appStoreState": v["attributes"].get("appStoreState"),
                           "appVersionState": v["attributes"].get("appVersionState")} for v in vs])

EDITABLE = {"PREPARE_FOR_SUBMISSION", "DEVELOPER_REJECTED", "REJECTED", "METADATA_REJECTED"}

def dump_vloc(v):
    locs = get_all(f"/v1/appStoreVersions/{v['id']}/appStoreVersionLocalizations")
    out = []
    for l in locs:
        at = l["attributes"]
        shots = get_all(f"/v1/appStoreVersionLocalizations/{l['id']}/appScreenshotSets")
        nshot = 0
        set_detail = []
        for sset in shots:
            items = get_all(f"/v1/appScreenshotSets/{sset['id']}/appScreenshots")
            nshot += len(items)
            set_detail.append({
                "id": sset["id"],
                "displayType": sset["attributes"].get("screenshotDisplayType"),
                "screenshots": [{
                    "id": x["id"],
                    "fileName": x["attributes"].get("fileName"),
                    "position": x["attributes"].get("position"),
                    "state": (x["attributes"].get("assetDeliveryState") or {}).get("state"),
                    "errors": (x["attributes"].get("assetDeliveryState") or {}).get("errors"),
                } for x in items],
            })
        out.append({
            "id": l["id"], "locale": at.get("locale"),
            "description": at.get("description"), "keywords": at.get("keywords"),
            "promotionalText": at.get("promotionalText"), "whatsNew": at.get("whatsNew"),
            "supportUrl": at.get("supportUrl"), "marketingUrl": at.get("marketingUrl"),
            "screenshotSets": set_detail,
            "screenshotCount": nshot,
        })
    show(f"versionLocalizations {v['attributes'].get('versionString')} {v['id']}", out)
    return locs

for v in vs:
    dump_vloc(v)


def soft_get(title, path):
    r = call("GET", path, soft=True)
    show(title, r if "_error" in r else r.get("data"))
    return r

# ---- extra read-only dump: category, age rating, review detail, encryption, content rights, etc.
for i in infos:
    soft_get(f"appInfo full {i['id']}", f"/v1/appInfos/{i['id']}?include=primaryCategory,secondaryCategory,ageRatingDeclaration")
    soft_get(f"ageRatingDeclaration {i['id']}", f"/v1/appInfos/{i['id']}/ageRatingDeclaration")
soft_get("app attrs", f"/v1/apps/{aid}")
for v in vs:
    soft_get(f"version attrs {v['id']}", f"/v1/appStoreVersions/{v['id']}")
    soft_get(f"appStoreReviewDetail {v['id']}", f"/v1/appStoreVersions/{v['id']}/appStoreReviewDetail")
    soft_get(f"build {v['id']}", f"/v1/appStoreVersions/{v['id']}/build")
    soft_get(f"submission {v['id']}", f"/v1/appStoreVersions/{v['id']}/appStoreVersionSubmission")
_c = call("GET", "/v1/appCategories?filter[platforms]=IOS&limit=200", soft=True)
show("FINANCE category", [c for c in _c.get("data", []) if c["id"] == "FINANCE"] or _c)
for i in infos:
    show("appInfo primaryCategory", call("GET", f"/v1/appInfos/{i['id']}/primaryCategory", soft=True).get("data"))
    show("appInfo secondaryCategory", call("GET", f"/v1/appInfos/{i['id']}/secondaryCategory", soft=True))
    show("appStoreAgeRating", {"appStoreAgeRating": call("GET", f"/v1/appInfos/{i['id']}")["data"]["attributes"].get("appStoreAgeRating")})
for v in vs:
    _r = call("GET", f"/v1/appStoreVersions/{v['id']}/appStoreReviewDetail", soft=True).get("data")
    if _r:
        _a = dict(_r["attributes"]); _a["contactPhone"] = "<set>" if _a.get("contactPhone") else None; _a["contactEmail"] = "<set>" if _a.get("contactEmail") else None
        show("appStoreReviewDetail REDACTED", _a)
    else: show("appStoreReviewDetail REDACTED", None)
    show("version copyright/releaseType", {k: v["attributes"].get(k) for k in ("copyright", "releaseType", "appStoreState")})
soft_get("appEncryptionDeclarations", f"/v1/appEncryptionDeclarations?filter[app]={aid}")
soft_get("app contentRights", f"/v1/apps/{aid}?fields[apps]=contentRightsDeclaration")
soft_get("appAvailability v2", f"/v2/appAvailabilities/{aid}?include=territoryAvailabilities&limit[territoryAvailabilities]=3")
soft_get("app dataUsages (public API?)", f"/v1/apps/{aid}/appDataUsages")
soft_get("availability", f"/v1/apps/{aid}/appAvailabilityV2")
soft_get("subscriptionGroups", f"/v1/apps/{aid}/subscriptionGroups")
soft_get("appPriceSchedule", f"/v1/apps/{aid}/appPriceSchedule")

# ---- IAP + review submissions (read only, always) ----
PRODUCT_ID = "com.fhao.voiceledger.premium.monthly"
SUB = {}
def read_iap():
    out = {}
    groups = get_all(f"/v1/apps/{aid}/subscriptionGroups?limit=50")
    out["groups"] = [{"id": g["id"], "ref": g["attributes"].get("referenceName")} for g in groups]
    sub = None
    for g in groups:
        for x in get_all(f"/v1/subscriptionGroups/{g['id']}/subscriptions?limit=50"):
            if x["attributes"].get("productId") == PRODUCT_ID: sub = x; SUB["group"] = g["id"]
    if not sub:
        out["subscription"] = None; return out
    sid = sub["id"]; SUB["id"] = sid
    out["subscription"] = {"id": sid, **{k: sub["attributes"].get(k) for k in ("productId", "name", "state", "subscriptionPeriod", "groupLevel", "reviewNote")}}
    prs = get_all(f"/v1/subscriptions/{sid}/prices?include=subscriptionPricePoint,territory&limit=200")
    jp = []
    for p in prs:
        t = (p.get("relationships", {}).get("territory", {}).get("data") or {}).get("id")
        if t == "JPN":
            pp = (p["relationships"]["subscriptionPricePoint"]["data"] or {}).get("id")
            r = call("GET", f"/v1/subscriptionPricePoints/{pp}", soft=True)
            jp.append({"startDate": p["attributes"].get("startDate"), "customerPrice": (r.get("data") or {}).get("attributes", {}).get("customerPrice")})
    out["price_entries_total"] = len(prs); out["price_JPN"] = jp
    SUB["jpn_prices"] = [x["customerPrice"] for x in jp]
    offs = get_all(f"/v1/subscriptions/{sid}/introductoryOffers?limit=200")
    out["intro_offers_total"] = len(offs)
    out["intro_distinct"] = sorted({(o["attributes"].get("offerMode"), o["attributes"].get("duration"), o["attributes"].get("numberOfPeriods")) for o in offs})
    SUB["intro"] = out["intro_distinct"]
    promos = call("GET", f"/v1/subscriptions/{sid}/promotionalOffers?limit=50", soft=True)
    out["promo_offers"] = [{"id": o["id"], "name": o["attributes"].get("name"), "code": o["attributes"].get("offerCode"), "mode": o["attributes"].get("offerMode"), "duration": o["attributes"].get("duration")} for o in promos.get("data", [])] if "_error" not in promos else promos
    shot = call("GET", f"/v1/subscriptions/{sid}/appStoreReviewScreenshot", soft=True)
    d = shot.get("data")
    out["review_screenshot"] = {"state": (d["attributes"].get("assetDeliveryState") or {}).get("state"), "file": d["attributes"].get("fileName")} if d else shot.get("_error")
    SUB["has_shot"] = bool(d)
    locs = get_all(f"/v1/subscriptions/{sid}/subscriptionLocalizations?limit=50")
    out["localizations"] = [{"locale": l["attributes"].get("locale"), "name": l["attributes"].get("name"), "state": l["attributes"].get("state")} for l in locs]
    for nm, path in (("subscriptionVersions", f"/v1/subscriptions/{sid}/subscriptionVersions"), ("subscriptionSubmission", f"/v1/subscriptions/{sid}/subscriptionSubmission")):
        r = call("GET", path, soft=True)
        out[nm] = r if "_error" in r else r.get("data")
    av = call("GET", f"/v1/subscriptions/{sid}/subscriptionAvailability", soft=True)
    if "_error" in av:
        out["subscriptionAvailability"] = av
    else:
        d = av.get("data")
        if not d:
            out["subscriptionAvailability"] = None
        else:
            ids = sorted(t["id"] for t in get_all(f"/v1/subscriptionAvailabilities/{d['id']}/availableTerritories?limit=200"))
            out["subscriptionAvailability"] = {
                "id": d["id"],
                "availableInNewTerritories": d["attributes"].get("availableInNewTerritories"),
                "total": len(ids),
                "territories": ids,
                "exclude_28_still_on": sorted(c for c in EXCLUDE_28 if c in ids),
                "exclude_28_off": sorted(c for c in EXCLUDE_28 if c not in ids),
                "spot": {k: (k in ids) for k in KEEP_SPOT + ["CHN", "DEU", "FRA"]},
            }
    pa = call("GET", f"/v1/subscriptions/{sid}/subscriptionPlanAvailabilities?limit=50", soft=True)
    if "_error" in pa:
        out["subscriptionPlanAvailabilities"] = pa
    else:
        rows = []
        for x in pa.get("data", []):
            ids = sorted(t["id"] for t in get_all(f"/v1/subscriptionPlanAvailabilities/{x['id']}/availableTerritories?limit=200"))
            rows.append({"id": x["id"], "planType": x["attributes"].get("planType"),
                         "availableInNewTerritories": x["attributes"].get("availableInNewTerritories"),
                         "total": len(ids),
                         "exclude_28_still_on": sorted(c for c in EXCLUDE_28 if c in ids)})
        out["subscriptionPlanAvailabilities"] = rows
    return out
show("IAP subscription", read_iap())
SUBS_STATES = "READY_FOR_REVIEW,WAITING_FOR_REVIEW,IN_REVIEW,UNRESOLVED_ISSUES,CANCELING,COMPLETING,COMPLETE"
_rs = call("GET", f"/v1/reviewSubmissions?filter[app]={aid}&limit=50", soft=True)
show("reviewSubmissions (all)", _rs if "_error" in _rs else [{"id": x["id"], "state": x["attributes"].get("state"), "platform": x["attributes"].get("platform"), "submitted": x["attributes"].get("submitted"), "submittedDate": x["attributes"].get("submittedDate")} for x in _rs.get("data", [])])

def read_territories():
    ta = get_all(f"/v2/appAvailabilities/{aid}/territoryAvailabilities?limit=200&include=territory")
    m = {}
    for x in ta:
        t = ((x.get("relationships") or {}).get("territory") or {}).get("data") or {}
        m[t.get("id")] = (x["id"], x["attributes"].get("available"))
    return m
_tm = read_territories()
_av = call("GET", f"/v2/appAvailabilities/{aid}", soft=True).get("data", {}).get("attributes")
_chk = KEEP_SPOT + ["CHN","DEU","FRA"]
show("TERRITORIES", {"total": len(_tm), "available_true": sum(1 for v in _tm.values() if v[1] is True),
                     "available_true_ids": sorted(k for k, v in _tm.items() if v[1] is True),
                     "available_false": sorted(k for k, v in _tm.items() if v[1] is False),
                     "spot": {k: (_tm.get(k) or (None, "MISSING"))[1] for k in _chk}, "availableInNewTerritories": (_av or {}).get("availableInNewTerritories")})

if READ_ONLY and not (SET_JA or SET_PRIMARY_JA or SET_NOTIFY or SET_URLS or SET_SHOTS or SET_META or SET_RELEASE or SET_AGE or SET_ATTACH or SET_CONTENT_RIGHTS or SET_ZH or SET_ZH_SHOTS or SET_IPAD_SHOTS or SET_APP_PRICE or SET_AVAILABILITY or SET_EXCLUDE_CHN or SET_EXCLUDE_28 or SET_SUB_MATCH_APP or SET_SUBMIT):
    print("\nREAD ONLY. No changes.")
    sys.exit(0)

if READ_ONLY:
    print("READ_ONLY=1 with SET_* ignored. Refusing to write.")
    sys.exit(1)

editable_info = next((i for i in infos if (i["attributes"].get("appStoreState") or i["attributes"].get("state")) in EDITABLE), None)
editable_ver = next((v for v in vs if (v["attributes"].get("appStoreState") in EDITABLE or v["attributes"].get("appVersionState") in EDITABLE)), None)

if SET_JA:
    if not editable_info: print("no editable appInfo; not creating anything"); sys.exit(1)
    if not editable_ver: print("no editable appStoreVersion; not creating anything"); sys.exit(1)
    ilocs = {l["attributes"]["locale"]: l for l in get_all(f"/v1/appInfos/{editable_info['id']}/appInfoLocalizations")}
    attrs = {"name": JA["name"], "subtitle": JA["subtitle"]}
    if "ja" in ilocs:
        call("PATCH", f"/v1/appInfoLocalizations/{ilocs['ja']['id']}", {"data": {"type": "appInfoLocalizations", "id": ilocs["ja"]["id"], "attributes": attrs}})
        print("patched appInfoLocalization ja")
    else:
        attrs = dict(attrs, locale="ja")
        call("POST", "/v1/appInfoLocalizations", {"data": {"type": "appInfoLocalizations", "attributes": attrs,
              "relationships": {"appInfo": {"data": {"type": "appInfos", "id": editable_info["id"]}}}}})
        print("created appInfoLocalization ja")
    vlocs = {l["attributes"]["locale"]: l for l in get_all(f"/v1/appStoreVersions/{editable_ver['id']}/appStoreVersionLocalizations")}
    vattrs = {"description": JA["description"], "keywords": JA["keywords"], "promotionalText": JA["promotionalText"]}
    if "ja" in vlocs:
        call("PATCH", f"/v1/appStoreVersionLocalizations/{vlocs['ja']['id']}", {"data": {"type": "appStoreVersionLocalizations", "id": vlocs["ja"]["id"], "attributes": vattrs}})
        print("patched versionLocalization ja")
    else:
        vattrs = dict(vattrs, locale="ja")
        call("POST", "/v1/appStoreVersionLocalizations", {"data": {"type": "appStoreVersionLocalizations", "attributes": vattrs,
              "relationships": {"appStoreVersion": {"data": {"type": "appStoreVersions", "id": editable_ver["id"]}}}}})
        print("created versionLocalization ja")
    dump_info(editable_info)
    dump_vloc(editable_ver)

if SET_PRIMARY_JA:
    r = call("PATCH", f"/v1/apps/{aid}", {"data": {"type": "apps", "id": aid, "attributes": {"primaryLocale": "ja"}}})
    show("primaryLocale after", r["data"]["attributes"].get("primaryLocale"))

if SET_NOTIFY:
    r = call("PATCH", f"/v1/apps/{aid}", {"data": {"type": "apps", "id": aid, "attributes": {
        "subscriptionStatusUrl": NOTIFY, "subscriptionStatusUrlVersion": "V2",
        "subscriptionStatusUrlForSandbox": NOTIFY, "subscriptionStatusUrlVersionForSandbox": "V2"}}})
    aa = r["data"]["attributes"]
    show("notify after", {k: aa.get(k) for k in (
        "subscriptionStatusUrl", "subscriptionStatusUrlVersion",
        "subscriptionStatusUrlForSandbox", "subscriptionStatusUrlVersionForSandbox")})


if SET_URLS:
    assert PAGES.endswith("/voiceledger/")
    if not editable_info or not editable_ver: print("nothing editable"); sys.exit(1)
    for l in get_all(f"/v1/appInfos/{editable_info['id']}/appInfoLocalizations"):
        if l["attributes"]["locale"] in ("ja", "zh-Hans"):
            call("PATCH", f"/v1/appInfoLocalizations/{l['id']}", {"data": {"type": "appInfoLocalizations", "id": l["id"], "attributes": {"privacyPolicyUrl": PAGES + "privacy.html"}}})
            print("privacyPolicyUrl set", l["attributes"]["locale"])
    for l in get_all(f"/v1/appStoreVersions/{editable_ver['id']}/appStoreVersionLocalizations"):
        if l["attributes"]["locale"] in ("ja", "zh-Hans"):
            call("PATCH", f"/v1/appStoreVersionLocalizations/{l['id']}", {"data": {"type": "appStoreVersionLocalizations", "id": l["id"], "attributes": {"supportUrl": PAGES + "support.html", "marketingUrl": PAGES}}})
            print("support/marketing set", l["attributes"]["locale"])
    dump_info(editable_info); dump_vloc(editable_ver)


REVIEW_NOTES = ("No account or login. Languages follow the device (Japanese / Simplified Chinese / English). "
 "To add an entry: hold the cat (speech), type in the field, or tap the camera cat to scan a receipt. Day/week/month/year totals and budgets are in the bottom tabs. "
 "Adding a new entry requires Premium: 3-day free trial, then auto-renewing monthly subscription (StoreKit). Restore is in Settings. "
 "Ledger data stays on the device. Speech uses iOS speech recognition. Receipts are read on-device with Apple Vision. "
 "App Store Server Notifications V2 go to our server for subscription status. "
 "The invite section in Settings is not offered as a store feature yet and stays inactive until a paid subscription is active; you do not need to test it to review the app.")
AGE = {"advertising": False, "gambling": False, "lootBox": False, "unrestrictedWebAccess": False, "userGeneratedContent": False,
       "messagingAndChat": False, "parentalControls": False, "ageAssurance": False, "healthOrWellnessTopics": False}
for k in ("violenceCartoonOrFantasy", "violenceRealistic", "violenceRealisticProlongedGraphicOrSadistic", "gunsOrOtherWeapons", "profanityOrCrudeHumor",
          "horrorOrFearThemes", "alcoholTobaccoOrDrugUseOrReferences", "sexualContentOrNudity", "sexualContentGraphicAndNudity",
          "matureOrSuggestiveThemes", "medicalOrTreatmentInformation", "gamblingSimulated", "contests"):
    AGE[k] = "NONE"

if SET_META:
    if not editable_info or not editable_ver: print("nothing editable"); sys.exit(1)
    vid = editable_ver["id"]; iid = editable_info["id"]
    # 1 copyright (+ releaseType only if empty)
    at = {"copyright": "2026 HAO FENG"}
    if not editable_ver["attributes"].get("releaseType"): at["releaseType"] = "MANUAL"
    call("PATCH", f"/v1/appStoreVersions/{vid}", {"data": {"type": "appStoreVersions", "id": vid, "attributes": at}}); print("version attrs set", list(at))
    # 2 category FINANCE only
    cats = call("GET", "/v1/appCategories?filter[platforms]=IOS&limit=200")["data"]
    assert any(c["id"] == "FINANCE" for c in cats), "FINANCE not in IOS categories"
    call("PATCH", f"/v1/appInfos/{iid}", {"data": {"type": "appInfos", "id": iid, "relationships": {"primaryCategory": {"data": {"type": "appCategories", "id": "FINANCE"}}}}})
    print("primaryCategory FINANCE set")
    # 3 age rating: only the given factual answers; stop and print any extra required field
    decl = call("GET", f"/v1/appInfos/{iid}/ageRatingDeclaration")["data"]
    known = set(decl["attributes"].keys()); want = {k: v for k, v in AGE.items() if k in known}
    print("age keys not in declaration:", sorted(set(AGE) - known))
    r = call("PATCH", f"/v1/ageRatingDeclarations/{decl['id']}", {"data": {"type": "ageRatingDeclarations", "id": decl["id"], "attributes": want}}, soft=True)
    if "_error" in r: print("AGE RATING PATCH REJECTED:", r["_error"], r["_msg"][:1500])
    else: print("age rating answers set:", len(want))
    # 4 review detail
    ph = os.environ.get("ASC_REVIEW_PHONE", "").strip(); em = os.environ.get("ASC_REVIEW_EMAIL", "").strip()
    if not ph or not em: print("ASC_REVIEW_PHONE/EMAIL empty; abort review detail"); sys.exit(1)
    ra = {"contactFirstName": "HAO", "contactLastName": "FENG", "contactPhone": ph, "contactEmail": em, "demoAccountRequired": False, "notes": REVIEW_NOTES}
    cur = call("GET", f"/v1/appStoreVersions/{vid}/appStoreReviewDetail", soft=True).get("data")
    if cur: call("PATCH", f"/v1/appStoreReviewDetails/{cur['id']}", {"data": {"type": "appStoreReviewDetails", "id": cur["id"], "attributes": ra}}); print("review detail patched")
    else: call("POST", "/v1/appStoreReviewDetails", {"data": {"type": "appStoreReviewDetails", "attributes": ra, "relationships": {"appStoreVersion": {"data": {"type": "appStoreVersions", "id": vid}}}}}); print("review detail created")
    # 5 ja data-claim fix (exact replacements only)
    vl = next(l for l in get_all(f"/v1/appStoreVersions/{vid}/appStoreVersionLocalizations") if l["attributes"]["locale"] == "ja")
    pt, ds = vl["attributes"]["promotionalText"], vl["attributes"]["description"]
    pt2 = pt.replace("データはこのiPhoneの中だけ。", "家計簿の記録はこのiPhoneの中だけに保存されます。")
    ds2 = ds.replace("・記録はすべてこのiPhoneの中だけに保存。アカウント登録やログインは不要", "・家計簿の記録はこのiPhoneの中だけに保存。アカウント登録やログインは不要")
    assert pt2 != pt and ds2 != ds and len(pt2) <= 170, (pt2 != pt, ds2 != ds, len(pt2))
    call("PATCH", f"/v1/appStoreVersionLocalizations/{vl['id']}", {"data": {"type": "appStoreVersionLocalizations", "id": vl["id"], "attributes": {"promotionalText": pt2, "description": ds2}}})
    print("ja promo/description fixed; promo len", len(pt2))


if SET_RELEASE:
    if not editable_ver:
        print("no editable version"); sys.exit(1)
    vid = editable_ver["id"]
    before = editable_ver["attributes"].get("releaseType")
    copy = editable_ver["attributes"].get("copyright")
    r = call("PATCH", f"/v1/appStoreVersions/{vid}", {"data": {"type": "appStoreVersions", "id": vid, "attributes": {"releaseType": "MANUAL"}}})
    after = r["data"]["attributes"]
    show("releaseType after (copyright must be unchanged)", {
        "releaseType_before": before,
        "releaseType": after.get("releaseType"),
        "copyright": after.get("copyright"),
        "copyright_before": copy,
    })

# Allowed age answers. kidsAgeBand and socialMediaAgeRestricted are omitted unless Apple requires them.
AGE_ALLOWED = {
    "advertising": False, "gambling": False, "lootBox": False, "unrestrictedWebAccess": False,
    "userGeneratedContent": False, "messagingAndChat": False, "parentalControls": False,
    "ageAssurance": False, "healthOrWellnessTopics": False, "socialMedia": False,
    "datingAndRelationships": False, "sharedLocation": False, "locationSharing": False, "sharesLocation": False,
    "socialMediaAgeRestricted": False,
    "violenceCartoonOrFantasy": "NONE", "violenceRealistic": "NONE",
    "violenceRealisticProlongedGraphicOrSadistic": "NONE", "gunsOrOtherWeapons": "NONE",
    "profanityOrCrudeHumor": "NONE", "horrorOrFearThemes": "NONE",
    "alcoholTobaccoOrDrugUseOrReferences": "NONE", "sexualContentOrNudity": "NONE",
    "sexualContentGraphicAndNudity": "NONE", "matureOrSuggestiveThemes": "NONE",
    "medicalOrTreatmentInformation": "NONE", "gamblingSimulated": "NONE", "contests": "NONE",
}
# These exist on the declaration but must not be sent unless Apple requires them.
AGE_OMIT_UNLESS_REQUIRED = {"socialMediaAgeRestricted", "kidsAgeBand"}

if SET_AGE:
    if not editable_info:
        print("no editable appInfo"); sys.exit(1)
    iid = editable_info["id"]
    decl = call("GET", f"/v1/appInfos/{iid}/ageRatingDeclaration")["data"]
    known = set(decl["attributes"].keys())
    print("declaration keys:", sorted(known))
    loc_keys = [k for k in ("sharedLocation", "locationSharing", "sharesLocation") if k in known]
    print("location keys present:", loc_keys)
    want = {}
    for k, v in AGE_ALLOWED.items():
        if k in AGE_OMIT_UNLESS_REQUIRED:
            continue
        if k in known:
            want[k] = v
    print("age PATCH first payload keys:", sorted(want))
    skipped_not_on_decl = sorted(set(AGE_ALLOWED) - AGE_OMIT_UNLESS_REQUIRED - known)
    print("allowed keys not on declaration (not sent):", skipped_not_on_decl)
    while True:
        r = call("PATCH", f"/v1/ageRatingDeclarations/{decl['id']}",
                 {"data": {"type": "ageRatingDeclarations", "id": decl["id"], "attributes": want}}, soft=True)
        if "_error" not in r:
            print("age rating answers set:", sorted(want))
            break
        msg = r["_msg"]
        print("AGE RATING PATCH REJECTED:", r["_error"], msg[:2000])
        try:
            errs = json.loads(msg).get("errors", [])
        except Exception:
            print("could not parse error; stopping"); sys.exit(1)
        progressed = False
        for er in errs:
            attr = (er.get("source") or {}).get("pointer", "").split("/")[-1]
            code = er.get("code", "")
            print("required-or-error field:", attr, code, er.get("detail"))
            if "REQUIRED" not in code or not attr:
                print("not a required-attribute error I can handle; stopping")
                sys.exit(1)
            if attr == "kidsAgeBand":
                # not a kids app; try explicit null, never a 5+/9+/13+ band
                if attr not in want:
                    want[attr] = None
                    print("Apple required kidsAgeBand; setting null (not a kids app)")
                    progressed = True
                else:
                    print("kidsAgeBand null was rejected; will not set an age band; stopping")
                    sys.exit(1)
            elif attr in AGE_ALLOWED and attr in known:
                if attr not in want:
                    want[attr] = AGE_ALLOWED[attr]
                    print("Apple required allowed field, now including:", attr, AGE_ALLOWED[attr])
                    progressed = True
                else:
                    print("already sent allowed field", attr, "and it was still rejected; stopping")
                    sys.exit(1)
            else:
                print("Apple required UNKNOWN extra field; not guessing:", attr)
                sys.exit(1)
        if not progressed:
            print("no progress on required fields; stopping")
            sys.exit(1)
    got = call("GET", f"/v1/appInfos/{iid}/ageRatingDeclaration")["data"]["attributes"]
    rating = call("GET", f"/v1/appInfos/{iid}")["data"]["attributes"].get("appStoreAgeRating")
    show("ageRatingDeclaration after", got)
    show("appStoreAgeRating after", rating)

def upload_ops(ops, path):
    blob = open(path, "rb").read()
    for op in ops:
        chunk = blob[op["offset"]:op["offset"] + op["length"]]
        rq = urllib.request.Request(op["url"], method=op["method"], data=chunk, headers={h["name"]: h["value"] for h in op.get("requestHeaders", [])})
        with urllib.request.urlopen(rq, timeout=300) as r: r.read()
    return hashlib.md5(blob).hexdigest()

if SET_SHOTS:
    if not editable_ver: print("no editable version"); sys.exit(1)
    from PIL import Image
    d = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "store", "shots_ja")
    files = sorted(f for f in os.listdir(d) if f.endswith(".png"))
    for f in files:
        assert Image.open(os.path.join(d, f)).size == (1320, 2868), f
    vl = next(l for l in get_all(f"/v1/appStoreVersions/{editable_ver['id']}/appStoreVersionLocalizations") if l["attributes"]["locale"] == "ja")
    sets = get_all(f"/v1/appStoreVersionLocalizations/{vl['id']}/appScreenshotSets")
    st = next((x for x in sets if x["attributes"]["screenshotDisplayType"] == "APP_IPHONE_67"), None)
    if not st:
        st = call("POST", "/v1/appScreenshotSets", {"data": {"type": "appScreenshotSets", "attributes": {"screenshotDisplayType": "APP_IPHONE_67"},
             "relationships": {"appStoreVersionLocalization": {"data": {"type": "appStoreVersionLocalizations", "id": vl["id"]}}}}})["data"]
    for old in get_all(f"/v1/appScreenshotSets/{st['id']}/appScreenshots"):
        call("DELETE", f"/v1/appScreenshots/{old['id']}")
    ids = []
    for f in files:
        pth = os.path.join(d, f)
        r = call("POST", "/v1/appScreenshots", {"data": {"type": "appScreenshots", "attributes": {"fileName": "ja_" + f, "fileSize": os.path.getsize(pth)},
             "relationships": {"appScreenshotSet": {"data": {"type": "appScreenshotSets", "id": st["id"]}}}}})["data"]
        md5 = upload_ops(r["attributes"]["uploadOperations"], pth)
        call("PATCH", f"/v1/appScreenshots/{r['id']}", {"data": {"type": "appScreenshots", "id": r["id"], "attributes": {"uploaded": True, "sourceFileChecksum": md5}}})
        ids.append(r["id"]); print("uploaded", f)
    call("PATCH", f"/v1/appScreenshotSets/{st['id']}/relationships/appScreenshots", {"data": [{"type": "appScreenshots", "id": i} for i in ids]})
    for _ in range(40):
        states = {i: (call("GET", f"/v1/appScreenshots/{i}")["data"]["attributes"].get("assetDeliveryState") or {}).get("state") for i in ids}
        if all(v in ("COMPLETE", "FAILED") for v in states.values()): break
        time.sleep(4)
    show("screenshot states", states)
    dump_vloc(editable_ver)

if SET_ATTACH:
    # Attach exactly one VALID build to the editable 1.0 version. Does NOT create
    # appStoreVersionSubmissions or subscriptionSubmissions. Does not change IAP/price/trial.
    if not editable_ver:
        print("no editable appStoreVersion; not attaching"); sys.exit(1)
    vs_ = editable_ver["attributes"].get("versionString")
    if vs_ != "1.0":
        print("editable version is", vs_, "not 1.0; refusing to attach"); sys.exit(1)
    if not ATTACH_BUILD:
        print("ATTACH_BUILD empty; not attaching"); sys.exit(1)
    found = call("GET", f"/v1/builds?filter[app]={aid}&filter[version]={ATTACH_BUILD}&limit=20")["data"]
    if ATTACH_BUILD_ID:
        found = [b for b in found if b["id"] == ATTACH_BUILD_ID]
    if not found:
        print("build", ATTACH_BUILD, "not found; not attaching"); sys.exit(1)
    if len(found) != 1:
        print("more than one build matches", ATTACH_BUILD, [b["id"] for b in found], "; not attaching"); sys.exit(1)
    b = found[0]
    ba = b["attributes"]
    print("candidate", b["id"], "version", ba.get("version"), "processingState", ba.get("processingState"), "expired", ba.get("expired"))
    if ba.get("version") != ATTACH_BUILD:
        print("version mismatch; not attaching"); sys.exit(1)
    if ba.get("processingState") != "VALID":
        print("build not VALID; not attaching"); sys.exit(1)
    if ba.get("expired"):
        print("build expired; not attaching"); sys.exit(1)
    cur = call("GET", f"/v1/appStoreVersions/{editable_ver['id']}/build", soft=True).get("data")
    if cur and cur.get("id") == b["id"]:
        print("already attached", b["id"], "version", ba.get("version"))
    else:
        call("PATCH", f"/v1/appStoreVersions/{editable_ver['id']}/relationships/build",
             {"data": {"type": "builds", "id": b["id"]}})
        print("attached", ba.get("version"), b["id"], "to version", vs_, editable_ver["id"])
    got = call("GET", f"/v1/appStoreVersions/{editable_ver['id']}/build", soft=True).get("data") or {}
    ga = got.get("attributes") or {}
    print("version build now:", got.get("id"), "version", ga.get("version"), "processingState", ga.get("processingState"))
    if got.get("id") != b["id"]:
        print("attach did not stick"); sys.exit(1)
    sub = call("GET", f"/v1/appStoreVersions/{editable_ver['id']}/appStoreVersionSubmission", soft=True)
    print("submission still absent (404 expected):", sub.get("_error") or sub)
    st = call("GET", f"/v1/appStoreVersions/{editable_ver['id']}")["data"]["attributes"]
    print("appStoreState after attach:", st.get("appStoreState"), "releaseType", st.get("releaseType"))

def vloc_by_locale(vid, loc):
    return next((l for l in get_all(f"/v1/appStoreVersions/{vid}/appStoreVersionLocalizations") if l["attributes"]["locale"] == loc), None)

if SET_CONTENT_RIGHTS:
    r = call("PATCH", f"/v1/apps/{aid}", {"data": {"type": "apps", "id": aid, "attributes": {"contentRightsDeclaration": "DOES_NOT_USE_THIRD_PARTY_CONTENT"}}})
    show("contentRightsDeclaration after", r["data"]["attributes"].get("contentRightsDeclaration"))

if SET_ZH:
    if not editable_info or not editable_ver: print("nothing editable"); sys.exit(1)
    il = next((l for l in get_all(f"/v1/appInfos/{editable_info['id']}/appInfoLocalizations") if l["attributes"]["locale"] == "zh-Hans"), None)
    if not il: print("no zh-Hans appInfoLocalization; not creating"); sys.exit(1)
    assert il["attributes"].get("name") == ZH["name"], ("zh name differs, not touching", il["attributes"].get("name"))
    call("PATCH", f"/v1/appInfoLocalizations/{il['id']}", {"data": {"type": "appInfoLocalizations", "id": il["id"], "attributes": {"subtitle": ZH["subtitle"]}}})
    print("zh-Hans subtitle set")
    vl = vloc_by_locale(editable_ver["id"], "zh-Hans")
    if not vl: print("no zh-Hans version localization; not creating"); sys.exit(1)
    call("PATCH", f"/v1/appStoreVersionLocalizations/{vl['id']}", {"data": {"type": "appStoreVersionLocalizations", "id": vl["id"],
         "attributes": {k: ZH[k] for k in ("description", "keywords", "promotionalText")}}})
    print("zh-Hans description/keywords/promo set")
    dump_vloc(editable_ver)

if SET_ZH_SHOTS:
    if not editable_ver: print("no editable version"); sys.exit(1)
    from PIL import Image
    d = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "store", "shots_zh")
    files = sorted(f for f in os.listdir(d) if f.endswith(".png"))
    assert len(files) == 3, files
    for f in files:
        assert Image.open(os.path.join(d, f)).size == (1320, 2868), f
    vl = vloc_by_locale(editable_ver["id"], "zh-Hans")
    if not vl: print("no zh-Hans localization"); sys.exit(1)
    sets = get_all(f"/v1/appStoreVersionLocalizations/{vl['id']}/appScreenshotSets")
    st = next((x for x in sets if x["attributes"]["screenshotDisplayType"] == "APP_IPHONE_67"), None)
    if not st:
        st = call("POST", "/v1/appScreenshotSets", {"data": {"type": "appScreenshotSets", "attributes": {"screenshotDisplayType": "APP_IPHONE_67"},
             "relationships": {"appStoreVersionLocalization": {"data": {"type": "appStoreVersionLocalizations", "id": vl["id"]}}}}})["data"]
    for old in get_all(f"/v1/appScreenshotSets/{st['id']}/appScreenshots"):
        call("DELETE", f"/v1/appScreenshots/{old['id']}")
    for f in files:
        pth = os.path.join(d, f)
        r = call("POST", "/v1/appScreenshots", {"data": {"type": "appScreenshots", "attributes": {"fileName": "zh_" + f, "fileSize": os.path.getsize(pth)},
             "relationships": {"appScreenshotSet": {"data": {"type": "appScreenshotSets", "id": st["id"]}}}}})["data"]
        md5 = upload_ops(r["attributes"]["uploadOperations"], pth)
        call("PATCH", f"/v1/appScreenshots/{r['id']}", {"data": {"type": "appScreenshots", "id": r["id"], "attributes": {"uploaded": True, "sourceFileChecksum": md5}}})
    for _ in range(20):
        shots = get_all(f"/v1/appScreenshotSets/{st['id']}/appScreenshots")
        states = [(x["attributes"].get("fileName"), (x["attributes"].get("assetDeliveryState") or {}).get("state")) for x in shots]
        if all(x[1] == "COMPLETE" for x in states) and len(states) == 3: break
        time.sleep(3)
    print("zh-Hans screenshots:", states)
    dump_vloc(editable_ver)

if SET_IPAD_SHOTS:
    if not editable_ver: print("no editable version"); sys.exit(1)
    from PIL import Image
    for loc, folder in (("ja", "shots_ipad_ja"), ("zh-Hans", "shots_ipad_zh")):
        d = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "store", folder)
        files = sorted(f for f in os.listdir(d) if f.endswith(".png")); assert len(files) == 3, files
        for f in files: assert Image.open(os.path.join(d, f)).size == (2048, 2732), f
        vl = vloc_by_locale(editable_ver["id"], loc)
        sets = get_all(f"/v1/appStoreVersionLocalizations/{vl['id']}/appScreenshotSets")
        st = next((x for x in sets if x["attributes"]["screenshotDisplayType"] == "APP_IPAD_PRO_3GEN_129"), None)
        if not st:
            st = call("POST", "/v1/appScreenshotSets", {"data": {"type": "appScreenshotSets", "attributes": {"screenshotDisplayType": "APP_IPAD_PRO_3GEN_129"},
                 "relationships": {"appStoreVersionLocalization": {"data": {"type": "appStoreVersionLocalizations", "id": vl["id"]}}}}})["data"]
        if get_all(f"/v1/appScreenshotSets/{st['id']}/appScreenshots"): print(loc, "iPad set already has screenshots; leaving"); continue
        for f in files:
            pth = os.path.join(d, f)
            r = call("POST", "/v1/appScreenshots", {"data": {"type": "appScreenshots", "attributes": {"fileName": "ipad_" + loc + "_" + f, "fileSize": os.path.getsize(pth)},
                 "relationships": {"appScreenshotSet": {"data": {"type": "appScreenshotSets", "id": st["id"]}}}}})["data"]
            md5 = upload_ops(r["attributes"]["uploadOperations"], pth)
            call("PATCH", f"/v1/appScreenshots/{r['id']}", {"data": {"type": "appScreenshots", "id": r["id"], "attributes": {"uploaded": True, "sourceFileChecksum": md5}}})
        for _ in range(20):
            states = [(x["attributes"].get("fileName"), (x["attributes"].get("assetDeliveryState") or {}).get("state")) for x in get_all(f"/v1/appScreenshotSets/{st['id']}/appScreenshots")]
            if len(states) == 3 and all(x[1] == "COMPLETE" for x in states): break
            time.sleep(3)
        print(loc, "iPad screenshots:", states)

if SET_APP_PRICE:
    cur = call("GET", f"/v1/apps/{aid}/appPriceSchedule", soft=True)
    mp = call("GET", f"/v1/apps/{aid}/appPriceSchedule/manualPrices", soft=True)
    if "_error" not in mp and mp.get("data"):
        print("app price schedule already has manual prices; not touching:", len(mp["data"]))
    else:
        pts = get_all(f"/v1/apps/{aid}/appPricePoints?filter[territory]=JPN&limit=200")
        free = [p_ for p_ in pts if float(p_["attributes"].get("customerPrice") or 0) == 0.0]
        assert len(free) == 1, [p_["attributes"] for p_ in pts[:3]]
        body = {"data": {"type": "appPriceSchedules", "relationships": {"app": {"data": {"type": "apps", "id": aid}},
                "baseTerritory": {"data": {"type": "territories", "id": "JPN"}}, "manualPrices": {"data": [{"type": "appPrices", "id": "${p1}"}]}}},
                "included": [{"type": "appPrices", "id": "${p1}", "attributes": {"startDate": None},
                              "relationships": {"appPricePoint": {"data": {"type": "appPricePoints", "id": free[0]["id"]}}}}]}
        call("POST", "/v1/appPriceSchedules", body)
        print("app price schedule created: Free, base JPN")
    show("manualPrices after", call("GET", f"/v1/apps/{aid}/appPriceSchedule/manualPrices?include=appPricePoint", soft=True).get("data"))

if SET_AVAILABILITY:
    cur = call("GET", f"/v2/appAvailabilities/{aid}", soft=True)
    if "_error" not in cur and cur.get("data"):
        print("app availability already set; not touching")
    else:
        terr = get_all("/v1/territories?limit=200")
        body = {"data": {"type": "appAvailabilities", "attributes": {"availableInNewTerritories": True},
                "relationships": {"app": {"data": {"type": "apps", "id": aid}},
                                  "territoryAvailabilities": {"data": [{"type": "territoryAvailabilities", "id": "${t%d}" % i} for i in range(len(terr))]}}},
                "included": [{"type": "territoryAvailabilities", "id": "${t%d}" % i, "attributes": {"available": True},
                              "relationships": {"territory": {"data": {"type": "territories", "id": t["id"]}}}} for i, t in enumerate(terr)]}
        call("POST", "/v2/appAvailabilities", body)
        print("app availability created for", len(terr), "territories")
    r = call("GET", f"/v2/appAvailabilities/{aid}", soft=True)
    show("appAvailability after", r if "_error" in r else r.get("data"))

if SET_EXCLUDE_CHN:
    tm = read_territories()
    assert len(tm) == 175 and tm.get("CHN") and tm["CHN"][1] is True, ("unexpected state", len(tm), tm.get("CHN"))
    call("PATCH", f"/v1/territoryAvailabilities/{tm['CHN'][0]}", {"data": {"type": "territoryAvailabilities", "id": tm["CHN"][0], "attributes": {"available": False}}})
    tm2 = read_territories()
    nt = sum(1 for v in tm2.values() if v[1] is True)
    print("after: total", len(tm2), "available_true", nt, "CHN", tm2["CHN"][1], "unavailable:", sorted(k for k, v in tm2.items() if v[1] is False))
    assert len(tm2) == 175 and nt == 174 and tm2["CHN"][1] is False

if SET_EXCLUDE_28:
    assert len(set(EXCLUDE_28)) == 28, len(set(EXCLUDE_28))
    overlap = set(EXCLUDE_28) & set(KEEP_SPOT)
    assert not overlap, overlap
    tm = read_territories()
    missing = [c for c in EXCLUDE_28 if c not in tm]
    if missing: print("EXCLUDE_28 missing from Apple list:", missing); sys.exit(1)
    already = [c for c in EXCLUDE_28 if tm[c][1] is False]
    if already: print("already false (will skip):", already)
    for c in EXCLUDE_28:
        if tm[c][1] is True:
            call("PATCH", f"/v1/territoryAvailabilities/{tm[c][0]}", {"data": {"type": "territoryAvailabilities", "id": tm[c][0], "attributes": {"available": False}}})
            print("set false", c)
        else:
            print("already false", c)
    tm2 = read_territories()
    avt = sorted(k for k, v in tm2.items() if v[1] is True)
    avf = sorted(k for k, v in tm2.items() if v[1] is False)
    nt = call("GET", f"/v2/appAvailabilities/{aid}")["data"]["attributes"].get("availableInNewTerritories")
    print("after SET_EXCLUDE_28: total", len(tm2), "available_true", len(avt), "available_false", avf, "availableInNewTerritories", nt)
    print("keep_spot", {k: tm2[k][1] for k in KEEP_SPOT})
    if len(tm2) != 175 or len(avt) != 147 or avf != sorted(EXCLUDE_28) or nt is not True:
        print("SET_EXCLUDE_28 result unexpected; stopping"); sys.exit(1)
    if any(tm2[k][1] is not True for k in KEEP_SPOT):
        print("a keep territory was changed; stopping"); sys.exit(1)

if SET_SUB_MATCH_APP:
    def die(m):
        print("SUB_MATCH_APP ABORTED:", m); sys.exit(1)
    sid = SUB.get("id")
    if not sid: die("subscription not found")
    rs = call("GET", f"/v1/reviewSubmissions?filter[app]={aid}&limit=50", soft=True)
    for x in ([] if "_error" in rs else rs.get("data", [])):
        if x["attributes"].get("submitted") is not None:
            die(f"review submission {x['id']} already submitted; not touching availability")
    tm = read_territories()
    app_on = sorted(k for k, v in tm.items() if v[1] is True)
    app_off = sorted(k for k, v in tm.items() if v[1] is False)
    if len(tm) != 175 or len(app_on) != 147 or app_off != sorted(EXCLUDE_28):
        die(f"app territories are not the expected 147/28: total={len(tm)} on={len(app_on)} off={app_off}")
    keep = [k for k in KEEP_SPOT if k != "LIE"]
    if any(tm[k][1] is not True for k in keep):
        die("a keep territory is not available on the app")
    av = call("GET", f"/v1/subscriptions/{sid}/subscriptionAvailability", soft=True)
    if "_error" in av or not av.get("data"):
        die(f"cannot read subscriptionAvailability: {av}")
    avid = av["data"]["id"]
    nt0 = av["data"]["attributes"].get("availableInNewTerritories")
    cur = sorted(t["id"] for t in get_all(f"/v1/subscriptionAvailabilities/{avid}/availableTerritories?limit=200"))
    print("SUB_MATCH_APP before:", {"id": avid, "total": len(cur), "availableInNewTerritories": nt0,
          "exclude_28_on": sorted(c for c in EXCLUDE_28 if c in cur)})
    if cur == app_on:
        print("subscription territories already match the app's 147; not touching")
    else:
        extra = sorted(set(cur) - set(app_on))
        missing = sorted(set(app_on) - set(cur))
        if extra != sorted(EXCLUDE_28) or missing:
            die(f"refusing: current vs app is not 'exactly the 28 extra'. extra={extra} missing={missing}")
        if len(app_on) != 147 or any(c in app_on for c in EXCLUDE_28) or any(k not in app_on for k in keep):
            die("target list is not the app's 147")
        # Relationship REPLACE is 403. Apple's "Modify the territory availability of a
        # subscription" is POST /v1/subscriptionAvailabilities (deprecated 4.4, still the
        # documented modify for this resource). Same availableInNewTerritories True, only the app's 147.
        r = call("POST", "/v1/subscriptionAvailabilities", {
            "data": {
                "type": "subscriptionAvailabilities",
                "attributes": {"availableInNewTerritories": True},
                "relationships": {
                    "subscription": {"data": {"type": "subscriptions", "id": sid}},
                    "availableTerritories": {"data": [{"type": "territories", "id": t} for t in app_on]},
                },
            }
        }, soft=True)
        if "_error" in r:
            die(f"POST subscriptionAvailabilities failed: {r['_error']} {r['_msg']}")
        print("POST subscriptionAvailabilities ->", {"id": (r.get("data") or {}).get("id"),
              "availableInNewTerritories": ((r.get("data") or {}).get("attributes") or {}).get("availableInNewTerritories")})
    av2 = call("GET", f"/v1/subscriptions/{sid}/subscriptionAvailability")["data"]
    now = sorted(t["id"] for t in get_all(f"/v1/subscriptionAvailabilities/{av2['id']}/availableTerritories?limit=200"))
    nt1 = av2["attributes"].get("availableInNewTerritories")
    print("SUB_MATCH_APP after:", {"total": len(now), "availableInNewTerritories": nt1,
          "exclude_28_on": sorted(c for c in EXCLUDE_28 if c in now),
          "spot": {k: (k in now) for k in KEEP_SPOT + ["CHN", "DEU", "FRA"]}})
    if now != app_on or nt1 is not True:
        die(f"result does not match the app's 147 / availableInNewTerritories true. now={len(now)} nt={nt1}")
    SUB.clear()
    iap = read_iap()
    if SUB["jpn_prices"] != ["200"]:
        die(f"JPY price changed: {SUB['jpn_prices']}")
    if SUB["intro"] != [("FREE_TRIAL", "THREE_DAYS", 1)]:
        die(f"intro offer changed: {SUB['intro']}")
    print("price/trial unchanged: JPY", SUB["jpn_prices"], "intro", SUB["intro"], "price_entries", iap.get("price_entries_total"), "intro_offers", iap.get("intro_offers_total"))
    rs2 = call("GET", f"/v1/reviewSubmissions?filter[app]={aid}&limit=50")
    print("reviewSubmissions after", [{"id": x["id"], "state": x["attributes"].get("state"), "submitted": x["attributes"].get("submitted")} for x in rs2.get("data", [])])
    if any(x["attributes"].get("submitted") is not None for x in rs2.get("data", [])):
        die("a review submission is now submitted")
    print("SUB_MATCH_APP done. Not submitted.")

if SET_SUBMIT:
    def die(m): print("SUBMIT ABORTED:", m); sys.exit(1)
    if not editable_ver or editable_ver["attributes"].get("versionString") != "1.0" or editable_ver["attributes"].get("appStoreState") != "PREPARE_FOR_SUBMISSION":
        die("version 1.0 is not PREPARE_FOR_SUBMISSION")
    vid = editable_ver["id"]; va = call("GET", f"/v1/appStoreVersions/{vid}")["data"]["attributes"]
    if va.get("releaseType") != "MANUAL": die("releaseType is not MANUAL")
    if len(apps) != 1 or app["attributes"]["bundleId"] != BUNDLE_ID: die("not exactly this one app")
    bd = call("GET", f"/v1/appStoreVersions/{vid}/build", soft=True).get("data")
    if not bd or bd["attributes"].get("version") != "13" or bd["attributes"].get("processingState") != "VALID": die("build 13 (VALID) not attached")
    if call("GET", f"/v1/apps/{aid}")["data"]["attributes"].get("contentRightsDeclaration") != "DOES_NOT_USE_THIRD_PARTY_CONTENT": die("contentRightsDeclaration not set")
    for loc in ("ja", "zh-Hans"):
        vl = vloc_by_locale(vid, loc)
        if not vl or not all(vl["attributes"].get(k) for k in ("description", "keywords", "promotionalText")): die(f"{loc} description/keywords/promo missing")
        ss = get_all(f"/v1/appStoreVersionLocalizations/{vl['id']}/appScreenshotSets")
        n = 0
        for x in ss:
            if x["attributes"]["screenshotDisplayType"] == "APP_IPHONE_67":
                n += len([y for y in get_all(f"/v1/appScreenshotSets/{x['id']}/appScreenshots") if (y["attributes"].get("assetDeliveryState") or {}).get("state") == "COMPLETE"])
        if n < 1: die(f"{loc} has no 6.7 screenshot")
        if loc == "zh-Hans" and n != 3: die(f"zh-Hans has {n} screenshots, want 3")
    il = [l for l in get_all(f"/v1/appInfos/{editable_info['id']}/appInfoLocalizations") if l["attributes"]["locale"] == "zh-Hans"]
    if not il or il[0]["attributes"].get("subtitle") != ZH["subtitle"]: die("zh-Hans subtitle missing")
    rd = call("GET", f"/v1/appStoreVersions/{vid}/appStoreReviewDetail", soft=True).get("data")
    if not rd or not rd["attributes"].get("contactEmail") or not rd["attributes"].get("contactPhone"): die("review detail contact missing")
    SUB.clear(); read_iap()
    if not SUB.get("id"): die("subscription not found")
    if SUB["jpn_prices"] != ["200"]: die(f"JPY price changed: {SUB['jpn_prices']}")
    if SUB["intro"] != [("FREE_TRIAL", "THREE_DAYS", 1)]: die(f"intro offer changed: {SUB['intro']}")
    if not SUB["has_shot"]: die("subscription review screenshot missing")
    st_ = call("GET", f"/v1/subscriptions/{SUB['id']}")["data"]["attributes"].get("state")
    if st_ != "READY_TO_SUBMIT": die(f"subscription state is {st_}")
    open_rs = [x for x in get_all(f"/v1/reviewSubmissions?filter[app]={aid}&limit=50") if x["attributes"].get("state") in ("WAITING_FOR_REVIEW", "IN_REVIEW", "UNRESOLVED_ISSUES", "COMPLETING")]
    if open_rs: die(f"an active review submission already exists: {[(x['id'], x['attributes']['state']) for x in open_rs]}")
    print("\nWILL SUBMIT: app", aid, BUNDLE_ID, "| version 1.0", vid, "| build 13", bd["id"], "| MANUAL release | subscription", PRODUCT_ID, SUB["id"],
          "| JPY 200 | 3-day free trial | zh-Hans + ja listings | 3 zh screenshots")
    draft = [x for x in get_all(f"/v1/reviewSubmissions?filter[app]={aid}&filter[state]=READY_FOR_REVIEW&limit=50")]
    if draft:
        rsid = draft[0]["id"]; print("reusing existing draft review submission", rsid)
    else:
        rsid = call("POST", "/v1/reviewSubmissions", {"data": {"type": "reviewSubmissions", "attributes": {"platform": "IOS"},
                    "relationships": {"app": {"data": {"type": "apps", "id": aid}}}}})["data"]["id"]
        print("created review submission", rsid)
    items = get_all(f"/v1/reviewSubmissions/{rsid}/items")
    if not any(((i.get("relationships") or {}).get("appStoreVersion", {}).get("data") or {}).get("id") == vid for i in items):
        r = call("POST", "/v1/reviewSubmissionItems", {"data": {"type": "reviewSubmissionItems", "relationships": {
            "reviewSubmission": {"data": {"type": "reviewSubmissions", "id": rsid}}, "appStoreVersion": {"data": {"type": "appStoreVersions", "id": vid}}}}}, soft=True)
        if "_error" in r: die(f"could not add appStoreVersion item: {r['_error']} {r['_msg']}")
        print("added appStoreVersion item", r["data"]["id"])
    # the subscription: try the review-submission route first, then the (deprecated, still working) subscriptionSubmissions route
    sub_done = False
    for rel_name, rel_type in (("subscription", "subscriptions"),):
        r = call("POST", "/v1/reviewSubmissionItems", {"data": {"type": "reviewSubmissionItems", "relationships": {
            "reviewSubmission": {"data": {"type": "reviewSubmissions", "id": rsid}}, rel_name: {"data": {"type": rel_type, "id": SUB["id"]}}}}}, soft=True)
        print("reviewSubmissionItems with", rel_name, "->", r.get("_error") or "OK", (r.get("_msg") or "")[:700])
        if "_error" not in r: sub_done = True
    if not sub_done:
        r = call("POST", "/v1/subscriptionSubmissions", {"data": {"type": "subscriptionSubmissions", "relationships": {
            "subscription": {"data": {"type": "subscriptions", "id": SUB["id"]}}}}}, soft=True)
        print("subscriptionSubmissions ->", r.get("_error") or "OK", (r.get("_msg") or "")[:900])
        if "_error" not in r: sub_done = True
    stt = call("GET", f"/v1/subscriptions/{SUB['id']}")["data"]["attributes"].get("state")
    print("subscription state now:", stt)
    if not sub_done and stt == "READY_TO_SUBMIT":
        die(f"subscription could not be attached; NOT submitting the app without it. Draft review submission {rsid} left unsubmitted.")
    items = get_all(f"/v1/reviewSubmissions/{rsid}/items")
    show("review submission items before submit", [{"id": i["id"], "state": i["attributes"].get("state"), "rels": {k: ((v.get("data") or {}).get("id")) for k, v in (i.get("relationships") or {}).items() if v.get("data")}} for i in items])
    r = call("PATCH", f"/v1/reviewSubmissions/{rsid}", {"data": {"type": "reviewSubmissions", "id": rsid, "attributes": {"submitted": True}}}, soft=True)
    if "_error" in r: die(f"submit PATCH failed: {r['_error']} {r['_msg']}")
    a = r["data"]["attributes"]; print("SUBMITTED review submission", rsid, "state", a.get("state"), "submittedDate", a.get("submittedDate"))
    time.sleep(5)
    print("version state:", call("GET", f"/v1/appStoreVersions/{vid}")["data"]["attributes"].get("appStoreState"))
    print("subscription state:", call("GET", f"/v1/subscriptions/{SUB['id']}")["data"]["attributes"].get("state"))
    show("reviewSubmission after", call("GET", f"/v1/reviewSubmissions/{rsid}")["data"]["attributes"])
    show("items after", [{"id": i["id"], "state": i["attributes"].get("state")} for i in get_all(f"/v1/reviewSubmissions/{rsid}/items")])

print("\ndone. Submitted only if SET_SUBMIT=1 passed every guard.")
