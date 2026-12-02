#!/usr/bin/env python3
"""Wait until 小猫大乱斗 TestFlight build is VALID, then ensure internal group 「自己」.

TestFlight only: never submits for App Review, never touches review submissions,
never adds external testers. 422 on adding an internal group is expected/harmless.
Never prints key material.
"""
import json, os, sys, time, urllib.request, urllib.error
from datetime import datetime, timezone, timedelta
import jwt

KEY_ID = os.environ["ASC_KEY_ID"]
ISSUER = os.environ["ASC_ISSUER_ID"]
KEY = open(os.environ["ASC_KEY_PATH"]).read()
API = "https://api.appstoreconnect.apple.com/v1"
BUNDLE = os.environ.get("BUNDLE_ID", "com.fhao.maomaoshooter")
BUILD = str(os.environ.get("BUILD_NUMBER") or "").strip()
GROUP_NAME = "自己"
JST = timezone(timedelta(hours=9))


def token():
    now = int(time.time())
    return jwt.encode(
        {"iss": ISSUER, "iat": now, "exp": now + 900, "aud": "appstoreconnect-v1"},
        KEY, algorithm="ES256", headers={"kid": KEY_ID, "typ": "JWT"},
    )


class ApiError(Exception):
    def __init__(self, code, msg):
        super().__init__(msg)
        self.code = code
        self.msg = msg


def call(method, path, body=None, ok=(200, 201, 204)):
    req = urllib.request.Request(
        API + path, method=method,
        data=json.dumps(body).encode() if body else None,
        headers={"Authorization": "Bearer " + token(), "Content-Type": "application/json"},
    )
    try:
        with urllib.request.urlopen(req) as r:
            raw = r.read() or b"{}"
            return json.loads(raw) if raw.strip() else {}
    except urllib.error.HTTPError as e:
        msg = e.read().decode(errors="replace")
        if e.code == 401:
            print("::error::401 = API key invalid")
            sys.exit(1)
        raise ApiError(e.code, msg[:1500])


def jst(iso):
    if not iso:
        return None
    s = iso.replace("Z", "+00:00")
    dt = datetime.fromisoformat(s)
    if dt.tzinfo is None:
        dt = dt.replace(tzinfo=timezone.utc)
    return dt.astimezone(JST).strftime("%Y-%m-%d %H:%M JST")


def find_app():
    apps = [a for a in call("GET", f"/apps?filter[bundleId]={BUNDLE}")["data"]
            if a["attributes"]["bundleId"] == BUNDLE]
    if not apps:
        print(f"::error::No app record for {BUNDLE}")
        sys.exit(1)
    app = apps[0]
    print(f"App: {app['attributes']['name']} (Apple ID {app['id']}, {BUNDLE})")
    return app


def find_build(app_id):
    seen = []
    qs = [f"/v1/builds?filter[app]={app_id}&filter[version]={BUILD}&limit=20"]
    for q in qs:
        for b in call("GET", q[3:] if q.startswith("/v1/") else q)["data"] or []:
            if str((b.get("attributes") or {}).get("version")) != BUILD:
                continue
            if b["id"] not in {x["id"] for x in seen}:
                seen.append(b)
    return seen[0] if seen else None


def wait_valid(app_id):
    b, a, st = None, {}, None
    for i in range(40):
        b = find_build(app_id)
        a = (b or {}).get("attributes") or {}
        st = a.get("processingState")
        if b and st == "VALID":
            break
        print(f"waiting for build {BUILD} (found={bool(b)} processingState={st or 'missing'}) try {i+1}/40")
        time.sleep(30)
    if not b:
        print(f"::error::build {BUILD} not found after waiting")
        sys.exit(1)
    if st != "VALID":
        print(f"::error::build {BUILD} processingState={st} (need VALID)")
        sys.exit(1)
    if a.get("usesNonExemptEncryption") is None:
        try:
            call("PATCH", f"/builds/{b['id']}", {
                "data": {"type": "builds", "id": b["id"],
                         "attributes": {"usesNonExemptEncryption": False}}
            })
            print("set usesNonExemptEncryption=false")
        except ApiError as e:
            print(f"::warning::could not set encryption flag: HTTP {e.code}")
    # refresh
    b = find_build(app_id) or b
    a = b.get("attributes") or {}
    print(
        f"VALID build {BUILD} id={b['id']} version={a.get('version')} "
        f"expired={a.get('expired')} minOs={a.get('minOsVersion')} "
        f"uploaded={jst(a.get('uploadedDate'))} expires={jst(a.get('expirationDate'))}"
    )
    return b, a


def builds_in_group(group_id):
    # GET build→betaGroups is 403 (only CREATE/DELETE). Query the group instead.
    data = call("GET", f"/betaGroups/{group_id}/builds?limit=200").get("data") or []
    return [b["id"] for b in data]


def ensure_group(app_id, build_id):
    groups = call("GET", f"/apps/{app_id}/betaGroups?limit=200").get("data") or []
    target = None
    print("beta groups:")
    for g in groups:
        a = g["attributes"]
        print(f"  - {a.get('name')} id={g['id']} internal={a.get('isInternalGroup')} public={a.get('isPublicEnabled')}")
        if a.get("name") == GROUP_NAME:
            target = g
    if not target:
        print(f"::warning::no beta group named {GROUP_NAME}")
        return False
    try:
        ids = builds_in_group(target["id"])
        already = build_id in ids
    except ApiError as e:
        print(f"::warning::list group builds HTTP {e.code}: {e.msg[:300]}")
        already, ids = False, []
    if already:
        print(f"build already in group {GROUP_NAME} ({len(ids)} builds listed)")
        return True
    try:
        call("POST", f"/betaGroups/{target['id']}/relationships/builds", {
            "data": [{"type": "builds", "id": build_id}]
        })
        print(f"added build to group {GROUP_NAME}")
        return True
    except ApiError as e:
        # 422 cannot add internal group is expected/harmless (Apple often auto-assigns)
        print(f"add-to-group HTTP {e.code}: {e.msg[:400]}")
        if e.code == 422:
            print("422 cannot add internal group is expected/harmless")
        try:
            ids = builds_in_group(target["id"])
            if build_id in ids:
                print(f"build is listed in group {GROUP_NAME} despite {e.code}")
                return True
        except ApiError as e2:
            print(f"::warning::relist group builds HTTP {e2.code}")
        if target["attributes"].get("isInternalGroup"):
            print(f"group {GROUP_NAME} is internal; VALID builds are available to it automatically")
            return True
        return False


def main():
    if not BUILD:
        print("::error::BUILD_NUMBER is required")
        sys.exit(1)
    print(f"Checking TestFlight build {BUILD} for {BUNDLE} — no review submit")
    app = find_app()
    b, a = wait_valid(app["id"])
    ok = ensure_group(app["id"], b["id"])
    print(f"RESULT VALID={a.get('processingState')} expires_jst={jst(a.get('expirationDate'))} group_ok={ok}")
    if not ok:
        sys.exit(1)


if __name__ == "__main__":
    main()
