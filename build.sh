set -euo pipefail
sdk=$(xcrun --sdk iphoneos --show-sdk-path)
app=Payload/ZeroStudio.app
mkdir -p "$app"
cp Info.plist "$app/"
xcrun --sdk iphoneos swiftc -sdk "$sdk" -target arm64-apple-ios16.0 -swift-version 5 -parse-as-library -O -Xlinker -no_adhoc_codesign -Xlinker -rpath -Xlinker /usr/lib/swift ZeroStudio.swift Preview.swift -o "$app/ZeroStudio"
for sz in 120 180; do
  sips -z "$sz" "$sz" Icon.png --out "$app/Icon$sz.png" >/dev/null
done
plutil -lint "$app/Info.plist"
file "$app/ZeroStudio" | grep arm64
zip -qrX ZeroStudio.ipa Payload
unzip -tq ZeroStudio.ipa
