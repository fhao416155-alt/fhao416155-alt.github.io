#!/usr/bin/env python3
"""Register PoranekoTabi Bundle IDs + APP_GROUPS capability and read-only check ASC App record.
Runs in GitHub Actions with repository secrets (never prints keys, never submits for review).
"""
import json, os, sys, time, urllib.request, urllib.error
import jwt

KEY_ID = os.environ["ASC_KEY_ID"]
ISSUER = os.environ["ASC_ISSUER_ID"]
KEY = open(os.environ["ASC_KEY_PATH"]).read()
API = "https://api.appstoreconnect.apple.com/v1"

TARGETS = [
    ("com.fhao.poranekotabi", "PoranekoTabi"),
    ("com.fhao.poranekotabi.widget", "PoranekoTabi Widget"),
]
APP_BID = "com.fhao.poranekotabi"

def token():
    now = int(time.time())
    return jwt.encode(
        {"iss": ISSUER, "iat": now, "exp": now + 900, "aud": "appstoreconnect-v1"},
        KEY, algorithm="ES256", headers={"kid": KEY_ID, "typ": "JWT"},
    )

class ApiError(Exception):
    def __init__(self, code, msg):
        super().__init__(f"HTTP {code}: {msg[:800]}")
        self.code = code
        self.msg = msg

def call(method, path, body=None):
    req = urllib.request.Request(
        API + path, method=method,
        data=json.dumps(body).encode() if body is not None else None,
        headers={"Authorization": "Bearer " + token(), "Content-Type": "application/json"},
    )
    try:
        with urllib.request.urlopen(req, timeout=60) as r:
            raw = r.read()
            return json.loads(raw) if raw else {}
    except urllib.error.HTTPError as e:
        msg = e.read().decode(errors="replace")
        if e.code == 401:
            print("::error::401 Unauthorized: check ASC_KEY_ID / ASC_ISSUER_ID / ASC_KEY_P8.")
            sys.exit(1)
        raise ApiError(e.code, msg)

def set_output(k, v):
    p = os.environ.get("GITHUB_OUTPUT")
    if p:
        with open(p, "a") as f:
            f.write(f"{k}={v}\n")

def ensure_bundle(identifier, name):
    data = call("GET", f"/bundleIds?filter[identifier]={identifier}&limit=200").get("data", [])
    matches = [b for b in data if b["attributes"]["identifier"] == identifier and b["attributes"].get("platform") in ("IOS", "UNIVERSAL")]
    if matches:
        bid_id = matches[0]["id"]
        print(f"Bundle ID exists: {identifier} (id={bid_id}, name={matches[0]['attributes'].get('name')})")
    else:
        res = call("POST", "/bundleIds", {
            "data": {
                "type": "bundleIds",
                "attributes": {
                    "identifier": identifier,
                    "name": name,
                    "platform": "IOS",
                },
            }
        })
        bid_id = res["data"]["id"]
        print(f"Registered Bundle ID: {identifier} (id={bid_id}, name={name})")

    caps = call("GET", f"/bundleIds/{bid_id}/bundleIdCapabilities?limit=50").get("data", [])
    cap_types = [c["attributes"]["capabilityType"] for c in caps]
    print(f"  Current capabilities for {identifier}: {cap_types}")
    if "APP_GROUPS" not in cap_types:
        try:
            cap_res = call("POST", "/bundleIdCapabilities", {
                "data": {
                    "type": "bundleIdCapabilities",
                    "attributes": {"capabilityType": "APP_GROUPS"},
                    "relationships": {
                        "bundleId": {"data": {"type": "bundleIds", "id": bid_id}}
                    },
                }
            })
            print(f"  Enabled APP_GROUPS on {identifier} (cap_id={cap_res['data']['id']})")
        except ApiError as e:
            print(f"  ::warning::Enabling APP_GROUPS on {identifier} returned {e}")
    else:
        print(f"  APP_GROUPS already enabled on {identifier}")
    return bid_id

def main():
    for identifier, name in TARGETS:
        ensure_bundle(identifier, name)

    # Read-only check for App Store Connect App record
    apps = call("GET", f"/apps?filter[bundleId]={APP_BID}&limit=10").get("data", [])
    apps = [a for a in apps if a["attributes"].get("bundleId") == APP_BID]
    if not apps:
        print(f"::warning::App Store Connect app record NOT found for {APP_BID}. Apple's API cannot create App records; it must be created once in App Store Connect web UI.")
        set_output("app_exists", "false")
        set_output("build_number", "1")
        return

    app = apps[0]
    app_id = app["id"]
    attrs = app["attributes"]
    print(f"Found ASC App record: id={app_id}, name={attrs.get('name')}, bundleId={attrs.get('bundleId')}, sku={attrs.get('sku')}, primaryLocale={attrs.get('primaryLocale')}")
    builds = call("GET", f"/apps/{app_id}/builds?limit=50").get("data", [])
    max_num = 0
    for b in builds:
        ver = str(b["attributes"].get("version", ""))
        state = b["attributes"].get("processingState", "")
        print(f"  existing build: version={ver}, state={state}")
        if ver.isdigit():
            max_num = max(max_num, int(ver))
    next_build = max_num + 1
    print(f"Selected BUILD_NUMBER={next_build}")
    set_output("app_exists", "true")
    set_output("app_id", app_id)
    set_output("build_number", str(next_build))

if __name__ == "__main__":
    main()
