"""Set personal Telegram application credentials locally, before signing the IPA."""
import argparse
import getpass
import pathlib
import plistlib
import re
import shutil
import zipfile


def app_info(archive):
    names = archive.namelist()
    matches = [p for p in names if re.fullmatch(r"Payload/[^/]+\.app/Info\.plist", p)]
    if len(matches) != 1 or len(names) != len(set(names)):
        raise ValueError("Expected one app and no duplicate archive entries")
    path = matches[0]
    info = plistlib.loads(archive.read(path))
    if (info.get("CFBundleIdentifier") != "app.doc.zerogram"
            or info.get("CFBundleDisplayName") != "Zerogram"
            or "iPhoneOS" not in info.get("CFBundleSupportedPlatforms", [])):
        raise ValueError("Expected a Zerogram device IPA")
    if path.rsplit("/", 1)[0] + "/embedded.mobileprovision" in names:
        raise ValueError("Use the unsigned packaging artifact")
    return path, info


def configure(source, destination, api_id, api_hash):
    if type(api_id) is not int or not 0 < api_id <= 2147483647:
        raise ValueError("Invalid Telegram API ID")
    if not isinstance(api_hash, str) or not re.fullmatch(r"[0-9a-fA-F]{32}", api_hash) or not int(api_hash, 16):
        raise ValueError("Invalid Telegram API Hash")
    if destination.exists():
        raise FileExistsError("Choose a new output file")
    with zipfile.ZipFile(source, "r") as original:
        path, info = app_info(original)
        info.update(ZerogramAPIID=api_id, ZerogramAPIHash=api_hash)
        # Preserve archive entries, permissions and compression. Do not extract payload paths.
        with destination.open("xb") as output:
            try:
                with zipfile.ZipFile(output, "w", allowZip64=True) as result:
                    result.comment = original.comment
                    for entry in original.infolist():
                        if entry.filename == path:
                            result.writestr(entry, plistlib.dumps(info, fmt=plistlib.FMT_BINARY))
                        else:
                            with original.open(entry) as src, result.open(entry, "w", force_zip64=entry.file_size >= 2**31) as dst:
                                shutil.copyfileobj(src, dst)
            except BaseException:
                output.close()
                destination.unlink(missing_ok=True)
                raise


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("source", type=pathlib.Path)
    parser.add_argument("destination", type=pathlib.Path)
    args = parser.parse_args()
    try:
        api_id = int(input("Telegram API ID: ").strip())
        api_hash = getpass.getpass("Telegram API Hash (hidden): ").strip()
        configure(args.source, args.destination, api_id, api_hash)
    except (ValueError, OSError, zipfile.BadZipFile, plistlib.InvalidFileException) as exc:
        parser.exit(1, f"Configuration failed: {exc}\n")
    print("Configured locally. Sign the resulting IPA with your own certificate before installing.")


if __name__ == "__main__":
    main()
