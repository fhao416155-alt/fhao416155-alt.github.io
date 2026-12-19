#!/usr/bin/env python3
"""Release 喵喵爱记账 (6841965047) iOS 1.0 build 16 manually. Guarded: aborts unless every check passes.
Only write: POST /v1/appStoreVersionReleaseRequests. Never touches price, subscription, territories, screenshots, text."""
import json, os, sys, time, urllib.request, urllib.error
import jwt

KEY_ID = os.environ["ASC_KEY_ID"]; ISSUER = os.environ["ASC_ISSUER_ID"]
KEY = open(os.environ["ASC_KEY_PATH"]).read()
API = "https://api.appstoreconnect.apple.com"
APP_ID = "6841965047"
VID = "53d5c18e-042e-47a6-a5df-98ad1098a108"

def token():
    n = int(time.time())
    return jwt.encode({"iss": ISSUER, "iat": n, "exp": n + 900, "aud": "appstoreconnect-v1"}, KEY, algorithm="ES256",
                      headers={"kid": KEY_ID, "typ": "JWT"})

def call(method, path, body=None):
    url = path if path.startswith("http") else API + path
    req = urllib.request.Request(url, method=method, data=json.dumps(body).encode() if body is not None else None,
                                 headers={"Authorization": "Bearer " + token(), "Content-Type": "application/json"})
    try:
        with urllib.request.urlopen(req, timeout=120) as r:
            raw = r.read()
            return r.status, (json.loads(raw) if raw else {})
    except urllib.error.HTTPError as e:
        msg = e.read().decode(errors="replace")
        try: return e.code, json.loads(msg)
        except Exception: return e.code, {"_raw": msg[:2000]}

def get_all(path):
    out = []; url = path
    while url:
        st, r = call("GET", url)
        if st != 200: die(f"GET {url} -> HTTP {st}: {json.dumps(r, ensure_ascii=False)[:800]}")
        out += r.get("data", []); url = (r.get("links") or {}).get("next")
    return out

def die(msg):
    print("ABORT (no release request sent):", msg); sys.exit(1)

checks = []
def check(name, ok, detail=""):
    checks.append((name, ok, detail))
    print(("PASS " if ok else "FAIL ") + name + (f"  [{detail}]" if detail else ""))

print("=== PRE-RELEASE CHECKS ===")
st, app = call("GET", f"/v1/apps/{APP_ID}")
if st != 200: die(f"GET app -> HTTP {st}")
check("App ID is 6841965047", app["data"]["id"] == APP_ID, f"id={app['data']['id']} bundleId={app['data']['attributes'].get('bundleId')}")

versions = get_all(f"/v1/apps/{APP_ID}/appStoreVersions?limit=50&filter[platform]=IOS")
print("versions:", [(v["id"], v["attributes"].get("versionString"), v["attributes"].get("appStoreState")) for v in versions])
v10 = [v for v in versions if v["attributes"].get("versionString") == "1.0"]
check("version 1.0 found with id 53d5c18e-042e-47a6-a5df-98ad1098a108",
      len(v10) == 1 and v10[0]["id"] == VID, f"matches={[v['id'] for v in v10]}")

st, vr = call("GET", f"/v1/appStoreVersions/{VID}")
if st != 200: die(f"GET version -> HTTP {st}")
va = vr["data"]["attributes"]
print("version attrs:", json.dumps({k: va.get(k) for k in ("platform","versionString","appStoreState","appVersionState","releaseType")}, ensure_ascii=False))
check("versionString == 1.0", va.get("versionString") == "1.0", va.get("versionString"))
check("appStoreState == PENDING_DEVELOPER_RELEASE", va.get("appStoreState") == "PENDING_DEVELOPER_RELEASE", va.get("appStoreState"))
check("releaseType == MANUAL", va.get("releaseType") == "MANUAL", va.get("releaseType"))
# membership: version was listed via /v1/apps/{APP_ID}/appStoreVersions above
check("version belongs to app 6841965047 (listed under the app)", any(v["id"] == VID for v in versions))

st, br = call("GET", f"/v1/appStoreVersions/{VID}/build")
bv = ((br.get("data") or {}).get("attributes") or {}).get("version") if st == 200 else None
check("attached build version == 16", bv == "16", f"build={bv} id={(br.get('data') or {}).get('id')}")

ta = get_all(f"/v2/appAvailabilities/{APP_ID}/territoryAvailabilities?limit=200&include=territory")
tm = {}
for x in ta:
    t = ((x.get("relationships") or {}).get("territory") or {}).get("data") or {}
    tm[t.get("id")] = x["attributes"].get("available")
avail = sum(1 for v in tm.values() if v is True)
check("available territories == 147", avail == 147, f"available={avail} total_records={len(tm)}")
check("CHN unavailable", tm.get("CHN") is False, f"CHN={tm.get('CHN')}")
check("JPN available", tm.get("JPN") is True, f"JPN={tm.get('JPN')}")
check("USA available", tm.get("USA") is True, f"USA={tm.get('USA')}")

if not all(ok for _, ok, _ in checks):
    die("one or more checks failed: " + ", ".join(n for n, ok, _ in checks if not ok))
print("ALL CHECKS PASSED")

print("\n=== RELEASE REQUEST ===")
body = {"data": {"type": "appStoreVersionReleaseRequests", "relationships": {"appStoreVersion": {"data": {"type": "appStoreVersions", "id": VID}}}}}
print("POST", API + "/v1/appStoreVersionReleaseRequests")
print("body:", json.dumps(body))
st, rr = call("POST", "/v1/appStoreVersionReleaseRequests", body)
print("RELEASE_POST_HTTP_STATUS:", st)
print("RELEASE_POST_RESPONSE:", json.dumps(rr, ensure_ascii=False)[:3000])
if st not in (200, 201):
    print("Release request failed."); sys.exit(1)

print("\n=== POLL ===")
last = None
for i in range(8):
    time.sleep(15 if i else 5)
    st, vr = call("GET", f"/v1/appStoreVersions/{VID}")
    a = (vr.get("data") or {}).get("attributes") or {}
    last = (a.get("appStoreState"), a.get("appVersionState"))
    print(f"poll {i+1} HTTP {st}: appStoreState={last[0]} appVersionState={last[1]} releaseType={a.get('releaseType')} at {time.strftime('%Y-%m-%d %H:%M:%S UTC', time.gmtime())}")
    if last[0] == "READY_FOR_SALE": break
print("FINAL:", last)
