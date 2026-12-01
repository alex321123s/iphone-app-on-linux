"""validate_source.py FILE|- — checks a SideStore/AltStore source against the AltStore source format."""
import json, sys
s = json.load(sys.stdin if sys.argv[1] == "-" else open(sys.argv[1]))
err = []
for k in ("name", "identifier", "sourceURL", "apps"):
    if k not in s: err.append(f"top: missing {k}")
for a in s.get("apps", []):
    for k in ("name", "bundleIdentifier", "developerName", "localizedDescription", "iconURL", "versions", "appPermissions"):
        if k not in a: err.append(f"app: missing {k}")
    if not isinstance(a.get("appPermissions", {}).get("entitlements"), list): err.append("appPermissions.entitlements not a list")
    if not isinstance(a.get("appPermissions", {}).get("privacy"), dict): err.append("appPermissions.privacy not a dict")
    if not a.get("versions"): err.append("app: no versions")
    for v in a.get("versions", []):
        for k in ("version", "buildVersion", "date", "downloadURL", "size"):
            if k not in v: err.append(f"version {v.get('version')}: missing {k}")
        if not isinstance(v.get("size"), int): err.append("size not int")
        if not str(v.get("downloadURL", "")).startswith("https://"): err.append("downloadURL not https")
if err: sys.exit("INVALID: " + "; ".join(err))
a = s["apps"][0]["versions"][0]
print(f"source OK: {s['name']} / {s['apps'][0]['name']} {a['version']} ({a['buildVersion']}) -> {a['downloadURL']}")
