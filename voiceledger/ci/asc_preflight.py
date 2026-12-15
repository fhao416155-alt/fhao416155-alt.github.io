#!/usr/bin/env python3
"""App Store Connect helper for 语音记账 (runs in CI with the API key from GitHub secrets).

  python3 ci/asc_preflight.py register   # App ID com.fhao.voiceledger + Time Sensitive Notifications capability. No fallback ID.
  python3 ci/asc_preflight.py record     # checks the App Store Connect app record exists (Apple's API can't create it)
  python3 ci/asc_preflight.py testflight # waits for the build, sets export compliance, ensures internal group 「自己」
                                         # and adds ASC_TESTER_EMAIL (workflow input; never committed) as internal tester

Never submits anything for App Review. Never adds external testers. Never prints key material; tester emails are masked.
"""
import json, os, sys, time, urllib.parse, urllib.request, urllib.error
import jwt  # PyJWT

KEY_ID = os.environ["ASC_KEY_ID"]; ISSUER = os.environ["ASC_ISSUER_ID"]
KEY = open(os.environ["ASC_KEY_PATH"]).read()
API = "https://api.appstoreconnect.apple.com/v1"
BUNDLE_ID = "com.fhao.voiceledger"
APP_NAME = "语音记账"
SKU = "voiceledger01"
GROUP = "自己"
TESTER_EMAIL = os.environ.get("ASC_TESTER_EMAIL", "").strip()
BUILD_NUMBER = os.environ.get("BUILD_NUMBER", "").strip()

def mask(e):
    if not e or "@" not in e: return "***"
    l, _, d = e.partition("@"); return f"{l[:2]}***@{d}"

def scrub(t):
    t = str(t)
    if TESTER_EMAIL:
        for x in (TESTER_EMAIL, TESTER_EMAIL.lower(), urllib.parse.quote(TESTER_EMAIL)):
            t = t.replace(x, "***")
    return t

def token():
    now = int(time.time())
    return jwt.encode({"iss": ISSUER, "iat": now, "exp": now + 900, "aud": "appstoreconnect-v1"},
                      KEY, algorithm="ES256", headers={"kid": KEY_ID, "typ": "JWT"})

class ApiError(Exception):
    def __init__(self, code, msg): super().__init__(f"HTTP {code}: {scrub(msg)[:800]}"); self.code = code; self.msg = scrub(msg)

def call(method, path, body=None):
    url = path if path.startswith("http") else API + path
    for attempt in range(4):
        req = urllib.request.Request(url, method=method,
                                     data=json.dumps(body).encode() if body is not None else None,
                                     headers={"Authorization": "Bearer " + token(), "Content-Type": "application/json"})
        try:
            with urllib.request.urlopen(req, timeout=120) as r:
                raw = r.read(); return json.loads(raw) if raw else {}
        except urllib.error.HTTPError as e:
            msg = e.read().decode(errors="replace")
            if e.code == 401:
                print("::error::401 = the API key is invalid: check ASC_KEY_ID / ASC_ISSUER_ID / ASC_KEY_P8 secrets.")
                sys.exit(1)
            if e.code in (429, 500, 502, 503) and attempt < 3:
                time.sleep(3 * (attempt + 1)); continue
            raise ApiError(e.code, msg)

def get_all(path):
    out, url = [], path
    while url:
        r = call("GET", url); out += r.get("data", []); url = (r.get("links") or {}).get("next")
    return out

def summary(lines):
    p = os.environ.get("GITHUB_STEP_SUMMARY")
    if p:
        with open(p, "a") as f: f.write(scrub("\n".join(lines)) + "\n")

def log(*a): print(scrub(" ".join(str(x) for x in a)), flush=True)

# ---------------------------------------------------------------- register
def register():
    data = call("GET", f"/bundleIds?filter[identifier]={BUNDLE_ID}&limit=200")["data"]
    got = [b for b in data if b["attributes"]["identifier"] == BUNDLE_ID and b["attributes"].get("platform") in ("IOS", "UNIVERSAL")]
    if got:
        bid = got[0]["id"]
        log(f"App ID {BUNDLE_ID} exists ({bid})")
    else:
        try:
            bid = call("POST", "/bundleIds", {"data": {"type": "bundleIds", "attributes": {
                "identifier": BUNDLE_ID, "name": "Voice Ledger", "platform": "IOS"}}})["data"]["id"]
            log(f"Registered App ID {BUNDLE_ID} ({bid})")
        except ApiError as e:
            print(f"::error::Could not register App ID {BUNDLE_ID}: {e}")
            summary([f"### ⛔ 无法注册 Bundle ID {BUNDLE_ID}", "", f"`{e.msg[:300]}`",
                     "", "这个 ID 可能已被别的开发者团队占用。本工作流不使用备用 ID，请人工确认后再跑。"])
            sys.exit(1)
    # Time Sensitive Notifications：备忘提醒突破专注模式/勿扰。
    # entitlement 在 ios/App/App/App.entitlements；App ID 上也要开 capability，
    # 否则 distribution profile 里没有该 entitlement，export 签名会失败。
    # API 开失败不中断构建（Xcode automatic signing + allowProvisioningUpdates
    # 也可能自动开），但明确打 warning，方便定位。
    try:
        caps = call("GET", f"/bundleIds/{bid}/bundleIdCapabilities?limit=200")["data"]
        have = [c["attributes"].get("capabilityType") for c in caps]
        if "USERNOTIFICATIONS_TIMESENSITIVE" in have:
            log("Time Sensitive Notifications capability already enabled on App ID")
        else:
            call("POST", "/bundleIdCapabilities", {"data": {"type": "bundleIdCapabilities",
                "attributes": {"capabilityType": "USERNOTIFICATIONS_TIMESENSITIVE"},
                "relationships": {"bundleId": {"data": {"type": "bundleIds", "id": bid}}}}})
            log("Enabled Time Sensitive Notifications capability on App ID")
    except ApiError as e:
        print(f"::warning::Could not enable Time Sensitive Notifications capability via ASC API: {e}")
        summary(["### ⚠️ Time Sensitive capability 未能通过 API 开启",
                 "", f"`{e.msg[:300]}`", "",
                 "若 export 签名因此失败，去 developer.apple.com → Identifiers → "
                 f"{BUNDLE_ID} 手动勾选 Time Sensitive Notifications 后重跑。"])

# ---------------------------------------------------------------- record
def find_app():
    apps = [a for a in call("GET", f"/apps?filter[bundleId]={BUNDLE_ID}")["data"] if a["attributes"]["bundleId"] == BUNDLE_ID]
    return apps[0] if apps else None

def record():
    a = find_app()
    if a:
        log(f"App record: {a['attributes']['name']} (Apple ID {a['id']}, primaryLocale={a['attributes'].get('primaryLocale')})"); return
    summary([
        f"### ⛔ App Store Connect 里还没有「{APP_NAME}」这个 App 记录（{BUNDLE_ID}）",
        "苹果的 API 不能自动建 App 记录，需要在网页上手动建一次，然后重新运行本工作流：",
        "appstoreconnect.apple.com → App（Apps）→ 左上「＋」→ 新建 App（New App）",
        "",
        "| 字段 Field | 填写 Value |", "|---|---|",
        "| 平台 Platforms | iOS |",
        f"| 名称 Name | {APP_NAME} |",
        "| 主要语言 Primary Language | 简体中文 Chinese (Simplified) |",
        f"| 套装 ID Bundle ID | {BUNDLE_ID} |",
        f"| SKU | {SKU} |",
        "| 用户访问权限 User Access | 完全访问 Full Access |",
    ])
    print(f"::error::App Store Connect 没有 {BUNDLE_ID} 的 App 记录。请新建 App：平台=iOS，名称={APP_NAME}，"
          f"主要语言=简体中文 Chinese (Simplified)，Bundle ID={BUNDLE_ID}，SKU={SKU}，用户访问=完全访问；建好后重新运行。")
    sys.exit(1)

# ---------------------------------------------------------------- testflight
def testflight():
    a = find_app()
    if not a: print("::error::No app record"); sys.exit(1)
    app_id = a["id"]; out = []
    # 1) wait for the build to finish processing
    b = None
    for i in range(60):  # up to ~30 min
        q = f"/builds?filter[app]={app_id}&sort=-uploadedDate&limit=5"
        if BUILD_NUMBER: q += f"&filter[version]={BUILD_NUMBER}"
        bs = call("GET", q)["data"]
        b = bs[0] if bs else None
        st = b["attributes"].get("processingState") if b else "NOT_FOUND"
        log(f"[{i}] build {BUILD_NUMBER or '(latest)'} processingState={st}")
        if st in ("VALID", "FAILED", "INVALID"): break
        time.sleep(30)
    if not b:
        print("::warning::Build not visible in App Store Connect yet; re-run with skip_build=true later."); sys.exit(1)
    ba = b["attributes"]; bid = b["id"]
    out.append(f"build {ba.get('version')} id={bid} processingState={ba.get('processingState')} uploaded={ba.get('uploadedDate')} expires={ba.get('expirationDate')}")
    if ba.get("processingState") != "VALID":
        log("\n".join(out)); print("::warning::Build not VALID yet; re-run with skip_build=true later."); sys.exit(1)
    # 2) export compliance (Info.plist already says ITSAppUsesNonExemptEncryption=false; this is a no-op then)
    if ba.get("usesNonExemptEncryption") is not False:
        try:
            call("PATCH", f"/builds/{bid}", {"data": {"type": "builds", "id": bid, "attributes": {"usesNonExemptEncryption": False}}})
            out.append("set usesNonExemptEncryption=false")
        except ApiError as e:
            out.append(f"export compliance PATCH: {e}")
    # 3) internal group 「自己」 (hasAccessToAllBuilds can only be set at creation)
    groups = get_all(f"/apps/{app_id}/betaGroups?limit=50")
    out.append("groups before: " + (", ".join(f"{g['attributes'].get('name')}(internal={g['attributes'].get('isInternalGroup')})" for g in groups) or "none"))
    grp = next((g for g in groups if g["attributes"].get("isInternalGroup") and g["attributes"].get("name") == GROUP), None)
    if not grp:
        grp = call("POST", "/betaGroups", {"data": {"type": "betaGroups", "attributes": {
            "name": GROUP, "isInternalGroup": True, "hasAccessToAllBuilds": True, "feedbackEnabled": True},
            "relationships": {"app": {"data": {"type": "apps", "id": app_id}}}}})["data"]
        out.append(f"created internal group {GROUP} id={grp['id']} hasAccessToAllBuilds={grp['attributes'].get('hasAccessToAllBuilds')}")
    else:
        out.append(f"internal group {GROUP} exists id={grp['id']} hasAccessToAllBuilds={grp['attributes'].get('hasAccessToAllBuilds')}")
    gid = grp["id"]
    # 4) internal tester (must be an App Store Connect user of this team)
    if TESTER_EMAIL:
        members = get_all(f"/betaGroups/{gid}/betaTesters?limit=50")
        if any((t["attributes"].get("email") or "").lower() == TESTER_EMAIL.lower() for t in members):
            out.append(f"tester {mask(TESTER_EMAIL)} already in group")
        else:
            users = get_all("/users?limit=200")
            u = next((x for x in users if (x["attributes"].get("email") or x["attributes"].get("username") or "").lower() == TESTER_EMAIL.lower()), None)
            first = (u or {}).get("attributes", {}).get("firstName") or "HAO"
            last = (u or {}).get("attributes", {}).get("lastName") or "FENG"
            out.append(f"ASC user match: {'yes' if u else 'NO (internal testers must be ASC users)'}")
            found = [t for t in (call("GET", "/betaTesters?filter[email]=" + urllib.parse.quote(TESTER_EMAIL) + "&limit=10").get("data") or [])
                     if (t["attributes"].get("email") or "").lower() == TESTER_EMAIL.lower()]
            added = False
            if found:
                try:
                    call("POST", f"/betaGroups/{gid}/relationships/betaTesters", {"data": [{"type": "betaTesters", "id": found[0]["id"]}]})
                    added = True; out.append(f"added existing betaTester {mask(TESTER_EMAIL)} to {GROUP}")
                except ApiError as e:
                    out.append(f"add-by-id failed ({e})")
            if not added:
                call("POST", "/betaTesters", {"data": {"type": "betaTesters", "attributes": {
                    "email": TESTER_EMAIL, "firstName": first, "lastName": last},
                    "relationships": {"betaGroups": {"data": [{"type": "betaGroups", "id": gid}]}}}})
                out.append(f"created/assigned betaTester {mask(TESTER_EMAIL)} in {GROUP}")
    else:
        # No email given: reuse the tester(s) of 小猫大乱斗's internal group 「自己」 (read-only there), add by id.
        src = [x for x in call("GET", "/apps?filter[bundleId]=com.fhao.maomaoshooter&limit=5")["data"]
               if x["attributes"]["bundleId"] == "com.fhao.maomaoshooter"]
        src_testers = []
        if src:
            for g in get_all(f"/apps/{src[0]['id']}/betaGroups?limit=50"):
                if g["attributes"].get("isInternalGroup") and g["attributes"].get("name") == GROUP:
                    src_testers += get_all(f"/betaGroups/{g['id']}/betaTesters?limit=50")
        have = {t["id"] for t in get_all(f"/betaGroups/{gid}/betaTesters?limit=50")}
        have_emails = {(t["attributes"].get("email") or "").lower() for t in get_all(f"/betaGroups/{gid}/betaTesters?limit=50")}
        n = 0
        for t in src_testers:
            ta = t["attributes"]; em = (ta.get("email") or "").strip()
            if t["id"] in have or em.lower() in have_emails: continue
            try:
                call("POST", f"/betaGroups/{gid}/relationships/betaTesters", {"data": [{"type": "betaTesters", "id": t["id"]}]})
                out.append(f"added tester {mask(em)} by id"); n += 1; continue
            except ApiError as e:
                out.append(f"add-by-id {mask(em)}: HTTP {e.code}; trying POST /betaTesters")
            if not em:
                out.append("source tester has no email; skipped"); continue
            try:
                call("POST", "/betaTesters", {"data": {"type": "betaTesters", "attributes": {
                    "email": em, "firstName": ta.get("firstName") or "HAO", "lastName": ta.get("lastName") or "FENG"},
                    "relationships": {"betaGroups": {"data": [{"type": "betaGroups", "id": gid}]}}}})
                out.append(f"created/assigned betaTester {mask(em)} in {GROUP}"); n += 1
            except ApiError as e:
                out.append(f"POST /betaTesters {mask(em)} failed: {str(e).replace(em, '***')[:400]}")
        out.append(f"copied {n} tester(s) from 小猫大乱斗 group {GROUP} (found {len(src_testers)})")
    members = get_all(f"/betaGroups/{gid}/betaTesters?limit=50")
    out.append(f"{GROUP} testers: " + (", ".join(mask(t["attributes"].get("email")) + f" state={t['attributes'].get('state')}" for t in members) or "(none)"))
    # 5) make sure the build is in the group (no-op with hasAccessToAllBuilds) and report state
    try:
        call("POST", f"/betaGroups/{gid}/relationships/builds", {"data": [{"type": "builds", "id": bid}]})
    except ApiError as e:
        out.append(f"group/builds: {e}")
    state = None
    for i in range(20):
        d = (call("GET", f"/builds/{bid}/buildBetaDetail").get("data") or {}).get("attributes") or {}
        state = d.get("internalBuildState")
        if state == "IN_BETA_TESTING" or state in ("EXPIRED", "PROCESSING_EXCEPTION"): break
        time.sleep(10)
    out.append(f"internalBuildState={state}")
    log("\n".join(out))
    summary(["### TestFlight（内部测试，未提交审核）", ""] + [f"- {x}" for x in out])

if __name__ == "__main__":
    {"register": register, "record": record, "testflight": testflight}[sys.argv[1] if len(sys.argv) > 1 else "register"]()
