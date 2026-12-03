#!/usr/bin/env python3
"""Invite-reward promotional offer for com.fhao.voiceledger.premium.monthly: 1 month FREE for existing subscribers.
READS the subscription, intro offers, promo offers, offer codes, then creates ONE promotional offer (idempotent).
NEVER submits anything for review, never touches price or the 3-day introductory trial. No secrets printed."""
import json, os, sys, time, urllib.request, urllib.error
import jwt
KEY_ID = os.environ["ASC_KEY_ID"]; ISSUER = os.environ["ASC_ISSUER_ID"]; KEY = open(os.environ["ASC_KEY_PATH"]).read()
API = "https://api.appstoreconnect.apple.com"
BUNDLE_ID = "com.fhao.voiceledger"; PRODUCT_ID = "com.fhao.voiceledger.premium.monthly"
OFFER_CODE = "invite_1m_free"; OFFER_NAME = "Invite reward: 1 month free"

def token():
    n = int(time.time())
    return jwt.encode({"iss": ISSUER, "iat": n, "exp": n + 900, "aud": "appstoreconnect-v1"}, KEY, algorithm="ES256", headers={"kid": KEY_ID, "typ": "JWT"})
def call(method, path, body=None, soft=False):
    url = path if path.startswith("http") else API + path
    req = urllib.request.Request(url, method=method, data=json.dumps(body).encode() if body is not None else None,
                                 headers={"Authorization": "Bearer " + token(), "Content-Type": "application/json"})
    try:
        with urllib.request.urlopen(req, timeout=120) as r:
            raw = r.read(); return json.loads(raw) if raw else {}
    except urllib.error.HTTPError as e:
        msg = e.read().decode(errors="replace")
        if soft: return {"_error": e.code, "_msg": msg[:1500]}
        print(f"HTTP {e.code} {method} {path}: {msg[:1500]}"); sys.exit(1)
def show(title, obj): print(f"\n=== {title} ===\n" + json.dumps(obj, ensure_ascii=False, indent=1)[:6000], flush=True)
def rel(t, i): return {"data": {"type": t, "id": i}}

app = call("GET", f"/v1/apps?filter[bundleId]={BUNDLE_ID}")["data"][0]["id"]
grp = next(g["id"] for g in call("GET", f"/v1/apps/{app}/subscriptionGroups?limit=50")["data"] if g["attributes"]["referenceName"] == "Premium")
sub = next(s for s in call("GET", f"/v1/subscriptionGroups/{grp}/subscriptions?limit=50")["data"] if s["attributes"]["productId"] == PRODUCT_ID)
sid = sub["id"]
show("subscription (before)", sub["attributes"] | {"id": sid})
intro_before = call("GET", f"/v1/subscriptions/{sid}/introductoryOffers?limit=200")["data"]
show("introductory offers (before): count + sample", {"count": len(intro_before), "sample": [o["attributes"] for o in intro_before[:2]]})
prices_before = call("GET", f"/v1/subscriptions/{sid}/prices?limit=200")
promo = call("GET", f"/v1/subscriptions/{sid}/promotionalOffers?limit=200&include=territory,prices")
show("promotional offers (existing)", {"count": len(promo.get("data", [])), "data": [o["attributes"] | {"id": o["id"]} for o in promo.get("data", [])]})
codes = call("GET", f"/v1/subscriptions/{sid}/offerCodes?limit=200", soft=True)
show("offer codes (existing)", {"count": len(codes.get("data", [])), "err": codes.get("_error")})
avail = call("GET", f"/v1/subscriptions/{sid}/subscriptionAvailability?include=availableTerritories&limit=1", soft=True)
terr = call("GET", f"/v1/subscriptions/{sid}/prices?include=territory&limit=200")
ids = sorted({(p.get("relationships", {}).get("territory", {}).get("data") or {}).get("id") for p in terr["data"]} - {None})
print("priced territories:", len(ids), "JPN in list:", "JPN" in ids)

if os.environ.get("READ_ONLY") == "1": sys.exit(0)

existing = [o for o in promo.get("data", []) if o["attributes"].get("offerCode") == OFFER_CODE]
have_t = {(o.get("relationships", {}).get("territory", {}).get("data") or {}).get("id") for o in existing}
ok = bad = 0; first_err = None; created = []
for t in ids:
    if t in have_t: continue
    body = {"data": {"type": "subscriptionPromotionalOffers",
            "attributes": {"name": OFFER_NAME, "offerCode": OFFER_CODE, "duration": "ONE_MONTH", "offerMode": "FREE_TRIAL", "numberOfPeriods": 1},
            "relationships": {"subscription": rel("subscriptions", sid), "prices": {"data": []}}}}
    # territory-less creation if API allows it (one offer for all priced territories), else per-territory prices
    r = call("POST", "/v1/subscriptionPromotionalOffers", body, soft=True)
    if "_error" in r:
        first_err = first_err or r
        bad += 1; break
    created.append(r["data"]["id"]); ok += 1; break
show("create result", {"created": created, "error": first_err})
after = call("GET", f"/v1/subscriptions/{sid}/promotionalOffers?limit=200&include=prices", soft=True)
show("promotional offers (after)", {"count": len(after.get("data", [])), "data": [o["attributes"] | {"id": o["id"]} for o in after.get("data", [])], "err": after.get("_error")})
state = call("GET", f"/v1/subscriptions/{sid}")["data"]["attributes"]["state"]
intro_after = call("GET", f"/v1/subscriptions/{sid}/introductoryOffers?limit=200")["data"]
prices_after = call("GET", f"/v1/subscriptions/{sid}/prices?limit=200")
show("sanity after", {"subscription_state": state, "intro_count_before": len(intro_before), "intro_count_after": len(intro_after),
     "price_entries_before": len(prices_before["data"]), "price_entries_after": len(prices_after["data"])})
