import pathlib
import plistlib
import struct
import tempfile
import unittest
import zipfile

from patch_ipa import ICONS, DYLIB_PATH, add_overlay, macho_commands, prepare, sha256_file, validate_module, localized_display_name, localized_settings


def header(filetype, commands):
    return struct.pack("<8I", 0xFEEDFACF, 0x0100000C, 0, filetype, len(commands),
                       sum(map(len, commands)), 0, 0) + b"".join(commands)


def executable(cryptid=0, first=512):
    section = struct.pack("<16s16s2Q8I", b"__text", b"__TEXT", first, 4, first, 0, 0, 0, 0, 0, 0, 0)
    segment = struct.pack("<2I16s4Q4I", 0x19, 152, b"__TEXT", 0, 1024, 0, 1024, 7, 5, 1, 0) + section
    encryption = struct.pack("<6I", 0x2C, 24, 0, 0, cryptid, 0)
    return header(2, [segment, encryption]).ljust(first, b"\0") + b"CODE" + b"\0" * 512


def module():
    name = DYLIB_PATH.encode() + b"\0"
    size = (24 + len(name) + 7) & ~7
    command = (struct.pack("<6I", 0xD, size, 24, 0, 0x10000, 0x10000) + name).ljust(size, b"\0")
    return header(6, [command])


class PatchTests(unittest.TestCase):
    def test_macho(self):
        main = executable()
        patched = add_overlay(main)
        self.assertEqual(len(main), len(patched))
        self.assertEqual(main[512:], patched[512:])
        self.assertEqual(macho_commands(patched, 2)[0], 3)
        with self.assertRaises(ValueError):
            add_overlay(patched)
        with self.assertRaises(ValueError):
            add_overlay(executable(cryptid=1))
        with self.assertRaises(ValueError):
            add_overlay(executable(first=224))
        validate_module(module())

    def test_localizations(self):
        data = plistlib.dumps({"NSCameraUsageDescription": "Camera"}, fmt=plistlib.FMT_BINARY)
        changed = plistlib.loads(localized_display_name(data))
        self.assertEqual(changed, {"NSCameraUsageDescription": "Camera", "CFBundleName": "Zerogram", "CFBundleDisplayName": "Zerogram"})
        old = '"CFBundleName" = "Reza";\n"CFBundleDisplayName" = "Reza";\n'.encode('utf-16')
        result = localized_display_name(old).decode('utf-16')
        self.assertEqual(result.count('"Zerogram"'), 2)
        settings = {"Settings.Pro.Title": "Reza Pro", "Settings.CallConfirmation.Notice": "Reza will ask first", "PayWall.Notice.Raw": "Reza Terms of Service", "AppUpdate.Title": "Reza Updates"}
        changed = plistlib.loads(localized_settings(plistlib.dumps(settings)))
        self.assertEqual(changed["Settings.Pro.Title"], "Zerogram · Reza Pro")
        self.assertEqual(changed["Settings.CallConfirmation.Notice"], "Zerogram will ask first")
        self.assertEqual(changed["PayWall.Notice.Raw"], settings["PayWall.Notice.Raw"])
        self.assertEqual(changed["AppUpdate.Title"], settings["AppUpdate.Title"])

    def test_ipa(self):
        with tempfile.TemporaryDirectory() as d:
            root = pathlib.Path(d)
            source, dest = root / "Reza.ipa", root / "Zerogram.ipa"
            (root / "ZerogramUI.dylib").write_bytes(module())
            for name in ICONS:
                (root / name).write_bytes(b"fixture icon")
            base = "Payload/Reza.app/"
            info = {"CFBundleIdentifier": "org.example.reza", "CFBundleDisplayName": "Reza",
                    "CFBundleShortVersionString": "13.5", "CFBundleSupportedPlatforms": ["iPhoneOS"],
                    "CFBundleExecutable": "Reza"}
            with zipfile.ZipFile(source, "w") as archive:
                archive.writestr(base + "Info.plist", plistlib.dumps(info))
                archive.writestr(base + "Reza", executable())
                archive.writestr(base + "en.lproj/InfoPlist.strings", b'"CFBundleDisplayName" = "Reza";')
                archive.writestr(base + "PlugIns/Test.appex/Info.plist", b"untouched extension")
            sha = sha256_file(source)
            prepare(source, dest, root, expected_hash=sha)
            with zipfile.ZipFile(dest) as archive:
                result = plistlib.loads(archive.read(base + "Info.plist"))
                self.assertEqual(result["CFBundleDisplayName"], "Zerogram")
                self.assertEqual(result["CFBundleName"], "Zerogram")
                self.assertEqual(result["CFBundleIdentifier"], info["CFBundleIdentifier"])
                self.assertIn("ZerogramIcon60", result["CFBundleIcons"]["CFBundlePrimaryIcon"]["CFBundleIconFiles"])
                self.assertIn(b"Zerogram", archive.read(base + "en.lproj/InfoPlist.strings"))
                self.assertEqual(archive.read(base + "PlugIns/Test.appex/Info.plist"), b"untouched extension")
                self.assertEqual(archive.read(base + "Frameworks/ZerogramUI.dylib"), module())
                self.assertIsNone(archive.testzip())
            self.assertEqual(sha, sha256_file(source))
            with self.assertRaises(FileExistsError):
                prepare(source, dest, root, expected_hash=sha)
            with self.assertRaises(ValueError):
                prepare(source, root / "bad.ipa", root, expected_hash="0" * 64)


if __name__ == "__main__":
    unittest.main()
