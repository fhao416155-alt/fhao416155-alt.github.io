#!/usr/bin/env python3
"""READ-ONLY App Store Connect / TestFlight status check for ぽらねこ旅 (com.fhao.poranekotabi).
Only HTTP GET requests are issued. Never prints key material or tester emails."""
import json, os, sys, time, urllib.request, urllib.error
from datetime import datetime, timezone, timedelta
import jwt

KEY_ID = os.environ["ASC_KEY_ID"]
ISSUER = os.environ["ASC_ISSUER_ID"]
KEY = open(os.environ["ASC_KEY_PATH"]).read()
API = "https://api.appstoreconnect.apple.com/v1"
BUNDLE = "com.fhao.poranekotabi"
CST = timezone(timedelta(hours=8))

def token():
    now = int(time.time())
    return jwt.encode({"iss": ISSUER, "iat": now, "exp": now + 900, "aud": "appstoreconnect-v1"},
                      KEY, algorithm="ES256", headers={"kid": KEY_ID, "typ": "JWT"})

def get(path):
    req = urllib.request.Request(API + path, method="GET",
        headers={"Authorization": "Bearer " + token(), "Content-Type": "application/json"})
    try:
        with urllib.request.urlopen(req) as r:
            return 200, json.loads(r.read() or b"{}")
    except urllib.error.HTTPError as e:
        return e.code, {"error": e.read().decode(errors="replace")[:500]}

def cst(iso):
    if not iso:
        return None
    dt = datetime.fromisoformat(iso.replace("Z", "+00:00"))
    if dt.tzinfo is None:
        dt = dt.replace(tzinfo=timezone.utc)
    return dt.astimezone(CST).strftime("%Y-%m-%d %H:%M 北京时间")

def main():
    code, apps = get(f"/apps?filter[bundleId]={BUNDLE}&limit=10")
    apps = [a for a in apps.get("data", []) if a["attributes"]["bundleId"] == BUNDLE]
    if code != 200 or not apps:
        print(f"apps lookup HTTP {code}: {json.dumps(apps)[:400]}"); sys.exit(1)
    app = apps[0]; aid = app["id"]; a = app["attributes"]
    print(f"APP id={aid} name={a.get('name')!r} bundleId={a.get('bundleId')} sku={a.get('sku')} primaryLocale={a.get('primaryLocale')}")

    # Display names per locale
    code, infos = get(f"/apps/{aid}/appInfos?limit=10")
    print(f"appInfos HTTP {code}")
    for info in infos.get("data", []) if code == 200 else []:
        c2, locs = get(f"/appInfos/{info['id']}/appInfoLocalizations?limit=50")
        for l in locs.get("data", []) if c2 == 200 else []:
            la = l["attributes"]
            print(f"  appInfo state={info['attributes'].get('appStoreState') or info['attributes'].get('state')} locale={la.get('locale')} name={la.get('name')!r} subtitle={la.get('subtitle')!r}")

    # Builds
    code, builds = get(f"/builds?filter[app]={aid}&limit=50&include=preReleaseVersion,buildBetaDetail")
    print(f"builds HTTP {code} count={len(builds.get('data', []))}")
    inc = {(x["type"], x["id"]): x for x in builds.get("included", [])}
    target = []
    for b in builds.get("data", []) if code == 200 else []:
        ba = b["attributes"]
        rel = b.get("relationships", {})
        prv = (rel.get("preReleaseVersion") or {}).get("data") or {}
        prva = (inc.get(("preReleaseVersions", prv.get("id"))) or {}).get("attributes", {})
        print(f"BUILD id={b['id']} buildNumber={ba.get('version')} marketingVersion={prva.get('version')} platform={prva.get('platform')} "
              f"processingState={ba.get('processingState')} expired={ba.get('expired')} usesNonExemptEncryption={ba.get('usesNonExemptEncryption')} "
              f"minOs={ba.get('minOsVersion')} uploaded={cst(ba.get('uploadedDate'))} expires={cst(ba.get('expirationDate'))}")
        if str(ba.get("version")) == "1":
            target.append(b)

    for b in target:
        bid = b["id"]
        code, d = get(f"/builds/{bid}/buildBetaDetail")
        if code == 200:
            da = d["data"]["attributes"]
            print(f"buildBetaDetail build1: internalBuildState={da.get('internalBuildState')} externalBuildState={da.get('externalBuildState')} autoNotifyEnabled={da.get('autoNotifyEnabled')}")
        else:
            print(f"buildBetaDetail HTTP {code}: {json.dumps(d)[:300]}")
        code, d = get(f"/builds/{bid}/betaAppReviewSubmission")
        print(f"betaAppReviewSubmission build1 HTTP {code}: " + (json.dumps((d.get('data') or {}).get('attributes')) if code == 200 else json.dumps(d)[:200]))
        code, d = get(f"/builds/{bid}/buildBundles?limit=10")
        if code == 200:
            for bb in d.get("data", []):
                bba = bb["attributes"]
                print(f"  buildBundle id={bb['id']} type={bba.get('bundleType')} includesSymbols={bba.get('includesSymbols')} platform={bba.get('platform')}")
                c3, bd = get(f"/buildBundles/{bb['id']}/buildBundleFileSizes")
        else:
            print(f"buildBundles HTTP {code}")
        code, d = get(f"/builds/{bid}/betaTesters?limit=200")
        print(f"build1 individual betaTesters HTTP {code} count={len(d.get('data', [])) if code == 200 else 'n/a'}")

    target_ids = {b["id"] for b in target}

    # Groups
    code, groups = get(f"/apps/{aid}/betaGroups?limit=200")
    print(f"betaGroups HTTP {code} count={len(groups.get('data', [])) if code == 200 else 'n/a'}")
    for g in groups.get("data", []) if code == 200 else []:
        ga = g["attributes"]; gid = g["id"]
        c2, gb = get(f"/betaGroups/{gid}/builds?limit=200")
        ids = [x["id"] for x in gb.get("data", [])] if c2 == 200 else []
        nums = [str(x["attributes"].get("version")) for x in gb.get("data", [])] if c2 == 200 else []
        c3, gt = get(f"/betaGroups/{gid}/betaTesters?limit=200")
        tcount = len(gt.get("data", [])) if c3 == 200 else "n/a"
        states = {}
        if c3 == 200:
            for t in gt.get("data", []):
                s = (t.get("attributes") or {}).get("state")
                states[str(s)] = states.get(str(s), 0) + 1
        print(f"GROUP name={ga.get('name')!r} id={gid} internal={ga.get('isInternalGroup')} publicLink={ga.get('publicLinkEnabled')} "
              f"hasAccessToAllBuilds={ga.get('hasAccessToAllBuilds')} created={cst(ga.get('createdDate'))} "
              f"| builds HTTP {c2} buildNumbers={nums} containsBuild1={bool(target_ids & set(ids))} "
              f"| testers HTTP {c3} testerCount={tcount} testerStates={states}")

    # Team users (internal testers are ASC users) - count + roles only, no emails/names
    code, users = get("/users?limit=200")
    if code == 200:
        print(f"ASC users HTTP 200 count={len(users.get('data', []))}")
        for u in users.get("data", []):
            ua = u["attributes"]
            c2, vis = get(f"/users/{u['id']}/visibleApps?limit=200")
            vis_ids = [x["id"] for x in vis.get("data", [])] if c2 == 200 else []
            print(f"  user roles={ua.get('roles')} allAppsVisible={ua.get('allAppsVisible')} provisioningAllowed={ua.get('provisioningAllowed')} "
                  f"visibleAppsHTTP={c2} seesPoranekoApp={(aid in vis_ids) if c2 == 200 else 'n/a'}")
    else:
        print(f"ASC users HTTP {code}: {json.dumps(users)[:200]}")

    code, d = get(f"/betaGroups?filter[app]={aid}&limit=200")
    print(f"betaGroups?filter[app] HTTP {code} count={len(d.get('data', [])) if code == 200 else 'n/a'}")
    for g in d.get("data", []) if code == 200 else []:
        print(f"  group {g['attributes'].get('name')!r} internal={g['attributes'].get('isInternalGroup')}")
    code, d = get(f"/betaTesters?filter[apps]={aid}&limit=200")
    print(f"app betaTesters HTTP {code} count={len(d.get('data', [])) if code == 200 else 'n/a'}")
    code, d = get("/betaGroups?limit=200&include=app")
    print(f"ALL team betaGroups HTTP {code} count={len(d.get('data', [])) if code == 200 else 'n/a'}")
    for g in d.get("data", []) if code == 200 else []:
        ga = g["attributes"]; gid = g["id"]
        ap = ((g.get("relationships", {}).get("app") or {}).get("data") or {})
        c3, gt = get(f"/betaGroups/{gid}/betaTesters?limit=200")
        print(f"  team group name={ga.get('name')!r} internal={ga.get('isInternalGroup')} appId={ap.get('id')} testerCount={len(gt.get('data', [])) if c3 == 200 else 'n/a'}")
    for b in target:
        code, d = get(f"/builds/{b['id']}/betaGroups")
        print(f"build1 betaGroups relationship HTTP {code} count={len(d.get('data', []) or []) if code == 200 else 'n/a'}")

if __name__ == "__main__":
    main()
