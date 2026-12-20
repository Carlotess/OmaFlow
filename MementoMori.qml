import QtQuick
import qs.Commons
import qs.Commons as Commons
import "TiemposModel.js" as Model

Item {
  id: mmRoot

  property string birthDate: ""
  property string todayKey: Model.dateKey(new Date())
  property var daysMap: ({})
  property var catalog: null
  property string hoveredLabel: ""
  property string draftBirth: ""

  signal birthDateSaved(string newBirthDate)
  signal backClicked()

  readonly property var stats: Model.mementoStats(birthDate, todayKey)
  readonly property var yearStats: Model.yearProgressStats(todayKey)
  readonly property var loggedWeeks: Model.loggedWeeksMap(daysMap, birthDate, todayKey)

  function tr(key, fallback) {
    return catalog ? catalog.t(key) : fallback
  }

  function syncDraft() {
    draftBirth = birthDate
    birthInput.text = birthDate
  }

  function submitBirth() {
    var clean = Model.sanitizeBirthDate(draftBirth, todayKey)
    if (clean !== "") {
      birthDateSaved(clean)
      birthInput.text = clean
    }
  }

  function repaint() {
    lifeCanvas.requestPaint()
  }

  onBirthDateChanged: {
    syncDraft()
    repaint()
  }
  onDaysMapChanged: repaint()
  onTodayKeyChanged: repaint()
  onVisibleChanged: {
    if (visible) {
      syncDraft()
      repaint()
      Qt.callLater(function() {
        mmKeyTarget.forceActiveFocus()
      })
    }
  }
  Component.onCompleted: {
    syncDraft()
    repaint()
  }

  implicitWidth: parent ? parent.width : Style.space(980)
  implicitHeight: mainCol.implicitHeight

  Item {
    id: mmKeyTarget
    focus: mmRoot.visible && !birthInput.activeFocus
    Keys.onEscapePressed: mmRoot.backClicked()
  }

  Column {
    id: mainCol
    width: parent.width
    spacing: Style.space(10)

    // Header
    Item {
      width: parent.width
      height: Math.max(mmTitleCol.implicitHeight, backBtn.height)

      Column {
        id: mmTitleCol
        anchors.left: parent.left
        anchors.verticalCenter: parent.verticalCenter
        spacing: Style.space(2)

        Text {
          textFormat: Text.PlainText
          text: mmRoot.tr("memento.title", "Memento Mori · 80 Years")
          color: Commons.Color.popups.text
          font.family: Style.font.family
          font.pixelSize: Style.font.subtitle + 2
          font.bold: true
        }

        Text {
          textFormat: Text.PlainText
          text: mmRoot.tr("memento.subtitle", "Each square = 1 week · 52 weeks × 80 years")
          color: Commons.Color.popups.text
          opacity: 0.58
          font.family: Style.font.family
          font.pixelSize: Math.max(9, Style.font.baseSize - 2)
        }
      }

      Rectangle {
        id: backBtn
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        height: Style.space(26)
        width: backTxt.implicitWidth + Style.space(18)
        radius: height / 2
        color: backMouse.containsMouse
          ? Util.mix(Commons.Color.popups.background, Commons.Color.popups.text, 0.16)
          : Util.mix(Commons.Color.popups.background, Commons.Color.popups.text, 0.08)
        border.width: 1
        border.color: Util.alpha(Commons.Color.popups.text, 0.22)

        Text {
          id: backTxt
          textFormat: Text.PlainText
          anchors.centerIn: parent
          text: mmRoot.tr("memento.back", "← History")
          color: Commons.Color.popups.text
          font.family: Style.font.family
          font.pixelSize: Math.max(9, Style.font.baseSize - 2)
          font.bold: true
        }

        MouseArea {
          id: backMouse
          anchors.fill: parent
          hoverEnabled: true
          cursorShape: Qt.PointingHandCursor
          onClicked: mmRoot.backClicked()
        }
      }
    }

    // Main split: Left = 80x52 Life Grid, Right = Stats + Birth date + Legend
    Row {
      width: parent.width
      spacing: Style.space(20)

      // 80 years × 52 weeks Canvas
      Rectangle {
        id: gridFrame
        readonly property real availableW: Math.max(360, parent.width - Style.space(276))
        readonly property real cell: Math.max(4, Math.min(7, Math.floor((availableW - Style.space(34)) / 52) - 1))
        readonly property real gap: cell >= 6 ? 2 : 1
        readonly property real axisW: Style.space(24)
        readonly property real gridW: 52 * cell + 51 * gap
        readonly property real decadeGap: 3
        readonly property real gridH: 80 * cell + 79 * gap + 7 * decadeGap

        width: axisW + gridW + Style.space(20)
        height: gridH + Style.space(20)
        radius: Style.space(8)
        color: Util.mix(Commons.Color.popups.background, Commons.Color.popups.text, 0.03)
        border.width: 1
        border.color: Util.alpha(Commons.Color.popups.text, 0.12)

        Canvas {
          id: lifeCanvas
          x: Style.space(10)
          y: Style.space(10)
          width: gridFrame.axisW + gridFrame.gridW
          height: gridFrame.gridH

          function yForRow(r) {
            return r * (gridFrame.cell + gridFrame.gap) + Math.floor(r / 10) * gridFrame.decadeGap
          }

          onPaint: {
            var ctx = getContext("2d")
            ctx.clearRect(0, 0, width, height)

            var c = gridFrame.cell
            var g = gridFrame.gap
            var ax = gridFrame.axisW
            var st = mmRoot.stats
            var logged = mmRoot.loggedWeeks

            ctx.font = Math.max(8, Math.round(Style.font.baseSize - 3)) + "px " + Style.font.family
            ctx.textAlign = "right"
            ctx.textBaseline = "middle"

            for (var r = 0; r < 80; r++) {
              var ry = yForRow(r)

              if (r === 0 || r % 10 === 0 || r === 79) {
                ctx.fillStyle = "rgba(255, 255, 255, 0.48)"
                ctx.fillText(String(r), ax - 5, ry + c / 2)
              }

              for (var w = 0; w < 52; w++) {
                var x = ax + w * (c + g)
                var isCurrent = st.valid && r === st.currentYearRow && w === st.currentWeekCol
                var isLived = st.valid && (r < st.currentYearRow || (r === st.currentYearRow && w < st.currentWeekCol) || (st.ageYears >= 80))
                var isTracked = st.valid && !!logged[r + ":" + w]

                if (isCurrent) {
                  ctx.fillStyle = "#FACC15"
                } else if (isTracked) {
                  ctx.fillStyle = "#39D353"
                } else if (isLived) {
                  ctx.fillStyle = "rgba(214, 211, 209, 0.70)"
                } else {
                  ctx.fillStyle = "rgba(255, 255, 255, 0.08)"
                }
                ctx.fillRect(x, ry, c, c)
              }
            }
          }
        }

        MouseArea {
          anchors.fill: lifeCanvas
          hoverEnabled: true
          onPositionChanged: function(mouse) {
            var relX = mouse.x - gridFrame.axisW
            if (relX < 0) { mmRoot.hoveredLabel = ""; return }
            var w = Math.floor(relX / (gridFrame.cell + gridFrame.gap))
            if (w < 0 || w >= 52) { mmRoot.hoveredLabel = ""; return }
            // Invert row y accounting for decadeGap
            var bestR = -1
            for (var r = 0; r < 80; r++) {
              var ry = lifeCanvas.yForRow(r)
              if (mouse.y >= ry && mouse.y <= ry + gridFrame.cell + gridFrame.gap) {
                bestR = r
                break
              }
            }
            if (bestR >= 0) {
              var label = mmRoot.tr("memento.hover", "Age %1 · Week %2").arg(bestR).arg(w + 1)
              if (mmRoot.stats.valid) {
                var birth = Model.parseDateKey(mmRoot.stats.birthKey)
                if (birth) label += " · " + (birth.getFullYear() + bestR)
              }
              mmRoot.hoveredLabel = label
            } else {
              mmRoot.hoveredLabel = ""
            }
          }
          onExited: mmRoot.hoveredLabel = ""
        }
      }

      // Right info panel: birth date + stats + legend + quote
      Column {
        width: Math.max(Style.space(220), parent.width - gridFrame.width - Style.space(20))
        spacing: Style.space(12)

        // Birth date input card
        Rectangle {
          width: parent.width
          radius: Style.space(8)
          color: Util.mix(Commons.Color.popups.background, Commons.Color.popups.text, 0.05)
          border.width: 1
          border.color: Util.alpha(Commons.Color.popups.text, 0.14)
          implicitHeight: birthCol.implicitHeight + Style.space(16)

          Column {
            id: birthCol
            x: Style.space(10)
            y: Style.space(8)
            width: parent.width - Style.space(20)
            spacing: Style.space(6)

            Text {
              textFormat: Text.PlainText
              text: mmRoot.tr("memento.birthLabel", "Birth date")
              color: Commons.Color.popups.text
              opacity: 0.78
              font.family: Style.font.family
              font.pixelSize: Math.max(9, Style.font.baseSize - 2)
              font.bold: true
            }

            Row {
              width: parent.width
              spacing: Style.space(6)

              Rectangle {
                width: parent.width - saveBirthBtn.width - Style.space(6)
                height: Style.space(26)
                radius: Style.space(6)
                color: Commons.Color.popups.background
                border.width: 1
                border.color: birthInput.activeFocus ? "#FACC15" : Util.alpha(Commons.Color.popups.text, 0.22)

                Text {
                  textFormat: Text.PlainText
                  visible: birthInput.text === ""
                  anchors.verticalCenter: parent.verticalCenter
                  anchors.left: parent.left
                  anchors.leftMargin: Style.space(8)
                  text: mmRoot.tr("memento.birthPlaceholder", "YYYY-MM-DD")
                  color: Commons.Color.popups.text
                  opacity: 0.36
                  font.family: Style.font.family
                  font.pixelSize: Math.max(10, Style.font.baseSize - 2)
                }

                TextInput {
                  id: birthInput
                  anchors.fill: parent
                  anchors.leftMargin: Style.space(8)
                  anchors.rightMargin: Style.space(8)
                  verticalAlignment: TextInput.AlignVCenter
                  color: Commons.Color.popups.text
                  selectionColor: Util.alpha("#FACC15", 0.35)
                  selectedTextColor: Commons.Color.popups.text
                  font.family: Style.font.family
                  font.pixelSize: Math.max(10, Style.font.baseSize - 2)
                  maximumLength: 10
                  onTextEdited: mmRoot.draftBirth = text
                  onAccepted: mmRoot.submitBirth()
                  Keys.onEscapePressed: {
                    mmKeyTarget.forceActiveFocus()
                    mmRoot.backClicked()
                  }
                }
              }

              Rectangle {
                id: saveBirthBtn
                height: Style.space(26)
                width: saveBirthTxt.implicitWidth + Style.space(16)
                radius: Style.space(6)
                color: "#FACC15"
                opacity: saveBirthMouse.containsMouse ? 0.90 : 1

                Text {
                  id: saveBirthTxt
                  textFormat: Text.PlainText
                  anchors.centerIn: parent
                  text: mmRoot.tr("memento.save", "Save")
                  color: "#2B1E00"
                  font.family: Style.font.family
                  font.pixelSize: Math.max(9, Style.font.baseSize - 2)
                  font.bold: true
                }

                MouseArea {
                  id: saveBirthMouse
                  anchors.fill: parent
                  hoverEnabled: true
                  cursorShape: Qt.PointingHandCursor
                  onClicked: mmRoot.submitBirth()
                }
              }
            }

            Text {
              textFormat: Text.PlainText
              visible: !mmRoot.stats.valid
              width: parent.width
              wrapMode: Text.Wrap
              text: mmRoot.tr("memento.birthUnset", "Enter your birth date (YYYY-MM-DD) to mark your lived weeks.")
              color: "#FACC15"
              opacity: 0.85
              font.family: Style.font.family
              font.pixelSize: Math.max(9, Style.font.baseSize - 3)
            }
          }
        }

        // Existential stats cards
        Rectangle {
          visible: mmRoot.stats.valid
          width: parent.width
          radius: Style.space(8)
          color: Util.mix(Commons.Color.popups.background, Commons.Color.popups.text, 0.05)
          border.width: 1
          border.color: Util.alpha(Commons.Color.popups.text, 0.12)
          implicitHeight: statsCol.implicitHeight + Style.space(18)

          Column {
            id: statsCol
            x: Style.space(12)
            y: Style.space(9)
            width: parent.width - Style.space(24)
            spacing: Style.space(7)

            Row {
              width: parent.width
              Text {
                textFormat: Text.PlainText
                text: mmRoot.tr("memento.age", "Age")
                color: Commons.Color.popups.text
                opacity: 0.62
                font.family: Style.font.family
                font.pixelSize: Math.max(9, Style.font.baseSize - 2)
                width: parent.width * 0.52
              }
              Text {
                textFormat: Text.PlainText
                text: mmRoot.tr("memento.ageValue", "%1y %2m")
                  .arg(mmRoot.stats.ageYears)
                  .arg(mmRoot.stats.ageMonths)
                color: Commons.Color.popups.text
                font.family: Style.font.family
                font.pixelSize: Math.max(10, Style.font.baseSize - 1)
                font.bold: true
                horizontalAlignment: Text.AlignRight
                width: parent.width * 0.48
              }
            }

            // Progress bar of 80 years
            Rectangle {
              width: parent.width
              height: Style.space(7)
              radius: height / 2
              color: Util.alpha(Commons.Color.popups.text, 0.10)
              clip: true

              Rectangle {
                height: parent.height
                width: parent.width * (mmRoot.stats.percentLived / 100)
                radius: height / 2
                color: "#FACC15"
              }
            }

            Text {
              textFormat: Text.PlainText
              text: Commons.I18n.formatNumber(mmRoot.stats.percentLived, 1) + "% · " + Commons.I18n.formatNumber(mmRoot.stats.weeksLived) + " / " + Commons.I18n.formatNumber(mmRoot.stats.totalWeeks)
              color: "#FACC15"
              font.family: Style.font.family
              font.pixelSize: Math.max(9, Style.font.baseSize - 2)
              font.bold: true
            }

            Repeater {
              model: [
                { k: "memento.weeksLived", v: Commons.I18n.formatNumber(mmRoot.stats.weeksLived) },
                { k: "memento.weeksLeft",  v: Commons.I18n.formatNumber(mmRoot.stats.weeksRemaining) },
                { k: "memento.daysLived",  v: Commons.I18n.formatNumber(mmRoot.stats.daysLived) },
                { k: "memento.daysLeft",   v: Commons.I18n.formatNumber(mmRoot.stats.daysRemaining) }
              ]

              delegate: Row {
                required property var modelData
                width: statsCol.width

                Text {
                  textFormat: Text.PlainText
                  text: mmRoot.tr(modelData.k, modelData.k)
                  color: Commons.Color.popups.text
                  opacity: 0.62
                  font.family: Style.font.family
                  font.pixelSize: Math.max(9, Style.font.baseSize - 2)
                  width: parent.width * 0.60
                }

                Text {
                  textFormat: Text.PlainText
                  text: modelData.v
                  color: Commons.Color.popups.text
                  font.family: Style.font.family
                  font.pixelSize: Math.max(9, Style.font.baseSize - 2)
                  font.bold: true
                  horizontalAlignment: Text.AlignRight
                  width: parent.width * 0.40
                }
              }
            }
          }
        }

        // Hover readout pill
        Rectangle {
          visible: mmRoot.hoveredLabel !== ""
          width: parent.width
          height: Style.space(26)
          radius: Style.space(6)
          color: Util.mix(Commons.Color.popups.background, "#FACC15", 0.14)
          border.width: 1
          border.color: Util.alpha("#FACC15", 0.40)

          Text {
            textFormat: Text.PlainText
            anchors.centerIn: parent
            text: mmRoot.hoveredLabel
            color: Commons.Color.popups.text
            font.family: Style.font.family
            font.pixelSize: Math.max(9, Style.font.baseSize - 2)
            font.bold: true
          }
        }

        // Legend
        Column {
          width: parent.width
          spacing: Style.space(5)

          Repeater {
            model: [
              { col: "#D6D3D1", key: "memento.legend.lived",   fb: "Lived" },
              { col: "#FACC15", key: "memento.legend.current", fb: "Current week" },
              { col: "#39D353", key: "memento.legend.tracked", fb: "Logged time" },
              { col: "#33FFFFFF", key: "memento.legend.future", fb: "Remaining" }
            ]

            delegate: Row {
              required property var modelData
              spacing: Style.space(7)

              Rectangle {
                width: Style.space(10)
                height: Style.space(10)
                radius: 2
                color: modelData.col
                anchors.verticalCenter: parent.verticalCenter
              }

              Text {
                textFormat: Text.PlainText
                text: mmRoot.tr(modelData.key, modelData.fb)
                color: Commons.Color.popups.text
                opacity: 0.78
                font.family: Style.font.family
                font.pixelSize: Math.max(9, Style.font.baseSize - 2)
                anchors.verticalCenter: parent.verticalCenter
              }
            }
          }
        }

        // Stoic quote
        Text {
          textFormat: Text.PlainText
          width: parent.width
          wrapMode: Text.Wrap
          font.italic: true
          text: mmRoot.tr("memento.quote", "\"It is not that we have a short time to live, but that we waste a lot of it.\" — Seneca")
          color: Commons.Color.popups.text
          opacity: 0.50
          font.family: Style.font.family
          font.pixelSize: Math.max(9, Style.font.baseSize - 2)
        }
      }
    }
  }
}
