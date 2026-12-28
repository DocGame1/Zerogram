#!/bin/bash
# Package a phone build for subsequent signing. No certificate/profile/API secrets on CI.
set -euo pipefail
umask 077
cd "$(dirname "$0")/../.."
[[ "$(uname -s)" == Darwin && "$(uname -m)" == arm64 ]] || { echo "Apple Silicon macOS runner required"; exit 2; }
[[ "$(git -C upstream rev-parse HEAD)" == "$(cat swiftgram.ref)" ]] || { echo "Upstream ref mismatch"; exit 2; }
required=$(python3 -c 'import json; print(json.load(open("upstream/versions.json"))["xcode"])')
export DEVELOPER_DIR="/Applications/Xcode_$required.app/Contents/Developer"
test -d "$DEVELOPER_DIR"
test "$(xcodebuild -version | head -n 1)" = "Xcode $required"
python3 verify.py upstream
git -C upstream submodule update --init --recursive --jobs 4
python3 tools/gbox/prepare.py upstream upstream/gbox-config.json
(
    cd upstream
    python3 -u build-system/Make/Make.py build --configurationPath=gbox-config.json \
        --xcodeManagedCodesigning --disableProvisioningProfiles \
        --configuration=release_arm64 --buildNumber="${BUILD_NUMBER:-135101}"
)
mkdir -p output
python3 - <<'PY'
import pathlib, shutil, sys, zipfile
sys.path.insert(0, "tools/gbox")
from configure_ipa import app_info
source = pathlib.Path("upstream/bazel-bin/Telegram/Swiftgram.ipa")
with zipfile.ZipFile(source) as archive:
    path, info = app_info(archive)
    names = archive.namelist()
    if any(p.endswith("/embedded.mobileprovision") for p in names):
        raise SystemExit("Unexpected embedded provisioning profile")
    if "ZerogramAPIID" in info or "ZerogramAPIHash" in info:
        raise SystemExit("Unexpected personal credentials")
    main = path.rsplit("/", 1)[0] + "/" + info["CFBundleExecutable"]
    if main not in names:
        raise SystemExit("Missing app executable")
destination = pathlib.Path("output/Zerogram-0.1-unsigned.ipa")
with source.open("rb") as src, destination.open("xb") as dst:
    shutil.copyfileobj(src, dst)
print("Unsigned iPhone IPA packaged; configure own API credentials and sign locally.")
PY
