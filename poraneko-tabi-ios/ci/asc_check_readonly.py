#!/usr/bin/env python3
"""Read-only App Store Connect check for PoranekoTabi (com.fhao.poranekotabi).
Never creates apps, never submits for review, never prints key material.
"""
import json, os, sys, time, urllib.request, urllib.error
import jwt

KEY_ID = os.environ["ASC_KEY_ID"]
ISSUER = os.environ["ASC_ISSUER_ID"]
KEY = open(os.environ["ASC_KEY_PATH"]).read()
API = "https://api.appstoreconnect.apple.com/v1"
APP_BID = "com.fhao.poranekotabi"
WIDGET_BID = "com.fhao.poranekotabi.widget"

def token():
    now = int(time.time())
    return jwt.encode(
        {"iss": ISSUER, "iat": now, "exp": now + 900, "aud": "appstoreconnect-v1"},
        KEY, algorithm="ES256", headers={"kid": KEY_ID, "typ": "JWT"},
    )

def get(path):
    req = urllib.request.Request(
        API + path, method="GET",
        headers={"Authorization": "Bearer " + token(), "Content-Type": "application/json"},
    )
    try:
        with urllib.request.urlopen(req) as r:
            return json.loads(r.read() or b"{}")
    except urllib.error.HTTPError as e:
        body = e.read().decode(errors="replace")
        print(f"::error::ASC API GET {path} failed: HTTP {e.code}: {body[:600]}")
        sys.exit(1)

def setenv(k, v):
    p = os.environ.get("GITHUB_ENV")
    if p:
        with open(p, "a") as f:
            f.write(f"{k}={v}\n")

def check_pre():
    bundles = get(f"/bundleIds?filter[identifier]={APP_BID}&limit=50").get("data", [])
    found_bids = [b["attributes"]["identifier"] for b in bundles]
    print(f"Bundle IDs matching {APP_BID}: {found_bids}")

    apps = get(f"/apps?filter[bundleId]={APP_BID}&limit=10").get("data", [])
    if not apps:
        print(f"::warning::No App Store Connect app record found for {APP_BID}.")
        setenv("ASC_APP_EXISTS", "false")
        setenv("BUILD_NUMBER", "1")
        return

    app = apps[0]
    app_id = app["id"]
    attrs = app["attributes"]
    print(f"Found ASC app: id={app_id}, name={attrs.get('name')}, bundleId={attrs.get('bundleId')}, sku={attrs.get('sku')}")
    setenv("ASC_APP_EXISTS", "true")
    setenv("ASC_APP_ID", app_id)

    builds = get(f"/apps/{app_id}/builds?limit=50").get("data", [])
    max_num = 0
    for b in builds:
        ver = b["attributes"].get("version", "")
        state = b["attributes"].get("processingState", "")
        print(f"  existing build: version={ver}, state={state}")
        if str(ver).isdigit():
            max_num = max(max_num, int(ver))
    next_build = max_num + 1
    print(f"Selected BUILD_NUMBER={next_build}")
    setenv("BUILD_NUMBER", str(next_build))

def check_post():
    app_id = os.environ.get("ASC_APP_ID", "")
    target_build = os.environ.get("BUILD_NUMBER", "")
    if not app_id:
        apps = get(f"/apps?filter[bundleId]={APP_BID}&limit=10").get("data", [])
        if not apps:
            print("Post-check: still no ASC app record found.")
            return
        app_id = apps[0]["id"]
    for attempt in range(6):
        builds = get(f"/apps/{app_id}/builds?limit=20").get("data", [])
        for b in builds:
            ver = str(b["attributes"].get("version", ""))
            state = b["attributes"].get("processingState", "")
            uploaded = b["attributes"].get("uploadedDate", "")
            if ver == str(target_build):
                print(f"Post-check: found build {ver}, processingState={state}, uploadedDate={uploaded}")
                return
        print(f"Post-check attempt {attempt + 1}/6: build {target_build} not visible yet...")
        time.sleep(15)
    print(f"Post-check: build {target_build} uploaded, still registering in App Store Connect.")

if __name__ == "__main__":
    mode = sys.argv[1] if len(sys.argv) > 1 else "pre"
    if mode == "post":
        check_post()
    else:
        check_pre()
