import json, os, sys, time, urllib.request, urllib.error
import jwt

KEY = open(os.environ["ASC_KEY_PATH"]).read()
def get(path):
    now = int(time.time())
    token = jwt.encode({"iss": os.environ["ASC_ISSUER_ID"], "iat": now, "exp": now + 900,
                        "aud": "appstoreconnect-v1"}, KEY, algorithm="ES256",
                       headers={"kid": os.environ["ASC_KEY_ID"], "typ": "JWT"})
    req = urllib.request.Request("https://api.appstoreconnect.apple.com/v1" + path,
                                 method="GET", headers={"Authorization": "Bearer " + token})
    with urllib.request.urlopen(req, timeout=60) as r:
        return json.loads(r.read())

apps = get("/apps?filter[bundleId]=com.fhao.poranekotabi&limit=10")["data"]
app = next(a for a in apps if a["attributes"]["bundleId"] == "com.fhao.poranekotabi")
print("APP", app["id"], app["attributes"]["name"], flush=True)
print("PRIMARY_LOCALE", app["attributes"].get("primaryLocale"), flush=True)
for info in get(f"/apps/{app['id']}/appInfos?limit=10")["data"]:
    for loc in get(f"/appInfos/{info['id']}/appInfoLocalizations?limit=50")["data"]:
        la = loc["attributes"]
        print("STORE_NAME", json.dumps({"locale": la.get("locale"), "name": la.get("name"), "subtitle": la.get("subtitle")}, ensure_ascii=False), flush=True)
sys.exit(0)

for attempt in range(60):
    data = get(f"/builds?filter[app]={app['id']}&filter[version]=36&include=preReleaseVersion,buildBetaDetail&limit=10")
    inc = {(x["type"], x["id"]): x for x in data.get("included", [])}
    found = [b for b in data["data"] if str(b["attributes"].get("version")) == "36"]
    if found:
        states = []
        for b in found:
            rel = b.get("relationships", {})
            def related(name):
                d = (rel.get(name) or {}).get("data") or {}
                return inc.get((d.get("type"), d.get("id")), {}).get("attributes", {})
            prv = related("preReleaseVersion")
            beta = related("buildBetaDetail")
            a = b["attributes"]
            states.append(a.get("processingState"))
            print(json.dumps({"id": b["id"], "build": a.get("version"), "version": prv.get("version"),
                "processingState": a.get("processingState"), "uploadedDate": a.get("uploadedDate"),
                "expired": a.get("expired"), "usesNonExemptEncryption": a.get("usesNonExemptEncryption"),
                "internalBuildState": beta.get("internalBuildState"),
                "externalBuildState": beta.get("externalBuildState")}, ensure_ascii=False), flush=True)
        if all(s in ("VALID", "FAILED", "INVALID") for s in states):
            sys.exit(0 if all(s == "VALID" for s in states) else 1)
    else:
        print("Build 36 not visible yet; attempt", attempt + 1, flush=True)
    time.sleep(30)
print("Timed out waiting for build 36 to finish processing.")
