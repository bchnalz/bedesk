# BeDesk

BeDesk is a branded build of [RustDesk](https://github.com/rustdesk/rustdesk)
(AGPL-3.0) that connects to our own server out of the box.

## What is changed from RustDesk

- Icons in `res/`, `flutter/assets/icon.svg`, `flutter/windows/runner/resources/`,
  `flutter/macos/Runner/AppIcon.icns` and the Android `mipmap-*` folders.
- `bedesk/brand.py` runs during the build. It sets the app name to BeDesk,
  presets our server and key, and renames RustDesk in the UI text.
- `.github/workflows/flutter-build.yml` runs `brand.py` and skips platforms we
  don't ship (iOS, Sciter, RISC-V, Flatpak).
- The desktop look: `flutter/lib/common/piksel.dart` (colours and pixel widgets)
  and `tema_piksel.dart` (theme), used by the home, connection and connection
  manager pages. Desktop has this one look only; Android keeps RustDesk's.
- The typeface is Sofia Sans Semi Condensed, Copyright 2019 The Sofia Sans
  Project Authors (https://github.com/lettersoup/Sofia-Sans), SIL Open Font
  License 1.1 (https://openfontlicense.org).
- Because the app name isn't "RustDesk", the app never offers RustDesk updates.

## Build

1. Set the `BEDESK_SERVER` and `BEDESK_KEY` repository secrets (Settings >
   Secrets and variables > Actions). The build stops if either is missing.
2. Actions > BeDesk Build > Run workflow.
3. Installers appear under Releases > `bedesk` when the run finishes.

## Server

On the always-on Windows PC, run `bedesk/server/setup-server.ps1` in
PowerShell as Administrator. It installs the server to start with Windows (two Scheduled Tasks),
opens the firewall and prints the key. Forward TCP 21115-21117 and UDP 21116
on the router to that PC.
