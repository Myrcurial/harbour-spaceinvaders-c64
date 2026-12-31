import QtQuick 2.6
import QtMultimedia 5.6

Item {
    id: root
    property int marchIndex: 0

    function play(name) {
        if (name === "march") {
            var march = [march1, march2, march3, march4][marchIndex % 4]
            marchIndex++
            march.play()
            return
        }
        var effect = name === "shoot" ? shoot : name === "kill" ? kill
                    : name === "bunker" ? bunker : name === "ufo" ? ufo
                    : name === "ufohit" ? ufohit : name === "hit" ? hit
                    : name === "over" ? over : name === "wave" ? wave
                    : name === "coin" ? coin : shoot
        effect.play()
    }

    SoundEffect { id: march1; source: "sounds/march1.wav"; volume: 0.55 }
    SoundEffect { id: march2; source: "sounds/march2.wav"; volume: 0.55 }
    SoundEffect { id: march3; source: "sounds/march3.wav"; volume: 0.55 }
    SoundEffect { id: march4; source: "sounds/march4.wav"; volume: 0.55 }
    SoundEffect { id: shoot; source: "sounds/shoot.wav"; volume: 0.5 }
    SoundEffect { id: kill; source: "sounds/kill.wav"; volume: 0.6 }
    SoundEffect { id: bunker; source: "sounds/bunker.wav"; volume: 0.5 }
    SoundEffect { id: ufo; source: "sounds/ufo.wav"; volume: 0.4 }
    SoundEffect { id: ufohit; source: "sounds/ufohit.wav"; volume: 0.6 }
    SoundEffect { id: hit; source: "sounds/hit.wav"; volume: 0.7 }
    SoundEffect { id: over; source: "sounds/over.wav" }
    SoundEffect { id: wave; source: "sounds/wave.wav"; volume: 0.6 }
    SoundEffect { id: coin; source: "sounds/coin.wav"; volume: 0.5 }
}