import QtQuick
import qs.Commons
import qs.Commons as Commons
import "TiemposModel.js" as Model

Rectangle {
  id: miniRoot

  property var modeMeta: Model.DEFAULT_BLOCKS[0]
  property var kanbanMap: ({})
  property var catalog: null
  property bool focused: false
  signal clicked()

  readonly property var counts: Model.kanbanCounts(kanbanMap, modeMeta ? modeMeta.id : "work")
  readonly property var notesList: (kanbanMap && modeMeta && Array.isArray(kanbanMap[modeMeta.id])) ? kanbanMap[modeMeta.id] : []

  function tr(key, fallback) {
    return catalog ? catalog.t(key) : fallback
  }

  function countFor(colId) {
    return counts[colId] || 0
  }

  implicitHeight: Style.space(86)
  radius: Style.space(8)
  color: miniMouse.containsMouse
    ? Util.mix(Commons.Color.popups.background, modeMeta.color, 0.12)
    : Util.mix(Commons.Color.popups.background, Commons.Color.popups.text, 0.05)
  border.width: miniRoot.focused ? 2 : 1
  border.color: (miniRoot.focused || miniMouse.containsMouse)
    ? (miniRoot.focused ? Commons.Color.accent : Util.alpha(modeMeta.color, 0.65))
    : Util.alpha(Commons.Color.popups.text, 0.12)

  Behavior on color {
    ColorAnimation { duration: Style.duration(140); easing.type: Easing.OutCubic }
  }

  MouseArea {
    id: miniMouse
    anchors.fill: parent
    hoverEnabled: true
    cursorShape: Qt.PointingHandCursor
    onClicked: miniRoot.clicked()
  }

  Column {
    anchors.fill: parent
    anchors.margins: Style.space(10)
    spacing: Style.space(6)

    // Header row: colored dot + "Kanban · MODE" + total notes count
    Item {
      width: parent.width
      height: headerRow.implicitHeight

      Row {
        id: headerRow
        anchors.left: parent.left
        anchors.verticalCenter: parent.verticalCenter
        spacing: Style.space(6)

        Rectangle {
          width: Style.space(7)
          height: Style.space(7)
          radius: 3.5
          color: miniRoot.modeMeta.color
          anchors.verticalCenter: parent.verticalCenter
        }

        Text {
          textFormat: Text.PlainText
          text: miniRoot.tr("kanban.title", "Kanban · %1").arg(miniRoot.modeMeta.label)
          color: Commons.Color.popups.text
          font.family: Style.font.family
          font.pixelSize: Math.max(10, Style.font.baseSize - 1)
          font.bold: true
          anchors.verticalCenter: parent.verticalCenter
        }
      }

      Text {
        textFormat: Text.PlainText
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        text: miniRoot.catalog
          ? miniRoot.catalog.tn("kanban.notesCount", miniRoot.counts.total).arg(Commons.I18n.formatNumber(miniRoot.counts.total))
          : String(miniRoot.counts.total)
        color: Commons.Color.popups.text
        opacity: 0.58
        font.family: Style.font.family
        font.pixelSize: Math.max(8, Style.font.baseSize - 3)
      }
    }

    // 3 minimalist preview columns
    Row {
      width: parent.width
      height: parent.height - headerRow.implicitHeight - hintTxt.implicitHeight - Style.space(12)
      spacing: Style.space(6)

      Repeater {
        model: Model.KANBAN_COLS

        delegate: Rectangle {
          id: colPreview
          required property string modelData
          readonly property int cnt: miniRoot.countFor(modelData)
          width: (parent.width - Style.space(12)) / 3
          height: parent.height
          radius: Style.space(4)
          color: Util.alpha(Commons.Color.popups.text, 0.05)

          Row {
            anchors.centerIn: parent
            spacing: Style.space(5)

            Text {
              textFormat: Text.PlainText
              text: miniRoot.tr("kanban.col." + colPreview.modelData, colPreview.modelData)
              color: Commons.Color.popups.text
              opacity: 0.62
              font.family: Style.font.family
              font.pixelSize: Math.max(8, Style.font.baseSize - 3)
              anchors.verticalCenter: parent.verticalCenter
            }

            Rectangle {
              height: Style.space(14)
              width: Math.max(Style.space(16), cntTxt.implicitWidth + Style.space(8))
              radius: height / 2
              color: colPreview.cnt > 0
                ? Util.alpha(miniRoot.modeMeta.color, 0.28)
                : Util.alpha(Commons.Color.popups.text, 0.08)
              anchors.verticalCenter: parent.verticalCenter

              Text {
                id: cntTxt
                textFormat: Text.PlainText
                anchors.centerIn: parent
                text: String(colPreview.cnt)
                color: Commons.Color.popups.text
                font.family: Style.font.family
                font.pixelSize: Math.max(8, Style.font.baseSize - 3)
                font.bold: colPreview.cnt > 0
              }
            }
          }
        }
      }
    }

    Text {
      id: hintTxt
      textFormat: Text.PlainText
      text: miniRoot.tr("kanban.hint", "Click to open board")
      color: Commons.Color.popups.text
      opacity: miniMouse.containsMouse ? 0.85 : 0.45
      font.family: Style.font.family
      font.pixelSize: Math.max(8, Style.font.baseSize - 3)
    }
  }
}
