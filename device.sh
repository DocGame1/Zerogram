#!/bin/bash
# Run on a trusted macOS worker with the signing identity already in Keychain.
# Usage: bash device.sh /absolute/config.json /absolute/signing /absolute/new.ipa
# signing/ contains profiles/*.mobileprovision and certs/. Never commit secrets.
set -euo pipefail
umask 077
cd "$(dirname "$0")"
[[ $# == 3 && $1 == /* && $2 == /* && $3 == /*.ipa ]] || { echo "Expected absolute config, signing directory and IPA paths"; exit 2; }
[[ ! -e "$3" && -d "$2/profiles" && -d "$2/certs" && -f "$1" ]] || { echo "Check signing inputs and use a new output file"; exit 2; }
[[ "$(git -C upstream rev-parse HEAD)" == "$(cat swiftgram.ref)" ]] || exit 1
python3 - "$1" "$2" <<'PY'
import json, pathlib, plistlib, re, subprocess, sys
config = json.load(open(sys.argv[1]))
if not re.fullmatch(r"[1-9][0-9]*", str(config["api_id"])) or not re.fullmatch(r"[a-fA-F0-9]{32}",config["api_hash"]) or not int(config["api_hash"],16):
    sys.exit("Provide your own Telegram API credentials")
if config["bundle_id"] != "app.doc.zerogram":
    sys.exit("Expected app.doc.zerogram")
for profile in (pathlib.Path(sys.argv[2])/"profiles").glob("*.mobileprovision"):
    data = subprocess.check_output(["security","cms","-D","-i",str(profile)])
    ent = plistlib.loads(data)["Entitlements"]
    if ent.get("application-identifier")==config["team_id"]+"."+config["bundle_id"] and ent.get("aps-environment"):
        break
else:
    sys.exit("Swiftgram requires an exact app profile with aps-environment")
PY
python3 verify.py upstream
(
  cd upstream
  git submodule update --init --recursive --jobs 6
  python3 build-system/Make/Make.py build --configurationPath="$1" \
    --codesigningInformationPath="$2" --configuration=release_arm64 \
    --disableExtensions --buildNumber="${BUILD_NUMBER:-135101}"
)
python3 - "$3" <<'PY'
import plistlib, re, shutil, sys, zipfile
path = "upstream/bazel-bin/Telegram/Swiftgram.ipa"
with zipfile.ZipFile(path) as archive:
    [entry] = [p for p in archive.namelist() if re.fullmatch(r"Payload/[^/]+\.app/Info\.plist",p)]
    info = plistlib.loads(archive.read(entry))
    if (info["CFBundleIdentifier"]!="app.doc.zerogram" or info["CFBundleDisplayName"]!="Zerogram"
            or "iPhoneOS" not in info["CFBundleSupportedPlatforms"]):
        sys.exit("Unexpected device build")
with open(path,"rb") as src, open(sys.argv[1],"xb") as dst:
    shutil.copyfileobj(src,dst)
PY
