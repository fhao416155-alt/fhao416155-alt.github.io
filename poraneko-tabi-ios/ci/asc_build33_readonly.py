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
    with urllib.request.urlopen(req , timeout=60) as r:
        return json.loads(r.read())

apps = get("/apps?filter[bundleId]=com.fhao.poranekotabi&limit=10")["data"]
app = next(a for a in apps if a["attributes"]["bundleId"] == "com.fhao.poranekotabi")
print("APP", app["id"], app["attributes"]["name"], flush=True)
for attempt in range(60):
    data = get(f"/builds?filter[app]={app['id']}&filter[version]=38&include=preReleaseVersion,buildBetaDetail&limit=10")
    inc = {(x["type"], x["id"]): x for x in data.get("included", [])}
    found = [b for b in data["data"] if str(b["attributes"].get("version")) == "38"]
    if found:
        states = []
        betas = []
        for b in found:
            rel = b.get("relationships", {})
            def related(name):
                d = (rel.get(name) or {}).get("data") or {}
                return inc.get((d.get("type"), d.get("id")), {}).get("attributes", {})
            prv = related("preReleaseVersion")
            beta = related("buildBetaDetail")
            a = b["attributes"]
            states.append(a.get("processingState"))
            betas.append(beta.get("internalBuildState"))
            print(json.dumps({"id": b["id"], "build": a.get("version"), "version": prv.get("version"),
                "processingState": a.get("processingState"), "uploadedDate": a.get("uploadedDate"),
                "expired": a.get("expired"), "usesNonExemptEncryption": a.get("usesNonExemptEncryption"),
                "internalBuildState": beta.get("internalBuildState"),
                "externalBuildState": beta.get("externalBuildState")}, ensure_ascii=False), flush=True)
        if any(s in ("FAILED", "INVALID") for s in states) or (all(s == "VALID" for s in states) and all(b == "IN_BETA_TESTING" for b in betas)):
            sys.exit(0 if all(s == "VALID" for s in states) else 1)
    else:
        print("Build 38 not visible yet; attempt", attempt + 1, flush=True)
    time.sleep(30)
print("Timed out waiting for build 38 to finish processing.")
