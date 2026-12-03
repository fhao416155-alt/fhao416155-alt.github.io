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

check_limits()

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
        for s in shots:
            nshot += len(get_all(f"/v1/appScreenshotSets/{s['id']}/appScreenshots"))
        out.append({
            "id": l["id"], "locale": at.get("locale"),
            "description": at.get("description"), "keywords": at.get("keywords"),
            "promotionalText": at.get("promotionalText"), "whatsNew": at.get("whatsNew"),
            "supportUrl": at.get("supportUrl"), "marketingUrl": at.get("marketingUrl"),
            "screenshotSets": [{"id": s["id"], "displayType": s["attributes"].get("screenshotDisplayType")} for s in shots],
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
soft_get("appEncryptionDeclarations", f"/v1/apps/{aid}/appEncryptionDeclarations")
soft_get("availability", f"/v1/apps/{aid}/appAvailabilityV2")
soft_get("subscriptionGroups", f"/v1/apps/{aid}/subscriptionGroups")
soft_get("appPriceSchedule", f"/v1/apps/{aid}/appPriceSchedule")

if READ_ONLY and not (SET_JA or SET_PRIMARY_JA or SET_NOTIFY or SET_URLS or SET_SHOTS):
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

print("\ndone. never submitted.")
