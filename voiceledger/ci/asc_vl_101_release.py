#!/usr/bin/env python3
"""TEMP: release 喵喵爱记账 (6841965047) iOS 1.0.1 build 35 manually. MODE=status: GET only. MODE=release: guarded, only write POST /v1/appStoreVersionReleaseRequests for 1.0.1.
Never touches 1.0, price, subscription, territories, screenshots, text."""
import json, os, sys, time, urllib.request, urllib.error
import jwt

KEY_ID = os.environ["ASC_KEY_ID"]; ISSUER = os.environ["ASC_ISSUER_ID"]
KEY = open(os.environ["ASC_KEY_PATH"]).read()
API = "https://api.appstoreconnect.apple.com"
APP_ID = "6841965047"
VID = "3bfa8101-619b-466b-a28d-51c9e6df6c28"   # 1.0.1
V10 = "53d5c18e-042e-47a6-a5df-98ad1098a108"  # 1.0
BUILD_ID = "7d5bf16b-b7f2-4bfe-8083-f2c066f8c891"
SUB_ID = "6a200a7d-ee3d-4b87-9067-70f8273400c1"
MODE = (os.environ.get("MODE", "status").strip() or "status").lower()
EU27 = "AUT BEL BGR HRV CYP CZE DNK EST FIN FRA DEU GRC HUN IRL ITA LVA LTU LUX MLT NLD POL PRT ROU SVK SVN ESP SWE".split()

def token():
    n = int(time.time())
    return jwt.encode({"iss": ISSUER, "iat": n, "exp": n + 900, "aud": "appstoreconnect-v1"}, KEY, algorithm="ES256",
                      headers={"kid": KEY_ID, "typ": "JWT"})

def call(method, path, body=None):
    if MODE != "release" and method != "GET":
        raise SystemExit("status mode is GET only")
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

def vstate(vid):
    st, vr = call("GET", f"/v1/appStoreVersions/{vid}")
    a = (vr.get("data") or {}).get("attributes") or {}
    return st, a

print("MODE:", MODE, "at", time.strftime("%Y-%m-%d %H:%M:%S UTC", time.gmtime()))
print("=== PRE-RELEASE CHECKS (GET only) ===")
st, app = call("GET", f"/v1/apps/{APP_ID}")
if st != 200: die(f"GET app -> HTTP {st}")
aa = app["data"]["attributes"]
check("App ID is 6841965047 and bundle com.fhao.voiceledger", app["data"]["id"] == APP_ID and aa.get("bundleId") == "com.fhao.voiceledger",
      f"id={app['data']['id']} bundleId={aa.get('bundleId')} name={aa.get('name')}")

versions = get_all(f"/v1/apps/{APP_ID}/appStoreVersions?limit=50&filter[platform]=IOS")
print("versions:", [(v["id"], v["attributes"].get("versionString"), v["attributes"].get("appStoreState"), v["attributes"].get("appVersionState"), v["attributes"].get("releaseType")) for v in versions])
v101 = [v for v in versions if v["attributes"].get("versionString") == "1.0.1"]
check("version 1.0.1 found with id 3bfa8101-619b-466b-a28d-51c9e6df6c28", len(v101) == 1 and v101[0]["id"] == VID, f"matches={[v['id'] for v in v101]}")

st, va = vstate(VID)
if st != 200: die(f"GET version 1.0.1 -> HTTP {st}")
print("1.0.1 attrs:", json.dumps({k: va.get(k) for k in ("platform","versionString","appStoreState","appVersionState","releaseType","createdDate")}, ensure_ascii=False))
check("1.0.1 versionString == 1.0.1", va.get("versionString") == "1.0.1", va.get("versionString"))
check("1.0.1 state == PENDING_DEVELOPER_RELEASE", va.get("appStoreState") == "PENDING_DEVELOPER_RELEASE" or va.get("appVersionState") == "PENDING_DEVELOPER_RELEASE",
      f"appStoreState={va.get('appStoreState')} appVersionState={va.get('appVersionState')}")
check("1.0.1 releaseType == MANUAL", va.get("releaseType") == "MANUAL", va.get("releaseType"))

st, br = call("GET", f"/v1/appStoreVersions/{VID}/build")
bd = br.get("data") or {}
bv = (bd.get("attributes") or {}).get("version")
check("1.0.1 attached build == 35 (id 7d5bf16b...)", bv == "35" and bd.get("id") == BUILD_ID, f"build={bv} id={bd.get('id')} processingState={(bd.get('attributes') or {}).get('processingState')}")

st, s10 = vstate(V10)
print("1.0 attrs:", json.dumps({k: s10.get(k) for k in ("versionString","appStoreState","appVersionState","releaseType")}, ensure_ascii=False))

st, sub = call("GET", f"/v1/reviewSubmissions/{SUB_ID}")
sa = (sub.get("data") or {}).get("attributes") or {}
print(f"review submission {SUB_ID}: HTTP {st}", json.dumps(sa, ensure_ascii=False))

ta = get_all(f"/v2/appAvailabilities/{APP_ID}/territoryAvailabilities?limit=200&include=territory")
tm = {}
for x in ta:
    t = ((x.get("relationships") or {}).get("territory") or {}).get("data") or {}
    tm[t.get("id")] = x["attributes"].get("available")
avail = sum(1 for v in tm.values() if v is True)
check("available territories == 147", avail == 147, f"available={avail} total_records={len(tm)}")
check("CHN unavailable", tm.get("CHN") is False, f"CHN={tm.get('CHN')}")
eu_avail = [c for c in EU27 if tm.get(c) is not False]
check("EU27 all unavailable", not eu_avail, f"EU available or missing={eu_avail}")
check("JPN available", tm.get("JPN") is True, f"JPN={tm.get('JPN')}")
check("USA available", tm.get("USA") is True, f"USA={tm.get('USA')}")
print("unavailable list:", sorted(k for k, v in tm.items() if v is not True))

if not all(ok for _, ok, _ in checks):
    die("one or more checks failed: " + ", ".join(n for n, ok, _ in checks if not ok))
print("ALL CHECKS PASSED")

if MODE != "release":
    print("STATUS_ONLY: no release request sent"); sys.exit(0)

print("\n=== RELEASE REQUEST (1.0.1 only) ===")
body = {"data": {"type": "appStoreVersionReleaseRequests", "relationships": {"appStoreVersion": {"data": {"type": "appStoreVersions", "id": VID}}}}}
print("POST", API + "/v1/appStoreVersionReleaseRequests")
print("body:", json.dumps(body))
print("sent at", time.strftime("%Y-%m-%d %H:%M:%S UTC", time.gmtime()))
st, rr = call("POST", "/v1/appStoreVersionReleaseRequests", body)
print("RELEASE_POST_HTTP_STATUS:", st)
print("RELEASE_POST_RESPONSE:", json.dumps(rr, ensure_ascii=False)[:3000])
if st not in (200, 201):
    print("Release request failed.")

print("\n=== POLL ===")
last = None
for i in range(16):
    time.sleep(15 if i else 5)
    st, a = vstate(VID)
    last = (a.get("appStoreState"), a.get("appVersionState"))
    print(f"poll {i+1} HTTP {st}: 1.0.1 appStoreState={last[0]} appVersionState={last[1]} releaseType={a.get('releaseType')} at {time.strftime('%Y-%m-%d %H:%M:%S UTC', time.gmtime())}")
    if last[0] == "READY_FOR_SALE" or last[1] == "READY_FOR_DISTRIBUTION": break
print("FINAL 1.0.1:", last)
st, a = vstate(V10)
print("FINAL 1.0:", (a.get("versionString"), a.get("appStoreState"), a.get("appVersionState")))
st, br = call("GET", f"/v1/appStoreVersions/{VID}/build")
print("FINAL 1.0.1 build:", ((br.get("data") or {}).get("attributes") or {}).get("version"))
