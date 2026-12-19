"""Contrôles hors réseau et sans appareil des garde-fous de recette."""

import hashlib
import json
from datetime import datetime
from pathlib import Path
import shutil
import sys
import tempfile
import unittest

sys.path.insert(0, str(Path(__file__).resolve().parent))
from device_matrix import MOBILE, validate_events
from distribute import export_options
from signing import BASE, validate, configure


class Validation(unittest.TestCase):
    def test_events(self):
        events = [
            dict(type="testStart", test=dict(name="mission_lab_qa", id=5)),
            dict(type="testDone", testID=5, result="success", skipped=False),
            dict(type="done", success=True),
        ]
        def check(items):
            validate_events("\n".join(map(json.dumps, items)))
        check(events)
        for bad in ([], events[:2], events[1:], events * 2,
                    [events[0], dict(events[1], skipped=True), events[2]],
                    [events[0], dict(events[1], result="failure"), events[2]],
                    [events[0], dict(events[1], testID=6), events[2]]):
            with self.assertRaises(ValueError):
                check(bad)

    def test_profiles(self):
        team = "ABC1234567"
        digest = hashlib.sha256(b"fixture").hexdigest()
        ent = {"com.apple.developer.team-identifier": team,
               "application-identifier": team + "." + BASE, "get-task-allow": False}
        profile = dict(UUID="12345678-1111-2222-3333-444444444444",
                       TeamIdentifier=[team], Platform=["iOS"], Entitlements=ent,
                       ExpirationDate=datetime(2099, 1, 1), ApplicationIdentifierPrefix=[team],
                       DeveloperCertificates=[b"fixture"])
        identity = validate(profile, team, BASE, digest)
        for invalid in [dict(profile, ProvisionedDevices=["phone"]),
                        dict(profile, ProvisionsAllDevices=True),
                        dict(profile, DeveloperCertificates=[b"other"]),
                        dict(profile, ExpirationDate=datetime(2000, 1, 1)),
                        dict(profile, Entitlements={**ent, "get-task-allow": True})]:
            with self.assertRaises(ValueError):
                validate(invalid, team, BASE, digest)
        dev = dict(profile, ProvisionedDevices=["phone"],
                   Entitlements={**ent, "get-task-allow": True})
        self.assertEqual(validate(dev, team, BASE, digest, "phone"), identity)
        with self.assertRaises(ValueError):
            validate(dev, team, BASE, digest, "other")
        settings = team, BASE, profile["UUID"], identity, digest
        options = export_options(settings)
        self.assertEqual(options["destination"], "export")
        self.assertEqual(options["signingStyle"], "manual")
        with tempfile.TemporaryDirectory() as folder:
            path = Path("ios/Runner.xcodeproj/project.pbxproj")
            target = Path(folder) / path
            target.parent.mkdir(parents=True)
            shutil.copy(MOBILE / path, target)
            configure(Path(folder), settings)
            self.assertEqual(target.read_text().count("CODE_SIGN_STYLE = Manual;"), 3)


if __name__ == "__main__":
    unittest.main()
