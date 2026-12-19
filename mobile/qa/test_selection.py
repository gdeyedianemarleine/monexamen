import unittest
from run import select


class Selection(unittest.TestCase):
    phone = dict(
        id="phone-123", isSupported=True, emulator=False, targetPlatform="android-arm64"
    )

    def test_mobile(self):
        self.assertEqual(select([self.phone], "phone-123"), "android")
        self.assertEqual(
            select([dict(self.phone, targetPlatform="ios")], "phone-123"), "ios"
        )

    def test_no_fallback(self):
        for devices in [
            [],
            [self.phone, self.phone],
            [dict(self.phone, emulator=True)],
            [dict(self.phone, targetPlatform="ios", emulator=True)],
            [dict(self.phone, targetPlatform="linux-x64")],
            [dict(self.phone, isSupported=False)],
            [dict(self.phone, emulator=None)],
        ]:
            with self.assertRaises(ValueError):
                select(devices, "phone-123")
        with self.assertRaises(ValueError):
            select([self.phone], "phone")
