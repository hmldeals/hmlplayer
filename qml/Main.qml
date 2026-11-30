import QtCore
import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Dialogs
import QtQuick.Layouts
import HMLPlayer

ApplicationWindow {
    id: win
    width: 1280
    height: 720
    minimumWidth: 320
    minimumHeight: 180
    visible: false   // shown by restoreWindow() at the size it was last closed with
    color: "#07080c"
    title: player.title ? player.title + " — HML Player" : "HML Player"
    // Frameless like PotPlayer: HML draws its own auto-hiding title bar.
    flags: Qt.Window | Qt.FramelessWindowHint | Qt.WindowMinimizeButtonHint
           | (onTop ? Qt.WindowStaysOnTopHint : 0)

    property url initialFile
    property bool onTop: true            // "always on top", saved in settings
    readonly property color accent: "#7c5cff"
    readonly property color accent2: "#22d3ee"
    readonly property string iconFont: "Segoe MDL2 Assets"

    Settings {
        id: winState
        category: "window"
        property alias alwaysOnTop: win.onTop
        // Last normal (non-maximized, non-fullscreen) geometry; w = 0 means never saved.
        property int x: 0
        property int y: 0
        property int w: 0
        property int h: 0
        property bool maximized: false
    }

    // Reopen at the size/position the window was closed with (if it still fits on a screen).
    function restoreWindow() {
        const r = { x: winState.x, y: winState.y, w: winState.w, h: winState.h }
        const onScreen = Qt.application.screens.some(s =>
            r.x + 80 < s.virtualX + s.width && r.x + r.w - 80 > s.virtualX
            && r.y >= s.virtualY - 10 && r.y + 40 < s.virtualY + s.height)
        if (r.w >= minimumWidth && r.h >= minimumHeight && onScreen) {
            x = r.x; y = r.y; width = r.w; height = r.h
        }
        if (winState.maximized) showMaximized()
        else show()
    }

    // Save geometry a moment after it settles, and only while in a normal window,
    // so a maximize/fullscreen transition never overwrites the normal size.
    Timer {
        id: saveGeometry
        interval: 400
        onTriggered: {
            if (win.visibility !== Window.Windowed) return
            winState.x = win.x; winState.y = win.y
            winState.w = win.width; winState.h = win.height
        }
    }
    onXChanged: saveGeometry.restart()
    onYChanged: saveGeometry.restart()
    onWidthChanged: saveGeometry.restart()
    onHeightChanged: saveGeometry.restart()
    onVisibilityChanged: {
        if (visibility === Window.Maximized) winState.maximized = true
        else if (visibility === Window.Windowed) winState.maximized = false
        // Minimized / FullScreen / Hidden keep the last state.
    }

    // Called from C++ when HML Player is launched again (e.g. double-clicking
    // another video): play that file here and bring this window forward.
    function openFromOtherInstance(fileUrl) {
        if (fileUrl !== "") player.open(fileUrl)
        if (visibility === Window.Minimized) winState.maximized ? showMaximized() : showNormal()
        raise()
        requestActivate()
    }

    // ------------------------------------------------------ window state
    readonly property bool isFull: visibility === Window.FullScreen
    readonly property bool isMax: visibility === Window.Maximized
    property bool wasMaximized: false

    function toggleFullScreen() {
        if (isFull) {
            wasMaximized ? showMaximized() : showNormal()
        } else {
            wasMaximized = isMax
            showFullScreen()
        }
    }
    function toggleMaximized() { isMax ? showNormal() : showMaximized() }

    // Layout size classes: 0 = tiny, 1 = medium, 2 = full set of controls.
    readonly property int sizeClass: width < 560 ? 0 : (width < 900 ? 1 : 2)
    readonly property bool tight: sizeClass === 0 || height < 420
    // Every control stays visible; buttons shrink so the whole row fits the bar.
    // Row = 10 icon buttons + play (1.3x) + 2 pills (~1.3x each) = ~13.9 button widths.
    readonly property real barInner: width - 2 * (tight ? 6 : 14) - 2 * (tight ? 10 : 18)
    readonly property real volSliderW: sizeClass >= 2 ? 110 : (sizeClass === 1 ? 70 : 0)
    readonly property int btnSize: Math.max(18, Math.min(40, Math.floor((barInner - volSliderW - 30) / 13.9)))

    // ------------------------------------------- auto-hiding bars & cursor
    // Each bar shows only while the mouse is in its zone (or it's in use),
    // and hides shortly after the mouse leaves.
    property bool mouseInTop: false
    property bool mouseInBottom: false
    property bool cursorIdle: false
    readonly property bool wantTop: !player.hasMedia || mouseInTop || topHover.hovered || topDrag.pressed
    readonly property bool wantBottom: player.hasMedia && (mouseInBottom || barHover.hovered || seekSlider.pressed
                                       || subMenu.opened || audioMenu.opened || adjustPanel.opened || urlDialog.opened)
    property bool topShown: true
    property bool bottomShown: false
    onWantTopChanged: { if (wantTop) { topShown = true; topHide.stop() } else topHide.restart() }
    onWantBottomChanged: { if (wantBottom) { bottomShown = true; bottomHide.stop() } else bottomHide.restart() }
    Timer { id: topHide; interval: 600; onTriggered: win.topShown = false }
    Timer { id: bottomHide; interval: 600; onTriggered: win.bottomShown = false }
    Timer {
        id: cursorTimer
        interval: 2000
        onTriggered: win.cursorIdle = player.hasMedia && !win.wantTop && !win.wantBottom
    }

    function trackMouse(y) {
        mouseInTop = y < topBar.height + 24
        mouseInBottom = y > height - (bar.height + bar.anchors.bottomMargin + 40)
        cursorIdle = false
        cursorTimer.restart()
    }

    function fmt(s) {
        if (!isFinite(s) || s < 0) s = 0
        s = Math.floor(s)
        const h = Math.floor(s / 3600), m = Math.floor(s % 3600 / 60), sec = s % 60
        const p = n => (n < 10 ? "0" : "") + n
        return (h > 0 ? h + ":" + p(m) : m) + ":" + p(sec)
    }
    // "English (ENG)  ·  aac 2ch" style label for a track from player.tracks.
    readonly property var langNames: ({
        en: "English", eng: "English", bn: "Bangla", ben: "Bangla", hi: "Hindi", hin: "Hindi",
        ur: "Urdu", urd: "Urdu", ar: "Arabic", ara: "Arabic", fr: "French", fre: "French", fra: "French",
        es: "Spanish", spa: "Spanish", de: "German", ger: "German", deu: "German", it: "Italian", ita: "Italian",
        ja: "Japanese", jpn: "Japanese", ko: "Korean", kor: "Korean", zh: "Chinese", chi: "Chinese", zho: "Chinese",
        ru: "Russian", rus: "Russian", pt: "Portuguese", por: "Portuguese", tr: "Turkish", tur: "Turkish",
        ta: "Tamil", tam: "Tamil", te: "Telugu", tel: "Telugu", id: "Indonesian", ind: "Indonesian"
    })
    function trackLabel(t) {
        const code = t.lang ? String(t.lang).toLowerCase() : ""
        const lang = langNames[code] || code.toUpperCase()
        let name = t.title ? String(t.title) : (lang ? lang : "Track " + t.id)
        if (t.title && lang && name.indexOf(lang) < 0) name += " (" + lang + ")"
        const extra = []
        if (t.codec) extra.push(t.codec)
        if (t["demux-channel-count"]) extra.push(t["demux-channel-count"] + "ch")
        if (t.external) extra.push("file")
        return name + (extra.length ? "  ·  " + extra.join(" ") : "")
    }
    function osd(text) { osdText.text = text; osdBox.opacity = 1; osdTimer.restart() }

    Component.onCompleted: {
        restoreWindow()
        if (initialFile.toString() !== "") player.open(initialFile)
    }

    // Lift subtitles above the control bar while it is visible.
    // mpv measures sub-margin-y in a 720-pixel-tall reference frame.
    readonly property int subMargin: bottomShown
        ? Math.round((bar.height + bar.anchors.bottomMargin + 12) / Math.max(win.height, 1) * 720) : 22
    onSubMarginChanged: player.setMpvProperty("sub-margin-y", subMargin)

    // ---------------------------------------------------------------- video
    MpvObject {
        id: player
        anchors.fill: parent
    }

    // ------------------------------------------------- mouse / drag & drop
    MouseArea {
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: win.cursorIdle ? Qt.BlankCursor : Qt.ArrowCursor
        // Moving the window by dragging the video:
        //   * press and drag, or
        //   * double-click and keep the button down on the second click, then drag.
        // A double-click released without dragging toggles fullscreen as before.
        property point pressPos
        property bool dragged: false
        property bool pendingFullscreen: false   // second click of a double-click is held
        onPressed: mouse => { pressPos = Qt.point(mouse.x, mouse.y); dragged = false }
        onPositionChanged: mouse => {
            win.trackMouse(mouse.y)
            if (pressed && !dragged && !win.isFull
                    && Math.abs(mouse.x - pressPos.x) + Math.abs(mouse.y - pressPos.y) > 6) {
                dragged = true
                pendingFullscreen = false  // it was a double-click-drag, not a fullscreen toggle
                clickTimer.stop()          // moving the window must not pause playback
                win.startSystemMove()
            }
        }
        onReleased: {
            if (pendingFullscreen) toggleFullScreen()
            pendingFullscreen = false
        }
        onExited: { win.mouseInTop = false; win.mouseInBottom = false }
        // A single click pauses only once it's clear it isn't a double-click,
        // so double-click toggles fullscreen without touching playback.
        onClicked: if (!dragged) clickTimer.restart()
        // Decide on release: drag => move window, no drag => fullscreen.
        onDoubleClicked: { clickTimer.stop(); pendingFullscreen = true }
        onWheel: wheel => {
            player.setVolume(player.volume + (wheel.angleDelta.y > 0 ? 5 : -5))
            osd("Volume " + Math.round(Math.max(0, Math.min(130, player.volume + (wheel.angleDelta.y > 0 ? 5 : -5)))) + "%")
        }
        Timer {
            id: clickTimer
            interval: Application.styleHints.mouseDoubleClickInterval
            onTriggered: if (player.hasMedia) player.togglePause()
        }
    }

    DropArea {
        anchors.fill: parent
        onDropped: drop => {
            if (!drop.hasUrls) return
            const url = drop.urls[0]
            // A subtitle dropped on a playing video is added to it, not opened.
            if (player.hasMedia && /\.(srt|ass|ssa|vtt|sub|sup|idx)$/i.test(url.toString())) {
                player.addSubtitle(url)
                osd("Subtitle loaded")
            } else {
                player.open(url)
            }
        }
    }

    // --------------------------------------------------------- empty state
    Column {
        visible: !player.hasMedia
        anchors.centerIn: parent
        spacing: win.tight ? 10 : 18

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: "HML"
            font.pixelSize: win.tight ? 40 : 72
            font.weight: Font.Black
            font.letterSpacing: win.tight ? 3 : 6
            color: win.accent
        }
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: "Drop a video here, or press Ctrl+O"
            font.pixelSize: win.tight ? 12 : 15
            color: "#8a90a6"
        }
        PillButton {
            anchors.horizontalCenter: parent.horizontalCenter
            label: "Open file"
            glyph: ""
            onClicked: fileDialog.open()
        }
    }

    // ------------------------------------------------------------ top bar
    Rectangle {
        id: topBar
        anchors { left: parent.left; right: parent.right; top: parent.top }
        height: win.tight ? 34 : 42
        opacity: win.topShown ? 1 : 0
        visible: opacity > 0
        Behavior on opacity { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
        gradient: Gradient {
            GradientStop { position: 0; color: "#e6000000" }
            GradientStop { position: 1; color: "#66000000" }
        }

        HoverHandler { id: topHover }

        // Drag the bar to move the window; double-click to maximize/restore.
        MouseArea {
            id: topDrag
            anchors.fill: parent
            property point pressPos
            onPressed: mouse => pressPos = Qt.point(mouse.x, mouse.y)
            onPositionChanged: mouse => {
                if (pressed && !win.isFull
                        && Math.abs(mouse.x - pressPos.x) + Math.abs(mouse.y - pressPos.y) > 4)
                    win.startSystemMove()
            }
            onDoubleClicked: if (!win.isFull) win.toggleMaximized()
        }

        RowLayout {
            anchors { fill: parent; leftMargin: 14; rightMargin: 0 }
            spacing: 10
            Text {
                text: "HML"
                color: win.accent
                font.pixelSize: win.tight ? 13 : 15
                font.weight: Font.Black
                font.letterSpacing: 2
            }
            Text {
                Layout.fillWidth: true
                elide: Text.ElideRight
                text: player.title
                color: "#e6e8f0"
                font.pixelSize: win.tight ? 12 : 13
            }
            RowLayout {
                spacing: 0
                Layout.fillHeight: true
                WinButton {
                    glyph: win.onTop ? "" : ""
                    tip: win.onTop ? "Always on top: ON" : "Always on top: OFF"
                    lit: win.onTop
                    onClicked: { win.onTop = !win.onTop; osd(win.onTop ? "Always on top" : "Not on top") }
                }
                WinButton { glyph: ""; tip: "Minimize"; onClicked: win.showMinimized() }
                WinButton {
                    visible: !win.isFull
                    glyph: win.isMax ? "" : ""
                    tip: win.isMax ? "Restore" : "Maximize"
                    onClicked: win.toggleMaximized()
                }
                WinButton { glyph: ""; tip: "Close"; danger: true; onClicked: Qt.quit() }
            }
        }
    }

    // ---------------------------------------------------- bottom controls
    Rectangle {
        id: bar
        anchors {
            left: parent.left; right: parent.right; bottom: parent.bottom
            margins: win.tight ? 6 : 14
        }
        height: Math.round(win.btnSize * 1.3) + (win.tight ? 26 : 40)
        radius: win.tight ? 12 : 18
        color: "#b3101320"
        border.color: "#26ffffff"
        opacity: win.bottomShown ? 1 : 0
        visible: opacity > 0
        Behavior on opacity { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }

        HoverHandler { id: barHover }

        ColumnLayout {
            anchors {
                fill: parent
                leftMargin: win.tight ? 10 : 18; rightMargin: win.tight ? 10 : 18
                topMargin: win.tight ? 4 : 10; bottomMargin: win.tight ? 4 : 10
            }
            spacing: win.tight ? 0 : 4

            // seek bar
            RowLayout {
                Layout.fillWidth: true
                spacing: win.tight ? 8 : 12
                Text { text: fmt(seekSlider.pressed ? seekSlider.value : player.position); color: "#d6d9e6"; font.pixelSize: win.tight ? 11 : 12 }
                FancySlider {
                    id: seekSlider
                    Layout.fillWidth: true
                    from: 0
                    to: Math.max(player.duration, 0.001)
                    onMoved: player.seek(value)
                    Binding on value { value: player.position; when: !seekSlider.pressed; restoreMode: Binding.RestoreNone }

                    // A-B loop range on the seek bar
                    Rectangle {
                        readonly property real span: Math.max(player.duration, 0.001)
                        readonly property real endT: player.loopB >= 0 ? player.loopB : player.position
                        visible: player.loopA >= 0
                        x: seekSlider.leftPadding + seekSlider.availableWidth * Math.min(player.loopA, endT) / span
                        width: Math.max(3, seekSlider.availableWidth * Math.abs(endT - player.loopA) / span)
                        y: seekSlider.topPadding + seekSlider.availableHeight / 2 - height / 2
                        height: 10
                        radius: 3
                        color: "#55facc15"
                        border.color: "#facc15"
                        border.width: player.loopB >= 0 ? 1 : 0
                    }
                }
                Text { text: fmt(player.duration); color: "#8a90a6"; font.pixelSize: win.tight ? 11 : 12 }
            }

            // buttons — less important ones drop out as the window shrinks
            RowLayout {
                Layout.fillWidth: true
                spacing: win.tight ? 2 : 6

                IconButton { glyph: ""; tip: "Back 10s (←)"; onClicked: player.seekRelative(-10) }
                IconButton {
                    glyph: player.paused ? "" : ""
                    tip: "Play / Pause (Space)"
                    big: true
                    onClicked: player.togglePause()
                }
                IconButton { glyph: ""; tip: "Forward 10s (→)"; onClicked: player.seekRelative(10) }
                IconButton { glyph: ""; tip: "Open file (Ctrl+O)"; onClicked: fileDialog.open() }
                IconButton { glyph: ""; tip: "Open URL / stream (Ctrl+U)"; onClicked: urlDialog.open() }

                Item { Layout.fillWidth: true }

                PillButton {
                    // A-B repeat: shows the step the next click performs.
                    label: player.loopA < 0 ? "A" : (player.loopB < 0 ? "A-?" : "A-B")
                    compact: true
                    lit: player.loopA >= 0
                    ToolTip.visible: hovered
                    ToolTip.delay: 600
                    ToolTip.text: "A-B repeat (L) — right-click to clear"
                    onClicked: player.cycleAbLoop()
                    TapHandler { acceptedButtons: Qt.RightButton; onTapped: player.clearAbLoop() }
                }
                PillButton {
                    label: player.speed.toFixed(2).replace(/\.?0+$/, "") + "×"
                    compact: true
                    onClicked: {
                        const steps = [0.5, 0.75, 1, 1.25, 1.5, 2]
                        const i = steps.findIndex(s => Math.abs(s - player.speed) < 0.01)
                        player.setSpeed(steps[(i + 1) % steps.length])
                    }
                }
                IconButton {
                    glyph: ""
                    tip: "Subtitles (S)"
                    active: player.subId > 0
                    onClicked: subMenu.opened ? subMenu.close() : subMenu.open()
                    TrackMenu { id: subMenu; heading: "Subtitles"; kind: "sub" }
                }
                IconButton {
                    glyph: ""
                    tip: "Audio track (A)"
                    onClicked: audioMenu.opened ? audioMenu.close() : audioMenu.open()
                    TrackMenu { id: audioMenu; heading: "Audio"; kind: "audio" }
                }
                IconButton { glyph: ""; tip: "Screenshot (Ctrl+E)"; onClicked: player.screenshot() }
                IconButton {
                    glyph: ""
                    tip: "Video & audio adjust (E)"
                    active: adjustPanel.opened || adjustPanel.modified
                    onClicked: adjustPanel.opened ? adjustPanel.close() : adjustPanel.open()
                }
                IconButton {
                    glyph: player.muted || player.volume === 0 ? "" : ""
                    tip: "Mute (M)"
                    onClicked: player.toggleMute()
                }
                FancySlider {
                    visible: win.sizeClass >= 1   // volume slider: mute + wheel cover tiny windows
                    Layout.preferredWidth: win.volSliderW
                    from: 0; to: 100
                    value: player.volume
                    onMoved: player.setVolume(value)
                }
                IconButton {
                    glyph: win.isFull ? "" : ""
                    tip: "Fullscreen (F / double-click)"
                    onClicked: toggleFullScreen()
                }
            }
        }
    }

    // ------------------------------------------- resize from window edges
    // (the window is frameless, so HML provides its own resize handles)
    Item {
        anchors.fill: parent
        visible: !win.isFull && !win.isMax
        readonly property int g: 6   // grip thickness
        ResizeGrip { edges: Qt.LeftEdge; anchors { left: parent.left; top: parent.top; bottom: parent.bottom } width: parent.g; cursorShape: Qt.SizeHorCursor }
        ResizeGrip { edges: Qt.RightEdge; anchors { right: parent.right; top: parent.top; bottom: parent.bottom } width: parent.g; cursorShape: Qt.SizeHorCursor }
        ResizeGrip { edges: Qt.TopEdge; anchors { left: parent.left; right: parent.right; top: parent.top } height: parent.g; cursorShape: Qt.SizeVerCursor }
        ResizeGrip { edges: Qt.BottomEdge; anchors { left: parent.left; right: parent.right; bottom: parent.bottom } height: parent.g; cursorShape: Qt.SizeVerCursor }
        ResizeGrip { edges: Qt.LeftEdge | Qt.TopEdge; width: parent.g * 2; height: width; cursorShape: Qt.SizeFDiagCursor }
        ResizeGrip { edges: Qt.RightEdge | Qt.BottomEdge; anchors { right: parent.right; bottom: parent.bottom } width: parent.g * 2; height: width; cursorShape: Qt.SizeFDiagCursor }
        ResizeGrip { edges: Qt.RightEdge | Qt.TopEdge; anchors { right: parent.right; top: parent.top } width: parent.g * 2; height: width; cursorShape: Qt.SizeBDiagCursor }
        ResizeGrip { edges: Qt.LeftEdge | Qt.BottomEdge; anchors { left: parent.left; bottom: parent.bottom } width: parent.g * 2; height: width; cursorShape: Qt.SizeBDiagCursor }
    }

    // ------------------------------------------------------------------ OSD
    Rectangle {
        id: osdBox
        anchors { top: parent.top; right: parent.right; topMargin: (win.topShown ? topBar.height : 0) + 14; rightMargin: 20 }
        width: osdText.implicitWidth + 32
        height: 40
        radius: 12
        color: "#cc101320"
        opacity: 0
        Behavior on opacity { NumberAnimation { duration: 180 } }
        Text { id: osdText; anchors.centerIn: parent; color: "white"; font.pixelSize: 15 }
        Timer { id: osdTimer; interval: 1200; onTriggered: osdBox.opacity = 0 }
    }

    // ------------------------------------------------------------ shortcuts
    Shortcut { sequence: "Space"; onActivated: player.togglePause() }
    Shortcut { sequence: "Left"; onActivated: { player.seekRelative(-5); osd("−5s") } }
    Shortcut { sequence: "Right"; onActivated: { player.seekRelative(5); osd("+5s") } }
    Shortcut { sequence: "Up"; onActivated: { player.setVolume(player.volume + 5); osd("Volume " + Math.round(player.volume + 5) + "%") } }
    Shortcut { sequence: "Down"; onActivated: { player.setVolume(player.volume - 5); osd("Volume " + Math.max(0, Math.round(player.volume - 5)) + "%") } }
    Shortcut { sequence: "M"; onActivated: player.toggleMute() }
    Shortcut { sequences: ["F", "Return"]; onActivated: toggleFullScreen() }
    Shortcut { sequence: "Escape"; onActivated: if (win.visibility === Window.FullScreen) win.showNormal() }
    Shortcut { sequences: [StandardKey.Open]; onActivated: fileDialog.open() }
    Shortcut { sequence: "S"; onActivated: { win.pendingOsd = "sub"; player.command(["cycle", "sub"]) } }
    Shortcut { sequence: "A"; onActivated: { win.pendingOsd = "audio"; player.command(["cycle", "audio"]) } }
    Shortcut { sequence: ","; onActivated: { player.setSubDelay(player.subDelay - 0.1); osd("Subtitle delay " + (player.subDelay - 0.1).toFixed(1) + "s") } }
    Shortcut { sequence: "."; onActivated: { player.setSubDelay(player.subDelay + 0.1); osd("Subtitle delay " + (player.subDelay + 0.1).toFixed(1) + "s") } }

    // Show which track was picked when the S / A shortcuts cycle tracks.
    property string pendingOsd: ""
    Connections {
        target: player
        function onSubIdChanged() {
            if (win.pendingOsd !== "sub") return
            win.pendingOsd = ""
            const t = player.tracks.find(t => t.type === "sub" && t.id === player.subId)
            osd("Subtitles: " + (t ? trackLabel(t) : "Off"))
        }
        function onAudioIdChanged() {
            if (win.pendingOsd !== "audio") return
            win.pendingOsd = ""
            const t = player.tracks.find(t => t.type === "audio" && t.id === player.audioId)
            osd("Audio: " + (t ? trackLabel(t) : "Off"))
        }
    }

    Shortcut { sequence: "L"; onActivated: player.cycleAbLoop() }
    Shortcut { sequence: "Ctrl+E"; onActivated: player.screenshot() }
    Shortcut { sequence: "Ctrl+U"; onActivated: urlDialog.open() }
    Shortcut { sequence: "E"; onActivated: adjustPanel.opened ? adjustPanel.close() : adjustPanel.open() }

    Connections {
        target: player
        function onErrorOccurred(message) { osd("⚠  " + message) }
        function onScreenshotSaved(path) { osd("Screenshot saved: " + path.split(/[\\/]/).pop()) }
        function onAbLoopChanged() {
            if (player.loopA < 0) osd("A-B repeat off")
            else if (player.loopB < 0) osd("Loop start A = " + fmt(player.loopA) + "  —  press L again for B")
            else osd("A-B repeat " + fmt(player.loopA) + " → " + fmt(player.loopB))
        }
    }

    // ---------------------------------------------------------- URL dialog
    Popup {
        id: urlDialog
        parent: Overlay.overlay
        anchors.centerIn: parent
        width: Math.min(560, win.width - 40)
        modal: true
        padding: 22
        Overlay.modal: Rectangle { color: "#99000000" }
        background: Rectangle { radius: 16; color: "#f2141826"; border.color: "#26ffffff" }
        onOpened: { urlField.text = ""; urlField.forceActiveFocus() }

        function go() {
            const text = urlField.text.trim()
            if (text === "") return
            close()
            player.open(text)
        }

        contentItem: ColumnLayout {
            spacing: 12
            Text { text: "Open URL"; color: "white"; font.pixelSize: 20; font.weight: Font.DemiBold }
            Text {
                text: "Direct video links, HLS (.m3u8), RTMP/RTSP streams"
                color: "#8a90a6"; font.pixelSize: 13
            }
            TextField {
                id: urlField
                Layout.fillWidth: true
                placeholderText: "https://…"
                placeholderTextColor: "#6b7186"
                color: "white"
                font.pixelSize: 14
                selectByMouse: true
                leftPadding: 14; rightPadding: 14; topPadding: 11; bottomPadding: 11
                background: Rectangle {
                    radius: 10
                    color: "#14ffffff"
                    border.color: urlField.activeFocus ? win.accent : "#26ffffff"
                }
                onAccepted: urlDialog.go()
            }
            RowLayout {
                Layout.fillWidth: true
                Layout.topMargin: 4
                spacing: 10
                Item { Layout.fillWidth: true }
                PillButton { label: "Cancel"; compact: true; onClicked: urlDialog.close() }
                PillButton { glyph: ""; label: "Play"; onClicked: urlDialog.go() }
            }
        }
    }

    // ------------------------------------------------- video & audio adjust
    Popup {
        id: adjustPanel
        parent: Overlay.overlay
        x: win.width - width - 20
        y: (win.topShown ? topBar.height : 0) + 12
        width: Math.min(380, win.width - 40)
        height: Math.min(implicitHeight, win.height - y - 20 - (win.bottomShown ? bar.height + 30 : 0))
        padding: 16
        closePolicy: Popup.CloseOnEscape
        background: Rectangle { radius: 16; color: "#f2141826"; border.color: "#26ffffff" }
        enter: Transition {
            NumberAnimation { property: "opacity"; from: 0; to: 1; duration: 160 }
            NumberAnimation { property: "x"; from: win.width - adjustPanel.width + 20; duration: 200; easing.type: Easing.OutCubic }
        }
        exit: Transition { NumberAnimation { property: "opacity"; to: 0; duration: 120 } }

        readonly property var videoProps: [
            { prop: "brightness", label: "Brightness" },
            { prop: "contrast", label: "Contrast" },
            { prop: "saturation", label: "Saturation" },
            { prop: "gamma", label: "Gamma" },
            { prop: "hue", label: "Hue" }
        ]
        readonly property var eqBands: ["31", "62", "125", "250", "500", "1k", "2k", "4k", "8k", "16k"]
        readonly property var eqPresets: [
            { name: "Flat",   g: [0, 0, 0, 0, 0, 0, 0, 0, 0, 0] },
            { name: "Bass",   g: [7, 6, 5, 3, 1, 0, 0, 0, 0, 0] },
            { name: "Vocal",  g: [-2, -2, -1, 1, 3, 4, 4, 2, 0, -1] },
            { name: "Treble", g: [0, 0, 0, 0, 0, 1, 3, 5, 6, 7] },
            { name: "Movie",  g: [4, 3, 1, 0, -1, 1, 3, 3, 2, 1] }
        ]

        property var vid: ({ brightness: 0, contrast: 0, saturation: 0, gamma: 0, hue: 0 })
        property int rotation: 0
        property bool flip: false
        property bool deinterlace: false
        property var eq: [0, 0, 0, 0, 0, 0, 0, 0, 0, 0]
        property real audioDelay: 0
        readonly property bool modified: Object.keys(vid).some(k => vid[k] !== 0) || rotation !== 0
                                         || flip || deinterlace || eq.some(g => g !== 0) || audioDelay !== 0

        function setVid(prop, v) {
            const o = Object.assign({}, vid); o[prop] = v; vid = o
            player.setMpvProperty(prop, v)
        }
        function resetVideo() {
            for (const p of videoProps) setVid(p.prop, 0)
            rotation = 0; player.setMpvProperty("video-rotate", 0)
            flip = false; player.setMpvProperty("vf", "")
            deinterlace = false; player.setMpvProperty("deinterlace", false)
        }
        function setEq(gains) { eq = gains; eqTimer.restart() }
        function resetAudio() {
            setEq([0, 0, 0, 0, 0, 0, 0, 0, 0, 0])
            audioDelay = 0; player.setMpvProperty("audio-delay", 0)
        }
        // Rebuilding the audio filter restarts audio briefly, so batch slider drags.
        Timer { id: eqTimer; interval: 180; onTriggered: player.setEqualizer(adjustPanel.eq) }

        contentItem: Flickable {
            clip: true
            contentHeight: panelCol.implicitHeight
            implicitHeight: panelCol.implicitHeight
            boundsBehavior: Flickable.StopAtBounds
            ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }

            ColumnLayout {
                id: panelCol
                width: parent.width
                spacing: 12

                RowLayout {
                    Layout.fillWidth: true
                    Text { text: "Adjust"; color: "white"; font.pixelSize: 18; font.weight: Font.DemiBold }
                    Item { Layout.fillWidth: true }
                    Chip { label: "Video"; selected: tabs.currentIndex === 0; onClicked: tabs.currentIndex = 0 }
                    Chip { label: "Audio"; selected: tabs.currentIndex === 1; onClicked: tabs.currentIndex = 1 }
                    IconButton { glyph: ""; implicitWidth: 32; implicitHeight: 32; onClicked: adjustPanel.close() }
                }

                StackLayout {
                    id: tabs
                    Layout.fillWidth: true
                    currentIndex: 0

                    // ---- Video tab
                    ColumnLayout {
                        spacing: 10
                        Repeater {
                            model: adjustPanel.videoProps
                            LabeledSlider {
                                required property var modelData
                                Layout.fillWidth: true
                                label: modelData.label
                                value: adjustPanel.vid[modelData.prop]
                                onUserChanged: v => adjustPanel.setVid(modelData.prop, v)
                            }
                        }
                        Flow {
                            Layout.fillWidth: true
                            Layout.topMargin: 4
                            spacing: 8
                            Chip {
                                label: "Rotate " + adjustPanel.rotation + "°"
                                selected: adjustPanel.rotation !== 0
                                onClicked: {
                                    adjustPanel.rotation = (adjustPanel.rotation + 90) % 360
                                    player.setMpvProperty("video-rotate", adjustPanel.rotation)
                                }
                            }
                            Chip {
                                label: "Mirror"
                                selected: adjustPanel.flip
                                onClicked: { adjustPanel.flip = !adjustPanel.flip; player.setMpvProperty("vf", adjustPanel.flip ? "hflip" : "") }
                            }
                            Chip {
                                label: "Deinterlace"
                                selected: adjustPanel.deinterlace
                                onClicked: { adjustPanel.deinterlace = !adjustPanel.deinterlace; player.setMpvProperty("deinterlace", adjustPanel.deinterlace) }
                            }
                        }
                        PillButton { Layout.alignment: Qt.AlignRight; label: "Reset video"; compact: true; onClicked: adjustPanel.resetVideo() }
                    }

                    // ---- Audio tab
                    ColumnLayout {
                        spacing: 10
                        Flow {
                            Layout.fillWidth: true
                            spacing: 8
                            Repeater {
                                model: adjustPanel.eqPresets
                                Chip {
                                    required property var modelData
                                    label: modelData.name
                                    selected: JSON.stringify(adjustPanel.eq) === JSON.stringify(modelData.g)
                                    onClicked: adjustPanel.setEq(modelData.g.slice())
                                }
                            }
                        }
                        RowLayout {
                            Layout.fillWidth: true
                            Layout.topMargin: 6
                            spacing: 0
                            Repeater {
                                model: adjustPanel.eqBands
                                EqSlider {
                                    required property string modelData
                                    required property int index
                                    Layout.fillWidth: true
                                    band: modelData
                                    gain: adjustPanel.eq[index]
                                    onUserChanged: v => {
                                        const g = adjustPanel.eq.slice(); g[index] = v
                                        adjustPanel.setEq(g)
                                    }
                                }
                            }
                        }
                        StepRow {
                            Layout.fillWidth: true
                            label: "Audio delay"
                            valueText: (adjustPanel.audioDelay >= 0 ? "+" : "") + adjustPanel.audioDelay.toFixed(1) + "s"
                            onDecrease: { adjustPanel.audioDelay = Math.round((adjustPanel.audioDelay - 0.1) * 10) / 10; player.setMpvProperty("audio-delay", adjustPanel.audioDelay) }
                            onIncrease: { adjustPanel.audioDelay = Math.round((adjustPanel.audioDelay + 0.1) * 10) / 10; player.setMpvProperty("audio-delay", adjustPanel.audioDelay) }
                        }
                        PillButton { Layout.alignment: Qt.AlignRight; label: "Reset audio"; compact: true; onClicked: adjustPanel.resetAudio() }
                    }
                }
            }
        }
    }

    FileDialog {
        id: subFileDialog
        title: "Load subtitle"
        nameFilters: ["Subtitles (*.srt *.ass *.ssa *.vtt *.sub *.sup *.idx)", "All files (*)"]
        onAccepted: { player.addSubtitle(selectedFile); osd("Subtitle loaded") }
    }

    FileDialog {
        id: fileDialog
        title: "Open video"
        nameFilters: ["Media files (*.mp4 *.mkv *.avi *.mov *.webm *.flv *.wmv *.m4v *.ts *.m2ts *.mpg *.mpeg *.3gp *.mp3 *.flac *.m4a)", "All files (*)"]
        onAccepted: player.open(selectedFile)
    }

    // ------------------------------------------------------- UI components
    component IconButton: AbstractButton {
        id: ib
        property string glyph
        property string tip
        property bool big: false
        property bool active: false   // highlights the glyph (e.g. subtitles on)
        focusPolicy: Qt.NoFocus
        implicitWidth: Math.round(big ? win.btnSize * 1.3 : win.btnSize)
        implicitHeight: implicitWidth
        hoverEnabled: true
        ToolTip.visible: hovered && tip !== ""
        ToolTip.text: tip
        ToolTip.delay: 600
        background: Rectangle {
            radius: width / 2
            color: ib.big ? win.accent : (ib.hovered ? "#22ffffff" : "transparent")
            scale: ib.pressed ? 0.92 : 1
            Behavior on scale { NumberAnimation { duration: 90 } }
            Behavior on color { ColorAnimation { duration: 120 } }
        }
        contentItem: Text {
            text: ib.glyph
            font.family: win.iconFont
            font.pixelSize: Math.max(9, Math.round(win.btnSize * (ib.big ? 0.5 : 0.4)))
            color: ib.active ? win.accent2 : "white"
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
        }
    }

    // Title-bar button (pin / minimize / maximize / close).
    component WinButton: AbstractButton {
        id: wb
        property string glyph
        property string tip
        property bool lit: false
        property bool danger: false   // red hover, for Close
        focusPolicy: Qt.NoFocus
        hoverEnabled: true
        implicitWidth: win.tight ? 38 : 46
        implicitHeight: topBar.height
        ToolTip.visible: hovered && tip !== ""
        ToolTip.text: tip
        ToolTip.delay: 600
        background: Rectangle {
            color: wb.hovered ? (wb.danger ? "#e81123" : "#26ffffff") : "transparent"
            Behavior on color { ColorAnimation { duration: 100 } }
        }
        contentItem: Text {
            text: wb.glyph
            font.family: win.iconFont
            font.pixelSize: win.tight ? 10 : 11
            color: wb.lit ? win.accent2 : "white"
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
        }
    }

    // Invisible strip along a window edge that starts a native resize.
    component ResizeGrip: MouseArea {
        property int edges
        hoverEnabled: true
        onPressed: win.startSystemResize(edges)
    }

    // One clickable line in a TrackMenu, with a check mark when selected.
    component MenuRow: AbstractButton {
        id: mr
        property string label
        property bool selected: false
        property string glyph: ""   // optional leading icon instead of the check
        focusPolicy: Qt.NoFocus
        hoverEnabled: true
        width: parent ? parent.width : 0
        implicitHeight: 36
        background: Rectangle { radius: 8; color: mr.hovered ? "#1fffffff" : "transparent" }
        contentItem: Row {
            spacing: 10
            leftPadding: 10
            Text {
                width: 18
                anchors.verticalCenter: parent.verticalCenter
                text: mr.glyph !== "" ? mr.glyph : (mr.selected ? "" : "")
                font.family: win.iconFont
                font.pixelSize: 13
                color: mr.glyph !== "" ? "#d6d9e6" : win.accent2
            }
            Text {
                width: mr.width - 48
                anchors.verticalCenter: parent.verticalCenter
                text: mr.label
                elide: Text.ElideRight
                font.pixelSize: 13
                font.weight: mr.selected ? Font.DemiBold : Font.Normal
                color: mr.selected ? "white" : "#c9cdda"
            }
        }
    }

    // "−  value  +" stepper row used for subtitle delay / size.
    component StepRow: RowLayout {
        id: sr
        property string label
        property string valueText
        signal decrease()
        signal increase()
        width: parent ? parent.width : 0
        height: 38
        spacing: 2
        Text { Layout.leftMargin: 12; text: sr.label; color: "#c9cdda"; font.pixelSize: 13 }
        Item { Layout.fillWidth: true }
        IconButton { glyph: ""; implicitWidth: 30; implicitHeight: 30; onClicked: sr.decrease() }
        Text {
            Layout.preferredWidth: 56
            horizontalAlignment: Text.AlignHCenter
            text: sr.valueText
            color: "white"
            font.pixelSize: 13
            font.weight: Font.DemiBold
        }
        IconButton { glyph: ""; implicitWidth: 30; implicitHeight: 30; onClicked: sr.increase() }
    }

    // Small toggle pill (tabs, presets, on/off options).
    component Chip: AbstractButton {
        id: ch
        property string label
        property bool selected: false
        focusPolicy: Qt.NoFocus
        hoverEnabled: true
        implicitHeight: 30
        implicitWidth: chText.implicitWidth + 24
        background: Rectangle {
            radius: height / 2
            color: ch.selected ? "#337c5cff" : (ch.hovered ? "#1fffffff" : "#0fffffff")
            border.color: ch.selected ? win.accent : "#1fffffff"
        }
        contentItem: Text {
            id: chText
            text: ch.label
            color: ch.selected ? "white" : "#c9cdda"
            font.pixelSize: 12
            font.weight: ch.selected ? Font.DemiBold : Font.Normal
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
        }
    }

    // "Brightness ……… +12" with a -100..100 slider; double-click resets to 0.
    component LabeledSlider: ColumnLayout {
        id: ls
        property string label
        property real value: 0
        signal userChanged(real v)
        spacing: 0
        RowLayout {
            Layout.fillWidth: true
            Text { text: ls.label; color: "#c9cdda"; font.pixelSize: 13 }
            Item { Layout.fillWidth: true }
            Text {
                text: (ls.value > 0 ? "+" : "") + Math.round(ls.value)
                color: ls.value !== 0 ? win.accent2 : "#6b7186"
                font.pixelSize: 12
                font.weight: Font.DemiBold
            }
        }
        FancySlider {
            Layout.fillWidth: true
            from: -100; to: 100; stepSize: 1
            value: ls.value
            onMoved: ls.userChanged(Math.round(value))
            TapHandler { onDoubleTapped: ls.userChanged(0) }
        }
    }

    // Vertical equalizer band: -12..+12 dB, fill grows from the 0 dB line.
    component EqSlider: ColumnLayout {
        id: es
        property string band
        property real gain: 0
        signal userChanged(real v)
        spacing: 4
        Text {
            Layout.alignment: Qt.AlignHCenter
            text: (es.gain > 0 ? "+" : "") + Math.round(es.gain)
            color: es.gain !== 0 ? win.accent2 : "#6b7186"
            font.pixelSize: 10
        }
        Slider {
            id: eqs
            Layout.alignment: Qt.AlignHCenter
            Layout.preferredHeight: 140
            implicitWidth: 26
            orientation: Qt.Vertical
            focusPolicy: Qt.NoFocus
            from: -12; to: 12; stepSize: 1
            value: es.gain
            onMoved: es.userChanged(value)
            background: Rectangle {
                x: eqs.leftPadding + eqs.availableWidth / 2 - width / 2
                y: eqs.topPadding
                width: 4
                height: eqs.availableHeight
                radius: 2
                color: "#26ffffff"
                Rectangle {   // 0 dB tick
                    x: -4; y: parent.height / 2; width: 12; height: 1
                    color: "#55ffffff"
                }
                Rectangle {   // fill from 0 dB to the handle
                    readonly property real mid: parent.height / 2
                    readonly property real pos: eqs.visualPosition * parent.height
                    width: parent.width
                    y: Math.min(mid, pos)
                    height: Math.abs(pos - mid)
                    radius: 2
                    color: es.gain >= 0 ? win.accent2 : win.accent
                }
            }
            handle: Rectangle {
                x: eqs.leftPadding + eqs.availableWidth / 2 - width / 2
                y: eqs.topPadding + eqs.visualPosition * (eqs.availableHeight - height)
                width: 14; height: 14; radius: 7
                color: "white"
            }
        }
        Text { Layout.alignment: Qt.AlignHCenter; text: es.band; color: "#8a90a6"; font.pixelSize: 10 }
    }

    // Pop-up track picker that opens above its button.
    component TrackMenu: Popup {
        id: tm
        property string heading
        property string kind   // "sub" or "audio"
        readonly property var items: player.tracks.filter(t => t.type === kind)
        readonly property int current: kind === "sub" ? player.subId : player.audioId

        function pick(id) {
            if (kind === "sub") player.setSubtitleTrack(id)
            else player.setAudioTrack(id)
            close()
        }

        width: 340
        x: parent.width - width
        y: -height - 34   // clear of the control bar
        padding: 8
        closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutsideParent
        enter: Transition {
            NumberAnimation { property: "opacity"; from: 0; to: 1; duration: 140 }
            NumberAnimation { property: "scale"; from: 0.96; to: 1; duration: 140; easing.type: Easing.OutCubic }
        }
        exit: Transition { NumberAnimation { property: "opacity"; to: 0; duration: 100 } }
        background: Rectangle { radius: 14; color: "#f2141826"; border.color: "#26ffffff" }

        contentItem: Column {
            spacing: 2
            Text {
                leftPadding: 12; topPadding: 4; bottomPadding: 6
                text: tm.heading
                color: "#8a90a6"
                font.pixelSize: 12
                font.weight: Font.DemiBold
                font.capitalization: Font.AllUppercase
                font.letterSpacing: 1
            }
            MenuRow { visible: tm.kind === "sub"; label: "Off"; selected: tm.current === 0; onClicked: tm.pick(0) }
            Repeater {
                model: tm.items
                MenuRow {
                    required property var modelData
                    label: win.trackLabel(modelData)
                    selected: modelData.id === tm.current
                    onClicked: tm.pick(modelData.id)
                }
            }
            Text {
                visible: tm.items.length === 0
                leftPadding: 40; topPadding: 6; bottomPadding: 8
                text: tm.kind === "sub" ? "No subtitles in this file" : "No audio tracks"
                color: "#6b7186"
                font.pixelSize: 13
            }

            // subtitle-only extras
            Rectangle { visible: tm.kind === "sub"; width: parent.width; height: 1; color: "#1fffffff" }
            MenuRow {
                visible: tm.kind === "sub"
                glyph: ""
                label: "Load subtitle file…"
                onClicked: { tm.close(); subFileDialog.open() }
            }
            StepRow {
                visible: tm.kind === "sub"
                label: "Delay  ( , / . )"
                valueText: (player.subDelay >= 0 ? "+" : "") + player.subDelay.toFixed(1) + "s"
                onDecrease: player.setSubDelay(player.subDelay - 0.1)
                onIncrease: player.setSubDelay(player.subDelay + 0.1)
            }
            StepRow {
                visible: tm.kind === "sub"
                label: "Size"
                valueText: Math.round(player.subScale * 100) + "%"
                onDecrease: player.setSubScale(player.subScale - 0.1)
                onIncrease: player.setSubScale(player.subScale + 0.1)
            }
        }
    }

    component PillButton: AbstractButton {
        id: pb
        property string label
        property string glyph: ""
        property bool compact: false
        property bool lit: false   // amber "on" state (e.g. A-B loop active)
        focusPolicy: Qt.NoFocus
        hoverEnabled: true
        implicitHeight: compact ? Math.round(win.btnSize * 0.8) : 44
        implicitWidth: Math.max(row.implicitWidth + (compact ? Math.round(win.btnSize * 0.5) : 40), implicitHeight)
        background: Rectangle {
            radius: height / 2
            gradient: pb.compact ? null : grad
            color: pb.lit ? "#40facc15" : (pb.hovered ? "#2effffff" : "#1affffff")
            border.color: pb.lit ? "#facc15" : "transparent"
            Gradient {
                id: grad
                orientation: Gradient.Horizontal
                GradientStop { position: 0; color: win.accent }
                GradientStop { position: 1; color: win.accent2 }
            }
            scale: pb.pressed ? 0.95 : 1
            Behavior on scale { NumberAnimation { duration: 90 } }
        }
        contentItem: Item {
            Row {
                id: row
                anchors.centerIn: parent
                spacing: 8
                Text { visible: pb.glyph !== ""; text: pb.glyph; font.family: win.iconFont; font.pixelSize: 15; color: "white"; anchors.verticalCenter: parent.verticalCenter }
                Text { text: pb.label; font.pixelSize: pb.compact ? Math.max(9, Math.round(win.btnSize * 0.32)) : 15; font.weight: Font.DemiBold; color: pb.lit ? "#fde68a" : "white"; anchors.verticalCenter: parent.verticalCenter }
            }
        }
    }

    component FancySlider: Slider {
        id: fs
        focusPolicy: Qt.NoFocus
        hoverEnabled: true
        implicitHeight: 20
        background: Rectangle {
            x: fs.leftPadding
            y: fs.topPadding + fs.availableHeight / 2 - height / 2
            width: fs.availableWidth
            height: fs.hovered || fs.pressed ? 6 : 4
            radius: height / 2
            color: "#33ffffff"
            Behavior on height { NumberAnimation { duration: 120 } }
            Rectangle {
                width: fs.visualPosition * parent.width
                height: parent.height
                radius: height / 2
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0; color: win.accent }
                    GradientStop { position: 1; color: win.accent2 }
                }
            }
        }
        handle: Rectangle {
            x: fs.leftPadding + fs.visualPosition * (fs.availableWidth - width)
            y: fs.topPadding + fs.availableHeight / 2 - height / 2
            width: 14; height: 14; radius: 7
            color: "white"
            scale: fs.hovered || fs.pressed ? 1 : 0
            Behavior on scale { NumberAnimation { duration: 120 } }
        }
    }
}
