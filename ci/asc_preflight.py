#!/usr/bin/env python3
"""App Store Connect preflight (runs in CI with the API key from GitHub secrets).

1. Makes sure the explicit App ID (bundle ID) exists, with Sign in with Apple enabled
   (what Xcode automatic signing would register anyway).
2. Checks that an App Store Connect app record exists for the bundle ID -- Apple's API
   cannot create it, so if it is missing the run stops with instructions.
"""
import json, os, sys, time, urllib.request, urllib.error
import jwt  # PyJWT

KEY_ID = os.environ["ASC_KEY_ID"]; ISSUER = os.environ["ASC_ISSUER_ID"]
KEY = open(os.environ["ASC_KEY_PATH"]).read()
BID = os.environ["BUNDLE_ID"]; API = "https://api.appstoreconnect.apple.com/v1"

def token():
    now = int(time.time())
    return jwt.encode({"iss": ISSUER, "iat": now, "exp": now + 900, "aud": "appstoreconnect-v1"},
                      KEY, algorithm="ES256", headers={"kid": KEY_ID, "typ": "JWT"})

def call(method, path, body=None):
    req = urllib.request.Request(API + path, method=method,
                                 data=json.dumps(body).encode() if body else None,
                                 headers={"Authorization": "Bearer " + token(), "Content-Type": "application/json"})
    try:
        with urllib.request.urlopen(req) as r:
            return json.loads(r.read() or b"{}")
    except urllib.error.HTTPError as e:
        msg = e.read().decode(errors="replace")
        print(f"::error::App Store Connect API {method} {path} -> HTTP {e.code}: {msg[:800]}")
        if e.code == 401:
            print("::error::401 = the API key is invalid: check ASC_KEY_ID / ASC_ISSUER_ID / ASC_KEY_P8 secrets.")
        sys.exit(1)

ids = [b for b in call("GET", f"/bundleIds?filter[identifier]={BID}&limit=200")["data"]
       if b["attributes"]["identifier"] == BID and b["attributes"].get("platform") in ("IOS", "UNIVERSAL")]
if ids:
    bid_id = ids[0]["id"]; print(f"App ID {BID} exists ({bid_id})")
else:
    bid_id = call("POST", "/bundleIds", {"data": {"type": "bundleIds", "attributes": {
        "identifier": BID, "name": "Meow Treasure Hunt", "platform": "IOS"}}})["data"]["id"]
    print(f"Registered App ID {BID} ({bid_id})")

caps = [c["attributes"]["capabilityType"] for c in call("GET", f"/bundleIds/{bid_id}/bundleIdCapabilities")["data"]]
print("Capabilities:", caps)
if not {"APPLE_ID_AUTH", "SIGN_IN_WITH_APPLE"} & set(caps):
    call("POST", "/bundleIdCapabilities", {"data": {"type": "bundleIdCapabilities",
        "attributes": {"capabilityType": "APPLE_ID_AUTH", "settings": [{"key": "APPLE_ID_AUTH_APP_CONSENT",
                       "options": [{"key": "PRIMARY_APP_CONSENT"}]}]},
        "relationships": {"bundleId": {"data": {"type": "bundleIds", "id": bid_id}}}}})
    print("Enabled Sign in with Apple on the App ID")

apps = call("GET", f"/apps?filter[bundleId]={BID}")["data"]
apps = [a for a in apps if a["attributes"]["bundleId"] == BID]
if not apps:
    print(f"::error::No App Store Connect app record for {BID}. Create it once: appstoreconnect.apple.com -> Apps -> + -> New App "
          f"(platform iOS, bundle ID {BID}, SKU e.g. meowtreasurehunt), then re-run this workflow.")
    sys.exit(1)
print(f"App record: {apps[0]['attributes']['name']} (Apple ID {apps[0]['id']})")
