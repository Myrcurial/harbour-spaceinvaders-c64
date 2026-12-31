import QtQuick 2.6
import Sailfish.Silica 1.0
import Nemo.Configuration 1.0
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