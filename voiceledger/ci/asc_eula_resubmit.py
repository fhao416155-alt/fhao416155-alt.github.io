#!/usr/bin/env python3
"""One-shot for 喵喵爱记账 (com.fhao.voiceledger) 1.0 build 14 after the EULA rejection.

MODE=inspect   default. Read only. Never writes.
MODE=eula      PATCH only version localization `description` for ja and zh-Hans, appending the
               exact EULA line, and only if the live description still equals the 2026-12-04 22:14 JST text.
MODE=resubmit  On the existing UNRESOLVED_ISSUES review submission only: PATCH resolved=true on
               REJECTED items, add the subscription to THAT submission if it is missing, then
               PATCH submitted=true. Never creates a submission. Never sets canceled. Never releases.

Never changes keywords, promotionalText, name, subtitle, build, price, trial, territories, releaseType.
Never uses the listing script SET_SUBMIT / SET_JA / SET_ZH / SET_RELEASE.
Stops if any Apple error looks like China / AIGC / App Compliance / deep synthesis.
"""
import json, os, sys, time, urllib.request, urllib.error
import jwt

MODE = os.environ.get("MODE", "inspect").strip().lower()
CONFIRM = os.environ.get("CONFIRM", "").strip()

KEY_ID = os.environ["ASC_KEY_ID"]
ISSUER = os.environ["ASC_ISSUER_ID"]
KEY = open(os.environ["ASC_KEY_PATH"]).read()
API = "https://api.appstoreconnect.apple.com"

APP_ID = "6841965047"
BUNDLE_ID = "com.fhao.voiceledger"
VERSION_ID = "53d5c18e-042e-47a6-a5df-98ad1098a108"
VERSION_STRING = "1.0"
BUILD_NUMBER = "14"
BUILD_ID = "da80efb2-8c0a-4185-9e05-b35838ef8e52"
RSID = "e378106b-09e3-4191-be69-18958ee8e7cd"
SUB_ID = "6842255501"
PRODUCT_ID = "com.fhao.voiceledger.premium.monthly"
JA_LOC_ID = "0c4c2287-6a7d-481a-8fe2-c4fd237db3ba"
ZH_LOC_ID = "20a6e76d-fddf-46a7-96e6-efc24cd46ccb"
EULA = "https://www.apple.com/legal/internet-services/itunes/dev/stdeula/"
EXCLUDE_28 = ["CHN","AUT","BEL","BGR","HRV","CYP","CZE","DNK","EST","FIN","FRA","DEU","GRC","HUN","IRL","ITA","LVA","LTU","LUX","MLT","NLD","POL","PRT","ROU","SVK","SVN","ESP","SWE"]
KEEP = ["GBR","NOR","CHE","ISL","HKG","MAC","TWN","JPN","USA"]

JA_OLD = (
"「にゃんこ家計簿」は、話すだけで支出を記録できる家計簿アプリです。上のにゃんこを長押しして「ランチ 1200円」のように話すと、金額と内容を読み取って記録します。\n"
"\n【できること】\n"
"・長押しして話すだけで記録\n"
"・文字入力、手入力でも記録\n"
"・レシートを撮影して合計金額を読み取り、確認してから記録\n"
"・日別・週間・月間・年間の集計と、カテゴリ別の内訳\n"
"・月の総予算とカテゴリ予算。使いすぎそうなときにお知らせ\n"
"・家計簿の記録はこのiPhoneの中だけに保存。アカウント登録やログインは不要\n"
"・日本語 / 中文 / English。最初はiPhoneの言語に合わせます\n"
"\n【プレミアム】\n"
"過去の記録、集計、予算は無料のまま見られます。新しく記録するにはプレミアムが必要です。まず3日間無料。その後は月額の自動更新で、いつでも解約できます。無料期間中に解約すれば料金はかかりません。価格はApp内に表示されます。\n"
"\nお支払いはApple IDに請求されます。自動更新は、更新の24時間前までに解約すれば次回から課金されません。"
)
ZH_OLD = (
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
)
JA_LINE = "利用規約（EULA）：" + EULA
ZH_LINE = "使用条款（EULA）：" + EULA
JA_NEW = JA_OLD + "\n\n" + JA_LINE
ZH_NEW = ZH_OLD + "\n\n" + ZH_LINE

CHINA_NEEDLES = (
    "china", "chn", "aigc", "app compliance", "appcompliance", "deep synthesis",
    "深度合成", "中国", "备案", "生成式", "algorithm", "security assessment",
    "app information / app compliance",
)

def die(msg):
    print("ABORTED:", msg, flush=True)
    sys.exit(1)

def show(title, obj):
    print(f"\n=== {title} ===\n" + json.dumps(obj, ensure_ascii=False, indent=1)[:20000], flush=True)

def china_hit(text):
    t = (text or "").lower()
    return [n for n in CHINA_NEEDLES if n.lower() in t]

def token():
    n = int(time.time())
    return jwt.encode({"iss": ISSUER, "iat": n, "exp": n + 900, "aud": "appstoreconnect-v1"}, KEY,
                      algorithm="ES256", headers={"kid": KEY_ID, "typ": "JWT"})

def call(method, path, body=None, soft=False):
    url = path if path.startswith("http") else API + path
    req = urllib.request.Request(
        url, method=method,
        data=json.dumps(body).encode() if body is not None else None,
        headers={"Authorization": "Bearer " + token(), "Content-Type": "application/json"},
    )
    try:
        with urllib.request.urlopen(req, timeout=120) as r:
            raw = r.read()
            return json.loads(raw) if raw else {}
    except urllib.error.HTTPError as e:
        msg = e.read().decode(errors="replace")
        hit = china_hit(msg)
        if hit:
            die(f"China/compliance-looking Apple error, stopping. needles={hit} HTTP {e.code} {method} {path}: {msg[:2000]}")
        if soft:
            return {"_error": e.code, "_msg": msg}
        die(f"HTTP {e.code} {method} {path}: {msg[:2000]}")

def get_all(path):
    out, url = [], path if path.startswith("http") else API + path
    while url:
        r = call("GET", url)
        if "_error" in r:
            die(f"GET failed {url}: {r}")
        out += r.get("data", [])
        url = (r.get("links") or {}).get("next")
    return out

def loc_snapshot(loc_id):
    d = call("GET", f"/v1/appStoreVersionLocalizations/{loc_id}")["data"]
    a = d["attributes"]
    return {
        "id": d["id"],
        "locale": a.get("locale"),
        "description": a.get("description"),
        "keywords": a.get("keywords"),
        "promotionalText": a.get("promotionalText"),
        "whatsNew": a.get("whatsNew"),
        "supportUrl": a.get("supportUrl"),
        "marketingUrl": a.get("marketingUrl"),
        "all_attributes": a,
    }

ITEM_INCLUDES = [
    "appStoreVersion", "subscriptionVersion", "subscriptionGroupVersion", "inAppPurchaseVersion",
    "appCustomProductPageVersion", "appEvent", "appStoreVersionExperiment",
    "backgroundAssetVersion",
]
ITEM_INCLUDE = ",".join(ITEM_INCLUDES)
# Apple rejects including both experiment v1 and v2.
ITEM_INCLUDE_V2 = ",".join(["appStoreVersionExperimentV2" if x == "appStoreVersionExperiment" else x for x in ITEM_INCLUDES])

def get_items():
    r = call("GET", f"/v1/reviewSubmissions/{RSID}/items?include={ITEM_INCLUDE}&limit=50", soft=True)
    if "_error" in r:
        print("GET items with include failed, retry without include", r.get("_error"), str(r.get("_msg"))[:500], flush=True)
        r = call("GET", f"/v1/reviewSubmissions/{RSID}/items?limit=50", soft=True)
    if "_error" in r:
        die(f"GET items failed: {r.get('_error')} {str(r.get('_msg'))[:2000]}")
    included = r.get("included") or []
    inc_map = {(x["type"], x["id"]): x for x in included}
    out = []
    url = (r.get("links") or {}).get("next")
    items = r.get("data") or []
    while True:
        out += items
        if not url:
            break
        more = call("GET", url)
        if "_error" in more:
            die(f"GET items next failed: {more}")
        items = more.get("data") or []
        for x in more.get("included") or []:
            inc_map[(x["type"], x["id"])] = x
        url = (more.get("links") or {}).get("next")
    return out, inc_map

def item_brief(i, inc_map=None):
    rels = {}
    for k, v in (i.get("relationships") or {}).items():
        data = (v or {}).get("data")
        if data:
            extra = {}
            if inc_map and (data.get("type"), data.get("id")) in inc_map:
                a = inc_map[(data["type"], data["id"])].get("attributes") or {}
                extra = {kk: a.get(kk) for kk in ("versionString", "productId", "name", "state", "platform", "storeState") if kk in a or True}
                extra = {kk: vv for kk, vv in extra.items() if vv is not None}
            rels[k] = {"type": data.get("type"), "id": data.get("id"), **extra}
    decoded = None
    try:
        import base64
        pad = i["id"] + "=" * ((-len(i["id"])) % 4)
        decoded = base64.b64decode(pad).decode("utf-8", "replace")
    except Exception:
        pass
    return {
        "id": i["id"],
        "decoded_id": decoded,
        "state": (i.get("attributes") or {}).get("state"),
        "resolved": (i.get("attributes") or {}).get("resolved"),
        "rels": rels,
        "raw_rel_keys": sorted((i.get("relationships") or {}).keys()),
    }

def related_id(i, name):
    data = (((i.get("relationships") or {}).get(name) or {}).get("data")) or {}
    return data.get("id")

def read_state():
    apps = [a for a in call("GET", f"/v1/apps?filter[bundleId]={BUNDLE_ID}")["data"] if a["attributes"]["bundleId"] == BUNDLE_ID]
    if len(apps) != 1:
        die(f"expected exactly one app, got {[a['id'] for a in apps]}")
    app = apps[0]
    if app["id"] != APP_ID:
        die(f"app id is {app['id']}, expected {APP_ID}")
    va = call("GET", f"/v1/appStoreVersions/{VERSION_ID}")["data"]["attributes"]
    build = call("GET", f"/v1/appStoreVersions/{VERSION_ID}/build", soft=True).get("data")
    locs = get_all(f"/v1/appStoreVersions/{VERSION_ID}/appStoreVersionLocalizations")
    ja, zh = loc_snapshot(JA_LOC_ID), loc_snapshot(ZH_LOC_ID)
    rss = get_all(f"/v1/reviewSubmissions?filter[app]={APP_ID}&limit=50")
    items, inc_map = get_items()
    if any(not item_brief(i, inc_map)["rels"] for i in items):
        print("list items omitted relationships; GET each item with include, then related endpoints", flush=True)
        filled = []
        for i in items:
            one = None
            for inc in (ITEM_INCLUDE, ITEM_INCLUDE_V2, None):
                q = f"?include={inc}" if inc else ""
                one = call("GET", f"/v1/reviewSubmissionItems/{i['id']}{q}", soft=True)
                if "_error" not in one:
                    break
                print("GET item failed", i["id"], inc, one.get("_error"), str(one.get("_msg"))[:300], flush=True)
            if not one or "_error" in one:
                filled.append(i)
                continue
            for x in one.get("included") or []:
                inc_map[(x["type"], x["id"])] = x
            d = one.get("data") or i
            if not item_brief(d, inc_map)["rels"]:
                rels = dict(d.get("relationships") or {})
                for name in ITEM_INCLUDES + ["appStoreVersionExperimentV2", "subscription"]:
                    rr = call("GET", f"/v1/reviewSubmissionItems/{i['id']}/{name}", soft=True)
                    if "_error" in rr:
                        continue
                    data = rr.get("data")
                    if data:
                        rels[name] = {"data": {"type": data["type"], "id": data["id"]} if isinstance(data, dict) else data}
                        inc_map[(data["type"], data["id"])] = data
                        print("related", i["id"], name, data.get("type"), data.get("id"), flush=True)
                d = dict(d)
                d["relationships"] = rels
            filled.append(d)
        items = filled
    # Collection endpoints 404'd. Verify each related id belongs to Premium Monthly / group Premium.
    sub_ver_ids, grp_ver_ids = [], []
    seen = set()
    for i in items:
        b = item_brief(i, inc_map)
        for name, rel in b["rels"].items():
            rid, rtype = rel.get("id"), rel.get("type")
            if not rid or (name, rid) in seen:
                continue
            seen.add((name, rid))
            if name == "subscriptionVersion":
                for q in (
                    f"/v1/subscriptionVersions/{rid}?include=subscription",
                    f"/v1/subscriptionVersions/{rid}",
                    f"/v1/subscriptions/{SUB_ID}/relationships/subscriptionVersions",
                ):
                    r = call("GET", q, soft=True)
                    print("verify", q, r.get("_error") or {
                        "id": (r.get("data") or {}).get("id") if isinstance(r.get("data"), dict) else r.get("data"),
                        "type": (r.get("data") or {}).get("type") if isinstance(r.get("data"), dict) else None,
                        "attrs": (r.get("data") or {}).get("attributes") if isinstance(r.get("data"), dict) else None,
                        "rels": {k: (v or {}).get("data") for k, v in (((r.get("data") or {}).get("relationships") or {}).items())} if isinstance(r.get("data"), dict) else None,
                        "included": [{"type": x["type"], "id": x["id"], "attrs": x.get("attributes")} for x in r.get("included") or []],
                    }, flush=True)
                    if "_error" in r:
                        continue
                    d = r.get("data")
                    if isinstance(d, dict) and d.get("id") == rid:
                        inc_map[(d["type"], d["id"])] = d
                        sid = (((d.get("relationships") or {}).get("subscription") or {}).get("data") or {}).get("id")
                        inc_ids = [x["id"] for x in r.get("included") or [] if x.get("type") == "subscriptions"]
                        product_ok = any((x.get("attributes") or {}).get("productId") == "com.fhao.voiceledger.premium.monthly" for x in r.get("included") or [])
                        if sid == SUB_ID or SUB_ID in inc_ids or product_ok:
                            sub_ver_ids.append(rid)
                            print("VERIFIED subscriptionVersion", rid, "belongs to", SUB_ID, flush=True)
                    elif isinstance(d, list) and any(x.get("id") == rid for x in d if isinstance(x, dict)):
                        sub_ver_ids.append(rid)
                        print("VERIFIED subscriptionVersion", rid, "listed under subscription", SUB_ID, flush=True)
            if name == "subscriptionGroupVersion":
                for q in (
                    f"/v1/subscriptionGroupVersions/{rid}?include=subscriptionGroup",
                    f"/v1/subscriptionGroupVersions/{rid}",
                    f"/v1/subscriptionGroups/22656370/relationships/subscriptionGroupVersions",
                ):
                    r = call("GET", q, soft=True)
                    print("verify", q, r.get("_error") or {
                        "id": (r.get("data") or {}).get("id") if isinstance(r.get("data"), dict) else r.get("data"),
                        "type": (r.get("data") or {}).get("type") if isinstance(r.get("data"), dict) else None,
                        "attrs": (r.get("data") or {}).get("attributes") if isinstance(r.get("data"), dict) else None,
                        "rels": {k: (v or {}).get("data") for k, v in (((r.get("data") or {}).get("relationships") or {}).items())} if isinstance(r.get("data"), dict) else None,
                        "included": [{"type": x["type"], "id": x["id"], "attrs": x.get("attributes")} for x in r.get("included") or []],
                    }, flush=True)
                    if "_error" in r:
                        continue
                    d = r.get("data")
                    if isinstance(d, dict) and d.get("id") == rid:
                        inc_map[(d["type"], d["id"])] = d
                        gid = (((d.get("relationships") or {}).get("subscriptionGroup") or {}).get("data") or {}).get("id")
                        inc_g = [x["id"] for x in r.get("included") or [] if x.get("type") == "subscriptionGroups"]
                        if gid == "22656370" or "22656370" in inc_g:
                            grp_ver_ids.append(rid)
                            print("VERIFIED subscriptionGroupVersion", rid, "belongs to group 22656370", flush=True)
                    elif isinstance(d, list) and any(x.get("id") == rid for x in d if isinstance(x, dict)):
                        grp_ver_ids.append(rid)
                        print("VERIFIED subscriptionGroupVersion", rid, "listed under group 22656370", flush=True)
            if name == "subscription" and rid == SUB_ID:
                pass
    # Also try listing versions from the subscription resource relationships
    for q, bucket in (
        (f"/v1/subscriptions/{SUB_ID}/relationships/subscriptionVersions", "sv"),
        (f"/v1/subscriptionGroups/22656370/relationships/subscriptionGroupVersions", "gv"),
    ):
        r = call("GET", q, soft=True)
        print("rel-list", q, r.get("_error") or r.get("data"), flush=True)
        if "_error" not in r:
            ids = [x["id"] for x in (r.get("data") or []) if isinstance(x, dict)]
            if bucket == "sv":
                sub_ver_ids += ids
            else:
                grp_ver_ids += ids
    sub_ver_ids = sorted(set(sub_ver_ids))
    grp_ver_ids = sorted(set(grp_ver_ids))
    print("verified_sub_ver_ids", sub_ver_ids, "verified_grp_ver_ids", grp_ver_ids, flush=True)
    inc_map[("_meta", "sub_ver_ids")] = {"ids": sub_ver_ids}
    inc_map[("_meta", "grp_ver_ids")] = {"ids": grp_ver_ids}
    sub = call("GET", f"/v1/subscriptions/{SUB_ID}")["data"]
    sa = sub["attributes"]
    prices = get_all(f"/v1/subscriptions/{SUB_ID}/prices?include=subscriptionPricePoint&limit=200")
    # JPN customer price via included is easier from price points territory filter
    intro = get_all(f"/v1/subscriptions/{SUB_ID}/introductoryOffers?limit=200")
    intro_brief = []
    for x in intro:
        a = x["attributes"]
        terr = ((x.get("relationships") or {}).get("territory") or {}).get("data") or {}
        if terr.get("id") == "JPN" or a.get("duration"):
            intro_brief.append({"id": x["id"], "types": a.get("offerMode") or a.get("type"), "duration": a.get("duration"), "numberOfPeriods": a.get("numberOfPeriods"), "startDate": a.get("startDate"), "endDate": a.get("endDate"), "territory": terr.get("id")})
    return {
        "app": {"id": app["id"], "bundle": app["attributes"]["bundleId"], "name": app["attributes"].get("name"), "primaryLocale": app["attributes"].get("primaryLocale")},
        "version": {"id": VERSION_ID, **{k: va.get(k) for k in ("versionString", "appStoreState", "appVersionState", "releaseType", "platform")}},
        "build": ({"id": build["id"], "version": build["attributes"].get("version"), "processingState": build["attributes"].get("processingState")} if build else None),
        "loc_ids": [(x["id"], x["attributes"].get("locale")) for x in locs],
        "ja": ja,
        "zh": zh,
        "reviewSubmissions": [{"id": x["id"], "state": x["attributes"].get("state"), "submittedDate": x["attributes"].get("submittedDate"), "platform": x["attributes"].get("platform")} for x in rss],
        "items": [item_brief(i, inc_map) for i in items],
        "subscription": {"id": sub["id"], "productId": sa.get("productId"), "name": sa.get("name"), "state": sa.get("state"), "period": sa.get("subscriptionPeriod"), "groupLevel": sa.get("groupLevel")},
        "intro_all_count": len(intro),
        "intro_sample": intro_brief[:8],
        "intro_distinct": sorted({(x["attributes"].get("offerMode"), x["attributes"].get("duration"), x["attributes"].get("numberOfPeriods")) for x in intro}),
    }, items, inc_map, intro, build, va, locs

def read_territories():
    # Same path as voiceledger/ci/asc_listing.py
    ta = get_all(f"/v2/appAvailabilities/{APP_ID}/territoryAvailabilities?limit=200&include=territory")
    m = {}
    for x in ta:
        t = ((x.get("relationships") or {}).get("territory") or {}).get("data") or {}
        m[t.get("id")] = x["attributes"].get("available")
    return m

def common_guards(st, build, va, locs):
    if va.get("versionString") != VERSION_STRING:
        die(f"versionString is {va.get('versionString')}")
    if va.get("releaseType") != "MANUAL":
        die(f"releaseType is {va.get('releaseType')}, refusing (must stay MANUAL)")
    if not build or build["id"] != BUILD_ID or build["attributes"].get("version") != BUILD_NUMBER or build["attributes"].get("processingState") != "VALID":
        die(f"attached build is not 14 VALID {BUILD_ID}: {st.get('build')}")
    got = sorted(x["attributes"].get("locale") for x in locs)
    if got != ["ja", "zh-Hans"]:
        die(f"version localizations are {got}, expected exactly ja + zh-Hans")
    loc_map = {x["attributes"].get("locale"): x["id"] for x in locs}
    if loc_map.get("ja") != JA_LOC_ID or loc_map.get("zh-Hans") != ZH_LOC_ID:
        die(f"localization ids changed: {loc_map}")
    tm = read_territories()
    on = sorted(k for k, v in tm.items() if v is True)
    off = sorted(k for k, v in tm.items() if v is False)
    if len(tm) != 175 or len(on) != 147 or off != sorted(EXCLUDE_28):
        die(f"territories not 147/28: total={len(tm)} on={len(on)} off={off}")
    if any(tm.get(k) is not True for k in KEEP):
        die("a keep territory is not available")
    if st["subscription"]["productId"] != PRODUCT_ID or st["subscription"]["id"] != SUB_ID:
        die(f"subscription mismatch {st['subscription']}")
    if st["intro_distinct"] != [("FREE_TRIAL", "THREE_DAYS", 1)]:
        die(f"intro offer changed: {st['intro_distinct']}")
    return tm

def dump(st, tm=None):
    show("app/version/build", {k: st[k] for k in ("app", "version", "build")})
    show("loc ids", st["loc_ids"])
    for key in ("ja", "zh"):
        loc = dict(st[key])
        loc["description"] = st[key]["description"]
        show(f"{key} localization", {
            "id": loc["id"], "locale": loc["locale"],
            "keywords": loc["keywords"], "promotionalText": loc["promotionalText"],
            "whatsNew": loc["whatsNew"], "supportUrl": loc["supportUrl"], "marketingUrl": loc["marketingUrl"],
            "description_len": len(loc["description"] or ""),
            "description_equals_OLD": loc["description"] == (JA_OLD if key == "ja" else ZH_OLD),
            "description_equals_NEW": loc["description"] == (JA_NEW if key == "ja" else ZH_NEW),
            "has_eula_url": EULA in (loc["description"] or ""),
            "description": loc["description"],
        })
    show("reviewSubmissions", st["reviewSubmissions"])
    show("items of e378106b", st["items"])
    show("subscription", st["subscription"])
    show("intro_distinct", st["intro_distinct"])
    if tm is not None:
        on = sorted(k for k, v in tm.items() if v is True)
        off = sorted(k for k, v in tm.items() if v is False)
        show("territories", {"total": len(tm), "available_true": len(on), "available_false_ids": off})

def assert_other_fields_unchanged(before, after):
    skip = {"description"}
    b = {k: v for k, v in before["all_attributes"].items() if k not in skip}
    a = {k: v for k, v in after["all_attributes"].items() if k not in skip}
    if b != a:
        die(f"non-description attributes changed for {before['locale']}: before={b} after={a}")

def do_eula(st, build, va, locs):
    if CONFIRM != "EULA":
        die("MODE=eula requires CONFIRM=EULA")
    if va.get("appStoreState") not in ("REJECTED", "PREPARE_FOR_SUBMISSION", "READY_FOR_REVIEW", "DEVELOPER_REJECTED"):
        die(f"version state is {va.get('appStoreState')}, not editable for this fix")
    common_guards(st, build, va, locs)
    for key, loc_id, old, new in (
        ("ja", JA_LOC_ID, JA_OLD, JA_NEW),
        ("zh-Hans", ZH_LOC_ID, ZH_OLD, ZH_NEW),
    ):
        snap = loc_snapshot(loc_id)
        if snap["description"] == new:
            print(f"{key} already has the exact new description; not patching", flush=True)
            continue
        if snap["description"] != old:
            die(f"{key} live description is neither the 22:14 text nor the intended new text. Not patching. live={snap['description']!r}")
        if EULA in snap["description"]:
            die(f"{key} already contains the EULA URL in a different form. Not patching.")
        before = snap
        r = call("PATCH", f"/v1/appStoreVersionLocalizations/{loc_id}", {
            "data": {"type": "appStoreVersionLocalizations", "id": loc_id, "attributes": {"description": new}}
        }, soft=True)
        if "_error" in r:
            die(f"PATCH description {key} failed: {r['_error']} {r['_msg'][:2000]}")
        after = loc_snapshot(loc_id)
        if after["description"] != new:
            die(f"{key} description after PATCH is not the intended text")
        assert_other_fields_unchanged(before, after)
        print(f"PATCHED {key} description only. len {len(old)} -> {len(after['description'])}. EULA line present.", flush=True)
    st2, _, _, _, build2, va2, locs2 = read_state()
    dump(st2, read_territories())
    for key, new in (("ja", JA_NEW), ("zh", ZH_NEW)):
        if st2[key]["description"] != new:
            die(f"reread {key} description is not the intended new text")
        if st2[key]["keywords"] != st[key]["keywords"] or st2[key]["promotionalText"] != st[key]["promotionalText"]:
            die(f"{key} keywords/promo changed")
    if va2.get("releaseType") != "MANUAL":
        die("releaseType is no longer MANUAL")
    print("\nEULA_OK both descriptions now end with the standard EULA line. Other listing fields unchanged. Still MANUAL. NOT submitted.", flush=True)

def do_resubmit(st, items, inc_map, build, va, locs):
    if CONFIRM != "RESUBMIT":
        die("MODE=resubmit requires CONFIRM=RESUBMIT")
    if va.get("releaseType") != "MANUAL":
        die("releaseType is not MANUAL")
    common_guards(st, build, va, locs)
    if st["ja"]["description"] != JA_NEW or st["zh"]["description"] != ZH_NEW:
        die("descriptions are not the exact text with EULA lines. Run MODE=eula first. Not submitting.")
    rss = st["reviewSubmissions"]
    this = [x for x in rss if x["id"] == RSID]
    if len(this) != 1 or this[0]["state"] != "UNRESOLVED_ISSUES":
        die(f"review submission {RSID} is not UNRESOLVED_ISSUES: {this}")
    open_other = [x for x in rss if x["id"] != RSID and x["state"] in ("WAITING_FOR_REVIEW", "IN_REVIEW", "UNRESOLVED_ISSUES", "COMPLETING", "READY_FOR_REVIEW")]
    if open_other:
        die(f"other open review submissions exist, not touching: {open_other}")
    if st["subscription"]["state"] not in ("READY_TO_SUBMIT", "WAITING_FOR_REVIEW", "IN_REVIEW"):
        die(f"subscription state is {st['subscription']['state']}, not submitting")
    prs = get_all(f"/v1/subscriptions/{SUB_ID}/prices?include=subscriptionPricePoint,territory&limit=200")
    jp = []
    for p_ in prs:
        t = (p_.get("relationships", {}).get("territory", {}).get("data") or {}).get("id")
        if t == "JPN":
            ppid = (p_["relationships"]["subscriptionPricePoint"]["data"] or {}).get("id")
            rpp = call("GET", f"/v1/subscriptionPricePoints/{ppid}", soft=True)
            jp.append({"startDate": p_["attributes"].get("startDate"), "customerPrice": (rpp.get("data") or {}).get("attributes", {}).get("customerPrice")})
    jpn_prices = [x["customerPrice"] for x in jp]
    print("price_JPN", jp, "jpn_prices", jpn_prices, flush=True)
    if jpn_prices != ["200"]:
        die(f"JPY price is {jpn_prices}, expected ['200']. Not submitting.")
    shot = call("GET", f"/v1/subscriptions/{SUB_ID}/appStoreReviewScreenshot", soft=True).get("data")
    if not shot:
        die("subscription review screenshot missing. Not submitting.")

    show("items before resolve", [item_brief(i, inc_map) for i in items])
    sub_ver_ids = (inc_map.get(("_meta", "sub_ver_ids")) or {}).get("ids") or []
    grp_ver_ids = (inc_map.get(("_meta", "grp_ver_ids")) or {}).get("ids") or []

    def classify(i):
        rels = item_brief(i, inc_map)["rels"]
        if "appStoreVersion" in rels and rels["appStoreVersion"]["id"] == VERSION_ID:
            return "version"
        if "subscription" in rels and rels["subscription"]["id"] == SUB_ID:
            return "subscription"
        if "subscriptionVersion" in rels:
            if sub_ver_ids and rels["subscriptionVersion"]["id"] in sub_ver_ids:
                return "subscriptionVersion"
            if not sub_ver_ids:
                return "subscriptionVersion_unverified"
        if "subscriptionGroupVersion" in rels:
            if grp_ver_ids and rels["subscriptionGroupVersion"]["id"] in grp_ver_ids:
                return "subscriptionGroupVersion"
            if not grp_ver_ids:
                return "subscriptionGroupVersion_unverified"
        return "other"

    classes = {i["id"]: classify(i) for i in items}
    show("item classification", {i["id"]: {"class": classes[i["id"]], **item_brief(i, inc_map)} for i in items})
    v_items = [i for i in items if classes[i["id"]] == "version"]
    unverified = [item_brief(i, inc_map) for i in items if classes[i["id"]].endswith("_unverified")]
    if unverified:
        die(f"subscription/group version items present but could not match them to Premium Monthly / group Premium. Not resolving, not submitting: {unverified}")
    s_items = [i for i in items if classes[i["id"]] in ("subscription", "subscriptionVersion", "subscriptionGroupVersion")]
    if not s_items:
        die("subscription is not on the existing submission. Not adding it, not creating a new submission, NOT submitting.")
    unexpected = [item_brief(i, inc_map) for i in items if classes[i["id"]] == "other"]
    if not v_items:
        die("could not identify the version 1.0 item on the existing submission. Not creating a new submission. Not resolving blindly.")
    if len(v_items) != 1:
        die(f"expected exactly one version item, got {len(v_items)}")
    if unexpected:
        show("unexpected items", unexpected)
        for u in unexpected:
            if u["state"] == "REJECTED":
                die(f"an item other than the version/subscription is REJECTED. Stopping so we do not blindly resolve it: {u}")
    if v_items[0]["attributes"].get("state") != "REJECTED":
        die(f"version item is not REJECTED (state={v_items[0]['attributes'].get('state')}). Not resolving other items. Not submitting.")

    def resolve(item):
        if item["attributes"].get("state") != "REJECTED":
            print(f"item {item['id']} state {item['attributes'].get('state')}, not resolving", flush=True)
            return
        r = call("PATCH", f"/v1/reviewSubmissionItems/{item['id']}", {
            "data": {"type": "reviewSubmissionItems", "id": item["id"], "attributes": {"resolved": True}}
        }, soft=True)
        if "_error" in r:
            die(f"PATCH resolved failed for {item['id']}: {r['_error']} {r['_msg'][:2000]}")
        print(f"PATCH resolved=true item {item['id']} -> state now {r['data']['attributes'].get('state')}", flush=True)

    for i in v_items:
        resolve(i)
    for i in s_items:
        resolve(i)

    items2, inc2 = get_items()
    if any(not item_brief(i, inc2)["rels"] for i in items2):
        filled = []
        for i in items2:
            one = call("GET", f"/v1/reviewSubmissionItems/{i['id']}?include={ITEM_INCLUDE}", soft=True)
            if "_error" not in one:
                for x in one.get("included") or []:
                    inc2[(x["type"], x["id"])] = x
                filled.append(one.get("data") or i)
            else:
                filled.append(i)
        items2 = filled
    def on_sub(i):
        rels = item_brief(i, inc2)["rels"]
        if "subscription" in rels and rels["subscription"]["id"] == SUB_ID:
            return True
        if "subscriptionVersion" in rels:
            return True
        if "subscriptionGroupVersion" in rels:
            return True
        return False
    s_items2 = [i for i in items2 if on_sub(i)]
    v_items2 = [i for i in items2 if related_id(i, "appStoreVersion") == VERSION_ID]
    sub_state = call("GET", f"/v1/subscriptions/{SUB_ID}")["data"]["attributes"].get("state")
    if not s_items2:
        die(f"subscription/group is not on the existing submission (sub state {sub_state}). Not adding, not creating a new submission, NOT submitting. Re-inspect first.")
    if not v_items2:
        die("version 1.0 is no longer on the existing submission. NOT submitting.")

    show("items before submit", [item_brief(i, inc2) for i in items2])
    still_rej = [item_brief(i, inc2) for i in items2 if i["attributes"].get("state") == "REJECTED"]
    if still_rej:
        die(f"items still REJECTED, not submitting: {still_rej}")

    va3 = call("GET", f"/v1/appStoreVersions/{VERSION_ID}")["data"]["attributes"]
    if va3.get("releaseType") != "MANUAL":
        die("releaseType is no longer MANUAL, not submitting")
    build3 = call("GET", f"/v1/appStoreVersions/{VERSION_ID}/build")["data"]
    if build3["id"] != BUILD_ID or build3["attributes"].get("version") != BUILD_NUMBER:
        die("build changed, not submitting")
    ja3, zh3 = loc_snapshot(JA_LOC_ID), loc_snapshot(ZH_LOC_ID)
    if ja3["description"] != JA_NEW or zh3["description"] != ZH_NEW:
        die("descriptions changed before submit")

    print("\nWILL RESUBMIT existing submission", RSID, "version 1.0 build 14 MANUAL + Premium Monthly. Not creating a new submission. Not canceling. Not releasing.", flush=True)
    r = call("PATCH", f"/v1/reviewSubmissions/{RSID}", {
        "data": {"type": "reviewSubmissions", "id": RSID, "attributes": {"submitted": True}}
    }, soft=True)
    if "_error" in r:
        die(f"submit PATCH failed. Submission left as-is (not canceled). {r['_error']} {r['_msg'][:2000]}")
    a = r["data"]["attributes"]
    print("SUBMITTED", RSID, "state", a.get("state"), "submittedDate", a.get("submittedDate"), flush=True)
    time.sleep(5)
    st4, items4, inc4, _, build4, va4, _ = read_state()
    dump(st4, read_territories())
    if va4.get("releaseType") != "MANUAL":
        die("releaseType is no longer MANUAL after submit — investigate, do not change it here")
    print("\nRESUBMIT_DONE", "version", va4.get("appStoreState"), "submission", [x for x in st4["reviewSubmissions"] if x["id"]==RSID], "sub", st4["subscription"]["state"], "still MANUAL", va4.get("releaseType"), flush=True)

def main():
    print("MODE", MODE, "CONFIRM", repr(CONFIRM), flush=True)
    if MODE not in ("inspect", "eula", "resubmit"):
        die(f"unknown MODE {MODE}")
    st, items, inc_map, intro, build, va, locs = read_state()
    tm = None
    try:
        tm = read_territories()
    except SystemExit:
        raise
    except Exception as e:
        print("territory read exception", e, flush=True)
    dump(st, tm)
    if MODE == "inspect":
        print("\ninspect only. No writes.", flush=True)
        return
    if MODE == "eula":
        do_eula(st, build, va, locs)
        return
    if MODE == "resubmit":
        do_resubmit(st, items, inc_map, build, va, locs)

if __name__ == "__main__":
    main()
