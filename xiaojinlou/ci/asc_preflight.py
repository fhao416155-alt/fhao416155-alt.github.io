#!/usr/bin/env python3
"""App Store Connect preflight for 宵禁楼 (runs in CI with the API key from GitHub secrets).

  python3 ci/asc_preflight.py register   # App ID (bundle ID) + Game Center + In-App Purchase capabilities
  python3 ci/asc_preflight.py record     # checks the App Store Connect app record exists (API can't create it)

`register` tries com.fhao.xiaojinlou first; if that identifier is taken by another team it falls back to
com.fhao.yashoujinja and exports BUNDLE_ID to $GITHUB_ENV for the following steps.
Never prints key material.
"""
import json, os, sys, time, urllib.request, urllib.error
import jwt  # PyJWT

KEY_ID = os.environ["ASC_KEY_ID"]; ISSUER = os.environ["ASC_ISSUER_ID"]
KEY = open(os.environ["ASC_KEY_PATH"]).read()
API = "https://api.appstoreconnect.apple.com/v1"
PRIMARY, FALLBACK = "com.fhao.xiaojinlou", "com.fhao.yashoujinja"
APP_NAME = "宵禁楼"
SKU = "xiaojinlou01"

def token():
    now = int(time.time())
    return jwt.encode({"iss": ISSUER, "iat": now, "exp": now + 900, "aud": "appstoreconnect-v1"},
                      KEY, algorithm="ES256", headers={"kid": KEY_ID, "typ": "JWT"})

class ApiError(Exception):
    def __init__(self, code, msg): super().__init__(msg); self.code = code; self.msg = msg

def call(method, path, body=None):
    req = urllib.request.Request(API + path, method=method,
                                 data=json.dumps(body).encode() if body else None,
                                 headers={"Authorization": "Bearer " + token(), "Content-Type": "application/json"})
    try:
        with urllib.request.urlopen(req) as r:
            return json.loads(r.read() or b"{}")
    except urllib.error.HTTPError as e:
        msg = e.read().decode(errors="replace")
        if e.code == 401:
            print("::error::401 = the API key is invalid: check ASC_KEY_ID / ASC_ISSUER_ID / ASC_KEY_P8 secrets.")
            sys.exit(1)
        raise ApiError(e.code, msg[:800])

def setenv(k, v):
    os.environ[k] = v
    p = os.environ.get("GITHUB_ENV")
    if p:
        with open(p, "a") as f: f.write(f"{k}={v}\n")

def summary(lines):
    p = os.environ.get("GITHUB_STEP_SUMMARY")
    if p:
        with open(p, "a") as f: f.write("\n".join(lines) + "\n")

def find_bundle(bid):
    data = call("GET", f"/bundleIds?filter[identifier]={bid}&limit=200")["data"]
    ids = [b for b in data if b["attributes"]["identifier"] == bid and b["attributes"].get("platform") in ("IOS", "UNIVERSAL")]
    return ids[0]["id"] if ids else None

def ensure_bundle(bid):
    got = find_bundle(bid)
    if got:
        print(f"App ID {bid} exists ({got})"); return got
    try:
        got = call("POST", "/bundleIds", {"data": {"type": "bundleIds", "attributes": {
            "identifier": bid, "name": "Xiaojinlou Curfew Tower", "platform": "IOS"}}})["data"]["id"]
        print(f"Registered App ID {bid} ({got})"); return got
    except ApiError as e:
        print(f"::warning::Could not register {bid}: HTTP {e.code}: {e.msg[:300]}")
        return None

def register():
    bid_id, bid = ensure_bundle(PRIMARY), PRIMARY
    if not bid_id:
        bid_id, bid = ensure_bundle(FALLBACK), FALLBACK
        if not bid_id:
            print(f"::error::Neither {PRIMARY} nor {FALLBACK} could be registered."); sys.exit(1)
        print(f"::warning::{PRIMARY} is not available — using fallback bundle ID {FALLBACK}")
        summary([f"⚠️ Bundle ID **{PRIMARY}** was not available; this build uses **{FALLBACK}**."])
    setenv("BUNDLE_ID", bid)
    caps = [c["attributes"]["capabilityType"] for c in call("GET", f"/bundleIds/{bid_id}/bundleIdCapabilities")["data"]]
    print("Capabilities:", caps)
    for cap in ("GAME_CENTER", "IN_APP_PURCHASE"):
        if cap in caps: continue
        try:
            call("POST", "/bundleIdCapabilities", {"data": {"type": "bundleIdCapabilities",
                "attributes": {"capabilityType": cap},
                "relationships": {"bundleId": {"data": {"type": "bundleIds", "id": bid_id}}}}})
            print(f"Enabled {cap}")
        except ApiError as e:
            # Game Center / IAP are on by default for explicit App IDs; Apple may answer 409 for those.
            print(f"::warning::{cap}: HTTP {e.code} (often means already enabled by default): {e.msg[:200]}")

def record():
    bid = os.environ.get("BUNDLE_ID", PRIMARY)
    apps = [a for a in call("GET", f"/apps?filter[bundleId]={bid}")["data"] if a["attributes"]["bundleId"] == bid]
    if apps:
        print(f"App record: {apps[0]['attributes']['name']} (Apple ID {apps[0]['id']})"); return
    lines = [
        f"### ⛔ No App Store Connect app record for {bid}",
        "Apple's API cannot create it. Create it once, then re-run this workflow:",
        "appstoreconnect.apple.com → Apps → ＋ → New App",
        "",
        "| Field | Value |", "|---|---|",
        "| Platforms | iOS |",
        f"| Name | {APP_NAME} |",
        "| Primary Language | Japanese |",
        f"| Bundle ID | {bid} |",
        f"| SKU | {SKU} |",
        "| User Access | Full Access |",
    ]
    summary(lines)
    print(f"::error::No App Store Connect app record for {bid}. Create it: Name={APP_NAME}, Primary Language=Japanese, "
          f"Bundle ID={bid}, SKU={SKU}; then re-run.")
    sys.exit(1)

if __name__ == "__main__":
    {"register": register, "record": record}[sys.argv[1] if len(sys.argv) > 1 else "register"]()
