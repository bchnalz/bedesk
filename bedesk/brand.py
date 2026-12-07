#!/usr/bin/env python3
"""Apply BeDesk branding and the preset server to a RustDesk checkout.

Run from the repository root after `git submodule update`:
    BEDESK_SERVER=host.or.ip BEDESK_KEY=base64key python3 bedesk/brand.py

Icons are already committed in res/ and flutter/; this script only changes
names and server settings that live in the hbb_common submodule or would
otherwise make the diff against upstream large.
"""
import os
import pathlib
import re
import sys

APP = "BeDesk"
ROOT = pathlib.Path(__file__).resolve().parent.parent


def edit(rel, pairs, required=True):
    p = ROOT / rel
    text = p.read_text(encoding="utf-8")
    for old, new in pairs:
        if isinstance(old, re.Pattern):
            text, n = old.subn(new, text)
        else:
            n = text.count(old)
            text = text.replace(old, new)
        if n == 0 and required:
            sys.exit(f"brand.py: '{getattr(old, 'pattern', old)}' not found in {rel}")
    p.write_text(text, encoding="utf-8")
    print(f"branded {rel}")


# Our server. The key is a public key, so it is safe to keep here; the
# BEDESK_SERVER / BEDESK_KEY repository secrets override these if set.
DEFAULT_SERVER = "139.190.110.131"
DEFAULT_KEY = "Q2YwZp3XWrJ+LZQ0USKfelRFZEs+UHH8X5UPcXXyNY8="
server = os.environ.get("BEDESK_SERVER", "").strip() or DEFAULT_SERVER
key = os.environ.get("BEDESK_KEY", "").strip() or DEFAULT_KEY

# Runtime app name, default server and its public key.
edit("libs/hbb_common/src/config.rs", [
    ('RwLock::new("RustDesk".to_owned())', f'RwLock::new("{APP}".to_owned())'),
    ('&["rs-ny.rustdesk.com"]', f'&["{server}"]'),
    (re.compile(r'pub const RS_PUB_KEY: &str = "[^"]*";'), f'pub const RS_PUB_KEY: &str = "{key}";'),
])

# Windows file metadata.
for cargo in ("Cargo.toml", "libs/portable/Cargo.toml"):
    edit(cargo, [
        ('description = "RustDesk Remote Desktop"', f'description = "{APP} Remote Desktop"'),
        ('ProductName = "RustDesk"', f'ProductName = "{APP}"'),
        ('FileDescription = "RustDesk Remote Desktop"', f'FileDescription = "{APP} Remote Desktop"'),
    ])
edit("flutter/windows/runner/Runner.rc", [
    ('"RustDesk Remote Desktop"', f'"{APP} Remote Desktop"'),
    ('"RustDesk"', f'"{APP}"'),
])
edit("flutter/windows/runner/main.cpp", [('L"RustDesk"', f'L"{APP}"')])

# Title of Windows message boxes (e.g. install errors).
edit("src/platform/windows.rs", [('"RustDesk Output"', f'"{APP} Output"')])

# Android launcher label.
edit("flutter/android/app/src/main/AndroidManifest.xml", [
    ('android:label="RustDesk"', f'android:label="{APP}"'),
    ('android:label="RustDesk Input"', f'android:label="{APP} Input"'),
])
edit("flutter/android/app/src/main/res/values/strings.xml", [("RustDesk", APP)])

# Android app ID (the Kotlin namespace stays; natives live in ffi.FFI).
edit("flutter/android/app/build.gradle", [
    ('applicationId "com.carriez.flutter_hbb"', 'applicationId "com.bedesk.app"'),
])

# UI text in every language: change only the translated value, never the
# lookup key, so every string is still found.
ENTRY = re.compile(r'^(\s*\("(?:[^"\\]|\\.)*",\s*)(.*)$')
for lang in sorted((ROOT / "src/lang").glob("*.rs")):
    lines = lang.read_text(encoding="utf-8").split("\n")
    for i, line in enumerate(lines):
        m = ENTRY.match(line)
        if m and "RustDesk" in m.group(2):
            lines[i] = m.group(1) + m.group(2).replace("RustDesk", APP)
    lang.write_text("\n".join(lines), encoding="utf-8")
print("branded src/lang/*.rs")

print(f"{APP} branding applied, server {server}")
