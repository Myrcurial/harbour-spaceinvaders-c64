.pragma library

var WIDTH = 416
var HEIGHT = 436
var COLS = 11
var ROWS = 5
var CELL_W = 32
var CELL_H = 24
var INV_W = 22
var INV_H = 14
var INV_OFFSET = (CELL_W - INV_W) / 2
var FORMATION_X = (WIDTH - COLS * CELL_W) / 2
var FORMATION_Y = 24
var STEP_X = 6
var DROP_Y = 14
var EDGE = 6
var PLAYER_W = 26
var PLAYER_H = 12
var PLAYER_Y = HEIGHT - 26
var SHOT_W = 3
var SHOT_H = 10
var SHOT_SPEED = 380
var BOMB_W = 3
var BOMB_H = 8
var BOMB_SPEED = 150
var MAX_BOMBS = 3
var BUNKER_COLS = 6
var BUNKER_ROWS = 5
var BUNKER_CELL = 7
var BUNKER_W = BUNKER_COLS * BUNKER_CELL
var BUNKER_H = BUNKER_ROWS * BUNKER_CELL
var BUNKER_Y = 300
var ROW_SCORES = [30, 20, 20, 10, 10]
var ROW_COLORS = ["#ff55ff", "#55ffff", "#55ffff", "#ff55ff", "#ff55ff"]
var UFO_W = 30
var UFO_H = 14
var UFO_Y = 4
var UFO_SPEED = 90
var UFO_SCORES = [50, 100, 150, 300]
var TOTAL_INVADERS = COLS * ROWS

var BUNKER_SHAPE = [
    [0, 1, 1, 1, 1, 0],
    [1, 1, 1, 1, 1, 1],
    [1, 1, 1, 1, 1, 1],
    [1, 1, 0, 0, 1, 1],
    [1, 1, 0, 0, 1, 1]
]

function makeInvaders() {
    var invaders = []
    for (var row = 0; row < ROWS; row++) {
        for (var col = 0; col < COLS; col++) {
            invaders.push({ row: row, col: col, alive: true })
        }
    }
    return invaders
}

function makeBunkers() {
    var bunkers = []
    var gap = (WIDTH - 4 * BUNKER_W) / 5
    for (var i = 0; i < 4; i++) {
        var cells = []
        for (var r = 0; r < BUNKER_ROWS; r++) {
            for (var c = 0; c < BUNKER_COLS; c++) {
                cells.push(BUNKER_SHAPE[r][c] === 1)
            }
        }
        bunkers.push({ x: gap * (i + 1) + BUNKER_W * i, y: BUNKER_Y, cells: cells })
    }
    return bunkers
}

function createGame() {
    return {
        invaders: makeInvaders(),
        formationX: FORMATION_X,
        formationY: FORMATION_Y,
        direction: 1,
        marchTimer: 0,
        marchPhase: 0,
        playerX: WIDTH / 2,
        shot: null,
        bombs: [],
        bombTimer: 0,
        bunkerEroded: false,
        bunkers: makeBunkers(),
        ufo: null,
        ufoTimer: 0,
        nextUfo: 16,
        score: 0,
        best: 0,
        lives: 3,
        wave: 1,
        over: false,
        overReason: "",
        muted: false,
        phosphor: false
    }
}

function resetGame(oldGame) {
    var game = createGame()
    if (oldGame) {
        game.best = oldGame.best || 0
        game.muted = !!oldGame.muted
        game.phosphor = !!oldGame.phosphor
    }
    return game
}

function waveStartY(wave) {
    return Math.min(FORMATION_Y + (wave - 1) * 8, 64)
}

function resetFormation(game) {
    game.invaders = makeInvaders()
    game.formationX = FORMATION_X
    game.formationY = waveStartY(game.wave)
    game.direction = 1
    game.marchTimer = 0
    game.marchPhase = 0
}

function invaderX(game, invader) {
    return game.formationX + invader.col * CELL_W + INV_OFFSET
}

function invaderY(game, invader) {
    return game.formationY + invader.row * CELL_H
}

function aliveCount(invaders) {
    var count = 0
    for (var i = 0; i < invaders.length; i++) if (invaders[i].alive) count++
    return count
}

function marchInterval(game) {
    var alive = aliveCount(game.invaders)
    if (alive <= 0) return 1
    var waveFactor = Math.max(0.55, Math.pow(0.92, game.wave - 1))
    return Math.max(0.09, 0.8 * Math.pow(alive / TOTAL_INVADERS, 0.75) * waveFactor)
}

function formationBounds(game) {
    var minCol = COLS
    var maxCol = -1
    for (var i = 0; i < game.invaders.length; i++) {
        var invader = game.invaders[i]
        if (!invader.alive) continue
        if (invader.col < minCol) minCol = invader.col
        if (invader.col > maxCol) maxCol = invader.col
    }
    if (maxCol < 0) return null
    return {
        left: game.formationX + minCol * CELL_W + INV_OFFSET,
        right: game.formationX + maxCol * CELL_W + INV_OFFSET + INV_W
    }
}

function lowestInvaderBottom(game) {
    var bottom = 0
    for (var i = 0; i < game.invaders.length; i++) {
        var invader = game.invaders[i]
        if (!invader.alive) continue
        bottom = Math.max(bottom, invaderY(game, invader) + INV_H)
    }
    return bottom
}

function erodeBunker(game, x, y, radius) {
    var changed = false
    for (var i = 0; i < game.bunkers.length; i++) {
        var bunker = game.bunkers[i]
        if (x + radius < bunker.x || x - radius > bunker.x + BUNKER_W) continue
        if (y + radius < bunker.y || y - radius > bunker.y + BUNKER_H) continue
        for (var r = 0; r < BUNKER_ROWS; r++) {
            for (var c = 0; c < BUNKER_COLS; c++) {
                var index = r * BUNKER_COLS + c
                if (!bunker.cells[index]) continue
                var cx = bunker.x + c * BUNKER_CELL + BUNKER_CELL / 2
                var cy = bunker.y + r * BUNKER_CELL + BUNKER_CELL / 2
                var dx = cx - x
                var dy = cy - y
                if (dx * dx + dy * dy <= radius * radius) {
                    bunker.cells[index] = false
                    changed = true
                    game.bunkerEroded = true
                }
            }
        }
    }
    return changed
}

function erodeUnderInvaders(game) {
    if (lowestInvaderBottom(game) < BUNKER_Y) return false
    var changed = false
    for (var i = 0; i < game.bunkers.length; i++) {
        var bunker = game.bunkers[i]
        for (var r = 0; r < BUNKER_ROWS; r++) {
            for (var c = 0; c < BUNKER_COLS; c++) {
                var index = r * BUNKER_COLS + c
                if (!bunker.cells[index]) continue
                var cx = bunker.x + c * BUNKER_CELL
                var cy = bunker.y + r * BUNKER_CELL
                for (var j = 0; j < game.invaders.length; j++) {
                    var invader = game.invaders[j]
                    if (!invader.alive) continue
                    var ix = invaderX(game, invader)
                    var iy = invaderY(game, invader)
                    if (cx < ix + INV_W && cx + BUNKER_CELL > ix
                            && cy < iy + INV_H && cy + BUNKER_CELL > iy) {
                        bunker.cells[index] = false
                        changed = true
                        game.bunkerEroded = true
                        break
                    }
                }
            }
        }
    }
    return changed
}

function spawnUfo(game) {
    var direction = Math.random() < 0.5 ? 1 : -1
    game.ufo = {
        x: direction > 0 ? -UFO_W : WIDTH,
        y: UFO_Y,
        dir: direction,
        score: UFO_SCORES[Math.floor(Math.random() * UFO_SCORES.length)]
    }
    game.ufoTimer = 0
    game.nextUfo = 14 + Math.random() * 10
}

function fireBomb(game) {
    var shooters = []
    for (var col = 0; col < COLS; col++) {
        for (var row = ROWS - 1; row >= 0; row--) {
            var invader = game.invaders[row * COLS + col]
            if (invader.alive) {
                shooters.push(invader)
                break
            }
        }
    }
    if (!shooters.length) return null
    var shooter = shooters[Math.floor(Math.random() * shooters.length)]
    var bomb = {
        x: invaderX(game, shooter) + INV_W / 2 - BOMB_W / 2,
        y: invaderY(game, shooter) + INV_H
    }
    game.bombs.push(bomb)
    return bomb
}

function bombInterval(game) {
    return Math.max(0.55, 1.5 * Math.pow(0.88, game.wave - 1))
}

function movePlayer(game, direction, distance) {
    if (!game || !direction) return
    var amount = distance === undefined ? 26 : distance
    game.playerX += direction < 0 ? -amount : amount
    game.playerX = Math.max(PLAYER_W / 2, Math.min(WIDTH - PLAYER_W / 2, game.playerX))
}

function fire(game) {
    if (!game || game.over || game.shot) return false
    game.shot = { x: game.playerX - SHOT_W / 2, y: PLAYER_Y - SHOT_H }
    return true
}

function hitInvader(game, shot) {
    var hit = null
    for (var i = 0; i < game.invaders.length; i++) {
        var invader = game.invaders[i]
        if (!invader.alive) continue
        var x = invaderX(game, invader)
        var y = invaderY(game, invader)
        if (shot.x < x + INV_W && shot.x + SHOT_W > x
                && shot.y < y + INV_H && shot.y + SHOT_H > y) {
            if (!hit || y > invaderY(game, hit)) hit = invader
        }
    }
    if (hit) {
        hit.alive = false
        game.score += ROW_SCORES[hit.row]
        game.best = Math.max(game.best, game.score)
    }
    return hit
}

function setEvent(current, next) {
    var order = { "": 0, march: 1, bunker: 2, kill: 3, ufo: 4, wave: 5, life: 6, over: 7 }
    return order[next] > order[current] ? next : current
}

function step(game, dt) {
    if (!game || game.over) return ""
    var elapsed = Math.max(0, Math.min(dt || 0, 0.05))
    var event = ""
    game.bunkerEroded = false

    game.marchTimer += elapsed
    if (game.marchTimer >= marchInterval(game)) {
        game.marchTimer = 0
        var bounds = formationBounds(game)
        if (bounds) {
            var nextLeft = bounds.left + game.direction * STEP_X
            var nextRight = bounds.right + game.direction * STEP_X
            if (nextLeft < EDGE || nextRight > WIDTH - EDGE) {
                game.direction = -game.direction
                game.formationY += DROP_Y
            } else {
                game.formationX += game.direction * STEP_X
            }
            game.marchPhase = game.marchPhase ? 0 : 1
            if (erodeUnderInvaders(game)) event = setEvent(event, "bunker")
            if (lowestInvaderBottom(game) >= PLAYER_Y - 4) {
                game.over = true
                game.overReason = "invasion"
                return "over"
            }
            event = setEvent(event, "march")
        }
    }

    if (game.ufo) {
        game.ufo.x += game.ufo.dir * UFO_SPEED * elapsed
        if (game.ufo.x > WIDTH || game.ufo.x + UFO_W < 0) game.ufo = null
    } else {
        game.ufoTimer += elapsed
        if (game.ufoTimer >= game.nextUfo && aliveCount(game.invaders) > 3) spawnUfo(game)
    }

    game.bombTimer += elapsed
    if (game.bombTimer >= bombInterval(game) && game.bombs.length < MAX_BOMBS
            && aliveCount(game.invaders) > 0) {
        game.bombTimer = 0
        fireBomb(game)
    }

    if (game.shot) {
        game.shot.y -= SHOT_SPEED * elapsed
        if (game.ufo && game.shot.x < game.ufo.x + UFO_W && game.shot.x + SHOT_W > game.ufo.x
                && game.shot.y < game.ufo.y + UFO_H && game.shot.y + SHOT_H > game.ufo.y) {
            game.score += game.ufo.score
            game.best = Math.max(game.best, game.score)
            game.ufo = null
            game.shot = null
            event = setEvent(event, "ufo")
        } else if (hitInvader(game, game.shot)) {
            game.shot = null
            event = setEvent(event, "kill")
        } else if (game.shot.y + SHOT_H < 0) {
            game.shot = null
        } else if (erodeBunker(game, game.shot.x + SHOT_W / 2, game.shot.y, 6)) {
            game.shot = null
            event = setEvent(event, "bunker")
        }
    }

    for (var i = game.bombs.length - 1; i >= 0; i--) {
        var bomb = game.bombs[i]
        bomb.y += BOMB_SPEED * elapsed
        if (bomb.y > HEIGHT) {
            game.bombs.splice(i, 1)
        } else if (bomb.x + BOMB_W > game.playerX - PLAYER_W / 2
                && bomb.x < game.playerX + PLAYER_W / 2
                && bomb.y + BOMB_H >= PLAYER_Y
                && bomb.y < PLAYER_Y + PLAYER_H) {
            game.bombs.splice(i, 1)
            game.shot = null
            game.lives = Math.max(0, game.lives - 1)
            if (game.lives === 0) {
                game.over = true
                game.overReason = "lives"
                event = "over"
            } else {
                event = setEvent(event, "life")
            }
        } else if (erodeBunker(game, bomb.x + BOMB_W / 2, bomb.y + BOMB_H, 5)) {
            game.bombs.splice(i, 1)
            event = setEvent(event, "bunker")
        }
    }

    if (!game.over && aliveCount(game.invaders) === 0) {
        game.wave++
        resetFormation(game)
        game.shot = null
        game.bombs = []
        game.ufo = null
        event = "wave"
    }
    return event
}

function addLife(game) {
    if (!game) return "life"
    if (game.over || game.lives <= 0) {
        var wasInvasion = game.overReason === "invasion"
        game.lives = 3
        game.over = false
        game.overReason = ""
        game.shot = null
        game.bombs = []
        game.ufo = null
        if (game.wave > 1 || wasInvasion) resetFormation(game)
        return "continue"
    }
    game.lives = Math.min(9, game.lives + 1)
    return "life"
}

function restore(text) {
    var game = createGame()
    if (!text) return game
    var saved = null
    try { saved = JSON.parse(text) } catch (e) { return game }
    if (!saved || !saved.invaders || saved.invaders.length !== TOTAL_INVADERS) return game
    for (var i = 0; i < TOTAL_INVADERS; i++) {
        if (typeof saved.invaders[i].alive !== "boolean") return game
    }
    if (!saved.bunkers || saved.bunkers.length !== 4) return game
    for (var b = 0; b < 4; b++) {
        if (!saved.bunkers[b].cells || saved.bunkers[b].cells.length !== BUNKER_COLS * BUNKER_ROWS) return game
        for (var c = 0; c < saved.bunkers[b].cells.length; c++) {
            if (typeof saved.bunkers[b].cells[c] !== "boolean") return game
        }
    }
    game.invaders = saved.invaders
    game.bunkers = saved.bunkers
    game.formationX = num(saved.formationX, FORMATION_X)
    game.formationY = num(saved.formationY, FORMATION_Y)
    game.direction = saved.direction === -1 ? -1 : 1
    game.marchTimer = num(saved.marchTimer, 0)
    game.marchPhase = saved.marchPhase === 1 ? 1 : 0
    game.playerX = Math.max(PLAYER_W / 2,
            Math.min(WIDTH - PLAYER_W / 2, num(saved.playerX, WIDTH / 2)))
    game.shot = validShot(saved.shot) ? saved.shot : null
    game.bombs = validBombs(saved.bombs)
    game.bombTimer = num(saved.bombTimer, 0)
    game.ufo = validUfo(saved.ufo) ? saved.ufo : null
    if (game.ufo) game.ufo.y = UFO_Y
    game.ufoTimer = num(saved.ufoTimer, 0)
    game.nextUfo = num(saved.nextUfo, 16)
    game.score = Math.max(0, Number(saved.score) || 0)
    game.best = Math.max(game.score, Number(saved.best) || 0)
    game.lives = Math.max(0, Math.min(9, Number(saved.lives) || 0))
    game.wave = Math.max(1, Number(saved.wave) || 1)
    game.over = !!saved.over || game.lives === 0
    game.overReason = saved.overReason === "invasion" ? "invasion"
            : saved.overReason === "lives" ? "lives" : ""
    game.muted = !!saved.muted
    game.phosphor = !!saved.phosphor
    return game
}

function num(value, fallback) {
    var n = Number(value)
    return isNaN(n) ? fallback : n
}

function validShot(shot) {
    return shot && typeof shot.x === "number" && typeof shot.y === "number"
}

function validBombs(bombs) {
    if (!Array.isArray(bombs)) return []
    var out = []
    for (var i = 0; i < bombs.length && i < MAX_BOMBS; i++) {
        if (typeof bombs[i].x === "number" && typeof bombs[i].y === "number") out.push(bombs[i])
    }
    return out
}

function validUfo(ufo) {
    return ufo && typeof ufo.x === "number" && (ufo.dir === 1 || ufo.dir === -1)
            && UFO_SCORES.indexOf(ufo.score) >= 0
}