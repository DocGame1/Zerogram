"""Prepare a private Zerogram overlay on the pinned, author-distributed Reza reference IPA."""
import argparse
import copy
import hashlib
import pathlib
import plistlib
import re
import shutil
import struct
import zipfile

SOURCE_SHA256 = "91f0fd1dd2f5403708a786814dc89b9906099674abceef7597ffad6d6b3cd6e7"
SOURCE_VERSION = "13.5"
DYLIB_PATH = "@executable_path/Frameworks/ZerogramUI.dylib"
ICONS = (
    "ZerogramIcon60@2x.png", "ZerogramIcon60@3x.png",
    "ZerogramIcon76@1x.png", "ZerogramIcon76@2x.png", "ZerogramIcon83.5@2x.png",
)


def sha256_file(path):
    with open(path, "rb") as stream:
        return hashlib.file_digest(stream, "sha256").hexdigest()


def macho_commands(data, expected_filetype):
    if len(data) < 32 or struct.unpack_from("<I", data)[0] != 0xFEEDFACF:
        raise ValueError("Expected unencrypted thin arm64 Mach-O")
    _, cpu, _, filetype, ncmds, sizeofcmds, _, _ = struct.unpack_from("<8I", data)
    if cpu != 0x0100000C or filetype != expected_filetype:
        raise ValueError("Unexpected CPU or Mach-O file type")
    end = 32 + sizeofcmds
    if end > len(data) or ncmds > sizeofcmds // 8:
        raise ValueError("Invalid Mach-O command table")
    commands = []
    pos = 32
    for _ in range(ncmds):
        if pos + 8 > end:
            raise ValueError("Truncated load command")
        cmd, size = struct.unpack_from("<2I", data, pos)
        if size < 8 or size % 8 or pos + size > end:
            raise ValueError("Invalid load-command size")
        if cmd in (0x21, 0x2C):  # LC_ENCRYPTION_INFO / LC_ENCRYPTION_INFO_64
            if size < 20 or struct.unpack_from("<I", data, pos + 16)[0] != 0:
                raise ValueError("Encrypted or unsupported Mach-O; no modification")
        commands.append((cmd, pos, size))
        pos += size
    if pos != end:
        raise ValueError("Load-command length mismatch")
    return ncmds, sizeofcmds, commands


def dylib_name(data, pos, size):
    if size < 24:
        raise ValueError("Malformed dylib load command")
    offset = struct.unpack_from("<I", data, pos + 8)[0]
    if not 24 <= offset < size:
        raise ValueError("Invalid dylib name offset")
    return data[pos + offset:pos + size].split(b"\0", 1)[0]


def validate_module(data):
    _, _, commands = macho_commands(data, 6)  # MH_DYLIB
    ids = [dylib_name(data, pos, size) for cmd, pos, size in commands if cmd == 0xD]
    if ids != [DYLIB_PATH.encode()]:
        raise ValueError("Unexpected overlay install name")


def add_overlay(data):
    ncmds, sizeofcmds, commands = macho_commands(data, 2)  # MH_EXECUTE
    end = 32 + sizeofcmds
    first_data = len(data)
    for cmd, pos, size in commands:
        if cmd in (0xC, 0x18 | 0x80000000, 0x1F | 0x80000000, 0x23 | 0x80000000):
            if dylib_name(data, pos, size) == DYLIB_PATH.encode():
                raise ValueError("Overlay already installed")
        if cmd == 0x19:  # LC_SEGMENT_64
            if size < 72:
                raise ValueError("Malformed segment")
            fileoff, filesize = struct.unpack_from("<2Q", data, pos + 40)
            nsects = struct.unpack_from("<I", data, pos + 64)[0]
            if 72 + 80 * nsects > size:
                raise ValueError("Malformed section table")
            if fileoff and filesize:
                first_data = min(first_data, fileoff)
            for i in range(nsects):
                section = pos + 72 + 80 * i
                section_size = struct.unpack_from("<Q", data, section + 40)[0]
                offset = struct.unpack_from("<I", data, section + 48)[0]
                if offset and section_size:
                    first_data = min(first_data, offset)
        if cmd == 0x1D:  # LC_CODE_SIGNATURE
            if size < 16:
                raise ValueError("Malformed code signature command")
            offset, length = struct.unpack_from("<2I", data, pos + 8)
            if offset and length:
                first_data = min(first_data, offset)
    name = DYLIB_PATH.encode() + b"\0"
    size = (24 + len(name) + 7) & ~7
    if first_data == len(data) or end + size > first_data or any(data[end:end + size]):
        raise ValueError("Not enough verified empty Mach-O header padding")
    command = struct.pack("<6I", 0xC, size, 24, 0, 0x10000, 0x10000) + name
    command = command.ljust(size, b"\0")
    result = bytearray(data)
    struct.pack_into("<2I", result, 16, ncmds + 1, sizeofcmds + size)
    result[end:end + size] = command
    macho_commands(result, 2)
    # Keep the original signature structure for the user's subsequent re-signing.
    # The old signature is invalidated by this modification, not a bypass of iOS signing.
    return bytes(result)


def safe_names(archive):
    names = archive.namelist()
    if len(names) != len(set(names)):
        raise ValueError("Duplicate IPA entries")
    for path in names:
        parts = pathlib.PurePosixPath(path)
        if parts.is_absolute() or "\\" in path or ".." in parts.parts:
            raise ValueError("Unsafe IPA entry")
    return names


def brand_plist(info):
    info["CFBundleDisplayName"] = "Zerogram"
    info["CFBundleName"] = "Zerogram"
    for key, primary in (
        ("CFBundleIcons", ["ZerogramIcon60"]),
        ("CFBundleIcons~ipad", ["ZerogramIcon60", "ZerogramIcon76", "ZerogramIcon83.5"]),
    ):
        icon_dict = info.get(key)
        icon_dict = dict(icon_dict) if isinstance(icon_dict, dict) else {}
        icon = icon_dict.get("CFBundlePrimaryIcon")
        icon = dict(icon) if isinstance(icon, dict) else {}
        icon.pop("CFBundleIconName", None)
        icon["CFBundleIconFiles"] = primary
        icon_dict["CFBundlePrimaryIcon"] = icon
        info[key] = icon_dict
    info["CFBundleIconFiles"] = ["ZerogramIcon60"]
    info.pop("CFBundleIconName", None)
    return info


def localized_display_name(data):
    try:
        info = plistlib.loads(data)
    except (plistlib.InvalidFileException, ValueError):
        info = None
    if isinstance(info, dict):
        info["CFBundleDisplayName"] = "Zerogram"
        info["CFBundleName"] = "Zerogram"
        return plistlib.dumps(info, fmt=plistlib.FMT_BINARY if data.startswith(b"bplist") else plistlib.FMT_XML)
    # Older localization tables can use OpenStep text rather than a plist.
    encodings = ("utf-16",) if data.startswith((b"\xff\xfe", b"\xfe\xff")) else ("utf-8-sig", "utf-8")
    for encoding in encodings:
        try:
            value = data.decode(encoding)
        except UnicodeError:
            continue
        if "\x00" in value:
            continue
        for key in ("CFBundleDisplayName", "CFBundleName"):
            value, count = re.subn(r'(\"?' + key + r'\"?\s*=\s*)"[^"\r\n]*"(\s*;)',
                                   r'\g<1>"Zerogram"\g<2>', value)
            if not count:
                value += f'\n"{key}" = "Zerogram";\n'
        return value.encode(encoding)
    raise ValueError("Unsupported InfoPlist.strings encoding")


# Only generic interface text is branded. Preserve the donor product's Pro
# subscription identity, legal notices, credits, and update/backup labels.
BRAND_SETTINGS_KEYS = frozenset({
    "Settings.CallConfirmation.Notice",
    "Settings.Folders.RememberLast.Notice",
    "Settings.Transcription.Backend.Notice",
    "Settings.Translation.Backend.Notice",
})


def localized_settings(data):
    info = plistlib.loads(data)
    if not isinstance(info, dict):
        raise ValueError("Unexpected RGLocalizable.strings format")
    changes = False
    for key in BRAND_SETTINGS_KEYS:
        value = info.get(key)
        if isinstance(value, str):
            branded = re.sub(r"\bReza\b", "Zerogram", value)
            if branded != value:
                info[key] = branded
                changes = True
    for key in ("Settings.Pro.Title", "Settings.Search.Pro"):
        value = info.get(key)
        if isinstance(value, str) and "Reza Pro" in value:
            info[key] = value.replace("Reza Pro", "Zerogram · Reza Pro")
            changes = True
    return plistlib.dumps(info, fmt=plistlib.FMT_BINARY if data.startswith(b"bplist") else plistlib.FMT_XML) if changes else data


def prepare(source, destination, kit, *, expected_hash=SOURCE_SHA256):
    if source.resolve() == destination.resolve() or destination.exists():
        raise FileExistsError("Choose a new output file; original IPA is never overwritten")
    if sha256_file(source) != expected_hash:
        raise ValueError("IPA SHA-256 differs from pinned author release")
    module = (kit / "ZerogramUI.dylib").read_bytes()
    validate_module(module)
    icons = {name: (kit / name).read_bytes() for name in ICONS}

    with zipfile.ZipFile(source) as original:
        names = safe_names(original)
        roots = [p for p in names if re.fullmatch(r"Payload/[^/]+\.app/Info\.plist", p)]
        if len(roots) != 1:
            raise ValueError("Expected one main application")
        plist_path = roots[0]
        base = plist_path.rsplit("/", 1)[0] + "/"
        info = plistlib.loads(original.read(plist_path))
        if (info.get("CFBundleShortVersionString") != SOURCE_VERSION
                or "iPhoneOS" not in info.get("CFBundleSupportedPlatforms", [])
                or info.get("CFBundleDisplayName") not in ("Reza", "Regram")):
            raise ValueError("Not the expected Reza 13.5 device application")
        executable = info.get("CFBundleExecutable")
        if not isinstance(executable, str) or not re.fullmatch(r"[A-Za-z0-9._-]+", executable) or executable in (".", ".."):
            raise ValueError("Unexpected executable")
        main = base + executable
        module_path = base + "Frameworks/ZerogramUI.dylib"
        if module_path in names or any(base + name in names for name in icons):
            raise ValueError("Overlay files already exist")
        patched = add_overlay(original.read(main))
        original_bundle_id = info["CFBundleIdentifier"]
        # Keep app identity, data group, API configuration, original frameworks, and extensions.
        branded = plistlib.dumps(brand_plist(info), fmt=plistlib.FMT_BINARY)
        if info["CFBundleIdentifier"] != original_bundle_id:
            raise AssertionError("Bundle ID unexpectedly changed")

        try:
            with destination.open("xb") as output:
                try:
                    with zipfile.ZipFile(output, "w", allowZip64=True) as result:
                        result.comment = original.comment
                        for entry in original.infolist():
                            path = entry.filename
                            meta = copy.copy(entry)
                            if path == plist_path:
                                result.writestr(meta, branded)
                            elif path == main:
                                result.writestr(meta, patched)
                            elif re.fullmatch(re.escape(base) + r"[^/]+\.lproj/InfoPlist\.strings", path):
                                result.writestr(meta, localized_display_name(original.read(path)))
                            elif re.fullmatch(re.escape(base) + r"[^/]+\.lproj/RGLocalizable\.strings", path):
                                result.writestr(meta, localized_settings(original.read(path)))
                            else:
                                with original.open(entry) as src, result.open(meta, "w", force_zip64=entry.file_size >= 2**31) as dst:
                                    shutil.copyfileobj(src, dst)
                        for path, data, mode in [(module_path, module, 0o100755), *[(base + n, d, 0o100644) for n, d in icons.items()]]:
                            entry = zipfile.ZipInfo(path)
                            entry.create_system = 3
                            entry.external_attr = mode << 16
                            entry.compress_type = zipfile.ZIP_DEFLATED
                            result.writestr(entry, data)
                except BaseException:
                    output.close()
                    destination.unlink(missing_ok=True)
                    raise
        except FileExistsError:
            raise
    print("Zerogram overlay prepared. Bundle ID is unchanged: " + original_bundle_id)
    print("The package MUST be re-signed with a valid profile before installation.")
    print("Use a separate signing identity/bundle configuration if Reza is already installed.")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("source", type=pathlib.Path)
    parser.add_argument("destination", type=pathlib.Path)
    parser.add_argument("--kit", type=pathlib.Path, default=pathlib.Path(__file__).resolve().parent)
    args = parser.parse_args()
    try:
        prepare(args.source, args.destination, args.kit)
    except (OSError, ValueError, zipfile.BadZipFile, struct.error, plistlib.InvalidFileException, KeyError) as exc:
        parser.exit(1, f"Could not prepare IPA: {exc}\n")


if __name__ == "__main__":
    main()
