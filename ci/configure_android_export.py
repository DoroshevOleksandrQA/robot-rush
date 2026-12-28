#!/usr/bin/env python3
"""Point Godot 4.3 at the Android SDK, JDK, and debug keystore."""

import os
from pathlib import Path


def main() -> None:
    sdk = os.environ["ANDROID_HOME"]
    java = os.environ["JAVA_HOME"]
    keystore = str(Path.home() / "debug.keystore")
    if not Path(keystore).is_file():
        raise SystemExit("debug keystore missing: %s" % keystore)
    settings = "\n".join(
        [
            '[gd_resource type="EditorSettings" format=3]',
            "",
            "[resource]",
            'export/android/android_sdk_path = "%s"' % sdk,
            'export/android/java_sdk_path = "%s"' % java,
            'export/android/debug_keystore = "%s"' % keystore,
            'export/android/debug_keystore_user = "androiddebugkey"',
            'export/android/debug_keystore_pass = "android"',
            "",
        ]
    )
    dest = Path.home() / ".config" / "godot" / "editor_settings-4.3.tres"
    dest.parent.mkdir(parents=True, exist_ok=True)
    dest.write_text(settings)
    preset = Path("export_presets.cfg")
    text = preset.read_text()
    old = 'keystore/debug=""'
    new = 'keystore/debug="%s"' % keystore
    if old not in text:
        raise SystemExit("keystore/debug placeholder missing from export_presets.cfg")
    preset.write_text(text.replace(old, new, 1))
    print(dest)
    print(preset.read_text().split("keystore/debug=")[1].splitlines()[0])


if __name__ == "__main__":
    main()
