import QtQuick 2.6

Item {
    id: root
    width: 22
    height: 14
    property int phase: 0
    property color tint: "#00cc55"
    property color eye: "#40318d"

    // head
    Rectangle { x: 7; y: 0; width: 8; height: 4; color: root.tint }
    // body
    Rectangle { x: 3; y: 4; width: 16; height: 6; color: root.tint }
    // arms shift with the march phase
    Rectangle { x: 0; y: root.phase === 0 ? 4 : 7; width: 3; height: 4; color: root.tint }
    Rectangle { x: 19; y: root.phase === 0 ? 4 : 7; width: 3; height: 4; color: root.tint }
    // legs
    Rectangle { x: root.phase === 0 ? 4 : 6; y: 10; width: 3; height: 4; color: root.tint }
    Rectangle { x: root.phase === 0 ? 15 : 13; y: 10; width: 3; height: 4; color: root.tint }
    // eyes
    Rectangle { x: 8; y: 5; width: 2; height: 2; color: root.eye }
    Rectangle { x: 12; y: 5; width: 2; height: 2; color: root.eye }
}