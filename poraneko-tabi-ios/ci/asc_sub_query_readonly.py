#!/usr/bin/env python3
"""Read-only App Store Connect query: does poraneko tabi have subscription
com.fhao.poranekotabi.premium.monthly and a 3-day free trial?
GET requests only. Never creates, modifies, or submits anything. Never prints key material.
"""
import json, os, sys, time, urllib.request, urllib.error
import jwt

KEY_ID = os.environ["ASC_KEY_ID"]
ISSUER = os.environ["ASC_ISSUER_ID"]
KEY = open(os.environ["ASC_KEY_PATH"]).read()
API = "https://api.appstoreconnect.apple.com"
APP_ID = "6849354128"
TARGET = "com.fhao.poranekotabi.premium.monthly"

def token():
    now = int(time.time())
    return jwt.encode({"iss": ISSUER, "iat": now, "exp": now + 900, "aud": "appstoreconnect-v1"},
                      KEY, algorithm="ES256", headers={"kid": KEY_ID, "typ": "JWT"})

def get(path):
    url = path if path.startswith("http") else API + path
    req = urllib.request.Request(url, method="GET", headers={"Authorization": "Bearer " + token()})
    try:
        with urllib.request.urlopen(req) as r:
            return r.status, json.loads(r.read() or b"{}")
    except urllib.error.HTTPError as e:
        body = e.read().decode(errors="replace")
        try:
            return e.code, json.loads(body)
        except Exception:
            return e.code, {"raw": body[:500]}

def get_all(path):
    items, included = [], []
    code, d = get(path)
    if code != 200:
        return code, items, included, d
    items += d.get("data", [])
    included += d.get("included", []) or []
    nxt = (d.get("links") or {}).get("next")
    while nxt:
        code, d = get(nxt)
        if code != 200:
            break
        items += d.get("data", [])
        included += d.get("included", []) or []
        nxt = (d.get("links") or {}).get("next")
    return 200, items, included, None

def main():
    code, app = get(f"/v1/apps/{APP_ID}")
    if code == 200:
        a = app["data"]["attributes"] if isinstance(app.get("data"), list) else app["data"]["attributes"]
        print(f"APP {APP_ID} HTTP 200 name={a.get('name')} bundleId={a.get('bundleId')} sku={a.get('sku')}")
    else:
        print(f"APP {APP_ID} HTTP {code}: {json.dumps(app)[:400]}")

    code, groups, _, err = get_all(f"/v1/apps/{APP_ID}/subscriptionGroups?limit=50")
    print(f"subscriptionGroups HTTP {code} count={len(groups)}")
    if code != 200:
        print("  error:", json.dumps(err)[:500])
    found = False
    for g in groups:
        print(f"  group id={g['id']} referenceName={g['attributes'].get('referenceName')!r}")
        c, subs, _, e = get_all(f"/v1/subscriptionGroups/{g['id']}/subscriptions?limit=50")
        print(f"    subscriptions HTTP {c} count={len(subs)}")
        for s in subs:
            sa = s["attributes"]
            print(f"    subscription id={s['id']} productId={sa.get('productId')} name={sa.get('name')!r} state={sa.get('state')} period={sa.get('subscriptionPeriod')} groupLevel={sa.get('groupLevel')}")
            if sa.get("productId") == TARGET:
                found = True
            sid = s["id"]
            c2, offers, _, e2 = get_all(f"/v1/subscriptions/{sid}/introductoryOffers?limit=200")
            distinct = sorted({(o['attributes'].get('offerMode'), o['attributes'].get('duration'), o['attributes'].get('numberOfPeriods'), o['attributes'].get('startDate'), o['attributes'].get('endDate')) for o in offers}, key=str)
            print(f"      introductoryOffers HTTP {c2} count={len(offers)} distinct(offerMode,duration,periods,start,end)={distinct}")
            if c2 != 200:
                print("      error:", json.dumps(e2)[:400])
            c3, prices, inc, e3 = get_all(f"/v1/subscriptions/{sid}/prices?include=subscriptionPricePoint,territory&limit=200")
            jpn = []
            pts = {x['id']: x for x in inc if x.get('type') == 'subscriptionPricePoints'}
            for p in prices:
                terr = (((p.get('relationships') or {}).get('territory') or {}).get('data') or {}).get('id')
                if terr == 'JPN':
                    pp = (((p.get('relationships') or {}).get('subscriptionPricePoint') or {}).get('data') or {}).get('id')
                    cust = (pts.get(pp) or {}).get('attributes', {}).get('customerPrice')
                    jpn.append(cust)
            print(f"      prices HTTP {c3} count={len(prices)} JPN customerPrice={jpn}")
            c4, promos, _, _ = get_all(f"/v1/subscriptions/{sid}/promotionalOffers?limit=50")
            print(f"      promotionalOffers HTTP {c4} count={len(promos)} codes={[p['attributes'].get('offerCode') for p in promos]}")
    # Also list in-app purchases (non-subscription) for completeness
    c5, iaps, _, _ = get_all(f"/v1/apps/{APP_ID}/inAppPurchasesV2?limit=50")
    print(f"inAppPurchasesV2 HTTP {c5} count={len(iaps)} ids={[i['attributes'].get('productId') for i in iaps]}")
    print(f"RESULT target {TARGET} found={found}")

if __name__ == "__main__":
    main()
