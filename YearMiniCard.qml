import QtQuick
import qs.Commons
import qs.Commons as Commons
import "TiemposModel.js" as Model

Rectangle {
  id: cardRoot

  property string todayKey: Model.dateKey(new Date())
  property var catalog: null
  property bool focused: false
  signal clicked()

  readonly property var stats: Model.yearProgressStats(todayKey)
  readonly property color livedColor: "#D6D3D1"
  readonly property color todayColor: "#FACC15"

  function tr(key, fallback) {
    return catalog ? catalog.t(key) : fallback
  }

  onTodayKeyChanged: yearCanvas.requestPaint()
  onVisibleChanged: if (visible) yearCanvas.requestPaint()
  onWidthChanged: yearCanvas.requestPaint()

  width: parent ? parent.width : Style.space(900)
  implicitHeight: Style.space(86)
  radius: Style.space(8)
  color: cardMouse.containsMouse
    ? Util.mix(Commons.Color.popups.background, Commons.Color.popups.text, 0.09)
    : Util.mix(Commons.Color.popups.background, Commons.Color.popups.text, 0.05)
  border.width: cardRoot.focused ? 2 : 1
  border.color: (cardRoot.focused || cardMouse.containsMouse)
    ? (cardRoot.focused ? Commons.Color.accent : Util.alpha(cardRoot.todayColor, 0.55))
    : Util.alpha(Commons.Color.popups.text, 0.12)

  Behavior on color {
    ColorAnimation { duration: Style.duration(140); easing.type: Easing.OutCubic }
  }

  MouseArea {
    id: cardMouse
    anchors.fill: parent
    hoverEnabled: true
    cursorShape: Qt.PointingHandCursor
    onClicked: cardRoot.clicked()
  }

  Row {
    anchors.fill: parent
    anchors.margins: Style.space(10)
    spacing: Style.space(16)

    // Left compact info column
    Column {
      width: Style.space(172)
      anchors.verticalCenter: parent.verticalCenter
      spacing: Style.space(3)

      Row {
        spacing: Style.space(6)
        Text {
          textFormat: Text.PlainText
          text: cardRoot.tr("year.title", "Year %1 used").arg(cardRoot.stats.year)
          color: Commons.Color.popups.text
          font.family: Style.font.family
          font.pixelSize: Math.max(11, Style.font.baseSize)
          font.bold: true
        }
        Text {
          textFormat: Text.PlainText
          text: "· " + cardRoot.tr("year.left", "%1 left").arg(Commons.I18n.formatNumber(cardRoot.stats.remainingDays))
          color: cardRoot.todayColor
          font.family: Style.font.family
          font.pixelSize: Math.max(9, Style.font.baseSize - 2)
          anchors.verticalCenter: parent.verticalCenter
        }
      }

      Text {
        textFormat: Text.PlainText
        text: cardRoot.tr("year.days", "%1 / %2 days (%3%)")
          .arg(Commons.I18n.formatNumber(cardRoot.stats.dayOfYear))
          .arg(Commons.I18n.formatNumber(cardRoot.stats.totalDays))
          .arg(Commons.I18n.formatNumber(cardRoot.stats.percent, 1))
        color: Commons.Color.popups.text
        opacity: 0.78
        font.family: Style.font.family
        font.pixelSize: Math.max(9, Style.font.baseSize - 2)
      }

      Text {
        textFormat: Text.PlainText
        text: cardRoot.tr("year.hint", "Click for Memento Mori (80 years)")
        color: Commons.Color.popups.text
        opacity: cardMouse.containsMouse ? 0.85 : 0.48
        font.family: Style.font.family
        font.pixelSize: Math.max(8, Style.font.baseSize - 3)
      }
    }

    // Right: Full-year 53x7 mini heatmap of days already used
    Canvas {
      id: yearCanvas
      width: Math.max(120, parent.width - Style.space(188))
      height: parent.height
      anchors.verticalCenter: parent.verticalCenter
      onPaint: {
        var ctx = getContext("2d")
        ctx.clearRect(0, 0, width, height)

        var cols = 53
        var rows = 7
        var gap = 2
        var cellW = Math.floor((width - (cols - 1) * gap) / cols)
        var cellH = Math.floor((height - (rows - 1) * gap) / rows)
        var cell = Math.max(3, Math.min(cellW, cellH))
        if (cell < 3) return

        var gridW = cols * cell + (cols - 1) * gap
        var gridH = rows * cell + (rows - 1) * gap
        var ox = Math.max(0, Math.floor((width - gridW) / 2))
        var oy = Math.max(0, Math.floor((height - gridH) / 2))

        var st = cardRoot.stats
        var total = st.totalDays
        var doy = st.dayOfYear
        var jan1Dow = st.jan1Dow

        for (var i = 0; i < total; i++) {
          var pos = jan1Dow + i
          var col = Math.floor(pos / 7)
          var row = pos % 7
          var dayNum = i + 1
          var x = ox + col * (cell + gap)
          var y = oy + row * (cell + gap)

          if (dayNum < doy) {
            ctx.fillStyle = "rgba(214, 211, 209, 0.72)"
          } else if (dayNum === doy) {
            ctx.fillStyle = "#FACC15"
          } else {
            ctx.fillStyle = "rgba(255, 255, 255, 0.09)"
          }
          ctx.fillRect(x, y, cell, cell)
        }
      }
    }
  }
}
