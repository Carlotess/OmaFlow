import QtQuick
import qs.Commons
import qs.Commons as Commons
import "TiemposModel.js" as Model

Item {
  id: clockRoot

  property int sleepStart: -1
  property int sleepEnd: -1
  property string activeTarget: "start" // "start" | "end"
  property string dialStep: "hour"      // "hour" | "minute"
  property color accentColor: Model.SLEEP_COLOR
  property var catalog: null
  property bool expanded: false

  signal timesChanged(int newStart, int newEnd)
  signal doneClicked()

  readonly property int activeMinutes: activeTarget === "start" ? sleepStart : sleepEnd
  readonly property int activeHour: activeMinutes >= 0 ? Math.floor(activeMinutes / 60) : -1
  readonly property int activeMin: activeMinutes >= 0 ? (activeMinutes % 60) : -1
  readonly property int durationMinutes: Model.sleepDurationMinutes(sleepStart, sleepEnd)
  readonly property real dialSize: expanded ? Style.space(228) : Style.space(184)
  readonly property real outerRadius: dialSize * 0.415
  readonly property real innerRadius: dialSize * 0.255

  function tr(key, fallback) {
    return catalog ? catalog.t(key) : fallback
  }

  function setEndpoint(target, hour, minute) {
    var h = ((Math.floor(hour) % 24) + 24) % 24
    var m = ((Math.floor(minute) % 60) + 60) % 60
    var total = h * 60 + m
    if (target === "start") {
      timesChanged(total, sleepEnd)
    } else {
      timesChanged(sleepStart, total)
    }
  }

  function pickHour(h) {
    var currentMin = activeMin >= 0 ? activeMin : 0
    setEndpoint(activeTarget, h, currentMin)
    dialStep = "minute"
  }

  function pickMinute(m) {
    var currentHour = activeHour >= 0 ? activeHour : (activeTarget === "start" ? 23 : 7)
    setEndpoint(activeTarget, currentHour, m)
    if (activeTarget === "start") {
      activeTarget = "end"
      dialStep = "hour"
    }
  }

  function nudgeMinutes(delta) {
    var base = activeMinutes >= 0 ? activeMinutes : (activeTarget === "start" ? 23 * 60 : 7 * 60)
    var next = ((base + delta) % 1440 + 1440) % 1440
    if (activeTarget === "start") timesChanged(next, sleepEnd)
    else timesChanged(sleepStart, next)
  }

  function angleForHour(h) {
    return ((h % 12) / 12) * Math.PI * 2 - Math.PI / 2
  }

  function angleForMinute(m) {
    return ((m % 60) / 60) * Math.PI * 2 - Math.PI / 2
  }

  onSleepStartChanged: dialCanvas.requestPaint()
  onSleepEndChanged: dialCanvas.requestPaint()
  onActiveTargetChanged: dialCanvas.requestPaint()
  onDialStepChanged: dialCanvas.requestPaint()
  onExpandedChanged: dialCanvas.requestPaint()

  implicitWidth: parent ? parent.width : Style.space(400)
  implicitHeight: col.implicitHeight

  Column {
    id: col
    width: parent.width
    spacing: Style.space(8)

    // Top row: Start / End toggle pills + Hours/Min switch
    Item {
      width: parent.width
      height: Math.max(endpointsRow.implicitHeight, stepRow.implicitHeight)

      Row {
        id: endpointsRow
        anchors.left: parent.left
        anchors.verticalCenter: parent.verticalCenter
        spacing: Style.space(6)

        Repeater {
          model: ["start", "end"]

          delegate: Rectangle {
            id: epBtn
            required property string modelData
            readonly property bool selected: clockRoot.activeTarget === modelData
            readonly property int val: modelData === "start" ? clockRoot.sleepStart : clockRoot.sleepEnd
            radius: Style.space(6)
            height: Style.space(28)
            width: epCol.implicitWidth + Style.space(18)
            color: selected
              ? Util.mix(Commons.Color.popups.background, clockRoot.accentColor, 0.24)
              : Util.mix(Commons.Color.popups.background, Commons.Color.popups.text, 0.06)
            border.width: selected ? 1.5 : 1
            border.color: selected ? clockRoot.accentColor : Util.alpha(Commons.Color.popups.text, 0.14)

            Row {
              id: epCol
              anchors.centerIn: parent
              spacing: Style.space(5)

              Text {
                textFormat: Text.PlainText
                text: clockRoot.tr("day.sleep." + epBtn.modelData, epBtn.modelData === "start" ? "Start" : "End")
                color: Commons.Color.popups.text
                opacity: epBtn.selected ? 0.95 : 0.60
                font.family: Style.font.family
                font.pixelSize: Math.max(9, Style.font.baseSize - 3)
                anchors.verticalCenter: parent.verticalCenter
              }

              Text {
                textFormat: Text.PlainText
                text: Model.formatTimeOfDay(epBtn.val)
                color: epBtn.selected ? clockRoot.accentColor : Commons.Color.popups.text
                font.family: Style.font.family
                font.pixelSize: Math.max(10, Style.font.baseSize - 1)
                font.bold: true
                anchors.verticalCenter: parent.verticalCenter
              }
            }

            MouseArea {
              anchors.fill: parent
              cursorShape: Qt.PointingHandCursor
              onClicked: {
                clockRoot.activeTarget = epBtn.modelData
                clockRoot.dialStep = "hour"
              }
            }
          }
        }
      }

      // H / Min mode switch
      Row {
        id: stepRow
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        spacing: Style.space(4)

        Repeater {
          model: ["hour", "minute"]

          delegate: Rectangle {
            id: stepPill
            required property string modelData
            readonly property bool selected: clockRoot.dialStep === modelData
            radius: height / 2
            height: Style.space(22)
            width: stepText.implicitWidth + Style.space(12)
            color: selected
              ? Util.mix(Commons.Color.popups.background, Commons.Color.popups.text, 0.18)
              : "transparent"
            border.width: 1
            border.color: selected
              ? Util.alpha(Commons.Color.popups.text, 0.35)
              : Util.alpha(Commons.Color.popups.text, 0.14)

            Text {
              id: stepText
              textFormat: Text.PlainText
              anchors.centerIn: parent
              text: stepPill.modelData === "hour"
                ? clockRoot.tr("day.sleep.hours", "Hours")
                : clockRoot.tr("day.sleep.minutes", "Min")
              color: Commons.Color.popups.text
              opacity: stepPill.selected ? 0.95 : 0.60
              font.family: Style.font.family
              font.pixelSize: Math.max(9, Style.font.baseSize - 3)
              font.bold: stepPill.selected
            }

            MouseArea {
              anchors.fill: parent
              cursorShape: Qt.PointingHandCursor
              onClicked: clockRoot.dialStep = stepPill.modelData
            }
          }
        }
      }
    }

    // Center row: Hint + Interactive circular 24h clock dial + fine-tune controls
    Row {
      anchors.horizontalCenter: parent.horizontalCenter
      spacing: Style.space(16)

      // Circular clock face
      Item {
        id: dialFace
        width: clockRoot.dialSize
        height: clockRoot.dialSize

        Rectangle {
          anchors.fill: parent
          radius: width / 2
          color: Util.mix(Commons.Color.popups.background, Commons.Color.popups.text, 0.06)
          border.width: 1
          border.color: Util.alpha(Commons.Color.popups.text, 0.14)
        }

        // Clock hand + start/end markers
        Canvas {
          id: dialCanvas
          anchors.fill: parent
          onPaint: {
            var ctx = getContext("2d")
            ctx.clearRect(0, 0, width, height)
            var cx = width / 2
            var cy = height / 2

            // Subtle inner ring guide in hour mode (separates 00-11 from 12-23)
            if (clockRoot.dialStep === "hour") {
              ctx.beginPath()
              ctx.arc(cx, cy, clockRoot.innerRadius + Style.space(11), 0, Math.PI * 2)
              ctx.strokeStyle = "rgba(255, 255, 255, 0.07)"
              ctx.lineWidth = 1
              ctx.stroke()
            }

            // Active hand from center to selected hour/minute
            var angle = -1
            var handRadius = clockRoot.outerRadius
            var hasVal = false
            if (clockRoot.dialStep === "hour" && clockRoot.activeHour >= 0) {
              var h = clockRoot.activeHour
              angle = clockRoot.angleForHour(h)
              handRadius = h < 12 ? clockRoot.innerRadius : clockRoot.outerRadius
              hasVal = true
            } else if (clockRoot.dialStep === "minute" && clockRoot.activeMin >= 0) {
              angle = clockRoot.angleForMinute(clockRoot.activeMin)
              handRadius = clockRoot.outerRadius
              hasVal = true
            }

            if (hasVal) {
              var tx = cx + Math.cos(angle) * handRadius
              var ty = cy + Math.sin(angle) * handRadius
              ctx.beginPath()
              ctx.moveTo(cx, cy)
              ctx.lineTo(tx, ty)
              ctx.strokeStyle = String(clockRoot.accentColor)
              ctx.lineWidth = 2
              ctx.stroke()

              ctx.beginPath()
              ctx.arc(tx, ty, Style.space(12), 0, Math.PI * 2)
              ctx.fillStyle = String(clockRoot.accentColor)
              ctx.fill()
            }

            // Center dot
            ctx.beginPath()
            ctx.arc(cx, cy, 3, 0, Math.PI * 2)
            ctx.fillStyle = String(clockRoot.accentColor)
            ctx.fill()
          }
        }

        // Hour mode: Outer ring (12..23) + Inner ring (00..11)
        Repeater {
          model: clockRoot.dialStep === "hour" ? 24 : 0

          delegate: Item {
            id: hourBtn
            required property int index
            readonly property bool isInner: index < 12
            readonly property real ringR: isInner ? clockRoot.innerRadius : clockRoot.outerRadius
            readonly property real ang: clockRoot.angleForHour(index)
            readonly property bool isSelected: clockRoot.activeHour === index
            readonly property bool isOtherEndpoint: (clockRoot.activeTarget === "start" ? clockRoot.sleepEnd : clockRoot.sleepStart) >= 0
              && Math.floor((clockRoot.activeTarget === "start" ? clockRoot.sleepEnd : clockRoot.sleepStart) / 60) === index

            width: Style.space(22)
            height: Style.space(22)
            x: dialFace.width / 2 + Math.cos(ang) * ringR - width / 2
            y: dialFace.height / 2 + Math.sin(ang) * ringR - height / 2

            Rectangle {
              anchors.fill: parent
              radius: width / 2
              color: hourBtn.isSelected
                ? clockRoot.accentColor
                : (hourMouse.containsMouse
                  ? Util.alpha(clockRoot.accentColor, 0.25)
                  : "transparent")
              border.width: hourBtn.isOtherEndpoint && !hourBtn.isSelected ? 1.5 : 0
              border.color: Util.alpha(clockRoot.accentColor, 0.75)
            }

            Text {
              textFormat: Text.PlainText
              anchors.centerIn: parent
              text: Model.pad2(hourBtn.index)
              color: hourBtn.isSelected
                ? Model.contrastInk(String(clockRoot.accentColor))
                : Commons.Color.popups.text
              opacity: hourBtn.isSelected ? 1 : (hourBtn.isInner ? 0.72 : 0.92)
              font.family: Style.font.family
              font.pixelSize: hourBtn.isInner ? Math.max(8, Style.font.baseSize - 3) : Math.max(9, Style.font.baseSize - 2)
              font.bold: hourBtn.isSelected
            }

            MouseArea {
              id: hourMouse
              anchors.fill: parent
              hoverEnabled: true
              cursorShape: Qt.PointingHandCursor
              onClicked: clockRoot.pickHour(hourBtn.index)
            }
          }
        }

        // Minute mode: 00, 05, 10, ..., 55
        Repeater {
          model: clockRoot.dialStep === "minute" ? 12 : 0

          delegate: Item {
            id: minBtn
            required property int index
            readonly property int minVal: index * 5
            readonly property real ang: clockRoot.angleForMinute(minVal)
            readonly property bool isSelected: clockRoot.activeMin === minVal

            width: Style.space(26)
            height: Style.space(26)
            x: dialFace.width / 2 + Math.cos(ang) * clockRoot.outerRadius - width / 2
            y: dialFace.height / 2 + Math.sin(ang) * clockRoot.outerRadius - height / 2

            Rectangle {
              anchors.fill: parent
              radius: width / 2
              color: minBtn.isSelected
                ? clockRoot.accentColor
                : (minMouse.containsMouse
                  ? Util.alpha(clockRoot.accentColor, 0.25)
                  : "transparent")
            }

            Text {
              textFormat: Text.PlainText
              anchors.centerIn: parent
              text: Model.pad2(minBtn.minVal)
              color: minBtn.isSelected
                ? Model.contrastInk(String(clockRoot.accentColor))
                : Commons.Color.popups.text
              font.family: Style.font.family
              font.pixelSize: Math.max(9, Style.font.baseSize - 2)
              font.bold: minBtn.isSelected
            }

            MouseArea {
              id: minMouse
              anchors.fill: parent
              hoverEnabled: true
              cursorShape: Qt.PointingHandCursor
              onClicked: clockRoot.pickMinute(minBtn.minVal)
            }
          }
        }
      }

      // Side summary & quick fine-tuning column
      Column {
        anchors.verticalCenter: parent.verticalCenter
        width: Style.space(126)
        spacing: Style.space(8)

        Text {
          textFormat: Text.PlainText
          width: parent.width
          wrapMode: Text.Wrap
          text: clockRoot.dialStep === "minute"
            ? clockRoot.tr("day.sleep.hintMin", "Tap minutes")
            : (clockRoot.activeTarget === "start"
              ? clockRoot.tr("day.sleep.hintStart", "Tap start hour")
              : clockRoot.tr("day.sleep.hintEnd", "Tap end hour"))
          color: Commons.Color.popups.text
          opacity: 0.72
          font.family: Style.font.family
          font.pixelSize: Math.max(9, Style.font.baseSize - 2)
        }

        // Big duration display
        Rectangle {
          width: parent.width
          radius: Style.space(6)
          color: Util.mix(Commons.Color.popups.background, clockRoot.accentColor, 0.14)
          border.width: 1
          border.color: Util.alpha(clockRoot.accentColor, 0.40)
          implicitHeight: durCol.implicitHeight + Style.space(10)

          Column {
            id: durCol
            anchors.centerIn: parent
            spacing: Style.space(1)

            Text {
              textFormat: Text.PlainText
              anchors.horizontalCenter: parent.horizontalCenter
              text: "\u{F0594} " + Model.formatSleepDuration(clockRoot.durationMinutes)
              color: Commons.Color.popups.text
              font.family: Style.font.family
              font.pixelSize: Style.font.subtitle
              font.bold: true
            }

            Text {
              textFormat: Text.PlainText
              anchors.horizontalCenter: parent.horizontalCenter
              text: Model.formatTimeOfDay(clockRoot.sleepStart) + " → " + Model.formatTimeOfDay(clockRoot.sleepEnd)
              color: Commons.Color.popups.text
              opacity: 0.70
              font.family: Style.font.family
              font.pixelSize: Math.max(9, Style.font.baseSize - 3)
            }
          }
        }

        // Fine minute adjustment (-5 / -1 / +1 / +5)
        Row {
          spacing: Style.space(4)

          Repeater {
            model: [-15, -5, 5, 15]

            delegate: Rectangle {
              id: nudgeBtn
              required property int modelData
              width: Style.space(28)
              height: Style.space(22)
              radius: Style.space(5)
              color: nudgeMouse.containsMouse
                ? Util.mix(Commons.Color.popups.background, Commons.Color.popups.text, 0.16)
                : Util.mix(Commons.Color.popups.background, Commons.Color.popups.text, 0.08)

              Text {
                textFormat: Text.PlainText
                anchors.centerIn: parent
                text: (nudgeBtn.modelData > 0 ? "+" : "") + nudgeBtn.modelData
                color: Commons.Color.popups.text
                font.family: Style.font.family
                font.pixelSize: Math.max(8, Style.font.baseSize - 3)
              }

              MouseArea {
                id: nudgeMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: clockRoot.nudgeMinutes(nudgeBtn.modelData)
              }
            }
          }
        }

        // Clear + Done buttons
        Row {
          spacing: Style.space(6)

          Rectangle {
            visible: clockRoot.sleepStart >= 0 || clockRoot.sleepEnd >= 0
            height: Style.space(24)
            width: clearText.implicitWidth + Style.space(14)
            radius: Style.space(6)
            color: clearMouse.containsMouse
              ? Util.alpha(Commons.Color.urgent, 0.22)
              : "transparent"
            border.width: 1
            border.color: Util.alpha(Commons.Color.popups.text, 0.18)

            Text {
              id: clearText
              textFormat: Text.PlainText
              anchors.centerIn: parent
              text: clockRoot.tr("day.sleep.clear", "Clear")
              color: clearMouse.containsMouse ? Commons.Color.urgent : Commons.Color.popups.text
              font.family: Style.font.family
              font.pixelSize: Math.max(9, Style.font.baseSize - 2)
            }

            MouseArea {
              id: clearMouse
              anchors.fill: parent
              hoverEnabled: true
              cursorShape: Qt.PointingHandCursor
              onClicked: clockRoot.timesChanged(-1, -1)
            }
          }

          Rectangle {
            height: Style.space(24)
            width: doneText.implicitWidth + Style.space(16)
            radius: Style.space(6)
            color: clockRoot.accentColor
            opacity: doneMouse.containsMouse ? 0.90 : 1

            Text {
              id: doneText
              textFormat: Text.PlainText
              anchors.centerIn: parent
              text: clockRoot.tr("day.sleep.done", "Done")
              color: Model.contrastInk(String(clockRoot.accentColor))
              font.family: Style.font.family
              font.pixelSize: Math.max(9, Style.font.baseSize - 2)
              font.bold: true
            }

            MouseArea {
              id: doneMouse
              anchors.fill: parent
              hoverEnabled: true
              cursorShape: Qt.PointingHandCursor
              onClicked: clockRoot.doneClicked()
            }
          }
        }
      }
    }
  }
}
