#!/usr/bin/env python3
"""Create / complete the auto-renewable subscription com.fhao.voiceledger.premium.monthly in App Store Connect.

  group 「Premium」 · 1 month · base price ¥200 JPY (lowest price point >= ¥200) with Apple-equalized prices in every territory
  · 3-day FREE TRIAL introductory offer for new subscribers · zh-Hans / ja / en-US localizations · availability · review screenshot

Idempotent (re-run safe). Runs in CI with the API key from GitHub secrets.
NEVER submits the subscription or the app for review: no subscriptionSubmissions / appStoreVersionSubmissions calls exist here.
"""
import hashlib, json, os, sys, time, urllib.request, urllib.error
import jwt  # PyJWT

KEY_ID = os.environ["ASC_KEY_ID"]; ISSUER = os.environ["ASC_ISSUER_ID"]
KEY = open(os.environ["ASC_KEY_PATH"]).read()
API = "https://api.appstoreconnect.apple.com"
BUNDLE_ID = "com.fhao.voiceledger"
PRODUCT_ID = "com.fhao.voiceledger.premium.monthly"
GROUP_REF = "Premium"
SUB_REF = "Premium Monthly"
MIN_PRICE_JPY = 200.0
BASE_TERRITORY = "JPN"
SCREENSHOT = os.environ.get("IAP_SCREENSHOT", "store/iap_review.png")
REVIEW_NOTE = ("Auto-renewable monthly subscription with a 3-day free trial for new subscribers. Without an active subscription (or trial), "
               "adding new entries (voice, typing, manual, receipt scan) is locked and a paywall is shown; viewing existing entries, statistics and "
               "budgets stays free. Tap the orange badge under the app title to open the paywall. 'Manage / cancel subscription' opens Apple's "
               "subscription management. 'Restore purchases' restores an existing subscription. No account or login is required.")
SUB_LOCS = {
    "zh-Hans": ("高级会员", "无限次记账，每月自动续订，随时可取消"),
    "ja": ("プレミアム", "記録し放題。毎月自動更新、いつでも解約OK"),
    "en-US": ("Premium", "Unlimited entries. Renews monthly, cancel any time"),
}
GROUP_LOCS = {"zh-Hans": "高级会员", "ja": "プレミアム", "en-US": "Premium"}
STATUS = []
RESULT = {}

def token():
    now = int(time.time())
    return jwt.encode({"iss": ISSUER, "iat": now, "exp": now + 900, "aud": "appstoreconnect-v1"},
                      KEY, algorithm="ES256", headers={"kid": KEY_ID, "typ": "JWT"})

class ApiError(Exception):
    def __init__(self, code, msg): super().__init__(f"HTTP {code}: {msg[:900]}"); self.code = code; self.msg = msg

def call(method, path, body=None):
    url = path if path.startswith("http") else API + path
    for attempt in range(4):
        req = urllib.request.Request(url, method=method, data=json.dumps(body).encode() if body is not None else None,
                                     headers={"Authorization": "Bearer " + token(), "Content-Type": "application/json"})
        try:
            with urllib.request.urlopen(req, timeout=120) as r:
                raw = r.read(); return json.loads(raw) if raw else {}
        except urllib.error.HTTPError as e:
            msg = e.read().decode(errors="replace")
            if e.code == 401:
                print("::error::401 = the API key is invalid: check ASC_KEY_ID / ASC_ISSUER_ID / ASC_KEY_P8 secrets."); sys.exit(1)
            if e.code in (429, 500, 502, 503) and attempt < 3: time.sleep(3 * (attempt + 1)); continue
            raise ApiError(e.code, msg)

def get_all(path):
    out, url = [], path
    while url:
        r = call("GET", url); out += r.get("data", []); url = (r.get("links") or {}).get("next")
    return out

def step(name, fn):
    try:
        r = fn(); STATUS.append((name, "OK", r or "")); print(f"[OK]   {name}: {r or ''}", flush=True); return r
    except ApiError as e:
        STATUS.append((name, "FAIL", str(e))); print(f"[FAIL] {name}: {e}", flush=True)
    except Exception as e:
        STATUS.append((name, "FAIL", repr(e))); print(f"[FAIL] {name}: {e!r}", flush=True)
    return None

def rel(t, i): return {"data": {"type": t, "id": i}}

def main():
    apps = call("GET", f"/v1/apps?filter[bundleId]={BUNDLE_ID}")["data"]
    if not apps: print("::error::app record not found"); sys.exit(1)
    app_id = apps[0]["id"]; print("app", app_id)

    # 1. subscription group
    groups = get_all(f"/v1/apps/{app_id}/subscriptionGroups?limit=50")
    grp = next((g["id"] for g in groups if g["attributes"].get("referenceName") == GROUP_REF), None)
    if grp: STATUS.append(("subscription group", "OK", f"exists {grp}"))
    else:
        grp = step("subscription group", lambda: call("POST", "/v1/subscriptionGroups", {"data": {"type": "subscriptionGroups", "attributes": {"referenceName": GROUP_REF},
                   "relationships": {"app": rel("apps", app_id)}}})["data"]["id"])
        if not grp: return finish()
    have = {l["attributes"]["locale"]: l["id"] for l in get_all(f"/v1/subscriptionGroups/{grp}/subscriptionGroupLocalizations?limit=50")}
    for loc, name in GROUP_LOCS.items():
        if loc in have: STATUS.append((f"group localization {loc}", "OK", "exists")); continue
        step(f"group localization {loc}", lambda l=loc, n=name: call("POST", "/v1/subscriptionGroupLocalizations", {"data": {"type": "subscriptionGroupLocalizations",
             "attributes": {"name": n, "locale": l}, "relationships": {"subscriptionGroup": rel("subscriptionGroups", grp)}}}) and "created")

    # 2. the subscription (1 month)
    subs = get_all(f"/v1/subscriptionGroups/{grp}/subscriptions?limit=50")
    sub = next((s["id"] for s in subs if s["attributes"].get("productId") == PRODUCT_ID), None)
    if sub: STATUS.append(("create subscription", "OK", f"exists {sub}"))
    else:
        sub = step("create subscription", lambda: call("POST", "/v1/subscriptions", {"data": {"type": "subscriptions", "attributes": {
            "name": SUB_REF, "productId": PRODUCT_ID, "subscriptionPeriod": "ONE_MONTH", "familySharable": False, "groupLevel": 1, "reviewNote": REVIEW_NOTE},
            "relationships": {"group": rel("subscriptionGroups", grp)}}})["data"]["id"])
        if not sub: return finish()
    RESULT["subscription_id"] = sub
    step("review note", lambda: call("PATCH", f"/v1/subscriptions/{sub}", {"data": {"type": "subscriptions", "id": sub, "attributes": {"reviewNote": REVIEW_NOTE}}}) and "set")

    # 3. localizations
    have = {l["attributes"]["locale"]: l["id"] for l in get_all(f"/v1/subscriptions/{sub}/subscriptionLocalizations?limit=50")}
    for loc, (name, desc) in SUB_LOCS.items():
        if loc in have:
            step(f"localization {loc}", lambda l=loc, n=name, d=desc: call("PATCH", f"/v1/subscriptionLocalizations/{have[l]}", {"data": {"type": "subscriptionLocalizations", "id": have[l], "attributes": {"name": n, "description": d}}}) and "updated")
        else:
            step(f"localization {loc}", lambda l=loc, n=name, d=desc: call("POST", "/v1/subscriptionLocalizations", {"data": {"type": "subscriptionLocalizations", "attributes": {"locale": l, "name": n, "description": d},
                 "relationships": {"subscription": rel("subscriptions", sub)}}}) and "created")

    # 4. price: lowest JPY price point >= ¥200, then Apple's equalized price in every other territory
    def price():
        existing = get_all(f"/v1/subscriptions/{sub}/prices?limit=200")
        if existing: return f"{len(existing)} prices already set"
        pts = get_all(f"/v1/subscriptions/{sub}/pricePoints?filter[territory]={BASE_TERRITORY}&limit=200")
        cand = sorted((float(p["attributes"]["customerPrice"]), p["id"]) for p in pts if float(p["attributes"]["customerPrice"]) >= MIN_PRICE_JPY - 0.001)
        if not cand: raise Exception(f"no JPY price point >= {MIN_PRICE_JPY} among {len(pts)}")
        jpy, pp = cand[0]; RESULT["price_jpy"] = jpy; RESULT["price_point"] = pp
        print(f"   price points near 200: {[c[0] for c in cand[:5]]}  → chosen ¥{jpy:.0f}")
        def post_price(point_id, terr):
            call("POST", "/v1/subscriptionPrices", {"data": {"type": "subscriptionPrices", "attributes": {"startDate": None, "preserveCurrentPrice": False},
                "relationships": {"subscription": rel("subscriptions", sub), "subscriptionPricePoint": rel("subscriptionPricePoints", point_id), "territory": rel("territories", terr)}}})
        post_price(pp, BASE_TERRITORY)
        eq = get_all(f"/v1/subscriptionPricePoints/{pp}/equalizations?include=territory&limit=200")
        done = fail = 0
        for e in eq:
            terr = (e.get("relationships", {}).get("territory", {}).get("data") or {}).get("id")
            if not terr or terr == BASE_TERRITORY: continue
            try: post_price(e["id"], terr); done += 1
            except ApiError as ex: fail += 1; print("   territory", terr, ex)
        return f"¥{jpy:.0f} JPN + {done} equalized territories ({fail} failed)"
    step("price (JPY base, equalized worldwide)", price)

    # 5. availability: all territories
    def avail():
        try:
            a = call("GET", f"/v1/subscriptions/{sub}/subscriptionAvailability")
            if a.get("data"): return "availability already set"
        except ApiError as e:
            if e.code != 404: raise
        terr = get_all("/v1/territories?limit=200")
        call("POST", "/v1/subscriptionAvailabilities", {"data": {"type": "subscriptionAvailabilities", "attributes": {"availableInNewTerritories": True},
            "relationships": {"subscription": rel("subscriptions", sub), "availableTerritories": {"data": [{"type": "territories", "id": t["id"]} for t in terr]}}}})
        return f"{len(terr)} territories"
    step("availability", avail)

    # 6. introductory offer: 3-day free trial for new subscribers
    def intro():
        cur = get_all(f"/v1/subscriptions/{sub}/introductoryOffers?limit=200")
        if cur: return f"{len(cur)} introductory offer(s) already exist"
        def body(terr=None):
            rels = {"subscription": rel("subscriptions", sub)}
            if terr: rels["territory"] = rel("territories", terr)
            return {"data": {"type": "subscriptionIntroductoryOffers", "attributes": {"duration": "THREE_DAYS", "offerMode": "FREE_TRIAL", "numberOfPeriods": 1, "startDate": None, "endDate": None}, "relationships": rels}}
        try:
            call("POST", "/v1/subscriptionIntroductoryOffers", body()); return "3-day FREE_TRIAL created for all territories"
        except ApiError as e:
            print("   all-territory offer refused, going per territory:", str(e)[:200])
        terr = get_all("/v1/subscriptionPrices?filter[subscription]=" + sub + "&include=territory&limit=200") if False else get_all(f"/v1/subscriptions/{sub}/prices?include=territory&limit=200")
        ids = sorted({(p.get("relationships", {}).get("territory", {}).get("data") or {}).get("id") for p in terr} - {None})
        ok = bad = 0
        for t in ids:
            try: call("POST", "/v1/subscriptionIntroductoryOffers", body(t)); ok += 1
            except ApiError as ex: bad += 1; print("   territory", t, str(ex)[:160])
        if not ok: raise Exception("no introductory offer could be created")
        return f"3-day FREE_TRIAL created in {ok} territories ({bad} failed)"
    step("intro offer: 3-day free trial", intro)

    # 7. review screenshot (needed before review; WE DO NOT SUBMIT)
    def shot():
        try:
            cur = call("GET", f"/v1/subscriptions/{sub}/appStoreReviewScreenshot")
            if cur.get("data"): return "review screenshot already present"
        except ApiError as e:
            if e.code != 404: raise
        data = open(SCREENSHOT, "rb").read()
        r = call("POST", "/v1/subscriptionAppStoreReviewScreenshots", {"data": {"type": "subscriptionAppStoreReviewScreenshots",
            "attributes": {"fileName": os.path.basename(SCREENSHOT), "fileSize": len(data)}, "relationships": {"subscription": rel("subscriptions", sub)}}})["data"]
        for op in r["attributes"]["uploadOperations"]:
            chunk = data[op["offset"]: op["offset"] + op["length"]]
            urllib.request.urlopen(urllib.request.Request(op["url"], method=op["method"], data=chunk, headers={h["name"]: h["value"] for h in op["requestHeaders"]}), timeout=120).read()
        call("PATCH", f"/v1/subscriptionAppStoreReviewScreenshots/{r['id']}", {"data": {"type": "subscriptionAppStoreReviewScreenshots", "id": r["id"],
            "attributes": {"uploaded": True, "sourceFileChecksum": hashlib.md5(data).hexdigest()}}})
        return "uploaded " + os.path.basename(SCREENSHOT)
    step("review screenshot", shot)
    finish(sub)

def finish(sub=None):
    state = "?"; price_line = ""
    if sub:
        try: state = call("GET", f"/v1/subscriptions/{sub}")["data"]["attributes"].get("state")
        except Exception as e: state = f"(read failed: {e})"
        try:
            prs = get_all(f"/v1/subscriptions/{sub}/prices?include=subscriptionPricePoint&limit=200")
            jp = [p for p in prs if (p.get("relationships", {}).get("territory", {}).get("data") or {}).get("id") == BASE_TERRITORY]
            price_line = f"JPN price entries: {len(jp)}; total price entries: {len(prs)}"
        except Exception as e: price_line = f"(price read failed: {e})"
    lines = ["## Subscription " + PRODUCT_ID, f"**ASC state: `{state}`** (never submitted for review by this script)",
             f"base price: ¥{RESULT.get('price_jpy', '?')} JPN · {price_line}", "", "| step | result | detail |", "|---|---|---|"]
    lines += [f"| {n} | {s} | {str(d)[:300].replace('|', '/')} |" for n, s, d in STATUS]
    print("\n".join(lines))
    p = os.environ.get("GITHUB_STEP_SUMMARY")
    if p: open(p, "a").write("\n".join(lines) + "\n")
    if any(s == "FAIL" for _, s, _ in STATUS): sys.exit(2)

if __name__ == "__main__":
    main()
