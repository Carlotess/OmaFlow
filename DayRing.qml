import QtQuick
import qs.Commons
import qs.Commons as Commons
import "TiemposModel.js" as Model

Item {
  id: ringRoot

  property var dayEntry: ({})
  property var daySegments: []
  property var blocks: []
  property int sleepStart: -1
  property int sleepEnd: -1
  property var catalog: null
  property color sleepColor: Model.SLEEP_COLOR
  property string addButtonLabel: ""
  property color addButtonColor: "#38BDF8"
  property bool addActive: false
  property bool expanded: false
  signal addHoursClicked()

  readonly property real ringSize: expanded ? Style.space(220) : Style.space(146)
  readonly property real ringThickness: expanded ? Style.space(19) : Style.space(13)
  readonly property int activeTotalSeconds: Model.dayTotal(dayEntry)
  readonly property int sleepMinutes: Model.sleepDurationMinutes(sleepStart, sleepEnd)
  readonly property var arcs: Model.buildRingArcs(dayEntry, daySegments, sleepStart, sleepEnd, blocks, sleepColor)

  readonly property var legendItems: {
    var items = []
    if (sleepMinutes > 0) {
      items.push({
        color: sleepColor,
        label: tr("day.ring.sleep", "Sleep"),
        value: Model.formatSleepDuration(sleepMinutes) + " (" + Model.formatTimeOfDay(sleepStart) + "–" + Model.formatTimeOfDay(sleepEnd) + ")",
        isSleep: true
      })
    }
    var list = Array.isArray(blocks) ? blocks : []
    for (var i = 0; i < list.length; i++) {
      var b = list[i]
      var sec = dayEntry && dayEntry[b.id] ? Model.clampSeconds(dayEntry[b.id]) : 0
      if (sec > 0) {
        items.push({
          color: b.color,
          label: b.label,
          value: Model.formatCompact(sec),
          isSleep: false
        })
      }
    }
    return items
  }

  function tr(key, fallback) {
    return catalog ? catalog.t(key) : fallback
  }

  function repaint() {
    ringCanvas.requestPaint()
  }

  onDayEntryChanged: repaint()
  onDaySegmentsChanged: repaint()
  onBlocksChanged: repaint()
  onSleepStartChanged: repaint()
  onSleepEndChanged: repaint()
  onExpandedChanged: repaint()
  onVisibleChanged: if (visible) repaint()
  Component.onCompleted: repaint()

  implicitWidth: parent ? parent.width : Style.space(400)
  implicitHeight: Math.max(ringSize, legendCol.implicitHeight)

  Row {
    anchors.fill: parent
    spacing: Style.space(16)

    // 24h circular ring (00:00 at top, clockwise to 23:59)
    Item {
      id: ringHolder
      width: ringRoot.ringSize
      height: ringRoot.ringSize
      anchors.verticalCenter: parent.verticalCenter

      Canvas {
        id: ringCanvas
        anchors.fill: parent
        onPaint: {
          var ctx = getContext("2d")
          ctx.clearRect(0, 0, width, height)

          var cx = width / 2
          var cy = height / 2
          var labelPad = Style.space(16)
          var r = Math.min(width, height) / 2 - labelPad - ringRoot.ringThickness / 2
          if (r <= 4) return

          // Base 24h track
          ctx.beginPath()
          ctx.arc(cx, cy, r, 0, Math.PI * 2)
          ctx.strokeStyle = "rgba(255, 255, 255, 0.08)"
          ctx.lineWidth = ringRoot.ringThickness
          ctx.lineCap = "butt"
          ctx.stroke()

          // Subtle hour tick marks inside the ring
          var tickInner = r - ringRoot.ringThickness / 2 - Style.space(5)
          var tickOuter = r - ringRoot.ringThickness / 2 - Style.space(1)
          for (var h = 0; h < 24; h++) {
            var ta = (h / 24) * Math.PI * 2 - Math.PI / 2
            var major = (h % 6 === 0)
            var tIn = major ? (tickInner - Style.space(2)) : tickInner
            ctx.beginPath()
            ctx.moveTo(cx + Math.cos(ta) * tIn, cy + Math.sin(ta) * tIn)
            ctx.lineTo(cx + Math.cos(ta) * tickOuter, cy + Math.sin(ta) * tickOuter)
            ctx.strokeStyle = major ? "rgba(255, 255, 255, 0.36)" : "rgba(255, 255, 255, 0.14)"
            ctx.lineWidth = major ? 1.5 : 1
            ctx.stroke()
          }

          // Colored arcs (sleep in purple + tracked blocks), 00:00 at top, clockwise
          var list = ringRoot.arcs
          var minSweep = 0.045 // keep very short sessions visible (~2.5 deg)
          for (var i = 0; i < list.length; i++) {
            var a = list[i]
            var startAng = a.startFrac * Math.PI * 2 - Math.PI / 2
            var rawSweep = (a.endFrac - a.startFrac) * Math.PI * 2
            if (rawSweep <= 0) continue
            var sweep = a.kind === "sleep" ? rawSweep : Math.max(minSweep, rawSweep)
            var endAng = startAng + Math.min(sweep, Math.PI * 2)

            ctx.beginPath()
            ctx.arc(cx, cy, r, startAng, endAng, false)
            ctx.strokeStyle = String(a.color)
            ctx.lineWidth = a.kind === "sleep" ? ringRoot.ringThickness : (ringRoot.ringThickness - Style.space(1))
            ctx.lineCap = "butt"
            ctx.stroke()
          }

          // Crisp 00:00 top marker needle
          var topY1 = cy - r - ringRoot.ringThickness / 2 - Style.space(2)
          var topY2 = cy - r + ringRoot.ringThickness / 2 + Style.space(2)
          ctx.beginPath()
          ctx.moveTo(cx, topY1)
          ctx.lineTo(cx, topY2)
          ctx.strokeStyle = "rgba(255, 255, 255, 0.45)"
          ctx.lineWidth = 1
          ctx.stroke()
        }
      }

      // Cardinal 24h labels: 00 (top), 06 (right), 12 (bottom), 18 (left)
      Text {
        textFormat: Text.PlainText
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        text: "00"
        color: Commons.Color.popups.text
        opacity: 0.65
        font.family: Style.font.family
        font.pixelSize: Math.max(8, Style.font.baseSize - 3)
        font.bold: true
      }
      Text {
        textFormat: Text.PlainText
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        text: "12"
        color: Commons.Color.popups.text
        opacity: 0.50
        font.family: Style.font.family
        font.pixelSize: Math.max(8, Style.font.baseSize - 3)
      }
      Text {
        textFormat: Text.PlainText
        anchors.verticalCenter: parent.verticalCenter
        anchors.right: parent.right
        text: "06"
        color: Commons.Color.popups.text
        opacity: 0.50
        font.family: Style.font.family
        font.pixelSize: Math.max(8, Style.font.baseSize - 3)
      }
      Text {
        textFormat: Text.PlainText
        anchors.verticalCenter: parent.verticalCenter
        anchors.left: parent.left
        text: "18"
        color: Commons.Color.popups.text
        opacity: 0.50
        font.family: Style.font.family
        font.pixelSize: Math.max(8, Style.font.baseSize - 3)
      }

      // Center summary readout
      Column {
        anchors.centerIn: parent
        spacing: Style.space(1)

        Text {
          textFormat: Text.PlainText
          anchors.horizontalCenter: parent.horizontalCenter
          text: Model.formatCompact(ringRoot.activeTotalSeconds)
          color: Commons.Color.popups.text
          font.family: Style.font.family
          font.pixelSize: ringRoot.expanded ? Math.max(15, Style.font.subtitle + 3) : Math.max(11, Style.font.baseSize + 1)
          font.bold: true
        }

        Text {
          textFormat: Text.PlainText
          visible: ringRoot.sleepMinutes > 0
          anchors.horizontalCenter: parent.horizontalCenter
          text: "\u{F0594} " + Model.formatSleepDuration(ringRoot.sleepMinutes)
          color: ringRoot.sleepColor
          font.family: Style.font.family
          font.pixelSize: ringRoot.expanded ? Math.max(11, Style.font.baseSize - 1) : Math.max(9, Style.font.baseSize - 3)
          font.bold: true
        }

        Text {
          textFormat: Text.PlainText
          visible: ringRoot.sleepMinutes <= 0
          anchors.horizontalCenter: parent.horizontalCenter
          text: "24h"
          color: Commons.Color.popups.text
          opacity: 0.42
          font.family: Style.font.family
          font.pixelSize: Math.max(8, Style.font.baseSize - 3)
        }
      }
    }

    // Legend column beside the ring
    Column {
      id: legendCol
      width: Math.max(0, parent.width - ringRoot.ringSize - Style.space(16))
      anchors.verticalCenter: parent.verticalCenter
      spacing: Style.space(5)

      Text {
        textFormat: Text.PlainText
        text: ringRoot.tr("day.ring.title", "24h day ring")
        color: Commons.Color.popups.text
        opacity: 0.85
        font.family: Style.font.family
        font.pixelSize: Math.max(9, Style.font.baseSize - 2)
        font.bold: true
      }

      Text {
        textFormat: Text.PlainText
        text: ringRoot.tr("day.ring.subtitle", "00:00 top · clockwise to 23:59")
        color: Commons.Color.popups.text
        opacity: 0.46
        font.family: Style.font.family
        font.pixelSize: Math.max(8, Style.font.baseSize - 3)
      }

      Item { width: 1; height: Style.space(2) }

      Text {
        textFormat: Text.PlainText
        visible: ringRoot.legendItems.length === 0
        width: parent.width
        wrapMode: Text.Wrap
        text: ringRoot.tr("day.ring.empty", "No activity or sleep logged yet.")
        color: Commons.Color.popups.text
        opacity: 0.45
        font.family: Style.font.family
        font.pixelSize: Math.max(9, Style.font.baseSize - 2)
      }

      Repeater {
        model: ringRoot.legendItems

        delegate: Row {
          required property var modelData
          width: legendCol.width
          spacing: Style.space(6)

          Rectangle {
            width: Style.space(8)
            height: Style.space(8)
            radius: 4
            color: modelData.color
            anchors.verticalCenter: parent.verticalCenter
          }

          Text {
            textFormat: Text.PlainText
            text: modelData.label
            color: Commons.Color.popups.text
            opacity: modelData.isSleep ? 0.95 : 0.82
            font.family: Style.font.family
            font.pixelSize: Math.max(9, Style.font.baseSize - 2)
            font.bold: modelData.isSleep
            anchors.verticalCenter: parent.verticalCenter
          }

          Text {
            textFormat: Text.PlainText
            text: modelData.value
            color: Commons.Color.popups.text
            opacity: 0.58
            font.family: Style.font.family
            font.pixelSize: Math.max(9, Style.font.baseSize - 3)
            elide: Text.ElideRight
            width: Math.max(0, parent.width - Style.space(14) - (modelData.label.length * Style.space(6.5)))
            anchors.verticalCenter: parent.verticalCenter
          }
        }
      }

      Item { width: 1; height: Style.space(4) }

      // "Add hours" button beside the ring (styled with the active mode color)
      Rectangle {
        visible: ringRoot.addButtonLabel !== ""
        height: Style.space(24)
        width: Math.min(legendCol.width, addBtnRow.implicitWidth + Style.space(16))
        radius: height / 2
        color: ringRoot.addActive
          ? Util.mix(Commons.Color.popups.background, ringRoot.addButtonColor, 0.28)
          : (addBtnMouse.containsMouse
            ? Util.mix(Commons.Color.popups.background, ringRoot.addButtonColor, 0.22)
            : Util.mix(Commons.Color.popups.background, ringRoot.addButtonColor, 0.13))
        border.width: 1
        border.color: ringRoot.addActive
          ? ringRoot.addButtonColor
          : Util.alpha(ringRoot.addButtonColor, 0.65)

        Row {
          id: addBtnRow
          anchors.centerIn: parent
          spacing: Style.space(5)

          Rectangle {
            width: Style.space(6)
            height: Style.space(6)
            radius: 3
            color: ringRoot.addButtonColor
            anchors.verticalCenter: parent.verticalCenter
          }

          Text {
            textFormat: Text.PlainText
            text: ringRoot.addButtonLabel
            color: Commons.Color.popups.text
            font.family: Style.font.family
            font.pixelSize: Math.max(9, Style.font.baseSize - 2)
            font.bold: true
            elide: Text.ElideRight
            anchors.verticalCenter: parent.verticalCenter
          }
        }

        MouseArea {
          id: addBtnMouse
          anchors.fill: parent
          hoverEnabled: true
          cursorShape: Qt.PointingHandCursor
          onClicked: ringRoot.addHoursClicked()
        }
      }
    }
  }
}
