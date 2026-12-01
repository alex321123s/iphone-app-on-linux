"""update_source.py IPA SOURCE BASE IPANAME VERSION BUILD NOTE — prepend a version to the SideStore source."""
import json, os, sys, zipfile, plistlib, datetime
SOURCE_NAME = os.environ.get("SOURCE_NAME", "My Apps")
DEVELOPER = os.environ.get("DEVELOPER_NAME", "Me")
SOURCE_ID = os.environ.get("SOURCE_ID", "com.example.source")
DESCRIPTION = os.environ.get("APP_DESCRIPTION", "A tile launcher for pages on your own server.")
ipa, src, base, name, ver, build, note = sys.argv[1:]
z = zipfile.ZipFile(ipa)
info = [n for n in z.namelist() if n.count('/') == 2 and n.endswith('.app/Info.plist')][0]
p = plistlib.loads(z.read(info))
if (p.get("CFBundleShortVersionString"), p.get("CFBundleVersion")) != (ver, build):
    sys.exit(f"ipa has {p.get('CFBundleShortVersionString')} ({p.get('CFBundleVersion')}), expected {ver} ({build}) - not published")
privacy = {k: v for k, v in p.items() if k.endswith("UsageDescription")}
if os.path.exists(src):
    s = json.load(open(src))
else:
    s = {"name": SOURCE_NAME, "identifier": SOURCE_ID, "sourceURL": base + "source.json",
         "subtitle": "Own iPhone apps, built on Linux", "iconURL": base + "icon.png", "tintColor": "#111111",
         "website": base, "apps": [{
             "name": "ETC", "bundleIdentifier": p["CFBundleIdentifier"], "developerName": DEVELOPER,
             "subtitle": "Tiles from your own server", "localizedDescription": DESCRIPTION,
             "iconURL": base + "icon.png", "tintColor": "#111111", "category": "utilities",
             "appPermissions": {"entitlements": [], "privacy": {}}, "versions": []}], "news": []}
s["sourceURL"] = base + "source.json"; s["iconURL"] = base + "icon.png"
app = s["apps"][0]
app["name"] = "ETC"
assert app["bundleIdentifier"] == p["CFBundleIdentifier"], "bundle ID changed"
app["iconURL"] = base + "icon.png"
app["appPermissions"]["privacy"] = privacy
v = {"version": ver, "buildVersion": build, "date": datetime.date.today().isoformat(),
     "localizedDescription": note, "downloadURL": base + name, "size": os.path.getsize(ipa),
     "minOSVersion": p.get("MinimumOSVersion", "17.0")}
app["versions"] = [v] + [x for x in app["versions"] if x["version"] != ver][:4]
# older entries point to files we delete after 5 releases; keep URLs consistent with base
for x in app["versions"]:
    x["downloadURL"] = base + os.path.basename(x["downloadURL"])
tmp = src + ".tmp"; json.dump(s, open(tmp, "w"), indent=2, ensure_ascii=False); os.replace(tmp, src)
print(f"source.json: ETC {ver} ({build}), {v['size']} bytes")
