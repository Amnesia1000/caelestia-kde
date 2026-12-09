pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Caelestia.Config
import qs.components.misc
import qs.services
import qs.utils
import "ChronoLines.js" as Lines
import "duration.js" as Duration

// Timer and stopwatch state for the clock popout. It lives here rather than in the
// popout so closing the popout doesn't stop anything. Both store wall-clock
// timestamps instead of counting ticks, so they survive shell restarts and don't drift.
Singleton {
    id: root


    // Timer
    property real timerDuration: 5 * 60 * 1000

    property real timerEnd: 0

    property real timerPausedLeft: 0

    property bool timerFinished: false

    // What the timer is for, if the thing that started it said. Used by the
    // notification when it ends.
    property string timerLabel: ""


    readonly property bool timerRunning: timerEnd > 0

    readonly property bool timerPaused: !timerRunning && timerPausedLeft > 0

    readonly property bool timerActive: timerRunning || timerPaused

    readonly property real timerLeft: timerRunning ? Math.max(0, timerEnd - now) : timerPaused ? timerPausedLeft : timerDuration

    readonly property real timerProgress: timerActive && timerDuration > 0 ? 1 - timerLeft / timerDuration : 0


    // Stopwatch
    property real swStart: 0

    property real swAccum: 0

    property list<real> laps: []


    readonly property bool swRunning: swStart > 0

    readonly property bool swStarted: swRunning || swAccum > 0


    property real now: Date.now()


    // Pomodoro. It drives the timer above, so the ring, the bar countdown and the
    // notifications all work unchanged; this only decides what comes next.
    property bool pomoActive: false

    property string pomoPhase: "focus" // focus, short or long

    property int pomoRound: 0 // focus sessions finished in this cycle

    property int pomoFocusMin: 25

    property int pomoShortMin: 5

    property int pomoLongMin: 15

    property int pomoRounds: 4

    property bool pomoAutoStart: true

    // Turn on Do Not Disturb during focus phases, off again for breaks.
    property bool pomoDnd: true

    // True while DND is on because we turned it on, so we only ever turn off our own.
    property bool dndOwned: false

    // Set if you switch DND off yourself mid-phase; we leave it alone until the next phase.
    property bool dndBackedOff: false


    // The flavour line for the current phase (see ChronoLines.js).
    property string pomoLine: ""

    // One shuffled bag per kind, drawn from in order so lines don't repeat until
    // the whole list has been seen.
    property var lineBags: ({})


    // Finish sound. There is no mute switch: the chime is part of the timer feature.
    readonly property bool soundEnabled: true


    // First-run hints, hidden for good once you've used the thing they explain.
    property bool scrollHintSeen: false

    // Header chip shows the next countdown instead of the week number (tap to switch).
    property bool chipCountdown: false

    // Header clock shows seconds (double-click it to switch).
    property bool headerSeconds: false

    property bool dayHintSeen: false


    readonly property bool pomoBreak: pomoActive && pomoPhase !== "focus"

    readonly property bool pomoWaiting: pomoActive && !timerActive


    // Do Not Disturb follows focus phases. Turning it on waits a moment, so the
    // "back to focus" notification shows before DND would hide it.
    readonly property bool wantDnd: pomoDnd && pomoActive && pomoPhase === "focus" && timerActive && !dndBackedOff


    // ---- Opening the popout from a shortcut ----
    // The drawers window on the active screen listens for openRequested (a small
    // ContentWindow.qml patch), opens the popout at the bar clock and pins it: it then
    // stays until you press Escape, click outside, or hover something else on the bar.
    property bool popoutPinned: false

    // Page the popout is showing, so pressing the same shortcut again closes it.
    property int popoutPage: -1

    // Timer tab's sub-tab (0 timer, 1 focus), for the same reason.
    property int popoutMode: 0

    property int requestedPage: -1

    property bool requestFocus: false


    // Nothing is written until the saved state has been read, so startup bindings
    // can't overwrite it with defaults.
    property bool ready: false


    signal openRequested(int page)

    signal closeRequested


    function pomoLength(phase: string): real {
        return (phase === "short" ? pomoShortMin : phase === "long" ? pomoLongMin : pomoFocusMin) * 60000;
    }


    function pomoLabel(phase: string): string {
        return phase === "short" ? qsTr("Short break") : phase === "long" ? qsTr("Long break") : qsTr("Focus");
    }


    function setPomoLength(phase: string, min: int): void {
        if (pomoActive)
            return;
        min = Math.max(1, Math.min(120, min));
        if (phase === "short")
            pomoShortMin = min;
        else if (phase === "long")
            pomoLongMin = min;
        else
            pomoFocusMin = min;
        save();
    }


    function nextLine(kind: string): string {
        const source = kind === "short" ? Lines.shortBreak : kind === "long" ? Lines.longBreak : kind === "cycle" ? Lines.cycleDone : Lines.focus;
        let bag = lineBags[kind];
        if (!bag || bag.length === 0) {
            bag = source.slice();
            for (let i = bag.length - 1; i > 0; i--) {
                const j = Math.floor(Math.random() * (i + 1));
                [bag[i], bag[j]] = [bag[j], bag[i]];
            }
            // Don't start a fresh bag with the line that was just shown.
            if (bag.length > 1 && bag[bag.length - 1] === pomoLine)
                [bag[0], bag[bag.length - 1]] = [bag[bag.length - 1], bag[0]];
        }
        const line = bag.pop();
        const bags = Object.assign({}, lineBags);
        bags[kind] = bag;
        lineBags = bags;
        return line ?? "";
    }


    function markHint(which: string): void {
        if (which === "scroll" && !scrollHintSeen)
            scrollHintSeen = true;
        else if (which === "day" && !dayHintSeen)
            dayHintSeen = true;
        else
            return;
        save();
    }


    function syncDnd(): void {
        if (wantDnd) {
            if (!Notifs.dnd)
                dndOn.restart();
        } else {
            dndOn.stop();
            if (dndOwned) {
                dndOwned = false;
                if (Notifs.dnd)
                    Notifs.dnd = false;
            }
        }
        save();
    }


    // Pause or resume whatever's running: timer or focus first, then the stopwatch.
    // A finished timer gets dismissed. Used by middle-click on the bar clock and the
    // clockPause shortcut.
    function togglePause(): void {
        if (timerFinished)
            resetTimer();
        else if (timerRunning)
            pauseTimer();
        else if (timerPaused || pomoWaiting)
            startTimer();
        else if (swRunning)
            pauseStopwatch();
        else if (swStarted)
            startStopwatch();
    }


    // Start a focus session, or pause/resume the current one. Leaves a plain timer alone.
    function toggleFocus(): void {
        if (pomoActive)
            timerRunning ? pauseTimer() : startTimer();
        else if (!timerActive && !timerFinished)
            startPomodoro();
    }


    // Same shortcut again closes it; another one switches page.
    function openPage(page: int, focus: bool): void {
        const showing = popoutPage === 1 ? (popoutMode === 1 ? "focus" : "timer") : popoutPage;
        const wanted = focus ? "focus" : page === 1 ? "timer" : page;
        if (popoutPage >= 0 && showing === wanted) {
            closeRequested();
            return;
        }
        requestedPage = page;
        requestFocus = focus;
        popoutPinned = true;
        openRequested(page);
    }


    function startPomodoro(): void {
        pomoActive = true;
        pomoPhase = "focus";
        pomoRound = 0;
        pomoLine = nextLine("focus");
        timerEnd = 0;
        timerPausedLeft = 0;
        timerFinished = false;
        timerDuration = pomoLength("focus");
        startTimer();
    }


    function stopPomodoro(): void {
        pomoActive = false;
        pomoPhase = "focus";
        pomoRound = 0;
        resetTimer();
    }


    // Moves to the next phase. Called when a phase runs out, or early by skip.
    function nextPomoPhase(announce: bool): void {
        const finished = pomoPhase;
        // Only focus phases that ran out on their own count towards stats.
        if (announce && finished === "focus")
            FocusStats.recordFocus(timerDuration / 60000);
        if (finished === "focus") {
            pomoRound += 1;
            pomoPhase = pomoRound >= pomoRounds ? "long" : "short";
        } else {
            if (finished === "long")
                pomoRound = 0;
            pomoPhase = "focus";
        }

        timerEnd = 0;
        timerPausedLeft = 0;
        timerFinished = false;
        timerDuration = pomoLength(pomoPhase);

        // Finishing the last focus round of a cycle gets a congratulations instead.
        const kind = finished === "focus" && pomoPhase === "long" ? "cycle" : pomoPhase;
        pomoLine = nextLine(kind);
        if (announce && kind === "cycle")
            FocusStats.recordCycle();
        dndBackedOff = false;
        // Off before the "focus done" notification goes out, so it isn't swallowed.
        syncDnd();

        if (announce) {
            const next = formatShort(timerDuration);
            const title = kind === "cycle" ? qsTr("Cycle complete · %1 break").arg(next) : kind === "focus" ? qsTr("Back to focus · %1").arg(next) : qsTr("Focus done · %1 break").arg(next);
            const icon = kind === "cycle" ? "celebration" : kind === "focus" ? "spa" : "coffee";
            Notifs.addShellNotification({
                appName: qsTr("Focus"),
                summary: title,
                body: pomoLine,
                materialIcon: icon
            });
            playSound();
        }

        if (pomoAutoStart)
            startTimer();
        else
            save();
    }


    function playSound(): void {
        if (!soundEnabled)
            return;
        Audio.playSystemSound(GlobalConfig.services.timerAlarmSound, 1);
    }


    function setTimerDuration(ms: real): void {
        if (timerActive || pomoActive)
            return;
        timerDuration = Math.max(1000, Math.min(ms, 100 * 3600 * 1000 - 1000));
        timerFinished = false;
        save();
    }


    function startTimer(): void {
        now = Date.now();
        timerEnd = now + (timerPaused ? timerPausedLeft : timerDuration);
        timerPausedLeft = 0;
        timerFinished = false;
        save();
    }


    function pauseTimer(): void {
        if (!timerRunning)
            return;
        timerPausedLeft = Math.max(1, timerEnd - Date.now());
        timerEnd = 0;
        save();
    }


    function resetTimer(): void {
        timerEnd = 0;
        timerPausedLeft = 0;
        timerFinished = false;
        timerLabel = "";
        save();
    }


    function addTimerTime(ms: real): void {
        if (!timerActive) {
            setTimerDuration(timerDuration + ms);
            return;
        }
        if (timerRunning)
            timerEnd += ms;
        else
            timerPausedLeft += ms;
        timerDuration += ms;
        save();
    }


    function finishTimer(): void {
        if (pomoActive) {
            nextPomoPhase(true);
            return;
        }

        timerEnd = 0;
        timerPausedLeft = 0;
        timerFinished = true;
        save();

        // The caller's own message when it gave one (the assistant's tool does), so the
        // notification says why the timer was set, not just that it ended.
        const body = timerLabel || qsTr("Your %1 timer has finished").arg(root.formatShort(root.timerDuration));
        Notifs.addShellNotification({
            appName: qsTr("Timers"),
            summary: qsTr("Time's up"),
            body: body,
            materialIcon: "timer"
        });
        timerLabel = "";
        playSound();
    }


    function swElapsed(): real {
        return swAccum + (swRunning ? Date.now() - swStart : 0);
    }


    function startStopwatch(): void {
        if (swRunning)
            return;
        swStart = Date.now();
        save();
    }


    function pauseStopwatch(): void {
        if (!swRunning)
            return;
        swAccum += Date.now() - swStart;
        swStart = 0;
        save();
    }


    function lap(): void {
        if (!swRunning)
            return;
        laps = [...laps, swElapsed()];
        save();
    }


    function resetStopwatch(): void {
        swStart = 0;
        swAccum = 0;
        laps = [];
        save();
    }


    // "5 min", "1 h 30 min", "45 s"
    function formatShort(ms: real): string {
        const total = Math.round(ms / 1000);
        const h = Math.floor(total / 3600);
        const m = Math.floor(total / 60) % 60;
        const s = total % 60;
        const parts = [];
        if (h > 0)
            parts.push(qsTr("%1 h").arg(h));
        if (m > 0)
            parts.push(qsTr("%1 min").arg(m));
        if (s > 0 && h === 0)
            parts.push(qsTr("%1 s").arg(s));
        return parts.join(" ") || qsTr("0 s");
    }


    // Counting down, so round up: a timer with 0.4s left still shows 00:01.
    function formatTimer(ms: real): string {
        const total = Math.ceil(ms / 1000);
        const h = Math.floor(total / 3600);
        const m = Math.floor(total / 60) % 60;
        const s = total % 60;
        const pad = n => n.toString().padStart(2, "0");
        return h > 0 ? `${h}:${pad(m)}:${pad(s)}` : `${pad(m)}:${pad(s)}`;
    }


    function formatStopwatch(ms: real): string {
        const cs = Math.floor(ms / 10) % 100;
        const total = Math.floor(ms / 1000);
        const h = Math.floor(total / 3600);
        const m = Math.floor(total / 60) % 60;
        const s = total % 60;
        const pad = n => n.toString().padStart(2, "0");
        return h > 0 ? `${h}:${pad(m)}:${pad(s)}.${pad(cs)}` : `${pad(m)}:${pad(s)}.${pad(cs)}`;
    }


    function save(): void {
        if (!ready)
            return;
        saveTimer.restart();
    }


    /// Starts a timer from a duration as typed, e.g. `25m`, `1h30` or `90s`. The grammar
    /// lives in duration.js so the command line and the assistant share it.
    function startFor(duration: string, label: string): void {
        const seconds = Duration.parse(duration);
        if (seconds <= 0)
            return;
        if (timerActive || pomoActive)
            resetTimer();
        timerLabel = label;
        setTimerDuration(seconds * 1000);
        startTimer();
    }


    function clearTimer(): void {
        if (pomoActive)
            stopPomodoro();
        else
            resetTimer();
        timerLabel = "";
    }


    onWantDndChanged: syncDnd()


    Timer {
        id: dndOn

        interval: 1500
        onTriggered: {
            if (root.wantDnd && !Notifs.dnd) {
                root.dndOwned = true;
                Notifs.dnd = true;
                root.save();
            }
        }
    }


    Connections {
        // You turned DND off yourself while we had it on: respect that for this phase.
        function onDndChanged(): void {
            if (!Notifs.dnd && root.dndOwned) {
                root.dndOwned = false;
                root.dndBackedOff = true;
                root.save();
            }
        }

        target: Notifs
    }


    CustomShortcut {
        name: "clockCalendar"
        description: qsTr("Open the clock popout on the calendar")
        onPressed: root.openPage(0, false)
    }


    CustomShortcut {
        name: "clockTimer"
        description: qsTr("Open the clock popout on the timer")
        onPressed: root.openPage(1, false)
    }


    CustomShortcut {
        name: "clockFocus"
        description: qsTr("Open the clock popout on Focus (Pomodoro)")
        onPressed: root.openPage(1, true)
    }


    CustomShortcut {
        name: "clockStopwatch"
        description: qsTr("Open the clock popout on the stopwatch")
        onPressed: root.openPage(2, false)
    }


    CustomShortcut {
        name: "clockWorld"
        description: qsTr("Open the clock popout on world clocks")
        onPressed: root.openPage(3, false)
    }


    // Bind in Hyprland, e.g.  bind = SUPER, P, global, caelestia:focusToggle
    CustomShortcut {
        name: "focusToggle"
        description: qsTr("Start a focus session, or pause/resume the current one")
        onPressed: root.toggleFocus()
    }


    CustomShortcut {
        name: "clockPause"
        description: qsTr("Pause or resume the running timer, focus session or stopwatch")
        onPressed: root.togglePause()
    }


    Timer {
        running: root.timerRunning
        repeat: true
        interval: 200
        triggeredOnStart: true
        onTriggered: {
            root.now = Date.now();
            if (root.now >= root.timerEnd)
                root.finishTimer();
        }
    }


    Timer {
        id: saveTimer

        interval: 300
        onTriggered: storage.setText(JSON.stringify({
            timerDuration: root.timerDuration,
            timerEnd: root.timerEnd,
            timerPausedLeft: root.timerPausedLeft,
            timerLabel: root.timerLabel,
            swStart: root.swStart,
            swAccum: root.swAccum,
            laps: root.laps,
            pomoActive: root.pomoActive,
            pomoPhase: root.pomoPhase,
            pomoRound: root.pomoRound,
            pomoFocusMin: root.pomoFocusMin,
            pomoShortMin: root.pomoShortMin,
            pomoLongMin: root.pomoLongMin,
            pomoRounds: root.pomoRounds,
            pomoAutoStart: root.pomoAutoStart,
            pomoLine: root.pomoLine,
            scrollHintSeen: root.scrollHintSeen,
            dayHintSeen: root.dayHintSeen,
            pomoDnd: root.pomoDnd,
            chipCountdown: root.chipCountdown,
            headerSeconds: root.headerSeconds,
            dndOwned: root.dndOwned
        }))
    }


    FileView {
        id: storage

        printErrors: false
        path: `${Paths.state}/chrono.json`
        onLoaded: {
            try {
                const d = JSON.parse(text());
                root.timerDuration = d.timerDuration ?? root.timerDuration;
                root.timerEnd = d.timerEnd ?? 0;
                root.timerPausedLeft = d.timerPausedLeft ?? 0;
                root.timerLabel = d.timerLabel ?? "";
                root.swStart = d.swStart ?? 0;
                root.swAccum = d.swAccum ?? 0;
                root.laps = d.laps ?? [];
                root.pomoActive = d.pomoActive ?? false;
                root.pomoPhase = d.pomoPhase ?? "focus";
                root.pomoRound = d.pomoRound ?? 0;
                root.pomoFocusMin = d.pomoFocusMin ?? 25;
                root.pomoShortMin = d.pomoShortMin ?? 5;
                root.pomoLongMin = d.pomoLongMin ?? 15;
                root.pomoRounds = d.pomoRounds ?? 4;
                root.pomoAutoStart = d.pomoAutoStart ?? true;
                root.pomoLine = d.pomoLine ?? "";
                root.scrollHintSeen = d.scrollHintSeen ?? false;
                root.dayHintSeen = d.dayHintSeen ?? false;
                root.pomoDnd = d.pomoDnd ?? true;
                root.chipCountdown = d.chipCountdown ?? false;
                root.headerSeconds = d.headerSeconds ?? false;
                root.dndOwned = d.dndOwned ?? false;
            } catch (e) {}
            root.ready = true;
            root.syncDnd();
        }
        onLoadFailed: {
            root.ready = true;
        }
    }


    // The shell's IPC, so `caelestia shell timers ...` keeps working.
    IpcHandler {
        function start(seconds: int, message: string): void {
            root.startFor(`${seconds}s`, message);
        }

        function startFor(duration: string, message: string): void {
            root.startFor(duration, message);
        }

        function pause(): void {
            root.pauseTimer();
        }

        function resume(): void {
            root.startTimer();
        }

        function toggleActive(): void {
            root.togglePause();
        }

        function cancel(): void {
            root.clearTimer();
        }

        function clear(): void {
            root.clearTimer();
        }

        /// The running timer, with the seconds it has left, or an empty list.
        function list(): string {
            if (!root.timerActive && !root.timerFinished)
                return "[]";
            return JSON.stringify([{
                    id: "timer",
                    message: root.timerLabel,
                    remaining: Math.ceil(root.timerLeft / 1000)
                }]);
        }

        target: "timers"
    }
}
