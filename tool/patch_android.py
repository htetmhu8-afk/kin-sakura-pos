"""Run after `flutter create --platforms=android .` (CI does this).

- INTERNET permission in release builds (tablets talk to the main PC).
- Plain HTTP on the local network (the main PC has no TLS certificate).
- App name shown under the icon.
"""
from pathlib import Path

p = Path("android/app/src/main/AndroidManifest.xml")
s = p.read_text(encoding="utf-8")

if "android.permission.INTERNET" not in s:
    s = s.replace("<application", '<uses-permission android:name="android.permission.INTERNET"/>\n    <application', 1)
if "usesCleartextTraffic" not in s:
    s = s.replace("<application", '<application\n        android:usesCleartextTraffic="true"', 1)
s = s.replace('android:label="cafe_pos"', 'android:label="Café POS"')

p.write_text(s, encoding="utf-8")
print("AndroidManifest.xml patched")
