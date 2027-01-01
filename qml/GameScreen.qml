import QtQuick 2.6
import "js/logic.js" as Logic

Rectangle {
    id: screen
    width: 480
    height: 640
    color: look.border
    focus: true

    property var state: Logic.createGame()
    property int revision: 0
    property int formationRevision: 0
    property int bunkerRevision: 0
    property bool leftHeld: false
    property bool rightHeld: false
    property real playerVelocity: 0
    property bool phosphor: state.phosphor
    property bool muted: state.muted
    property string arcadeMode: "splash"
    property string returnMode: "splash"
    property bool pauseAttract: false
    property int attractStep: 0
    property int credits: 0
    property var highScores: []
    property int pendingScore: 0
    property string initials: "AAA"
    property int initialIndex: 0
    property bool confirmNew: false
    property string notice: ""
    property bool ufoSeen: false
    property real lastTick: 0

    signal save(string json)
    signal scoresSave(string json)
    signal sound(string name)

    readonly property var look: phosphor ? {
        border: "#000000", paper: "#031205", ink: "#33ff66", dim: "#1c9c40", cell: "#08240d"
    } : {
        border: "#7869c4", paper: "#40318d", ink: "#a5a5ff", dim: "#7869c4", cell: "#352879"
    }

    function refresh(saveNow) {
        revision++
        if (saveNow) saveState()
    }

    function saveState() {
        state.muted = muted
        state.phosphor = phosphor
        save(JSON.stringify(state))
    }

    function say(name) {
        if (!muted) sound(name)
    }

    function restoreScores(text) {
        try {
            var parsed = JSON.parse(text)
            if (Array.isArray(parsed)) highScores = parsed.slice(0, 10)
        } catch (e) {}
    }

    function qualifies(value) {
        return value > 0 && (highScores.length < 10 || value > highScores[highScores.length - 1].score)
    }

    function saveHighScore() {
        var entry = { initials: initials, score: pendingScore }
        var next = highScores.slice(0)
        next.push(entry)
        next.sort(function (a, b) { return b.score - a.score })
        highScores = next.slice(0, 10)
        scoresSave(JSON.stringify(highScores))
        arcadeMode = credits > 0 ? "ready" : "over"
    }

    function beginScoreEntry(value) {
        if (!qualifies(value)) {
            arcadeMode = credits > 0 ? "ready" : "over"
            return
        }
        pendingScore = value
        initials = "AAA"
        initialIndex = 0
        arcadeMode = "initials"
    }

    function adjustInitial(direction) {
        var code = initials.charCodeAt(initialIndex) + direction
        if (code > 90) code = 65
        if (code < 65) code = 90
        initials = initials.substring(0, initialIndex) + String.fromCharCode(code)
                   + initials.substring(initialIndex + 1)
    }

    function confirmInitial() {
        if (initialIndex < 2) initialIndex++
        else saveHighScore()
    }

    function insertCredit() {
        credits++
        if (arcadeMode !== "playing" && arcadeMode !== "initials") {
            arcadeMode = "ready"
            pauseAttract = false
        }
    }

    function startArcade() {
        if (credits <= 0) return
        credits--
        state = Logic.resetGame(state)
        state.phosphor = phosphor
        state.muted = muted
        stopKeyboardMotion()
        ufoSeen = false
        arcadeMode = "playing"
        refresh(true)
    }

    function cycleAttract() {
        if (arcadeMode === "splash") arcadeMode = "attract"
        else if (arcadeMode === "attract") arcadeMode = "highscores"
        else arcadeMode = "splash"
    }

    function restore(text) {
        state = Logic.restore(text)
        phosphor = state.phosphor
        muted = state.muted
        confirmNew = false
        notice = ""
        noticeTimer.stop()
        stopKeyboardMotion()
        ufoSeen = false
        refresh(false)
    }

    function newGame() {
        state = Logic.resetGame(state)
        state.phosphor = phosphor
        state.muted = muted
        confirmNew = false
        stopKeyboardMotion()
        ufoSeen = false
        notice = "NEW GAME"
        noticeTimer.restart()
        refresh(true)
    }

    function askNewGame() {
        if (confirmNew) {
            newGame()
        } else {
            confirmNew = true
            notice = "PRESS 2 AGAIN"
            noticeTimer.restart()
            refresh(false)
        }
    }

    function fireShot() {
        if (arcadeMode !== "playing") return
        if (Logic.fire(state)) {
            say("shoot")
            refresh(false)
        }
    }

    function startKeyboardMove(direction) {
        if (direction < 0) leftHeld = true
        else rightHeld = true
        confirmNew = false
    }

    function endKeyboardMove(direction) {
        if (direction < 0) leftHeld = false
        else rightHeld = false
    }

    function stopKeyboardMotion() {
        leftHeld = false
        rightHeld = false
        playerVelocity = 0
    }

    function advanceKeyboardPlayer(dt) {
        var elapsed = Math.max(0, Math.min(dt || 0, 0.05))
        var direction = leftHeld === rightHeld ? 0 : leftHeld ? -1 : 1
        var acceleration = 1000
        var deceleration = 1500
        var maximumSpeed = 300

        if (direction !== 0) {
            playerVelocity = Math.max(-maximumSpeed,
                    Math.min(maximumSpeed, playerVelocity + direction * acceleration * elapsed))
        } else if (playerVelocity > 0) {
            playerVelocity = Math.max(0, playerVelocity - deceleration * elapsed)
        } else if (playerVelocity < 0) {
            playerVelocity = Math.min(0, playerVelocity + deceleration * elapsed)
        }

        if (Math.abs(playerVelocity) < 0.01) {
            playerVelocity = 0
            return
        }

        var previousX = state.playerX
        Logic.movePlayer(state, playerVelocity < 0 ? -1 : 1, Math.abs(playerVelocity) * elapsed)
        if (state.playerX === previousX) playerVelocity = 0
    }

    function tick() {
        var now = Date.now()
        var dt = lastTick > 0 ? Math.min((now - lastTick) / 1000, 0.05) : 0.016
        lastTick = now
        if (arcadeMode !== "playing") return
        advanceKeyboardPlayer(dt)
        var hadUfo = ufoSeen
        var event = Logic.step(state, dt)
        ufoSeen = !!state.ufo
        if (state.bunkerEroded) bunkerRevision++
        if (event === "kill" || event === "wave") formationRevision++
        if (state.ufo && !hadUfo) say("ufo")
        var saveNow = event === "kill" || event === "life" || event === "over"
                || event === "wave" || event === "ufo"
        refresh(saveNow)
        if (event === "march") say("march")
        else if (event === "kill") say("kill")
        else if (event === "bunker") say("bunker")
        else if (event === "ufo") {
            notice = "UFO SHOT"
            noticeTimer.restart()
            say("ufohit")
        } else if (event === "life") {
            notice = "SHIP DOWN"
            noticeTimer.restart()
            say("hit")
        } else if (event === "wave") {
            notice = "WAVE " + state.wave
            noticeTimer.restart()
            say("wave")
        } else if (event === "over") {
            notice = state.overReason === "invasion" ? "INVASION" : "GAME OVER"
            noticeTimer.stop()
            say("over")
            beginScoreEntry(state.score)
        }
    }

    Timer {
        interval: 16
        repeat: true
        running: Qt.application.active
        onTriggered: screen.tick()
    }

    Timer {
        id: noticeTimer
        interval: 1300
        onTriggered: {
            screen.notice = ""
            screen.refresh(false)
        }
    }

    Timer {
        id: arcadeTimer
        interval: 2600
        repeat: true
        running: Qt.application.active && screen.arcadeMode !== "ready"
                 && screen.arcadeMode !== "playing" && screen.arcadeMode !== "initials"
                 && screen.arcadeMode !== "over" && !screen.pauseAttract
        onTriggered: screen.cycleAttract()
    }

    Timer {
        interval: 280
        repeat: true
        running: Qt.application.active && screen.arcadeMode === "attract"
        onTriggered: screen.attractStep++
    }

    // Shared by the keypad (Keys.onPressed) and the gamepad bridge in GamePage.
    function handleKeyPressed(event) {
        var key = event.key
        if (key === Qt.Key_4) {
            event.accepted = true
            if (event.isAutoRepeat) return
            if (arcadeMode === "highscores") {
                arcadeMode = returnMode
                pauseAttract = false
            } else {
                returnMode = arcadeMode
                arcadeMode = "highscores"
                pauseAttract = true
            }
            return
        }
        if (key === Qt.Key_6) {
            event.accepted = true
            if (!event.isAutoRepeat) insertCredit()
            return
        }
        if (arcadeMode === "initials") {
            event.accepted = true
            if (event.isAutoRepeat) return
            if (key === Qt.Key_7 || key === Qt.Key_Left) adjustInitial(-1)
            else if (key === Qt.Key_9 || key === Qt.Key_Right) adjustInitial(1)
            else if (key === Qt.Key_5 || key === Qt.Key_Select || key === Qt.Key_0
                     || key === Qt.Key_Return || key === Qt.Key_Enter) confirmInitial()
            return
        }
        if (arcadeMode === "highscores") {
            event.accepted = true
            arcadeMode = returnMode
            pauseAttract = false
            return
        }
        if (arcadeMode === "over") {
            event.accepted = true
            arcadeMode = "splash"
            pauseAttract = false
            return
        }
        if ((arcadeMode === "splash" || arcadeMode === "attract")
                && key !== Qt.Key_3 && key !== Qt.Key_NumberSign) return
        if (arcadeMode === "ready" && (key === Qt.Key_0 || key === Qt.Key_Select
                || key === Qt.Key_Return || key === Qt.Key_Enter)) {
            event.accepted = true
            if (!event.isAutoRepeat) startArcade()
            return
        }
        if (arcadeMode !== "playing" && key !== Qt.Key_2 && key !== Qt.Key_3
                && key !== Qt.Key_NumberSign) return
        if (key === Qt.Key_Left || key === Qt.Key_7) {
            event.accepted = true
            if (!event.isAutoRepeat) startKeyboardMove(-1)
        } else if (key === Qt.Key_Right || key === Qt.Key_9) {
            event.accepted = true
            if (!event.isAutoRepeat) startKeyboardMove(1)
        } else if (key === Qt.Key_0 || key === Qt.Key_Select
                   || key === Qt.Key_Return || key === Qt.Key_Enter) {
            event.accepted = true
            fireShot()
        } else if (key === Qt.Key_2) {
            event.accepted = true
            if (!event.isAutoRepeat) askNewGame()
        } else if (key === Qt.Key_3) {
            event.accepted = true
            if (!event.isAutoRepeat) {
                phosphor = !phosphor
                refresh(true)
            }
        } else if (key === Qt.Key_NumberSign) {
            event.accepted = true
            if (!event.isAutoRepeat) {
                muted = !muted
                notice = muted ? "SOUND OFF" : "SOUND ON"
                noticeTimer.restart()
                refresh(true)
            }
        } else {
            return
        }
    }

    function handleKeyReleased(event) {
        if (event.key === Qt.Key_Left || event.key === Qt.Key_7) {
            event.accepted = true
            endKeyboardMove(-1)
        } else if (event.key === Qt.Key_Right || event.key === Qt.Key_9) {
            event.accepted = true
            endKeyboardMove(1)
        }
    }

    Keys.onPressed: handleKeyPressed(event)
    Keys.onReleased: handleKeyReleased(event)

    // Bluetooth/USB gamepad input, delivered by the launcher as the Qt key
    // the Gamepad reader maps each button to. Everything is routed
    // through the same handlers as the keypad, so held D-pad movement,
    // press/release and every arcade mode behave exactly as on the keypad.
    //   D-pad left/right  Key_Left/Key_Right  slide the cannon while held
    //   A                 Key_Return          OK: fire / start / confirm
    //   Start             Key_Launch0         start when ready, otherwise 4
    //                                         (high-score table = pause)
    //   Select, X         Key_P               4: pause / resume
    //   Y                 Key_NumberSign      #: sound on/off
    //   B                 Key_Back            back: close table, pause, or quit
    function gamepadKey(key, pressed) {
        if (key === Qt.Key_Launch0) {
            key = (arcadeMode === "playing" || arcadeMode === "highscores")
                    ? Qt.Key_4 : Qt.Key_Return
        } else if (key === Qt.Key_P) {
            key = Qt.Key_4
        } else if (key === Qt.Key_Back) {
            if (!pressed) return
            if (arcadeMode === "highscores" || arcadeMode === "playing") {
                key = Qt.Key_4
            } else if (arcadeMode === "initials") {
                return
            } else if (arcadeMode === "over") {
                key = Qt.Key_Return
            } else {
                Qt.quit()
                return
            }
        } else if (key === Qt.Key_Up || key === Qt.Key_Down) {
            return
        }
        var event = { key: key, isAutoRepeat: false, accepted: false }
        if (pressed) handleKeyPressed(event)
        else handleKeyReleased(event)
    }

    Rectangle {
        x: 16; y: 16; width: 448; height: 608
        color: screen.look.paper
        border.color: screen.look.dim
        border.width: 2
    }

    PixelText {
        x: 28; y: 26; width: 424; height: 24
        text: "**** C64 SPACE INVADERS ****"
        horizontalAlignment: Text.AlignHCenter
        font.pixelSize: 14
    }

    Row {
        x: 30; y: 56; spacing: 6
        Repeater {
            model: [
                { label: "SCORE" },
                { label: "BEST" },
                { label: "WAVE" },
                { label: "LIVES" }
            ]
            delegate: Rectangle {
                width: 100; height: 40
                color: screen.look.cell
                border.color: screen.look.dim
                border.width: 2
                PixelText {
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: 5
                    text: modelData.label
                    font.pixelSize: 9
                    color: screen.look.dim
                }
                PixelText {
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: 20
                    font.pixelSize: 14
                    text: {
                        screen.revision
                        if (index === 0) return screen.state.score
                        if (index === 1) return screen.state.best
                        if (index === 2) return screen.state.wave
                        return screen.state.lives
                    }
                }
            }
        }
    }

    Rectangle {
        id: court
        x: 32; y: 100; width: 416; height: 436
        color: screen.phosphor ? screen.look.paper : "#000000"
        border.color: screen.look.dim
        border.width: 2
        clip: true

        Repeater {
            model: { screen.formationRevision; return screen.state.invaders.filter(function (inv) { return inv.alive }) }
            delegate: Invader {
                x: { screen.revision; return Logic.invaderX(screen.state, modelData) }
                y: { screen.revision; return Logic.invaderY(screen.state, modelData) }
                phase: { screen.revision; return screen.state.marchPhase }
                tint: screen.phosphor ? screen.look.ink : Logic.ROW_COLORS[modelData.row]
                eye: screen.phosphor ? screen.look.paper : "#000000"
            }
        }

        Canvas {
            width: parent.width
            height: parent.height
            property int repaint: screen.revision
            onRepaintChanged: requestPaint()
            onPaint: {
                var ctx = getContext("2d")
                ctx.clearRect(0, 0, width, height)
                ctx.fillStyle = screen.phosphor ? screen.look.ink : "#00cc55"
                var bunkers = screen.state.bunkers
                for (var b = 0; b < bunkers.length; b++) {
                    var bunker = bunkers[b]
                    var cells = bunker.cells
                    for (var r = 0; r < Logic.BUNKER_ROWS; r++) {
                        for (var c = 0; c < Logic.BUNKER_COLS; c++) {
                            if (cells[r * Logic.BUNKER_COLS + c]) {
                                ctx.fillRect(bunker.x + c * Logic.BUNKER_CELL,
                                             bunker.y + r * Logic.BUNKER_CELL,
                                             Logic.BUNKER_CELL, Logic.BUNKER_CELL)
                            }
                        }
                    }
                }
            }
        }

        Rectangle {
            x: { screen.revision; return screen.state.playerX - Logic.PLAYER_W / 2 }
            y: Logic.PLAYER_Y
            width: Logic.PLAYER_W
            height: Logic.PLAYER_H
            color: screen.look.ink
            Rectangle {
                anchors.horizontalCenter: parent.horizontalCenter
                y: -4
                width: 4
                height: 5
                color: screen.look.ink
            }
        }

        Rectangle {
            x: { screen.revision; return screen.state.shot ? screen.state.shot.x : 0 }
            y: { screen.revision; return screen.state.shot ? screen.state.shot.y : 0 }
            width: Logic.SHOT_W
            height: Logic.SHOT_H
            visible: { screen.revision; return !!screen.state.shot }
            color: screen.phosphor ? "#ffffff" : "#eeee77"
        }

        Repeater {
            model: { screen.revision; return screen.state.bombs.slice(0) }
            delegate: Rectangle {
                x: modelData.x
                y: modelData.y
                width: Logic.BOMB_W
                height: Logic.BOMB_H
                color: screen.phosphor ? "#ffffff" : "#ff7777"
            }
        }

        Rectangle {
            x: { screen.revision; return screen.state.ufo ? screen.state.ufo.x : 0 }
            y: { screen.revision; return screen.state.ufo ? screen.state.ufo.y : 0 }
            width: Logic.UFO_W
            height: Logic.UFO_H
            visible: { screen.revision; return !!screen.state.ufo }
            radius: 5
            color: screen.phosphor ? screen.look.ink : "#cc44cc"
        }
    }

    PixelText {
        x: 24; y: 538; width: 432; height: 16
        text: {
            screen.revision
            return screen.notice || ("WAVE " + screen.state.wave)
        }
        font.pixelSize: 10
        horizontalAlignment: Text.AlignHCenter
        color: screen.notice ? screen.look.ink : screen.look.dim
    }

    PixelText {
        objectName: "controlLinePrimary"
        x: 32; y: 556; width: 416; height: 16
        text: "HOLD 7/9 OR D-PAD TO MOVE"
        font.pixelSize: 12
        horizontalAlignment: Text.AlignHCenter
        color: screen.look.ink
    }

    PixelText {
        objectName: "controlLineSecondary"
        x: 32; y: 572; width: 416; height: 16
        text: "OK OR 0 TO FIRE"
        font.pixelSize: 12
        horizontalAlignment: Text.AlignHCenter
        color: screen.look.ink
    }

    PixelText {
        objectName: "controlLineModes"
        x: 32; y: 588; width: 416; height: 16
        text: "4 SCORES   5 EXTRA LIFE   6 CREDIT"
        font.pixelSize: 12
        horizontalAlignment: Text.AlignHCenter
        color: screen.look.ink
    }

    PixelText {
        objectName: "controlLineActions"
        x: 32; y: 604; width: 416; height: 16
        text: "2 NEW   3 COLOR   # SOUND"
        font.pixelSize: 12
        horizontalAlignment: Text.AlignHCenter
        color: screen.look.ink
    }

    Rectangle {
        anchors.fill: parent
        z: 10
        visible: screen.arcadeMode !== "playing"
        color: screen.look.paper
        border.color: screen.look.ink
        border.width: 3

        MouseArea { anchors.fill: parent; onClicked: {} }

        Column {
            anchors.centerIn: parent
            width: parent.width - 36
            spacing: 22
            PixelText {
                anchors.horizontalCenter: parent.horizontalCenter
                text: "**** C64 SPACE INVADERS ****"
                font.pixelSize: 14
            }
            PixelText {
                anchors.horizontalCenter: parent.horizontalCenter
                text: screen.arcadeMode === "attract" ? "DESTROY THE INVADERS"
                    : screen.arcadeMode === "highscores" ? "TOP 10 SCORES"
                    : screen.arcadeMode === "ready" ? "READY PLAYER 1"
                    : screen.arcadeMode === "initials" ? "NEW HIGH SCORE"
                    : screen.arcadeMode === "over"
                        ? (screen.state.overReason === "invasion" ? "INVASION" : "GAME OVER")
                    : "INSERT COIN"
                font.pixelSize: 14
            }
            Item {
                width: parent.width
                height: 150
                visible: screen.arcadeMode === "attract"
                Repeater {
                    model: 24
                    delegate: Invader {
                        x: 24 + (index % 8) * 44 + ((screen.attractStep * 7) % 44)
                        y: 12 + Math.floor(index / 8) * 30
                        phase: screen.attractStep % 2
                        tint: screen.phosphor ? screen.look.ink
                              : ["#ff55ff", "#55ffff", "#ff55ff"][(screen.attractStep + index) % 3]
                        eye: screen.phosphor ? screen.look.paper : "#000000"
                    }
                }
                Rectangle {
                    width: 5; height: 14
                    color: screen.look.ink
                    x: 205
                    y: 140 - (screen.attractStep * 19) % 120
                }
            }
            Column {
                width: parent.width
                visible: screen.arcadeMode === "highscores"
                spacing: 9
                Repeater {
                    model: 10
                    Row {
                        anchors.horizontalCenter: parent.horizontalCenter
                        spacing: 24
                        PixelText { width: 28; text: (index + 1) + "."; font.pixelSize: 12 }
                        PixelText {
                            width: 80
                            text: index < screen.highScores.length ? screen.highScores[index].initials : "---"
                            font.pixelSize: 12
                        }
                        PixelText {
                            width: 110
                            horizontalAlignment: Text.AlignRight
                            text: index < screen.highScores.length ? screen.highScores[index].score : "-----"
                            font.pixelSize: 12
                        }
                    }
                }
            }
            PixelText {
                anchors.horizontalCenter: parent.horizontalCenter
                visible: screen.arcadeMode === "initials"
                text: screen.initials.substring(0, screen.initialIndex) + "[" +
                      screen.initials.charAt(screen.initialIndex) + "]" +
                      screen.initials.substring(screen.initialIndex + 1) + "   " + screen.pendingScore
                font.pixelSize: 14
            }
            PixelText {
                objectName: "arcadePrompt"
                anchors.horizontalCenter: parent.horizontalCenter
                horizontalAlignment: Text.AlignHCenter
                text: screen.arcadeMode === "highscores" ? "4 BACK"
                    : screen.arcadeMode === "initials" ? "7/9 LETTER   5 SELECT"
                    : screen.arcadeMode === "ready" ? "PRESS OK OR 0 TO PLAY"
                    : screen.arcadeMode === "over" ? "5 CONTINUE   6 INSERT COIN"
                    : screen.arcadeMode === "attract" ? "4 HIGH SCORES   6 INSERT COIN"
                    : "6 INSERT COIN   4 HIGH SCORES"
                font.pixelSize: 11
            }
            PixelText {
                anchors.horizontalCenter: parent.horizontalCenter
                visible: screen.arcadeMode === "ready"
                text: "CREDITS " + screen.credits
                font.pixelSize: 11
            }
        }
    }
}