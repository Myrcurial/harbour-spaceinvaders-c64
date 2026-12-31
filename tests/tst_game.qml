import QtQuick 2.6
import QtTest 1.2
import "../qml"

Item {
    width: 480
    height: 640

    GameScreen { id: game }

    TestCase {
        name: "SpaceInvaders"
        when: windowShown

        function reset() {
            game.restore("")
            game.arcadeMode = "playing"
            game.forceActiveFocus()
        }

        function test_player_moves_and_stops() {
            reset()
            var center = game.state.playerX
            keyPress(Qt.Key_7)
            for (var i = 0; i < 3; i++) game.advanceKeyboardPlayer(0.05)
            keyRelease(Qt.Key_7)
            verify(game.state.playerX < center)
            keyPress(Qt.Key_9)
            for (var j = 0; j < 8; j++) game.advanceKeyboardPlayer(0.05)
            keyRelease(Qt.Key_9)
            verify(game.state.playerX > center)
            for (var k = 0; k < 6; k++) game.advanceKeyboardPlayer(0.05)
            var stopped = game.state.playerX
            for (var m = 0; m < 4; m++) game.advanceKeyboardPlayer(0.05)
            compare(game.state.playerX, stopped)
        }

        function test_zero_fires_one_shot_at_a_time() {
            reset()
            var played = []
            var catcher = function (name) { played.push(name) }
            game.sound.connect(catcher)
            keyClick(Qt.Key_0)
            verify(game.state.shot)
            keyClick(Qt.Key_0)
            compare(played.length, 1)
            verify(game.state.shot)
            game.sound.disconnect(catcher)
        }

        function test_formation_marches_and_thins() {
            reset()
            var x0 = game.state.formationX
            game.state.marchTimer = 10
            game.tick()
            compare(game.state.formationX, x0 + 6)
            var full = game.state.invaders.filter(function (inv) { return inv.alive }).length
            compare(full, 55)
            for (var i = 0; i < 50; i++) game.state.invaders[i].alive = false
            verify(game.state.invaders.filter(function (inv) { return inv.alive }).length < full)
        }

        function test_color_and_sound_persist() {
            reset()
            var saved = ""
            var catcher = function (json) { saved = json }
            game.save.connect(catcher)
            keyClick(Qt.Key_3)
            keyClick(Qt.Key_NumberSign)
            verify(game.phosphor)
            verify(game.muted)
            verify(JSON.parse(saved).phosphor)
            verify(JSON.parse(saved).muted)
            game.save.disconnect(catcher)
        }

        function test_mute_silences_effects() {
            reset()
            var played = []
            var catcher = function (name) { played.push(name) }
            game.sound.connect(catcher)
            keyClick(Qt.Key_NumberSign)
            verify(game.muted)
            keyClick(Qt.Key_0)
            compare(played.length, 0)
            keyClick(Qt.Key_NumberSign)
            verify(!game.muted)
            game.state.shot = null
            keyClick(Qt.Key_0)
            compare(played.length, 1)
            compare(played[0], "shoot")
            game.sound.disconnect(catcher)
        }

        function test_new_game_requires_two_presses() {
            reset()
            game.state.score = 240
            game.refresh(false)
            keyClick(Qt.Key_2)
            compare(game.state.score, 240)
            keyClick(Qt.Key_2)
            compare(game.state.score, 0)
            compare(game.state.lives, 3)
        }

        function test_high_score_initials() {
            reset()
            game.arcadeMode = "splash"
            keyClick(Qt.Key_6)
            compare(game.arcadeMode, "ready")
            keyClick(Qt.Key_0)
            compare(game.arcadeMode, "playing")
            keyClick(Qt.Key_4)
            compare(game.arcadeMode, "highscores")
            keyClick(Qt.Key_4)
            compare(game.arcadeMode, "playing")
            var storedScores = ""
            var scoreCatcher = function (json) { storedScores = json }
            game.scoresSave.connect(scoreCatcher)
            game.beginScoreEntry(250)
            keyClick(Qt.Key_9)
            keyClick(Qt.Key_5)
            keyClick(Qt.Key_5)
            keyClick(Qt.Key_5)
            compare(game.highScores.length, 1)
            compare(game.highScores[0].initials, "BAA")
            compare(game.highScores[0].score, 250)
            compare(JSON.parse(storedScores)[0].score, 250)
            game.scoresSave.disconnect(scoreCatcher)
        }

        function test_screenshot() {
            reset()
            function capture(file) {
                var done = false
                game.grabToImage(function (result) { done = result.saveToFile(file) })
                tryVerify(function () { return done })
            }
            capture("tests/shot-invaders-playing.png")
            game.arcadeMode = "splash"
            capture("tests/shot-invaders-splash.png")
            game.arcadeMode = "ready"
            var primary = findChild(game, "controlLinePrimary")
            var secondary = findChild(game, "controlLineSecondary")
            var modes = findChild(game, "controlLineModes")
            var actions = findChild(game, "controlLineActions")
            var prompt = findChild(game, "arcadePrompt")
            compare(prompt.text, "PRESS OK OR 0 TO PLAY")
            for (var i = 0; i < 4; i++) {
                var line = [primary, secondary, modes, actions][i]
                compare(line.font.pixelSize, 12)
                verify(line.x >= 16 && line.x + line.width <= 464)
                verify(line.paintedWidth <= line.width)
            }
            capture("tests/shot-invaders-ready.png")
        }
    }
}