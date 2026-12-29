import QtQuick
import qs.Services

// The click after a volume change. Writes through Config.set() into the
// `volumeTone` group; the service reads both keys on the next change.
SettingsPage {
    title: "Sound"

    SettingSection {
        title: "Volume tone"
        help: "A short click once the volume stops changing."

        SettingRow {
            label: "Tone after a volume change"

            SettingSwitch {
                checked: Config.volumeTone.enabled
                onToggled: Config.set("volumeTone.enabled", !Config.volumeTone.enabled)
            }
        }

        SettingRow {
            label: "Volume keys and other apps"
            help: "Off: only the control centre and pshell audio."
            enabled: Config.volumeTone.enabled

            SettingSwitch {
                checked: Config.volumeTone.keys
                onToggled: Config.set("volumeTone.keys", !Config.volumeTone.keys)
            }
        }
    }
}
