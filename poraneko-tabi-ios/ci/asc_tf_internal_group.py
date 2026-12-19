#!/usr/bin/env python3
"""Give ぽらねこ旅 (com.fhao.poranekotabi) an internal TestFlight group named 自己,
add the account holder as its internal tester, and make build 1 available to that group.
Never submits for App Store review or external beta review. Never prints emails or key material."""
import json, os, sys, time, urllib.request, urllib.error, urllib.parse
import jwt

KEY_ID = os.environ["ASC_KEY_ID"]
ISSUER = os.environ["ASC_ISSUER_ID"]
KEY = open(os.environ["ASC_KEY_PATH"]).read()
API = "https://api.appstoreconnect.apple.com/v1"
APP = "6849354128"
BUNDLE = "com.fhao.poranekotabi"
GROUP_NAME = "自己"

def token():
    now = int(time.time())
    return jwt.encode({"iss": ISSUER, "iat": now, "exp": now + 900, "aud": "appstoreconnect-v1"},
                      KEY, algorithm="ES256", headers={"kid": KEY_ID, "typ": "JWT"})

def api(method, path, body=None):
    data = json.dumps(body).encode() if body is not None else None
    req = urllib.request.Request(API + path, data=data, method=method,
        headers={"Authorization": "Bearer " + token(), "Content-Type": "application/json"})
    try:
        with urllib.request.urlopen(req) as r:
            raw = r.read()
            return r.status, (json.loads(raw) if raw else {})
    except urllib.error.HTTPError as e:
        return e.code, {"error": e.read().decode(errors="replace")[:600]}

def mask(email):
    if not email or "@" not in email:
        return "(no email)"
    name, dom = email.split("@", 1)
    return name[:2] + "***@" + dom

def main():
    code, app = api("GET", f"/apps/{APP}")
    if code != 200 or app["data"]["attributes"].get("bundleId") != BUNDLE:
        print(f"app check failed HTTP {code}"); sys.exit(1)
    print(f"APP {APP} bundle={BUNDLE} name={app['data']['attributes'].get('name')!r}")

    code, builds = api("GET", f"/builds?filter[app]={APP}&limit=20")
    b1 = [b for b in builds.get("data", []) if str(b["attributes"].get("version")) == "1"]
    if code != 200 or not b1:
        print(f"build 1 not found HTTP {code}"); sys.exit(1)
    bid = b1[0]["id"]
    ba = b1[0]["attributes"]
    print(f"build 1 id={bid} processing={ba.get('processingState')} expired={ba.get('expired')} encryption={ba.get('usesNonExemptEncryption')}")

    # Internal group
    code, groups = api("GET", f"/apps/{APP}/betaGroups?limit=50")
    gs = groups.get("data", []) if code == 200 else []
    print(f"existing groups HTTP {code}: " + (", ".join(f"{g['attributes'].get('name')!r} internal={g['attributes'].get('isInternalGroup')}" for g in gs) or "(none)"))
    grp = next((g for g in gs if g["attributes"].get("isInternalGroup") and g["attributes"].get("name") == GROUP_NAME), None)
    if grp is None:
        grp = next((g for g in gs if g["attributes"].get("isInternalGroup")), None)
    if grp is None:
        code, r = api("POST", "/betaGroups", {"data": {"type": "betaGroups", "attributes": {
            "name": GROUP_NAME, "isInternalGroup": True, "hasAccessToAllBuilds": True, "feedbackEnabled": True},
            "relationships": {"app": {"data": {"type": "apps", "id": APP}}}}})
        if code not in (200, 201):
            print(f"create group failed HTTP {code}: {json.dumps(r)[:500]}"); sys.exit(1)
        grp = r["data"]
        print(f"created internal group {grp['attributes'].get('name')!r} hasAccessToAllBuilds={grp['attributes'].get('hasAccessToAllBuilds')}")
    else:
        print(f"internal group exists {grp['attributes'].get('name')!r} hasAccessToAllBuilds={grp['attributes'].get('hasAccessToAllBuilds')}")
    gid = grp["id"]

    # Tester: the only App Store Connect user (account holder), same person used by earlier apps
    code, users = api("GET", "/users?limit=200")
    us = users.get("data", []) if code == 200 else []
    holders = [u for u in us if "ACCOUNT_HOLDER" in (u["attributes"].get("roles") or [])]
    if len(holders) != 1:
        print(f"expected one account holder, found {len(holders)} of {len(us)} users; stopping without adding testers")
        sys.exit(1)
    u = holders[0]["attributes"]
    email = u.get("email")
    first = u.get("firstName") or "HAO"
    last = u.get("lastName") or "FENG"
    print(f"account holder username present={bool(u.get('username'))} email present={bool(email)} attribute keys={sorted(u.keys())}")
    source_tester = None
    if not email:
        # Same person as the internal tester already used by the other apps' internal groups.
        code, allg = api("GET", "/betaGroups?limit=200&include=app")
        candidates = []
        for g in allg.get("data", []) if code == 200 else []:
            if not g["attributes"].get("isInternalGroup"):
                continue
            ap = ((g.get("relationships", {}).get("app") or {}).get("data") or {}).get("id")
            if ap == APP:
                continue
            c3, gt = api("GET", f"/betaGroups/{g['id']}/betaTesters?limit=200")
            for t in gt.get("data", []) if c3 == 200 else []:
                candidates.append((g["attributes"].get("name"), ap, t))
        print("testers in other apps' internal groups: " + (", ".join(f"group={n!r} app={a} tester={t['id']} {mask(t['attributes'].get('email'))} state={t['attributes'].get('state')}" for n, a, t in candidates) or "(none)"))
        emails = {(t["attributes"].get("email") or "").lower() for _, _, t in candidates}
        uname = (u.get("username") or "").lower()
        print(f"distinct tester emails across other internal groups={len(emails)}; matches account holder username={emails == {uname} if uname else 'n/a'}")
        if len(emails) == 1 and candidates:
            # Prefer a record from a group named 自己, as on the most recent apps.
            source_tester = next((t for n, a, t in candidates if n == GROUP_NAME), candidates[0][2])
            email = source_tester["attributes"].get("email") or u.get("username")
            first = source_tester["attributes"].get("firstName") or first
            last = source_tester["attributes"].get("lastName") or last
        elif len(emails) > 1:
            print("more than one distinct tester email in other internal groups; stopping without adding testers"); sys.exit(1)
        else:
            email = u.get("username")
    if not email and not source_tester:
        print("no tester identity found; stopping"); sys.exit(1)
    print(f"tester candidate {first} {last} {mask(email)} roles={u.get('roles')}")

    code, members = api("GET", f"/betaGroups/{gid}/betaTesters?limit=50")
    mem = members.get("data", []) if code == 200 else []
    if (source_tester and any(t["id"] == source_tester["id"] for t in mem)) or (email and any((t["attributes"].get("email") or "").lower() == email.lower() for t in mem)):
        print("tester already in group")
    else:
        if source_tester:
            existing = [source_tester]
        else:
            code, found = api("GET", "/betaTesters?filter[email]=" + urllib.parse.quote(email) + "&limit=10")
            existing = [t for t in (found.get("data", []) if code == 200 else [])
                        if (t["attributes"].get("email") or "").lower() == email.lower()]
        added = False
        if existing:
            code, r = api("POST", f"/betaGroups/{gid}/relationships/betaTesters",
                          {"data": [{"type": "betaTesters", "id": existing[0]["id"]}]})
            if code in (200, 201, 204):
                added = True
                print("added existing internal tester record to group")
            else:
                print(f"add existing tester HTTP {code}: {json.dumps(r)[:300]}")
        if not added and not email:
            print("could not attach existing tester and no email available; stopping"); sys.exit(1)
        if not added:
            code, r = api("POST", "/betaTesters", {"data": {"type": "betaTesters", "attributes": {
                "email": email, "firstName": first, "lastName": last},
                "relationships": {"betaGroups": {"data": [{"type": "betaGroups", "id": gid}]}}}})
            if code not in (200, 201):
                print(f"add tester failed HTTP {code}: {json.dumps(r)[:500]}"); sys.exit(1)
            print("added account holder as internal tester")

    # Make sure build 1 is in the group
    if not grp["attributes"].get("hasAccessToAllBuilds"):
        code, r = api("POST", f"/betaGroups/{gid}/relationships/builds", {"data": [{"type": "builds", "id": bid}]})
        print(f"assign build 1 to group HTTP {code}" + ("" if code in (200, 201, 204) else f" {json.dumps(r)[:300]}"))

    # Verify
    for i in range(12):
        code, g = api("GET", f"/betaGroups/{gid}")
        ga = g.get("data", {}).get("attributes", {})
        code, gb = api("GET", f"/betaGroups/{gid}/builds?limit=50")
        nums = [str(x["attributes"].get("version")) for x in gb.get("data", [])] if code == 200 else f"HTTP {code}"
        code, gt = api("GET", f"/betaGroups/{gid}/betaTesters?limit=50")
        ts = gt.get("data", []) if code == 200 else []
        tdesc = ", ".join(f"{t['attributes'].get('firstName','')} {t['attributes'].get('lastName','')} {mask(t['attributes'].get('email'))} state={t['attributes'].get('state')} invite={t['attributes'].get('inviteType')}" for t in ts) or "(none)"
        code, bd = api("GET", f"/builds/{bid}/buildBetaDetail")
        bda = bd.get("data", {}).get("attributes", {})
        code, rev = api("GET", f"/builds/{bid}/betaAppReviewSubmission")
        print(f"verify {i}: group={ga.get('name')!r} internal={ga.get('isInternalGroup')} allBuilds={ga.get('hasAccessToAllBuilds')} "
              f"groupBuilds={nums} testers=[{tdesc}] internalBuildState={bda.get('internalBuildState')} "
              f"externalBuildState={bda.get('externalBuildState')} betaReviewSubmission={'none' if not rev.get('data') else 'EXISTS'}")
        if bda.get("internalBuildState") == "IN_BETA_TESTING" and ts and (nums == f"HTTP {code}" or "1" in nums or ga.get("hasAccessToAllBuilds")):
            if bda.get("internalBuildState") == "IN_BETA_TESTING":
                break
        time.sleep(10)

    code, infos = api("GET", f"/apps/{APP}/appStoreVersions?limit=10")
    if code == 200:
        print("app store versions: " + (", ".join(f"{v['attributes'].get('versionString')} state={v['attributes'].get('appStoreState')}" for v in infos.get("data", [])) or "(none)"))
    code, allg = api("GET", f"/apps/{APP}/betaGroups?limit=50")
    print("final groups for this app: " + ", ".join(f"{g['attributes'].get('name')!r} internal={g['attributes'].get('isInternalGroup')}" for g in allg.get("data", [])))

if __name__ == "__main__":
    main()
