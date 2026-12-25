#!/bin/bash
# Builds Pilot.app, signs it with a stable local certificate (so Accessibility permission survives
# rebuilds), installs it to ~/Applications and launches it.
#   app/build.sh                build, install, launch
#   app/build.sh --no-launch    build and install
#   app/build.sh --no-install   build app/build/Pilot.app and stop: the installed app isn't touched
#   app/build.sh --zip          build app/build/Pilot-2.0.zip for a release: nothing in it points at this Mac
#   app/build.sh --ad-hoc       sign without a certificate or keychain (CI). Permissions won't survive a rebuild
set -euo pipefail
LAUNCH=1 INSTALL=1 ADHOC=0 ZIP=0
VERSION=2.0
for arg in "$@"; do
  case "$arg" in
    --no-launch) LAUNCH=0 ;;
    --no-install) INSTALL=0 ;;
    --ad-hoc) ADHOC=1 ;;
    --zip) ZIP=1 INSTALL=0 ;;
    *) echo "Unknown option $arg" >&2; exit 2 ;;
  esac
done
cd "$(dirname "$0")"
REPO="$(cd .. && pwd)"
APP="build/Pilot.app"
DEST="$HOME/Applications/Pilot.app"
IDENTITY="Pilot Local Signing"
KEYCHAIN="$HOME/Library/Keychains/pilot-signing.keychain-db"
KC_PASS="pilot"   # only protects a self-signed cert used to sign this app on this Mac

# 1. One-time: a self-signed code-signing certificate in its own keychain (no password prompts).
if [ $ADHOC = 0 ]; then
  if ! security find-certificate -c "$IDENTITY" "$KEYCHAIN" >/dev/null 2>&1; then
    echo "Creating signing certificate '$IDENTITY' (one time)…"
    TMP="$(mktemp -d)"
    cat > "$TMP/cert.cnf" <<EOF
[req]
distinguished_name = dn
x509_extensions = ext
prompt = no
[dn]
CN = $IDENTITY
[ext]
basicConstraints = critical,CA:false
keyUsage = critical,digitalSignature
extendedKeyUsage = critical,codeSigning
EOF
    /usr/bin/openssl req -x509 -newkey rsa:2048 -nodes -days 3650 -config "$TMP/cert.cnf" \
      -keyout "$TMP/key.pem" -out "$TMP/cert.pem" 2>/dev/null
    /usr/bin/openssl pkcs12 -export -inkey "$TMP/key.pem" -in "$TMP/cert.pem" -out "$TMP/cert.p12" -passout pass:"$KC_PASS"
    [ -f "$KEYCHAIN" ] || security create-keychain -p "$KC_PASS" "$KEYCHAIN"
    security unlock-keychain -p "$KC_PASS" "$KEYCHAIN"
    security set-keychain-settings "$KEYCHAIN"   # no auto-lock
    security import "$TMP/cert.p12" -k "$KEYCHAIN" -P "$KC_PASS" -T /usr/bin/codesign >/dev/null
    security set-key-partition-list -S apple-tool:,apple:,codesign: -s -k "$KC_PASS" "$KEYCHAIN" >/dev/null
    rm -rf "$TMP"
  fi
  security unlock-keychain -p "$KC_PASS" "$KEYCHAIN"
  # codesign only finds identities in keychains on the search list
  if ! security list-keychains -d user | grep -q pilot-signing; then
    security list-keychains -d user -s $(security list-keychains -d user | tr -d '"') "$KEYCHAIN"
  fi
fi

# 2. Build and check the Brain.
swift build -c release --product Pilot
swift build -c release --product BrainCheck
.build/release/BrainCheck "$REPO/commands/commands.json"

# 3. Assemble the app bundle.
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp .build/release/Pilot "$APP/Contents/MacOS/Pilot"
# Built from a checkout, Pilot reads the checkout's commands.json. A release has only the copy inside the app.
COMMANDS_KEY="<key>PilotCommandsPath</key><string>$REPO/commands/commands.json</string>"
if [ $ZIP = 1 ]; then COMMANDS_KEY=""; strip -S -x "$APP/Contents/MacOS/Pilot"; fi
cp "$REPO/commands/commands.json" "$APP/Contents/Resources/commands.json"
cp Resources/AppIcon.icns "$APP/Contents/Resources/"   # from web: npm run app-icon
cp Resources/Fonts/Commissioner.ttf "$APP/Contents/Resources/"
cp Resources/Fonts/OFL.txt "$APP/Contents/Resources/Commissioner-OFL.txt"
cat > "$APP/Contents/Info.plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleIdentifier</key><string>dev.jsurya.pilot</string>
  <key>CFBundleName</key><string>Pilot</string>
  <key>CFBundleDisplayName</key><string>Pilot</string>
  <key>CFBundleExecutable</key><string>Pilot</string>
  <key>CFBundleIconFile</key><string>AppIcon</string>
  <key>CFBundleIconName</key><string>AppIcon</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>$VERSION</string>
  <key>CFBundleVersion</key><string>$(date +%Y%m%d%H%M)</string>
  <key>LSMinimumSystemVersion</key><string>13.0</string>
  <key>LSUIElement</key><true/>
  <key>NSHighResolutionCapable</key><true/>
  $COMMANDS_KEY
  <key>NSAppleEventsUsageDescription</key><string>Pilot plays the song you ask for from your Music library ("Pilot, play Florida on Apple Music").</string>
  <key>NSMicrophoneUsageDescription</key><string>Pilot listens for the word "Pilot" so it can start Wispr Flow without a key, only while you switch it on.</string>
  <key>NSSpeechRecognitionUsageDescription</key><string>Pilot recognises the word "Pilot" on this Mac, offline, to start Wispr Flow.</string>
</dict>
</plist>
EOF
if [ $ADHOC = 1 ]; then
  codesign --force --sign - --identifier dev.jsurya.pilot "$APP"
else
  codesign --force --sign "$IDENTITY" --keychain "$KEYCHAIN" --identifier dev.jsurya.pilot "$APP"
fi
if [ $ZIP = 1 ]; then
  if grep -rqF "$HOME" "$APP"; then echo "The app contains a path from this Mac:"; grep -rlF "$HOME" "$APP"; exit 1; fi
  rm -f "build/Pilot-$VERSION.zip"
  ditto -c -k --keepParent "$APP" "build/Pilot-$VERSION.zip"
  echo "Built $PWD/build/Pilot-$VERSION.zip"
  exit 0
fi
if [ $INSTALL = 0 ]; then echo "Built $PWD/$APP"; exit 0; fi

# 4. Install and (re)launch.
pkill -x Pilot 2>/dev/null && sleep 0.5 || true
mkdir -p "$HOME/Applications"
rm -rf "$DEST"
cp -R "$APP" "$DEST"
touch "$DEST"   # nudge Finder/Dock to pick up a changed icon
echo "Installed $DEST"
[ $LAUNCH = 0 ] || open "$DEST"
