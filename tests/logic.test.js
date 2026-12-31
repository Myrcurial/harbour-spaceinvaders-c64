const assert = require("assert")
const fs = require("fs")
const path = require("path")
const source = fs.readFileSync(path.join(__dirname, "../qml/js/logic.js"), "utf8").replace(".pragma library", "")
const L = new Function(source + "; return { createGame, resetGame, movePlayer, fire, step, addLife, restore, marchInterval, formationBounds, lowestInvaderBottom, invaderX, invaderY, ROW_SCORES, TOTAL_INVADERS, WIDTH, HEIGHT, PLAYER_Y, PLAYER_W, BUNKER_Y, BUNKER_COLS, BUNKER_ROWS, FORMATION_X, FORMATION_Y, STEP_X, DROP_Y, EDGE }")()

// --- fresh game shape ---
let game = L.createGame()
assert.strictEqual(game.invaders.length, L.TOTAL_INVADERS)
assert.strictEqual(game.lives, 3)
assert.strictEqual(game.wave, 1)
assert.strictEqual(game.over, false)
assert.strictEqual(game.bunkers.length, 4)
assert.strictEqual(game.bunkers[0].cells.length, L.BUNKER_COLS * L.BUNKER_ROWS)
assert.strictEqual(game.shot, null)
assert.strictEqual(game.ufo, null)

// --- player movement clamps ---
const start = game.playerX
L.movePlayer(game, -1)
assert.ok(game.playerX < start)
L.movePlayer(game, -1, 10000)
assert.strictEqual(game.playerX, L.PLAYER_W / 2)
L.movePlayer(game, 1, 10000)
assert.strictEqual(game.playerX, L.WIDTH - L.PLAYER_W / 2)

// --- fire: one shot at a time ---
game = L.createGame()
assert.strictEqual(L.fire(game), true)
assert.ok(game.shot)
assert.strictEqual(L.fire(game), false)

// --- march: formation steps and drops at the edge ---
game = L.createGame()
const beforeX = game.formationX
game.marchTimer = 10
let event = L.step(game, 0.016)
assert.strictEqual(event, "march")
assert.strictEqual(game.formationX, beforeX + L.STEP_X)
assert.strictEqual(game.marchPhase, 1)
// run until the formation hits the right edge and drops
let drops = 0
let lastY = game.formationY
for (let i = 0; i < 400; i++) {
    game.marchTimer = 10
    L.step(game, 0.016)
    if (game.formationY > lastY) { drops++; lastY = game.formationY }
    if (drops >= 2) break
}
assert.ok(drops >= 2, "formation should drop at least twice")
assert.ok(game.direction === -1 || game.direction === 1)

// --- march accelerates as invaders die ---
game = L.createGame()
const fullInterval = L.marchInterval(game)
for (let i = 0; i < 40; i++) game.invaders[i].alive = false
const fewInterval = L.marchInterval(game)
assert.ok(fewInterval < fullInterval, "march must accelerate with fewer invaders")
game.wave = 3
assert.ok(L.marchInterval(game) < fewInterval, "later waves march faster")

// --- kill scoring by row ---
game = L.createGame()
const target = game.invaders[0] // top row = 30 points
game.shot = { x: L.invaderX(game, target) + 8, y: L.invaderY(game, target) + 2 }
event = L.step(game, 0.016)
assert.strictEqual(event, "kill")
assert.strictEqual(target.alive, false)
assert.strictEqual(game.score, L.ROW_SCORES[0])
assert.strictEqual(game.best, L.ROW_SCORES[0])
assert.strictEqual(game.shot, null)

// bottom row is worth 10
game = L.createGame()
const bottom = game.invaders[L.TOTAL_INVADERS - 1]
game.shot = { x: L.invaderX(game, bottom) + 8, y: L.invaderY(game, bottom) + 2 }
L.step(game, 0.016)
assert.strictEqual(game.score, L.ROW_SCORES[4])
assert.strictEqual(game.score, 10)

// --- shot ascends and expires ---
game = L.createGame()
L.fire(game)
const shotY = game.shot.y
L.step(game, 0.05)
assert.ok(game.shot.y < shotY)
game.shot.y = -20
L.step(game, 0.016)
assert.strictEqual(game.shot, null)

// --- bunkers erode under a shot ---
game = L.createGame()
const bunker = game.bunkers[1]
const cellsBefore = bunker.cells.filter(Boolean).length
game.shot = { x: bunker.x + 10, y: L.BUNKER_Y + 20 }
event = L.step(game, 0.016)
assert.strictEqual(event, "bunker")
assert.ok(bunker.cells.filter(Boolean).length < cellsBefore, "shot must erode bunker chunks")
assert.strictEqual(game.shot, null)

// --- bombs: invaders drop them, they can hit the player ---
game = L.createGame()
game.bombTimer = 10
L.step(game, 0.016)
assert.strictEqual(game.bombs.length, 1)
const bomb = game.bombs[0]
assert.ok(bomb.y > L.FORMATION_Y, "bomb starts below the formation")
// park a bomb right above the player and step
game.bombs = [{ x: game.playerX - 1, y: L.PLAYER_Y - 6 }]
event = L.step(game, 0.016)
assert.strictEqual(event, "life")
assert.strictEqual(game.lives, 2)
assert.strictEqual(game.bombs.length, 0)

// --- losing the last life ends the game ---
game = L.createGame()
game.lives = 1
game.bombs = [{ x: game.playerX - 1, y: L.PLAYER_Y - 6 }]
event = L.step(game, 0.016)
assert.strictEqual(event, "over")
assert.strictEqual(game.over, true)
assert.strictEqual(game.overReason, "lives")
assert.strictEqual(game.lives, 0)

// --- invasion ends the game ---
game = L.createGame()
game.formationY = L.PLAYER_Y - 4 - (4 * 24 + 14) + 2
game.marchTimer = 10
event = L.step(game, 0.016)
assert.strictEqual(event, "over")
assert.strictEqual(game.overReason, "invasion")

// --- UFO: spawns over time, pays a bonus when shot ---
game = L.createGame()
game.ufoTimer = 100
L.step(game, 0.016)
assert.ok(game.ufo, "UFO must appear")
assert.ok([50, 100, 150, 300].indexOf(game.ufo.score) >= 0)
const ufoScore = game.ufo.score
game.shot = { x: game.ufo.x + 10, y: game.ufo.y + 4 }
const scoreBefore = game.score
event = L.step(game, 0.016)
assert.strictEqual(event, "ufo")
assert.strictEqual(game.score, scoreBefore + ufoScore)
assert.strictEqual(game.ufo, null)

// --- wave progression ---
game = L.createGame()
for (let i = 0; i < game.invaders.length; i++) game.invaders[i].alive = false
game.score = 500
event = L.step(game, 0.016)
assert.strictEqual(event, "wave")
assert.strictEqual(game.wave, 2)
assert.strictEqual(game.invaders.filter(inv => inv.alive).length, L.TOTAL_INVADERS)
assert.ok(game.formationY > L.FORMATION_Y, "later waves start lower")
assert.strictEqual(game.score, 500)

// --- addLife: +1 mid-game, continue after game over ---
game = L.createGame()
game.score = 120
assert.strictEqual(L.addLife(game), "life")
assert.strictEqual(game.lives, 4)
assert.strictEqual(game.score, 120)
game.over = true
game.overReason = "invasion"
game.wave = 1
assert.strictEqual(L.addLife(game), "continue")
assert.strictEqual(game.lives, 3)
assert.strictEqual(game.over, false)
assert.strictEqual(game.invaders.filter(inv => inv.alive).length, L.TOTAL_INVADERS)

// --- restore round trip ---
game = L.createGame()
game.score = 330
game.best = 900
game.lives = 2
game.wave = 2
game.invaders[3].alive = false
game.bunkers[0].cells[7] = false
game.muted = true
game.phosphor = true
const restored = L.restore(JSON.stringify(game))
assert.strictEqual(restored.score, 330)
assert.strictEqual(restored.best, 900)
assert.strictEqual(restored.lives, 2)
assert.strictEqual(restored.wave, 2)
assert.strictEqual(restored.invaders[3].alive, false)
assert.strictEqual(restored.bunkers[0].cells[7], false)
assert.strictEqual(restored.muted, true)
assert.strictEqual(restored.phosphor, true)
assert.strictEqual(L.restore(JSON.stringify(restored)).score, 330)

// --- restore rejects junk ---
assert.strictEqual(L.restore("not json").lives, 3)
assert.strictEqual(L.restore("").wave, 1)
const broken = JSON.parse(JSON.stringify(game))
broken.invaders = broken.invaders.slice(0, 10)
assert.strictEqual(L.restore(JSON.stringify(broken)).lives, 3)

// --- resetGame keeps best and settings ---
game = L.createGame()
game.best = 777
game.muted = true
game.phosphor = true
const reset = L.resetGame(game)
assert.strictEqual(reset.score, 0)
assert.strictEqual(reset.best, 777)
assert.strictEqual(reset.wave, 1)
assert.strictEqual(reset.muted, true)
assert.strictEqual(reset.phosphor, true)

console.log("logic: all checks passed")