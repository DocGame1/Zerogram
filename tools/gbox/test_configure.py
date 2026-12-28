import pathlib
import plistlib
import tempfile
import unittest
import zipfile

from configure_ipa import app_info, configure


class ConfigureTests(unittest.TestCase):
    def test_device_archive(self):
        with tempfile.TemporaryDirectory() as directory:
            source = pathlib.Path(directory) / "unsigned.ipa"
            destination = pathlib.Path(directory) / "personal.ipa"
            base = "Payload/Swiftgram.app/"
            info = {
                "CFBundleIdentifier": "app.doc.zerogram",
                "CFBundleDisplayName": "Zerogram",
                "CFBundleSupportedPlatforms": ["iPhoneOS"],
                "CFBundleExecutable": "Swiftgram",
            }
            with zipfile.ZipFile(source, "w") as archive:
                archive.writestr(base + "Info.plist", plistlib.dumps(info))
                item = zipfile.ZipInfo(base + "Swiftgram")
                item.external_attr = 0o100755 << 16
                archive.writestr(item, b"test executable")
            configure(source, destination, 12345, "a" * 32)
            with zipfile.ZipFile(destination) as archive:
                _, result = app_info(archive)
                self.assertEqual(result["ZerogramAPIID"], 12345)
                self.assertEqual(result["ZerogramAPIHash"], "a" * 32)
                self.assertEqual(archive.read(base + "Swiftgram"), b"test executable")
                self.assertEqual(archive.getinfo(base + "Swiftgram").external_attr, 0o100755 << 16)
                self.assertIsNone(archive.testzip())
            with zipfile.ZipFile(source) as archive:
                self.assertNotIn("ZerogramAPIHash", app_info(archive)[1])
            with self.assertRaises(ValueError):
                configure(source, pathlib.Path(directory) / "invalid.ipa", 0, "a" * 32)
            with self.assertRaises(ValueError):
                configure(source, pathlib.Path(directory) / "invalid.ipa", 12345, "0" * 32)
            with self.assertRaises(FileExistsError):
                configure(source, destination, 12345, "b" * 32)


if __name__ == "__main__":
    unittest.main()
