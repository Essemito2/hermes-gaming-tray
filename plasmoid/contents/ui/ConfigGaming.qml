/*
    hermes-gaming-tray — "Gaming" settings tab: auto-off hour and flag.
    Derived from Scriptinator (GPL-3.0-or-later, tubbadu): "executable"
    DataSource with markers on stdout (same pattern as main.qml).
    License: GPL-3.0-or-later
*/
import QtQuick
import QtQml
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.plasma5support as Plasma5Support
import org.kde.kirigami as Kirigami
import org.kde.kcmutils as KCM

KCM.SimpleKCM {
    id: root

    // plasmashell resolves relative URLs to file:// URIs, but the
    // executable engine hands the string to /bin/sh: a plain
    // filesystem path is required.
    function toPath(u: string): string {
        return u.startsWith("file://") ? u.slice(7) : u
    }

    readonly property string setHourCmd: toPath(Qt.resolvedUrl("hg-set-offhour.sh"))
    readonly property string currentHourCmd: toPath(Qt.resolvedUrl("hg-current-offhour.sh"))
    readonly property string setAutoOffCmd: toPath(Qt.resolvedUrl("hg-set-autooff.sh"))
    readonly property string setLangCmd: toPath(Qt.resolvedUrl("hg-set-language.sh"))

    // Result of the last apply (filled from the script markers)
    property string applyStatus: ""
    property bool applyOk: false

    // Re-entry guards: true from creation until the prefill data has been
    // handled. They also cover the initial value/checked bindings (evaluated
    // at component creation), which would otherwise trigger a spurious apply
    // every time the tab opens and could hit the hermes-gaming lock.
    property bool prefilling: true
    // Re-entry guard: same, for the auto-off CheckBox
    property bool prefillingAutoOff: true
    // Set script currently in flight
    property bool setRunning: false
    // Hour to apply (debounced)
    property int desiredHour: -1
    // Auto-off flag to apply (debounced); null = nothing queued
    property var desiredAutoOff: null
    // Re-entry guard: same, for the language ComboBox
    property bool prefillingLang: true
    // Translation catalog (filled from the {I18nStart}/{I18nEnd} marker of
    // hg-current-offhour.sh; empty {} = built-in English fallback in tr())
    property var catalog: ({})
    // Available languages [{code, name}, ...] from {LangsStart}/{LangsEnd}
    property var langs: []
    // Active language from {CurLangStart}/{CurLangEnd}
    property string curLang: ""

    // Translation lookup: catalog value or the built-in English fallback
    function tr(key, fallback) {
        var s = catalog ? catalog[key] : undefined
        return (s !== undefined && s !== null) ? s : fallback
    }

    // Pattern taken from main.qml: extracts the values between markers from stdout
    function extractFromTags(text, tag1, tag2) {
        const regex = new RegExp(tag1 + "(.*)" + tag2, "g");
        const matches = text.match(regex);
        if (matches) {
            return matches.map(match => match.replace(tag1, '').replace(tag2, ''));
        }
        return [];
    }

    // Issues the queued sets (after debounce): hour and/or auto-off flag
    function issueSets() {
        if (root.desiredHour >= 0) {
            let h = root.desiredHour
            root.desiredHour = -1
            Plasmoid.configuration.offHour = h
            execSrc.exec(root.setHourCmd + " " + h)
        }
        if (root.desiredAutoOff !== null) {
            let v = root.desiredAutoOff ? 1 : 0
            root.desiredAutoOff = null
            Plasmoid.configuration.autoOff = v
            // --silent: the dialog already shows the result label, no notification
            execSrc.exec(root.setAutoOffCmd + " " + v + " --silent")
        }
    }

    // "executable" runs the source as a shell command (setShellCommand):
    // arguments in the source name are supported.
    Plasma5Support.DataSource {
        id: execSrc
        engine: "executable"
        connectedSources: []

        onNewData: function(sourceName, data) {
            var exitCode = data["exit code"]
            var stdout = data["stdout"]
            var stderr = data["stderr"]
            exited(sourceName, exitCode, stdout, stderr)
            disconnectSource(sourceName)
        }

        function exec(cmd) {
            if (cmd) {
                connectSource(cmd)
            }
        }

        signal exited(string cmd, int exitCode, string stdout, string stderr)
    }

    // Debounce: coalesces consecutive stepper changes
    Timer {
        id: setDebounceTimer
        interval: 400
        repeat: false
        onTriggered: root.issueSets()
    }

    // Safety net for the prefill guards: if the prefill command never
    // reports back the guards (which start true) must not stay locked
    Timer {
        id: prefillGuardTimer
        interval: 3000
        repeat: false
        running: true
        onTriggered: {
            root.prefilling = false
            root.prefillingAutoOff = false
            root.prefillingLang = false
        }
    }

    // Safety net: the set result must not be left hanging
    Timer {
        id: setTimeoutTimer
        interval: 5000
        repeat: false
        onTriggered: {
            if (root.setRunning) {
                root.setRunning = false
                root.applyStatus = tr("timeout_warn", "Warning: result not confirmed. The script was launched: check with 'hermes-gaming offhour'")
                root.applyOk = false
            }
        }
    }

    Connections {
        target: execSrc

        function onExited(cmd, exitCode, stdout, stderr) {
            if (cmd === root.currentHourCmd) {
                // System state: prefill the SpinBox (+ align the configuration)
                let h = extractFromTags(stdout, "{CurHourStart}", "{CurHourEnd}").slice(-1)[0]
                if (h !== undefined) {
                    let v = parseInt(String(h).trim(), 10)
                    if (!isNaN(v)) {
                        root.prefilling = true
                        if (hourSpin.value !== v) {
                            hourSpin.value = v
                        }
                        if (Plasmoid.configuration.offHour !== v) {
                            Plasmoid.configuration.offHour = v
                        }
                        root.prefilling = false
                    }
                }
                // System state: prefill the auto-off CheckBox
                let ao = extractFromTags(stdout, "{CurAutoOffStart}", "{CurAutoOffEnd}").slice(-1)[0]
                if (ao !== undefined) {
                    let b = String(ao).trim() === "1"
                    root.prefillingAutoOff = true
                    if (autoOffCheck.checked !== b) {
                        autoOffCheck.checked = b
                    }
                    root.prefillingAutoOff = false
                }
                // System state: prefill the language ComboBox + the catalog
                // (the labels re-translate right away)
                let cl = extractFromTags(stdout, "{CurLangStart}", "{CurLangEnd}").slice(-1)[0]
                if (cl !== undefined) {
                    root.curLang = String(cl).trim()
                }
                let lg = extractFromTags(stdout, "{LangsStart}", "{LangsEnd}").slice(-1)[0]
                if (lg) {
                    try {
                        root.langs = JSON.parse(lg)
                    } catch (e) {
                        root.langs = []
                    }
                }
                let i18nRaw = extractFromTags(stdout, "{I18nStart}", "{I18nEnd}").slice(-1)[0]
                if (i18nRaw) {
                    try {
                        root.catalog = JSON.parse(i18nRaw)
                    } catch (e) {
                        // unparsable catalog: keep the previous one
                    }
                }
                if (root.langs.length > 0) {
                    root.prefillingLang = true
                    langModel.clear()
                    for (let i = 0; i < root.langs.length; i++) {
                        langModel.append(root.langs[i])
                    }
                    let idx = 0
                    for (let i = 0; i < langModel.count; i++) {
                        if (langModel.get(i).code === root.curLang) {
                            idx = i
                            break
                        }
                    }
                    if (langCombo.currentIndex !== idx) {
                        langCombo.currentIndex = idx
                    }
                    root.prefillingLang = false
                }
                // Prefill window over (markers present or not): from here on
                // user changes must apply, and the safety timer is no longer needed
                prefillGuardTimer.stop()
                root.prefilling = false
                root.prefillingAutoOff = false
                root.prefillingLang = false
            } else if (cmd.startsWith(root.setHourCmd) || cmd.startsWith(root.setAutoOffCmd) || cmd.startsWith(root.setLangCmd)) {
                root.setRunning = false
                setTimeoutTimer.stop()
                let ok = extractFromTags(stdout, "{SetHourStart}", "{SetHourEnd}").slice(-1)[0]
                if (ok === undefined) {
                    ok = extractFromTags(stdout, "{SetAutoOffStart}", "{SetAutoOffEnd}").slice(-1)[0]
                }
                if (ok === undefined) {
                    ok = extractFromTags(stdout, "{SetLangStart}", "{SetLangEnd}").slice(-1)[0]
                }
                let err = extractFromTags(stdout, "{ErrStart}", "{ErrEnd}").slice(-1)[0]
                if (ok !== undefined) {
                    root.applyStatus = ok.trim()
                    root.applyOk = true
                    if (cmd.startsWith(root.setLangCmd)) {
                        // language changed: re-read the system state so the
                        // labels of this tab switch to the new language right
                        // away (goes through the prefill branch, guarded)
                        execSrc.exec(root.currentHourCmd)
                    }
                } else if (err !== undefined) {
                    root.applyStatus = err.trim()
                    root.applyOk = false
                } else {
                    root.applyStatus = tr("error_exit", "Error (exit code {code}){err}").replace("{code}", exitCode).replace("{err}", stderr ? "\n" + stderr : "")
                    root.applyOk = false
                }
            }
        }
    }

    Component.onCompleted: {
        execSrc.exec(root.currentHourCmd)
    }

    // Model for the language ComboBox (filled by the prefill from the
    // applet's translations/ directory — auto-discovered, see hg-i18n.sh)
    ListModel { id: langModel }

    footer: Item {
        height: 60
    }

    Kirigami.FormLayout {
        SpinBox {
            id: hourSpin
            Kirigami.FormData.label: tr("opt_hour_label", "Turn off automatically at (hour 0-23)")
            Layout.fillWidth: true
            from: 0
            to: 23
            value: (Plasmoid.configuration.offHour === undefined) ? 0 : Plasmoid.configuration.offHour
            // the hour is meaningless if auto-off is disabled
            enabled: autoOffCheck.checked
            onValueChanged: {
                // The guard excludes the prefill; the debounce coalesces the stepper
                if (root.prefilling) {
                    return
                }
                root.desiredHour = hourSpin.value
                // Immediate feedback (the label has reserved space: no reflow)
                root.applyStatus = tr("applying", "Applying...")
                root.applyOk = false
                root.setRunning = true
                setTimeoutTimer.restart()
                setDebounceTimer.restart()
            }
        }
        CheckBox {
            id: autoOffCheck
            Kirigami.FormData.label: tr("opt_autooff_label", "Auto-off enabled")
            Layout.fillWidth: true
            checked: (Plasmoid.configuration.autoOff === undefined) ? true : (Plasmoid.configuration.autoOff !== 0)
            onCheckedChanged: {
                if (root.prefillingAutoOff) {
                    return
                }
                root.desiredAutoOff = autoOffCheck.checked
                root.applyStatus = tr("applying", "Applying...")
                root.applyOk = false
                root.setRunning = true
                setTimeoutTimer.restart()
                setDebounceTimer.restart()
            }
        }
        // Result row: Item with fixed width (420 px) -> the longest normal
        // messages fit on one line and the width stays constant regardless
        // of the text (fixes the SpinBox width wobble).
        // Wrap is only a fallback for exceptional messages (timeout ~90
        // chars, long stderr): they go on a second line, otherwise one line.
        Item {
            id: statusHolder
            Layout.fillWidth: true
            implicitWidth: 420
            Label {
                id: statusLabel
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                text: root.applyStatus
                wrapMode: Text.Wrap
                color: root.applyOk ? "#2e7d32" : "#c62828"
                // Space always reserved (opacity, not visible): no reflow/flicker
                opacity: root.applyStatus !== "" ? 1.0 : 0.0
            }
            implicitHeight: Math.max(22, statusLabel.implicitHeight)
        }
        // Local KConfig flag only (no script, no status row): main.qml reads
        // it on every double click, so there is nothing to prefill or apply.
        CheckBox {
            id: doubleClickCheck
            Kirigami.FormData.label: tr("opt_doubleclick_label", "Toggle with double click")
            Layout.fillWidth: true
            // Default (fresh install): unchecked = single click toggles
            checked: Plasmoid.configuration.doubleClickToggle === undefined
                ? false
                : Plasmoid.configuration.doubleClickToggle
            onCheckedChanged: {
                Plasmoid.configuration.doubleClickToggle = doubleClickCheck.checked
            }
        }
        // UI language (persistent global default: tooltip, notifications and
        // this tab). The options come from the applet's translations/ dir
        // (auto-discovered by the helpers); a change applies immediately and
        // re-prefills the tab so the labels switch right away.
        ComboBox {
            id: langCombo
            Kirigami.FormData.label: tr("opt_lang_label", "Language")
            Layout.fillWidth: true
            model: langModel
            textRole: "name"
            onCurrentIndexChanged: {
                if (root.prefillingLang) {
                    return
                }
                if (langCombo.currentIndex < 0 || langCombo.currentIndex >= langModel.count) {
                    return
                }
                let code = langModel.get(langCombo.currentIndex).code
                root.applyStatus = tr("applying", "Applying...")
                root.applyOk = false
                root.setRunning = true
                setTimeoutTimer.restart()
                execSrc.exec(root.setLangCmd + " " + code)
            }
        }
    }
}
