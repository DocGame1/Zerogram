"""Prepare a device build whose Telegram application API credentials are supplied locally."""
import json
import pathlib
import sys

root = pathlib.Path(sys.argv[1])
config_path = pathlib.Path(sys.argv[2])
version = json.loads((root / "versions.json").read_text())
if version["app"] != "13.5.1":
    raise SystemExit("Unexpected Swiftgram version")

source = root / "submodules/BuildConfig/Sources/BuildConfig.m"
old = """        _apiId = APP_CONFIG_API_ID;
        _apiHash = @(APP_CONFIG_API_HASH);"""
new = old + """

        // Zerogram: custom application credentials in the user's locally configured bundle.
        // Never transmit or log these values here.
        id localId = [[NSBundle mainBundle] objectForInfoDictionaryKey:@"ZerogramAPIID"];
        id localHash = [[NSBundle mainBundle] objectForInfoDictionaryKey:@"ZerogramAPIHash"];
        if ([localId isKindOfClass:[NSNumber class]] && [localHash isKindOfClass:[NSString class]]) {
            long long value = [localId longLongValue];
            NSString *hash = (NSString *)localHash;
            NSCharacterSet *nonHex = [[NSCharacterSet characterSetWithCharactersInString:@"0123456789abcdefABCDEF"] invertedSet];
            if (value > 0 && value <= 2147483647 && [localId doubleValue] == (double)value &&
                hash.length == 32 && [hash rangeOfCharacterFromSet:nonHex].location == NSNotFound &&
                ![hash isEqualToString:@"00000000000000000000000000000000"]) {
                _apiId = (int32_t)value;
                _apiHash = [hash copy];
            }
        }"""
content = source.read_text()
if new not in content:
    if content.count(old) != 1:
        raise SystemExit("BuildConfig integration anchor changed")
    source.write_text(content.replace(old, new, 1))

rc = root / ".bazelrc"
flags = ["build --features=disable_legacy_signing", "build --jobs=2"]
lines = rc.read_text().splitlines()
with rc.open("a") as out:
    for flag in flags:
        if flag not in lines:
            out.write("\n" + flag + "\n")

config = json.loads((root / "build-system/template_minimal_development_configuration.json").read_text())
config.update(bundle_id="app.doc.zerogram", api_id="0", api_hash="0"*32,
              team_id="0000000000", app_specific_url_scheme="zerogram",
              is_internal_build="false", is_appstore_build="false",
              enable_siri=False, enable_icloud=False, sg_config="")
config_path.write_text(json.dumps(config, indent=2) + "\n")
print("Device packaging prepared with placeholder API credentials")
