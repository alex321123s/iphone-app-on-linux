"""python3 release/test_release.py: update_source.py + validate_source.py on a fake .ipa (no SDK needed)."""
import json, os, plistlib, subprocess, sys, tempfile, unittest, zipfile

HERE = os.path.dirname(os.path.abspath(__file__))


def fake_ipa(path, ver, build):
    with zipfile.ZipFile(path, "w") as z:
        z.writestr("Payload/Hello.app/Info.plist", plistlib.dumps({
            "CFBundleIdentifier": "com.example.etc", "CFBundleShortVersionString": ver, "CFBundleVersion": build,
            "NSCameraUsageDescription": "camera"}))


def run(*a):
    return subprocess.run([sys.executable, "-I", *a], capture_output=True, text=True)


class Release(unittest.TestCase):
    def test_new_source_then_update(self):
        d = tempfile.mkdtemp(); src = os.path.join(d, "source.json"); base = "https://server.example.ts.net:8449/ios/"
        for ver, build in (("1.0.1", "2"), ("1.0.2", "3")):
            ipa = os.path.join(d, f"ETC-{ver}.ipa"); fake_ipa(ipa, ver, build)
            r = run(os.path.join(HERE, "update_source.py"), ipa, src, base, f"ETC-{ver}.ipa", ver, build, "note")
            self.assertEqual(r.returncode, 0, r.stderr)
        s = json.load(open(src))
        self.assertEqual([v["version"] for v in s["apps"][0]["versions"]], ["1.0.2", "1.0.1"])
        self.assertEqual(s["apps"][0]["appPermissions"]["privacy"], {"NSCameraUsageDescription": "camera"})
        r = run(os.path.join(HERE, "validate_source.py"), src)
        self.assertEqual(r.returncode, 0, r.stderr); self.assertIn("source OK", r.stdout)

    def test_refuses_wrong_version(self):
        d = tempfile.mkdtemp(); ipa = os.path.join(d, "x.ipa"); fake_ipa(ipa, "1.0.1", "2")
        r = run(os.path.join(HERE, "update_source.py"), ipa, os.path.join(d, "s.json"), "https://x/", "x.ipa", "1.0.9", "9", "n")
        self.assertNotEqual(r.returncode, 0); self.assertIn("not published", r.stderr)
        self.assertFalse(os.path.exists(os.path.join(d, "s.json")))


if __name__ == "__main__":
    unittest.main()
