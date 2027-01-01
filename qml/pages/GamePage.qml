import QtQuick 2.6
import Sailfish.Silica 1.0
import Nemo.Configuration 1.0
import Nemo.KeepAlive 1.2
import ".."

Page {
    id: page
    allowedOrientations: Orientation.Portrait
    onStatusChanged: if (status === PageStatus.Active) game.forceActiveFocus()

    ConfigurationValue {
        id: stored
        key: "/apps/harbour-spaceinvaders-c64/state"
        defaultValue: ""
    }

    ConfigurationValue {
        id: storedScores
        key: "/apps/harbour-spaceinvaders-c64/highscores"
        defaultValue: "[]"
    }

    // Keep the display on only while a game is in progress and the app is in
    // the foreground. Title/attract, ready, high-score table (pause), initials,
    // game over and background all let the normal screen timeout run.
    DisplayBlanking {
        id: displayBlanking
        preventBlanking: game.arcadeMode === "playing"
                         && Qt.application.state === Qt.ApplicationActive
                         && (typeof gamepad === "undefined" || !gamepad || gamepad.active)
        onPreventBlankingChanged: {
            if (typeof gamepad !== "undefined" && gamepad)
                gamepad.log("DISPLAY_BLANKING prevent=" + (preventBlanking ? 1 : 0)
                            + " mode=" + game.arcadeMode)
        }
    }

    // Present only when launched by the gamepad launcher binary.
    Connections {
        target: (typeof gamepad === "undefined") ? null : gamepad
        onGamepadKey: {
            if (pressed && displayBlanking.status === DisplayBlanking.Dimmed)
                gamepad.wakeDimmedDisplay()
            game.gamepadKey(key, pressed)
        }
        onActiveChanged: {
            // Drop any held direction if the app lost focus mid-press.
            if (!gamepad.active) game.stopKeyboardMotion()
        }
    }

    Loader {
        id: sounds
        source: "../Sounds.qml"
    }

    Rectangle {
        anchors.fill: parent
        color: game.color
    }

    GameScreen {
        id: game
        anchors.centerIn: parent
        scale: Math.min(page.width / width, page.height / height)
        onSave: stored.value = json
        onScoresSave: storedScores.value = json
        onSound: if (sounds.item) sounds.item.play(name)
        Component.onCompleted: {
            restore(stored.value)
            restoreScores(storedScores.value)
            forceActiveFocus()
        }
    }

    Connections {
        target: Qt.application
        onActiveChanged: {
            if (Qt.application.active) game.forceActiveFocus()
            else {
                game.stopKeyboardMotion()
                game.saveState()
            }
        }
    }
}