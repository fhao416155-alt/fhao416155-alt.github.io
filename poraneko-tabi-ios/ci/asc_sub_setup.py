#!/usr/bin/env python3
"""Create / complete the auto-renewable subscription com.fhao.poranekotabi.premium.monthly (ぽらねこ旅) in App Store Connect,
mirroring 喵喵爱记账 com.fhao.voiceledger.premium.monthly (read first, printed for comparison).

group 「Premium」 · 1 month · base price ¥200 JPY with Apple-equalized prices · 3-day FREE TRIAL introductory offer
· zh-Hans / ja / en-US localizations · availability copied from 喵喵爱记账.

Idempotent (re-run safe). NEVER submits the subscription or the app for review: no submission endpoints are called.
Never prints key material.
"""
import json, os, sys, time, urllib.request, urllib.error
import jwt

KEY_ID = os.environ["ASC_KEY_ID"]; ISSUER = os.environ["ASC_ISSUER_ID"]
KEY = open(os.environ["ASC_KEY_PATH"]).read()
API = "https://api.appstoreconnect.apple.com"
VL_APP = "6841965047"; VL_PRODUCT = "com.fhao.voiceledger.premium.monthly"
APP_ID = "6849354128"; BUNDLE_ID = "com.fhao.poranekotabi"
PRODUCT_ID = "com.fhao.poranekotabi.premium.monthly"
GROUP_REF = "Premium"
SUB_REF = "Poraneko Monthly"
BASE_TERRITORY = "JPN"; TARGET_JPY = 200.0
REVIEW_NOTE = ("Auto-renewable monthly subscription with a 3-day free trial for new subscribers. Without an active subscription (or trial), "
               "adding new photos, journal entries, tickets and wish-list items is locked and a paywall is shown; viewing saved content stays free. "
               "Open the bell (notifications / settings) and tap the subscription section to open the paywall. 'Manage / cancel subscription' opens Apple's "
               "subscription management. 'Restore purchases' restores an existing subscription. No account or login is required.")
SUB_LOCS = {
    "zh-Hans": ("高级会员", "继续拍照、写手帐、贴车票。每月自动续订，随时可取消"),
    "ja": ("プレミアム", "写真・手帖・きっぷを追加し続けられます。毎月自動更新、いつでも解約OK"),
    "en-US": ("Premium", "Keep adding photos, journal entries and tickets. Renews monthly, cancel any time"),
}
GROUP_LOCS = {"zh-Hans": "高级会员", "ja": "プレミアム", "en-US": "Premium"}
STATUS = []

def token():
    now = int(time.time())
    return jwt.encode({"iss": ISSUER, "iat": now, "exp": now + 900, "aud": "appstoreconnect-v1"},
                      KEY, algorithm="ES256", headers={"kid": KEY_ID, "typ": "JWT"})

class ApiError(Exception):
    def __init__(self, code, msg): super().__init__(f"HTTP {code}: {msg[:1200]}"); self.code = code; self.msg = msg

def call(method, path, body=None):
    assert "submission" not in path.lower(), "submission endpoints are forbidden"
    url = path if path.startswith("http") else API + path
    for attempt in range(5):
        req = urllib.request.Request(url, method=method, data=json.dumps(body).encode() if body is not None else None,
                                     headers={"Authorization": "Bearer " + token(), "Content-Type": "application/json"})
        try:
            with urllib.request.urlopen(req, timeout=120) as r:
                raw = r.read(); return json.loads(raw) if raw else {}
        except urllib.error.HTTPError as e:
            msg = e.read().decode(errors="replace")
            if e.code == 401:
                print("::error::401 = the API key is invalid"); sys.exit(1)
            if e.code in (429, 500, 502, 503) and attempt < 4: time.sleep(3 * (attempt + 1)); continue
            raise ApiError(e.code, msg)
        except urllib.error.URLError:
            if attempt < 4: time.sleep(3 * (attempt + 1)); continue
            raise

def soft(method, path):
    try: return call(method, path)
    except ApiError as e: return {"_error": e.code, "_msg": e.msg[:400]}

def get_all(path, with_included=False):
    out, inc, url = [], [], path
    while url:
        r = call("GET", url); out += r.get("data", []) or []; inc += r.get("included", []) or []
        url = (r.get("links") or {}).get("next")
    return (out, inc) if with_included else out

def step(name, fn):
    try:
        r = fn(); STATUS.append((name, "OK", r or "")); print(f"[OK]   {name}: {r or ''}", flush=True); return r
    except ApiError as e:
        STATUS.append((name, "FAIL", str(e))); print(f"[FAIL] {name}: {e}", flush=True)
    except Exception as e:
        STATUS.append((name, "FAIL", repr(e))); print(f"[FAIL] {name}: {e!r}", flush=True)
    return None

def rel(t, i): return {"data": {"type": t, "id": i}}

def terr_of(p): return ((p.get("relationships") or {}).get("territory") or {}).get("data", {}) or {}

def describe(app_id, product_id, label):
    print(f"\n######## READ {label} app {app_id} ########", flush=True)
    a = soft("GET", f"/v1/apps/{app_id}")
    if "_error" not in a:
        at = a["data"]["attributes"]; print(f"app name={at.get('name')} bundleId={at.get('bundleId')}")
    info = {"groups": [], "sub": None}
    groups = get_all(f"/v1/apps/{app_id}/subscriptionGroups?limit=50")
    print(f"subscriptionGroups count={len(groups)}")
    for g in groups:
        gl = get_all(f"/v1/subscriptionGroups/{g['id']}/subscriptionGroupLocalizations?limit=50")
        print(f"  group id={g['id']} ref={g['attributes'].get('referenceName')!r} localizations=" +
              json.dumps([{k: l['attributes'].get(k) for k in ('locale', 'name', 'customAppName', 'state')} for l in gl], ensure_ascii=False))
        subs = get_all(f"/v1/subscriptionGroups/{g['id']}/subscriptions?limit=50")
        for s in subs:
            sa = s["attributes"]; sid = s["id"]
            print(f"    subscription id={sid} productId={sa.get('productId')} name={sa.get('name')!r} state={sa.get('state')} period={sa.get('subscriptionPeriod')} "
                  f"groupLevel={sa.get('groupLevel')} familySharable={sa.get('familySharable')} reviewNote={'yes' if sa.get('reviewNote') else 'no'}")
            locs = get_all(f"/v1/subscriptions/{sid}/subscriptionLocalizations?limit=50")
            print("      localizations=" + json.dumps([{"locale": l["attributes"].get("locale"), "name": l["attributes"].get("name"),
                  "description": l["attributes"].get("description"), "state": l["attributes"].get("state")} for l in locs], ensure_ascii=False))
            av = soft("GET", f"/v1/subscriptions/{sid}/subscriptionAvailability")
            terrs = []
            if "_error" in av or not av.get("data"):
                print(f"      availability: {json.dumps(av)[:300]}")
            else:
                terrs = sorted(t["id"] for t in get_all(f"/v1/subscriptionAvailabilities/{av['data']['id']}/availableTerritories?limit=200"))
                print(f"      availability availableInNewTerritories={av['data']['attributes'].get('availableInNewTerritories')} territories={len(terrs)} CHN={'CHN' in terrs} JPN={'JPN' in terrs}")
                print(f"      territory list={terrs}")
            prices, inc = get_all(f"/v1/subscriptions/{sid}/prices?include=subscriptionPricePoint,territory&limit=200", True)
            pts = {x["id"]: x["attributes"] for x in inc if x.get("type") == "subscriptionPricePoints"}
            rows = []
            for p in prices:
                t = terr_of(p).get("id")
                pp = (((p.get("relationships") or {}).get("subscriptionPricePoint") or {}).get("data") or {}).get("id")
                rows.append((t, pts.get(pp, {}).get("customerPrice"), p["attributes"].get("startDate"), p["attributes"].get("preserved")))
            jp = [r for r in rows if r[0] == "JPN"]
            print(f"      prices entries={len(prices)} territories={len({r[0] for r in rows})} JPN={jp}")
            print(f"      price sample={sorted(rows, key=lambda r: str(r[0]))[:8]}")
            offers = get_all(f"/v1/subscriptions/{sid}/introductoryOffers?include=territory&limit=200", True)[0]
            distinct = sorted({(o['attributes'].get('offerMode'), o['attributes'].get('duration'), o['attributes'].get('numberOfPeriods'),
                                o['attributes'].get('startDate'), o['attributes'].get('endDate')) for o in offers}, key=str)
            it = sorted({terr_of(o).get("id") for o in offers} - {None})
            print(f"      introductoryOffers count={len(offers)} territories={len(it)} distinct(mode,duration,periods,start,end)={distinct}")
            promos = get_all(f"/v1/subscriptions/{sid}/promotionalOffers?limit=50")
            print(f"      promotionalOffers count={len(promos)} " + json.dumps([{k: p['attributes'].get(k) for k in ('name', 'offerCode', 'offerMode', 'duration', 'numberOfPeriods')} for p in promos], ensure_ascii=False))
            shot = soft("GET", f"/v1/subscriptions/{sid}/appStoreReviewScreenshot")
            if "_error" in shot: print(f"      reviewScreenshot: HTTP {shot['_error']}")
            else:
                d = shot.get("data"); print(f"      reviewScreenshot: {'present state=' + str(((d.get('attributes') or {}).get('assetDeliveryState') or {}).get('state')) if d else 'none'}")
            if sa.get("productId") == product_id:
                info.update(sub=s, sid=sid, group=g, territories=terrs, avail_new=(av.get("data") or {}).get("attributes", {}).get("availableInNewTerritories"),
                            intro_territories=it, intro_distinct=distinct, promos=promos)
    return info

def main():
    vl = describe(VL_APP, VL_PRODUCT, "喵喵爱记账 (reference)")
    before = describe(APP_ID, PRODUCT_ID, "ぽらねこ旅 (before)")

    a = call("GET", f"/v1/apps/{APP_ID}")["data"]["attributes"]
    if a.get("bundleId") != BUNDLE_ID:
        print("::error::bundle mismatch", a.get("bundleId")); sys.exit(1)

    print("\n######## WRITE ぽらねこ旅 ########", flush=True)
    # 1. group
    groups = get_all(f"/v1/apps/{APP_ID}/subscriptionGroups?limit=50")
    grp = next((g["id"] for g in groups if g["attributes"].get("referenceName") == GROUP_REF), None) or (groups[0]["id"] if groups else None)
    if grp: STATUS.append(("subscription group", "OK", f"exists {grp}"))
    else:
        grp = step("subscription group", lambda: call("POST", "/v1/subscriptionGroups", {"data": {"type": "subscriptionGroups", "attributes": {"referenceName": GROUP_REF},
                   "relationships": {"app": rel("apps", APP_ID)}}})["data"]["id"])
        if not grp: return finish(None)
    print("group id", grp)
    have = {l["attributes"]["locale"] for l in get_all(f"/v1/subscriptionGroups/{grp}/subscriptionGroupLocalizations?limit=50")}
    for loc, name in GROUP_LOCS.items():
        if loc in have: STATUS.append((f"group localization {loc}", "OK", "exists")); continue
        step(f"group localization {loc}", lambda l=loc, n=name: call("POST", "/v1/subscriptionGroupLocalizations", {"data": {"type": "subscriptionGroupLocalizations",
             "attributes": {"name": n, "locale": l}, "relationships": {"subscriptionGroup": rel("subscriptionGroups", grp)}}}) and "created")

    # 2. subscription
    subs = get_all(f"/v1/subscriptionGroups/{grp}/subscriptions?limit=50")
    sub = next((s["id"] for s in subs if s["attributes"].get("productId") == PRODUCT_ID), None)
    if sub: STATUS.append(("create subscription", "OK", f"exists {sub}"))
    else:
        sub = step("create subscription", lambda: call("POST", "/v1/subscriptions", {"data": {"type": "subscriptions", "attributes": {
            "name": SUB_REF, "productId": PRODUCT_ID, "subscriptionPeriod": "ONE_MONTH", "familySharable": False, "groupLevel": 1, "reviewNote": REVIEW_NOTE},
            "relationships": {"group": rel("subscriptionGroups", grp)}}})["data"]["id"])
        if not sub: return finish(None)
    print("subscription id", sub)

    # 3. localizations
    have = {l["attributes"]["locale"]: l["id"] for l in get_all(f"/v1/subscriptions/{sub}/subscriptionLocalizations?limit=50")}
    for loc, (name, desc) in SUB_LOCS.items():
        if loc in have: STATUS.append((f"localization {loc}", "OK", "exists")); continue
        step(f"localization {loc}", lambda l=loc, n=name, d=desc: call("POST", "/v1/subscriptionLocalizations", {"data": {"type": "subscriptionLocalizations",
             "attributes": {"locale": l, "name": n, "description": d}, "relationships": {"subscription": rel("subscriptions", sub)}}}) and "created")

    # 4. availability: copy 喵喵爱记账 territories
    vl_terr = vl.get("territories") or []
    def avail():
        cur = soft("GET", f"/v1/subscriptions/{sub}/subscriptionAvailability")
        if "_error" not in cur and cur.get("data"): return "availability already set"
        if vl_terr:
            ids, newflag = vl_terr, bool(vl.get("avail_new"))
        else:
            ids, newflag = sorted(t["id"] for t in get_all("/v1/territories?limit=200")), True
        call("POST", "/v1/subscriptionAvailabilities", {"data": {"type": "subscriptionAvailabilities", "attributes": {"availableInNewTerritories": newflag},
            "relationships": {"subscription": rel("subscriptions", sub), "availableTerritories": {"data": [{"type": "territories", "id": t} for t in ids]}}}})
        return f"{len(ids)} territories (copied from voiceledger={bool(vl_terr)}), availableInNewTerritories={newflag}"
    step("availability", avail)

    # 5. price: JPY 200 base, Apple equalizations elsewhere
    def price():
        existing = get_all(f"/v1/subscriptions/{sub}/prices?limit=200")
        if existing: return f"{len(existing)} prices already set"
        pts = get_all(f"/v1/subscriptions/{sub}/pricePoints?filter[territory]={BASE_TERRITORY}&limit=200")
        exact = [p for p in pts if abs(float(p["attributes"]["customerPrice"]) - TARGET_JPY) < 0.001]
        if not exact:
            near = sorted(float(p["attributes"]["customerPrice"]) for p in pts if 150 <= float(p["attributes"]["customerPrice"]) <= 260)
            raise Exception(f"no exact ¥200 JPY price point among {len(pts)}; near={near}")
        pp = exact[0]["id"]
        def post_price(point_id, terr):
            call("POST", "/v1/subscriptionPrices", {"data": {"type": "subscriptionPrices", "attributes": {"startDate": None, "preserveCurrentPrice": False},
                "relationships": {"subscription": rel("subscriptions", sub), "subscriptionPricePoint": rel("subscriptionPricePoints", point_id), "territory": rel("territories", terr)}}})
        post_price(pp, BASE_TERRITORY)
        eq = get_all(f"/v1/subscriptionPricePoints/{pp}/equalizations?include=territory&limit=200")
        done, fail = 0, []
        for e in eq:
            terr = terr_of(e).get("id")
            if not terr or terr == BASE_TERRITORY: continue
            try: post_price(e["id"], terr); done += 1
            except ApiError as ex: fail.append((terr, str(ex)[:200]))
        for f in fail[:10]: print("   price fail", f)
        return f"¥200 JPN + {done} equalized territories ({len(fail)} failed)"
    step("price (JPY 200 base, equalized)", price)

    # 6. introductory offer: 3-day free trial
    def intro():
        cur = get_all(f"/v1/subscriptions/{sub}/introductoryOffers?limit=200")
        if cur: return f"{len(cur)} introductory offer(s) already exist"
        prices = get_all(f"/v1/subscriptions/{sub}/prices?include=territory&limit=200", True)[0]
        ids = sorted({terr_of(p).get("id") for p in prices} - {None})
        ok, bad = 0, []
        for t in ids:
            try:
                call("POST", "/v1/subscriptionIntroductoryOffers", {"data": {"type": "subscriptionIntroductoryOffers",
                     "attributes": {"duration": "THREE_DAYS", "offerMode": "FREE_TRIAL", "numberOfPeriods": 1, "startDate": None, "endDate": None},
                     "relationships": {"subscription": rel("subscriptions", sub), "territory": rel("territories", t)}}})
                ok += 1
            except ApiError as ex: bad.append((t, str(ex)[:200]))
        for b in bad[:10]: print("   intro fail", b)
        if not ok: raise Exception("no introductory offer could be created")
        return f"3-day FREE_TRIAL created in {ok} territories ({len(bad)} failed)"
    step("intro offer: 3-day free trial", intro)

    describe(APP_ID, PRODUCT_ID, "ぽらねこ旅 (after)")
    finish(sub)

def finish(sub):
    print("\n## SUMMARY (nothing submitted for review)")
    for n, s, d in STATUS: print(f"| {n} | {s} | {str(d)[:300]} |")
    if any(s == "FAIL" for _, s, _ in STATUS): sys.exit(2)

if __name__ == "__main__":
    main()
