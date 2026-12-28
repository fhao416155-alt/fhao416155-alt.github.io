#!/usr/bin/env python3
"""Create promotional offer invite_1m_free and upload review screenshot for
ぽらねこ旅 com.fhao.poranekotabi.premium.monthly (id 6852608002).
Idempotent. NEVER submits anything for review. Never prints secrets.
"""
import hashlib, json, os, sys, time, urllib.request, urllib.error
import jwt

KEY_ID = os.environ["ASC_KEY_ID"]; ISSUER = os.environ["ASC_ISSUER_ID"]
KEY = open(os.environ["ASC_KEY_PATH"]).read()
API = "https://api.appstoreconnect.apple.com"
VL_APP = "6841965047"; VL_PRODUCT = "com.fhao.voiceledger.premium.monthly"
APP_ID = "6849354128"; PRODUCT_ID = "com.fhao.poranekotabi.premium.monthly"
OFFER_CODE = "invite_1m_free"; OFFER_NAME = "Invite reward: 1 month free"
SCREENSHOT = "poraneko-tabi-ios/store/iap_review.png"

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
                print("::error::401 invalid API key"); sys.exit(1)
            if e.code in (429, 500, 502, 503) and attempt < 4:
                time.sleep(3 * (attempt + 1)); continue
            raise ApiError(e.code, msg)

def soft(method, path):
    try: return call(method, path)
    except ApiError as e: return {"_error": e.code, "_msg": e.msg[:600]}

def get_all(path):
    out, url = [], path
    while url:
        r = call("GET", url); out += r.get("data", []) or []
        url = (r.get("links") or {}).get("next")
    return out

def rel(t, i): return {"data": {"type": t, "id": i}}

def find_sub(app_id, product_id):
    for g in get_all(f"/v1/apps/{app_id}/subscriptionGroups?limit=50"):
        for s in get_all(f"/v1/subscriptionGroups/{g['id']}/subscriptions?limit=50"):
            if s["attributes"].get("productId") == product_id:
                return s
    return None

def inspect_sub(label, s):
    sid = s["id"]; sa = s["attributes"]
    print(f"\n=== {label}: sub id={sid} productId={sa.get('productId')} state={sa.get('state')} ===", flush=True)
    promos = get_all(f"/v1/subscriptions/{sid}/promotionalOffers?limit=50")
    print(f"promotionalOffers count={len(promos)}")
    for p in promos:
        pa = p["attributes"]
        pr = get_all(f"/v1/subscriptionPromotionalOffers/{p['id']}/prices?limit=200")
        print(f"  promo id={p['id']} offerCode={pa.get('offerCode')} name={pa.get('name')!r} mode={pa.get('offerMode')} duration={pa.get('duration')} periods={pa.get('numberOfPeriods')} prices_count={len(pr)}")
    shot = soft("GET", f"/v1/subscriptions/{sid}/appStoreReviewScreenshot")
    if "_error" in shot:
        print(f"reviewScreenshot: HTTP {shot['_error']}")
    elif not shot.get("data"):
        print("reviewScreenshot: none")
    else:
        a = shot["data"]["attributes"]
        print(f"reviewScreenshot: id={shot['data']['id']} file={a.get('fileName')} size={a.get('fileSize')} delivery={a.get('assetDeliveryState')}")
    return promos, shot

def main():
    # 0. Read reference voiceledger
    vl_sub = find_sub(VL_APP, VL_PRODUCT)
    if vl_sub:
        inspect_sub("喵喵爱记账 (reference)", vl_sub)

    # 1. Read poraneko before
    sub = find_sub(APP_ID, PRODUCT_ID)
    if not sub:
        print("::error::poraneko subscription not found"); sys.exit(1)
    sid = sub["id"]
    promos, shot = inspect_sub("ぽらねこ旅 (before)", sub)

    # 2. Create promotional offer invite_1m_free (idempotent)
    existing = [p for p in promos if p["attributes"].get("offerCode") == OFFER_CODE]
    if existing:
        print(f"[OK] promotional offer {OFFER_CODE} already exists: {existing[0]['id']}", flush=True)
    else:
        prices = get_all(f"/v1/subscriptions/{sid}/prices?include=territory&limit=200")
        ids = sorted({(((p.get("relationships") or {}).get("territory") or {}).get("data") or {}).get("id") for p in prices} - {None})
        print(f"Creating promotional offer {OFFER_CODE} across {len(ids)} priced territories...", flush=True)
        d = chr(36)
        refs = [{"type": "subscriptionPromotionalOfferPrices", "id": f"{d}{{p{i}}}"} for i in range(len(ids))]
        inc = [{"type": "subscriptionPromotionalOfferPrices", "id": f"{d}{{p{i}}}",
                "relationships": {"territory": rel("territories", t)}} for i, t in enumerate(ids)]
        body = {
            "data": {
                "type": "subscriptionPromotionalOffers",
                "attributes": {
                    "name": OFFER_NAME,
                    "offerCode": OFFER_CODE,
                    "duration": "ONE_MONTH",
                    "offerMode": "FREE_TRIAL",
                    "numberOfPeriods": 1,
                },
                "relationships": {
                    "subscription": rel("subscriptions", sid),
                    "prices": {"data": refs},
                },
            },
            "included": inc,
        }
        res = call("POST", "/v1/subscriptionPromotionalOffers", body)
        print(f"[OK] promotional offer {OFFER_CODE} created: id={res['data']['id']}", flush=True)

    # 3. Upload review screenshot (idempotent; replaces FAILED screenshot)
    need_shot = ("_error" in shot) or (not shot.get("data"))
    if not need_shot:
        st = ((shot["data"]["attributes"].get("assetDeliveryState") or {}).get("state") or "")
        if st == "FAILED":
            print(f"Deleting FAILED review screenshot id={shot['data']['id']}...", flush=True)
            call("DELETE", f"/v1/subscriptionAppStoreReviewScreenshots/{shot['data']['id']}")
            need_shot = True
        else:
            print(f"[OK] review screenshot already present: id={shot['data']['id']} state={st}", flush=True)
    if need_shot:
        data = open(SCREENSHOT, "rb").read()
        print(f"Uploading review screenshot {SCREENSHOT} ({len(data)} bytes)...", flush=True)
        r = call("POST", "/v1/subscriptionAppStoreReviewScreenshots", {
            "data": {
                "type": "subscriptionAppStoreReviewScreenshots",
                "attributes": {"fileName": os.path.basename(SCREENSHOT), "fileSize": len(data)},
                "relationships": {"subscription": rel("subscriptions", sid)},
            }
        })["data"]
        for op in r["attributes"]["uploadOperations"]:
            chunk = data[op["offset"]: op["offset"] + op["length"]]
            req = urllib.request.Request(op["url"], method=op["method"], data=chunk,
                                         headers={h["name"]: h["value"] for h in op["requestHeaders"]})
            with urllib.request.urlopen(req, timeout=120) as resp:
                resp.read()
        call("PATCH", f"/v1/subscriptionAppStoreReviewScreenshots/{r['id']}", {
            "data": {
                "type": "subscriptionAppStoreReviewScreenshots",
                "id": r["id"],
                "attributes": {"uploaded": True, "sourceFileChecksum": hashlib.md5(data).hexdigest()},
            }
        })
        print(f"[OK] review screenshot uploaded & committed: id={r['id']}", flush=True)

    # 4. Poll until Apple finishes processing screenshot & updates subscription state
    for i in range(18):
        time.sleep(5)
        cur_sub = call("GET", f"/v1/subscriptions/{sid}")["data"]
        st = cur_sub["attributes"].get("state")
        cur_shot = soft("GET", f"/v1/subscriptions/{sid}/appStoreReviewScreenshot")
        deliv = (((cur_shot.get("data") or {}).get("attributes") or {}).get("assetDeliveryState") or {}).get("state")
        print(f"  poll {i+1}: subscription.state={st} screenshot.delivery={deliv}", flush=True)
        if st == "READY_TO_SUBMIT" and deliv == "COMPLETE":
            break

    # 5. Final read-back verification
    final_sub = call("GET", f"/v1/subscriptions/{sid}")["data"]
    inspect_sub("ぽらねこ旅 (after)", final_sub)
    intros = get_all(f"/v1/subscriptions/{sid}/introductoryOffers?limit=200")
    prices = get_all(f"/v1/subscriptions/{sid}/prices?limit=200")
    print(f"Sanity: introductoryOffers={len(intros)} prices={len(prices)} (nothing submitted for review)")

if __name__ == "__main__":
    main()
