import QtQuick
import qs.Commons
import qs.Commons as Commons
import "TiemposModel.js" as Model

Item {
  id: kbRoot

  property var blocks: []
  property string activeBoardMode: "work"
  property var kanbanMap: ({})
  property var archiveMap: ({})
  property var catalog: null
  property bool addingNote: false
  property bool archiveOpen: false
  property string editingNoteId: ""
  property string draftTitle: ""
  property string draftDesc: ""

  // Keyboard cursor & grab-to-move state
  property int cursorCol: 0
  property int cursorRow: 0
  property string grabbedNoteId: ""

  signal modeSelected(string modeId)
  signal noteAdded(string modeId, string title, string desc)
  signal noteUpdated(string modeId, string noteId, string title, string desc)
  signal noteMoved(string modeId, string noteId, int delta)
  signal noteReordered(string modeId, string noteId, int delta)
  signal noteDeleted(string modeId, string noteId)
  signal archiveRestored(string modeId, string noteId)
  signal archiveDeleted(string modeId, string noteId)
  signal backClicked()

  readonly property var currentMeta: Model.modeInfo(activeBoardMode, blocks)
  readonly property var currentNotes: (kanbanMap && Array.isArray(kanbanMap[activeBoardMode])) ? kanbanMap[activeBoardMode] : []
  readonly property var currentArchive: (archiveMap && Array.isArray(archiveMap[activeBoardMode])) ? archiveMap[activeBoardMode] : []
  readonly property int currentArchiveCount: currentArchive.length

  function tr(key, fallback) {
    return catalog ? catalog.t(key) : fallback
  }

  function notesInCol(colId) {
    var out = []
    var list = currentNotes
    for (var i = 0; i < list.length; i++) {
      if (list[i].col === colId) out.push(list[i])
    }
    return out
  }

  function colListAt(idx) {
    var clamped = Math.max(0, Math.min(2, idx))
    return notesInCol(Model.KANBAN_COLS[clamped])
  }

  function clampCursor() {
    if (cursorCol < 0) cursorCol = 0
    if (cursorCol > 2) cursorCol = 2
    var list = colListAt(cursorCol)
    if (list.length === 0) cursorRow = 0
    else if (cursorRow >= list.length) cursorRow = list.length - 1
    else if (cursorRow < 0) cursorRow = 0
  }

  function focusNoteById(noteId) {
    for (var c = 0; c < 3; c++) {
      var list = colListAt(c)
      for (var r = 0; r < list.length; r++) {
        if (list[r].id === noteId) {
          cursorCol = c
          cursorRow = r
          return true
        }
      }
    }
    return false
  }

  function focusBoardKeys() {
    Qt.callLater(function() {
      kbKeyTarget.forceActiveFocus()
    })
  }

  function openComposer() {
    archiveOpen = false
    grabbedNoteId = ""
    editingNoteId = ""
    draftTitle = ""
    draftDesc = ""
    titleInput.text = ""
    descInput.text = ""
    addingNote = true
    Qt.callLater(function() {
      titleInput.forceActiveFocus()
    })
  }

  function openEditComposer(noteObj) {
    if (!noteObj) return
    archiveOpen = false
    grabbedNoteId = ""
    editingNoteId = noteObj.id
    draftTitle = noteObj.title
    draftDesc = noteObj.desc || ""
    titleInput.text = draftTitle
    descInput.text = draftDesc
    addingNote = true
    Qt.callLater(function() {
      titleInput.forceActiveFocus()
      titleInput.cursorPosition = titleInput.text.length
    })
  }

  function cancelComposer() {
    var wasEditingId = editingNoteId
    addingNote = false
    editingNoteId = ""
    draftTitle = ""
    draftDesc = ""
    if (wasEditingId !== "") focusNoteById(wasEditingId)
    focusBoardKeys()
  }

  function submitComposer() {
    var t = Model.sanitizeKanbanTitle(draftTitle)
    if (!t) {
      titleInput.forceActiveFocus()
      return
    }
    var editId = editingNoteId
    if (editId !== "") {
      noteUpdated(activeBoardMode, editId, t, draftDesc)
    } else {
      noteAdded(activeBoardMode, t, draftDesc)
      cursorCol = 0
      cursorRow = 0
    }
    draftTitle = ""
    draftDesc = ""
    titleInput.text = ""
    descInput.text = ""
    editingNoteId = ""
    addingNote = false
    if (editId !== "") Qt.callLater(function() { kbRoot.focusNoteById(editId) })
    focusBoardKeys()
  }

  function closeAndSaveComposer() {
    var t = Model.sanitizeKanbanTitle(draftTitle)
    if (t !== "") {
      submitComposer()
    } else {
      cancelComposer()
    }
  }

  function handleBackOrEscape() {
    if (addingNote) {
      closeAndSaveComposer()
      return
    }
    if (grabbedNoteId !== "") {
      grabbedNoteId = ""
      return
    }
    if (archiveOpen) {
      archiveOpen = false
      focusBoardKeys()
      return
    }
    backClicked()
  }

  function handleArrow(dx, dy) {
    if (addingNote || archiveOpen) return
    if (grabbedNoteId !== "") {
      var gid = grabbedNoteId
      if (dx !== 0) {
        noteMoved(activeBoardMode, gid, dx)
        Qt.callLater(function() { kbRoot.focusNoteById(gid) })
      } else if (dy !== 0) {
        noteReordered(activeBoardMode, gid, dy)
        Qt.callLater(function() { kbRoot.focusNoteById(gid) })
      }
      return
    }
    if (dx !== 0) {
      cursorCol = Math.max(0, Math.min(2, cursorCol + dx))
      clampCursor()
    } else if (dy !== 0) {
      var list = colListAt(cursorCol)
      if (list.length > 0) {
        cursorRow = Math.max(0, Math.min(list.length - 1, cursorRow + dy))
      } else {
        cursorRow = 0
      }
    }
  }

  function handleEnter() {
    if (addingNote || archiveOpen) return
    if (grabbedNoteId !== "") {
      var list = currentNotes
      var target = null
      for (var i = 0; i < list.length; i++) {
        if (list[i].id === grabbedNoteId) { target = list[i]; break }
      }
      if (target) {
        openEditComposer(target)
      } else {
        grabbedNoteId = ""
      }
      return
    }
    var colList = colListAt(cursorCol)
    if (colList.length > 0 && cursorRow >= 0 && cursorRow < colList.length) {
      grabbedNoteId = colList[cursorRow].id
    }
  }

  onVisibleChanged: {
    if (visible) {
      grabbedNoteId = ""
      clampCursor()
      if (!addingNote) focusBoardKeys()
    } else {
      grabbedNoteId = ""
      addingNote = false
    }
  }

  onActiveBoardModeChanged: {
    grabbedNoteId = ""
    cursorRow = 0
    clampCursor()
  }

  onKanbanMapChanged: {
    if (grabbedNoteId !== "") {
      if (!focusNoteById(grabbedNoteId)) grabbedNoteId = ""
    } else {
      clampCursor()
    }
  }

  implicitWidth: parent ? parent.width : Style.space(980)
  implicitHeight: kbCol.implicitHeight

  Item {
    id: kbKeyTarget
    focus: kbRoot.visible && !kbRoot.addingNote
    Keys.onLeftPressed: kbRoot.handleArrow(-1, 0)
    Keys.onRightPressed: kbRoot.handleArrow(1, 0)
    Keys.onUpPressed: kbRoot.handleArrow(0, -1)
    Keys.onDownPressed: kbRoot.handleArrow(0, 1)
    Keys.onReturnPressed: kbRoot.handleEnter()
    Keys.onEnterPressed: kbRoot.handleEnter()
    Keys.onSpacePressed: kbRoot.handleEnter()
    Keys.onEscapePressed: kbRoot.handleBackOrEscape()
    Keys.onPressed: function(event) {
      if (event.key === Qt.Key_N && !kbRoot.addingNote) {
        kbRoot.openComposer()
        event.accepted = true
      } else if (event.key === Qt.Key_A && !kbRoot.addingNote) {
        kbRoot.grabbedNoteId = ""
        kbRoot.archiveOpen = !kbRoot.archiveOpen
        event.accepted = true
      }
    }
  }

  Column {
    id: kbCol
    width: parent.width
    spacing: Style.space(12)

    // Header: Title + Archivo + "+ Nota" + "← Historial"
    Item {
      width: parent.width
      height: Math.max(kbTitleRow.implicitHeight, kbActionsRow.implicitHeight)

      Row {
        id: kbTitleRow
        anchors.left: parent.left
        anchors.verticalCenter: parent.verticalCenter
        spacing: Style.space(8)

        Rectangle {
          width: Style.space(9)
          height: Style.space(9)
          radius: 4.5
          color: kbRoot.currentMeta.color
          anchors.verticalCenter: parent.verticalCenter
        }

        Text {
          textFormat: Text.PlainText
          text: kbRoot.tr("kanban.title", "Kanban · %1").arg(kbRoot.currentMeta.label)
          color: Commons.Color.popups.text
          font.family: Style.font.family
          font.pixelSize: Style.font.subtitle + 2
          font.bold: true
          anchors.verticalCenter: parent.verticalCenter
        }
      }

      Row {
        id: kbActionsRow
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        spacing: Style.space(6)

        // Archive button (monthly archived Done tasks)
        Rectangle {
          height: Style.space(26)
          width: archBtnTxt.implicitWidth + Style.space(16)
          radius: height / 2
          color: kbRoot.archiveOpen
            ? Util.mix(Commons.Color.popups.background, kbRoot.currentMeta.color, 0.25)
            : (archBtnMouse.containsMouse
              ? Util.mix(Commons.Color.popups.background, Commons.Color.popups.text, 0.16)
              : Util.mix(Commons.Color.popups.background, Commons.Color.popups.text, 0.08))
          border.width: 1
          border.color: kbRoot.archiveOpen ? kbRoot.currentMeta.color : Util.alpha(Commons.Color.popups.text, 0.22)

          Text {
            id: archBtnTxt
            textFormat: Text.PlainText
            anchors.centerIn: parent
            text: kbRoot.archiveOpen
              ? kbRoot.tr("kanban.archiveBack", "← Board")
              : kbRoot.tr("kanban.archive", "Archive (%1)").arg(Commons.I18n.formatNumber(kbRoot.currentArchiveCount))
            color: Commons.Color.popups.text
            font.family: Style.font.family
            font.pixelSize: Math.max(9, Style.font.baseSize - 2)
            font.bold: kbRoot.archiveOpen
          }

          MouseArea {
            id: archBtnMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: {
              kbRoot.grabbedNoteId = ""
              kbRoot.addingNote = false
              kbRoot.archiveOpen = !kbRoot.archiveOpen
              kbRoot.focusBoardKeys()
            }
          }
        }

        // "+ Note" button
        Rectangle {
          visible: !kbRoot.archiveOpen
          height: Style.space(26)
          width: addNoteTxt.implicitWidth + Style.space(18)
          radius: height / 2
          color: kbRoot.currentMeta.color
          opacity: addNoteMouse.containsMouse ? 0.90 : 1

          Text {
            id: addNoteTxt
            textFormat: Text.PlainText
            anchors.centerIn: parent
            text: kbRoot.tr("kanban.add.toggle", "+ Note")
            color: kbRoot.currentMeta.ink
            font.family: Style.font.family
            font.pixelSize: Math.max(9, Style.font.baseSize - 2)
            font.bold: true
          }

          MouseArea {
            id: addNoteMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: {
              if (kbRoot.addingNote) kbRoot.cancelComposer()
              else kbRoot.openComposer()
            }
          }
        }

        // Back button
        Rectangle {
          height: Style.space(26)
          width: kbBackTxt.implicitWidth + Style.space(18)
          radius: height / 2
          color: kbBackMouse.containsMouse
            ? Util.mix(Commons.Color.popups.background, Commons.Color.popups.text, 0.16)
            : Util.mix(Commons.Color.popups.background, Commons.Color.popups.text, 0.08)
          border.width: 1
          border.color: Util.alpha(Commons.Color.popups.text, 0.22)

          Text {
            id: kbBackTxt
            textFormat: Text.PlainText
            anchors.centerIn: parent
            text: kbRoot.tr("kanban.back", "← History")
            color: Commons.Color.popups.text
            font.family: Style.font.family
            font.pixelSize: Math.max(9, Style.font.baseSize - 2)
            font.bold: true
          }

          MouseArea {
            id: kbBackMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: {
              kbRoot.cancelComposer()
              kbRoot.grabbedNoteId = ""
              kbRoot.archiveOpen = false
              kbRoot.backClicked()
            }
          }
        }
      }
    }

    // Mode switcher pills
    Flow {
      width: parent.width
      spacing: Style.space(6)

      Repeater {
        model: kbRoot.blocks

        delegate: Rectangle {
          id: mPill
          required property var modelData
          readonly property bool sel: kbRoot.activeBoardMode === modelData.id
          height: Style.space(22)
          radius: height / 2
          width: mPillRow.implicitWidth + Style.space(16)
          color: sel ? modelData.color : Util.mix(Commons.Color.popups.background, Commons.Color.popups.text, 0.07)
          border.width: 1
          border.color: sel ? modelData.color : Util.alpha(Commons.Color.popups.text, 0.14)

          Row {
            id: mPillRow
            anchors.centerIn: parent
            spacing: Style.space(5)

            Rectangle {
              visible: !mPill.sel
              width: Style.space(6)
              height: Style.space(6)
              radius: 3
              color: mPill.modelData.color
              anchors.verticalCenter: parent.verticalCenter
            }

            Text {
              textFormat: Text.PlainText
              text: mPill.modelData.label
              color: mPill.sel ? mPill.modelData.ink : Commons.Color.popups.text
              font.family: Style.font.family
              font.pixelSize: Math.max(9, Style.font.baseSize - 2)
              font.bold: mPill.sel
              anchors.verticalCenter: parent.verticalCenter
            }
          }

          MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: {
              kbRoot.modeSelected(mPill.modelData.id)
              kbRoot.focusBoardKeys()
            }
          }
        }
      }
    }

    // ── Archive view (monthly archived Done tasks) ──
    Rectangle {
      visible: kbRoot.archiveOpen
      width: parent.width
      implicitHeight: Math.max(Style.space(220), archCol.implicitHeight + Style.space(24))
      radius: Style.space(8)
      color: Util.mix(Commons.Color.popups.background, Commons.Color.popups.text, 0.04)
      border.width: 1
      border.color: Util.alpha(Commons.Color.popups.text, 0.10)

      Column {
        id: archCol
        x: Style.space(12)
        y: Style.space(12)
        width: parent.width - Style.space(24)
        spacing: Style.space(8)

        Text {
          textFormat: Text.PlainText
          visible: kbRoot.currentArchive.length === 0
          width: parent.width
          wrapMode: Text.Wrap
          horizontalAlignment: Text.AlignHCenter
          text: kbRoot.tr("kanban.archiveEmpty", "No archived tasks yet.")
          color: Commons.Color.popups.text
          opacity: 0.45
          font.family: Style.font.family
          font.pixelSize: Math.max(10, Style.font.baseSize - 1)
        }

        Repeater {
          model: kbRoot.currentArchive

          delegate: Rectangle {
            id: archCard
            required property var modelData
            width: archCol.width
            implicitHeight: archItemCol.implicitHeight + Style.space(14)
            radius: Style.space(6)
            color: Util.mix(Commons.Color.popups.background, Commons.Color.popups.text, 0.06)
            border.width: 1
            border.color: Util.alpha(Commons.Color.popups.text, 0.12)

            Column {
              id: archItemCol
              x: Style.space(10)
              y: Style.space(7)
              width: parent.width - Style.space(20)
              spacing: Style.space(4)

              Item {
                width: parent.width
                height: Math.max(archTitleTxt.implicitHeight, archActions.implicitHeight)

                Row {
                  anchors.left: parent.left
                  anchors.verticalCenter: parent.verticalCenter
                  spacing: Style.space(8)

                  Rectangle {
                    visible: archCard.modelData.month !== ""
                    height: Style.space(16)
                    width: monthBadgeTxt.implicitWidth + Style.space(10)
                    radius: height / 2
                    color: Util.alpha(kbRoot.currentMeta.color, 0.22)
                    anchors.verticalCenter: parent.verticalCenter

                    Text {
                      id: monthBadgeTxt
                      textFormat: Text.PlainText
                      anchors.centerIn: parent
                      text: archCard.modelData.month
                      color: Commons.Color.popups.text
                      font.family: Style.font.family
                      font.pixelSize: Math.max(8, Style.font.baseSize - 3)
                      font.bold: true
                    }
                  }

                  Text {
                    id: archTitleTxt
                    textFormat: Text.PlainText
                    text: archCard.modelData.title
                    color: Commons.Color.popups.text
                    font.family: Style.font.family
                    font.pixelSize: Math.max(10, Style.font.baseSize - 1)
                    font.bold: true
                    anchors.verticalCenter: parent.verticalCenter
                  }
                }

                Row {
                  id: archActions
                  anchors.right: parent.right
                  anchors.verticalCenter: parent.verticalCenter
                  spacing: Style.space(6)

                  Rectangle {
                    height: Style.space(20)
                    width: restTxt.implicitWidth + Style.space(12)
                    radius: 4
                    color: restM.containsMouse ? Util.alpha(kbRoot.currentMeta.color, 0.28) : Util.alpha(Commons.Color.popups.text, 0.10)

                    Text {
                      id: restTxt
                      textFormat: Text.PlainText
                      anchors.centerIn: parent
                      text: kbRoot.tr("kanban.restore", "Restore")
                      color: Commons.Color.popups.text
                      font.family: Style.font.family
                      font.pixelSize: Math.max(8, Style.font.baseSize - 3)
                    }

                    MouseArea {
                      id: restM
                      anchors.fill: parent
                      hoverEnabled: true
                      cursorShape: Qt.PointingHandCursor
                      onClicked: kbRoot.archiveRestored(kbRoot.activeBoardMode, archCard.modelData.id)
                    }
                  }

                  Rectangle {
                    height: Style.space(20)
                    width: Style.space(20)
                    radius: 4
                    color: archDelM.containsMouse ? Util.alpha(Commons.Color.urgent, 0.25) : "transparent"

                    Text {
                      textFormat: Text.PlainText
                      anchors.centerIn: parent
                      text: "\u{F0156}"
                      color: archDelM.containsMouse ? Commons.Color.urgent : Commons.Color.popups.text
                      opacity: archDelM.containsMouse ? 1 : 0.45
                      font.family: Style.font.family
                      font.pixelSize: Math.max(8, Style.font.baseSize - 3)
                    }

                    MouseArea {
                      id: archDelM
                      anchors.fill: parent
                      hoverEnabled: true
                      cursorShape: Qt.PointingHandCursor
                      onClicked: kbRoot.archiveDeleted(kbRoot.activeBoardMode, archCard.modelData.id)
                    }
                  }
                }
              }

              Text {
                textFormat: Text.PlainText
                visible: archCard.modelData.desc !== ""
                width: parent.width
                wrapMode: Text.Wrap
                text: archCard.modelData.desc
                color: Commons.Color.popups.text
                opacity: 0.65
                font.family: Style.font.family
                font.pixelSize: Math.max(9, Style.font.baseSize - 2)
              }
            }
          }
        }
      }
    }

    // Minimalist quick-note composer (title + description ONLY)
    Rectangle {
      visible: kbRoot.addingNote && !kbRoot.archiveOpen
      width: parent.width
      radius: Style.space(8)
      color: Util.mix(Commons.Color.popups.background, kbRoot.currentMeta.color, 0.08)
      border.width: 1
      border.color: Util.alpha(kbRoot.currentMeta.color, 0.45)
      implicitHeight: compCol.implicitHeight + Style.space(20)

      Column {
        id: compCol
        x: Style.space(12)
        y: Style.space(10)
        width: parent.width - Style.space(24)
        spacing: Style.space(8)

        Rectangle {
          width: parent.width
          height: Style.space(28)
          radius: Style.space(6)
          color: Commons.Color.popups.background
          border.width: 1
          border.color: titleInput.activeFocus ? kbRoot.currentMeta.color : Util.alpha(Commons.Color.popups.text, 0.20)

          Text {
            textFormat: Text.PlainText
            visible: titleInput.text === ""
            anchors.verticalCenter: parent.verticalCenter
            anchors.left: parent.left
            anchors.leftMargin: Style.space(8)
            text: kbRoot.tr("kanban.add.titlePlaceholder", "Title")
            color: Commons.Color.popups.text
            opacity: 0.38
            font.family: Style.font.family
            font.pixelSize: Math.max(10, Style.font.baseSize - 1)
          }

          TextInput {
            id: titleInput
            anchors.fill: parent
            anchors.leftMargin: Style.space(8)
            anchors.rightMargin: Style.space(8)
            verticalAlignment: TextInput.AlignVCenter
            color: Commons.Color.popups.text
            selectionColor: Util.alpha(kbRoot.currentMeta.color, 0.38)
            selectedTextColor: Commons.Color.popups.text
            font.family: Style.font.family
            font.pixelSize: Math.max(10, Style.font.baseSize - 1)
            font.bold: true
            maximumLength: Model.MAX_KANBAN_TITLE
            clip: true
            onTextEdited: kbRoot.draftTitle = text
            onAccepted: descInput.forceActiveFocus()
            Keys.onTabPressed: function(event) {
              descInput.forceActiveFocus()
              event.accepted = true
            }
            Keys.onBacktabPressed: function(event) {
              descInput.forceActiveFocus()
              event.accepted = true
            }
            Keys.onPressed: function(event) {
              if ((event.key === Qt.Key_Return || event.key === Qt.Key_Enter) && (event.modifiers & Qt.ControlModifier)) {
                kbRoot.submitComposer()
                event.accepted = true
              }
            }
            Keys.onEscapePressed: kbRoot.closeAndSaveComposer()
          }
        }

        Rectangle {
          width: parent.width
          height: Math.max(Style.space(48), Math.min(Style.space(90), descInput.contentHeight + Style.space(14)))
          radius: Style.space(6)
          color: Commons.Color.popups.background
          border.width: 1
          border.color: descInput.activeFocus ? kbRoot.currentMeta.color : Util.alpha(Commons.Color.popups.text, 0.20)

          Text {
            textFormat: Text.PlainText
            visible: descInput.text === ""
            anchors.left: parent.left
            anchors.top: parent.top
            anchors.margins: Style.space(8)
            text: kbRoot.tr("kanban.add.descPlaceholder", "Description (optional)")
            color: Commons.Color.popups.text
            opacity: 0.38
            font.family: Style.font.family
            font.pixelSize: Math.max(10, Style.font.baseSize - 2)
          }

          TextEdit {
            id: descInput
            anchors.fill: parent
            anchors.margins: Style.space(8)
            textFormat: TextEdit.PlainText
            wrapMode: TextEdit.Wrap
            color: Commons.Color.popups.text
            selectionColor: Util.alpha(kbRoot.currentMeta.color, 0.38)
            selectedTextColor: Commons.Color.popups.text
            font.family: Style.font.family
            font.pixelSize: Math.max(10, Style.font.baseSize - 2)
            clip: true
            onTextChanged: {
              if (text.length > Model.MAX_KANBAN_DESC) {
                var cur = cursorPosition
                text = text.slice(0, Model.MAX_KANBAN_DESC)
                cursorPosition = Math.min(cur, text.length)
                return
              }
              kbRoot.draftDesc = text
            }
            Keys.onTabPressed: function(event) {
              titleInput.forceActiveFocus()
              titleInput.cursorPosition = titleInput.text.length
              event.accepted = true
            }
            Keys.onBacktabPressed: function(event) {
              titleInput.forceActiveFocus()
              titleInput.cursorPosition = titleInput.text.length
              event.accepted = true
            }
            Keys.onPressed: function(event) {
              if ((event.key === Qt.Key_Return || event.key === Qt.Key_Enter) && (event.modifiers & Qt.ControlModifier)) {
                kbRoot.submitComposer()
                event.accepted = true
              }
            }
            Keys.onEscapePressed: kbRoot.closeAndSaveComposer()
          }
        }
      }
    }

    // 3 minimalist Kanban columns (with full keyboard cursor & grab visual)
    Row {
      visible: !kbRoot.archiveOpen
      width: parent.width
      spacing: Style.space(12)

      Repeater {
        model: Model.KANBAN_COLS

        delegate: Rectangle {
          id: colBox
          required property string modelData
          required property int index
          readonly property var colNotes: kbRoot.notesInCol(modelData)
          readonly property bool isColFocused: kbRoot.cursorCol === index

          width: (parent.width - Style.space(24)) / 3
          implicitHeight: Math.max(Style.space(240), colInner.implicitHeight + Style.space(20))
          radius: Style.space(8)
          color: Util.mix(Commons.Color.popups.background, Commons.Color.popups.text, isColFocused ? 0.06 : 0.04)
          border.width: isColFocused ? 1.5 : 1
          border.color: isColFocused
            ? Util.alpha(kbRoot.currentMeta.color, 0.55)
            : Util.alpha(Commons.Color.popups.text, 0.10)

          Column {
            id: colInner
            x: Style.space(10)
            y: Style.space(10)
            width: parent.width - Style.space(20)
            spacing: Style.space(8)

            Item {
              width: parent.width
              height: colTitle.implicitHeight

              Text {
                id: colTitle
                textFormat: Text.PlainText
                anchors.left: parent.left
                text: kbRoot.tr("kanban.col." + colBox.modelData, colBox.modelData)
                color: Commons.Color.popups.text
                opacity: colBox.isColFocused ? 1 : 0.80
                font.family: Style.font.family
                font.pixelSize: Math.max(10, Style.font.baseSize - 1)
                font.bold: true
              }

              Text {
                textFormat: Text.PlainText
                anchors.right: parent.right
                text: String(colBox.colNotes.length)
                color: kbRoot.currentMeta.color
                font.family: Style.font.family
                font.pixelSize: Math.max(10, Style.font.baseSize - 1)
                font.bold: true
              }
            }

            Rectangle {
              width: parent.width
              height: 1
              color: Util.alpha(Commons.Color.popups.text, 0.08)
            }

            Text {
              textFormat: Text.PlainText
              visible: colBox.colNotes.length === 0
              anchors.horizontalCenter: parent.horizontalCenter
              text: kbRoot.tr("kanban.empty", "Empty")
              color: Commons.Color.popups.text
              opacity: 0.32
              font.family: Style.font.family
              font.pixelSize: Math.max(9, Style.font.baseSize - 2)
            }

            Repeater {
              model: colBox.colNotes

              delegate: Rectangle {
                id: noteCard
                required property var modelData
                required property int index
                readonly property bool isFocused: colBox.isColFocused && kbRoot.cursorRow === index && kbRoot.grabbedNoteId === ""
                readonly property bool isGrabbed: kbRoot.grabbedNoteId === modelData.id

                width: colInner.width
                implicitHeight: noteCol.implicitHeight + Style.space(14)
                radius: Style.space(6)
                color: isGrabbed
                  ? Util.mix(Commons.Color.popups.background, kbRoot.currentMeta.color, 0.22)
                  : (isFocused
                    ? Util.mix(Commons.Color.popups.background, Commons.Color.popups.text, 0.13)
                    : Util.mix(Commons.Color.popups.background, Commons.Color.popups.text, 0.07))
                border.width: (isGrabbed || isFocused) ? 2 : 1
                border.color: isGrabbed
                  ? kbRoot.currentMeta.color
                  : (isFocused
                    ? Commons.Color.popups.text
                    : Util.alpha(Commons.Color.popups.text, 0.12))
                scale: isGrabbed ? 1.02 : 1.0

                Behavior on scale {
                  NumberAnimation { duration: Style.duration(120); easing.type: Easing.OutCubic }
                }

                Rectangle {
                  width: 3
                  anchors.left: parent.left
                  anchors.top: parent.top
                  anchors.bottom: parent.bottom
                  anchors.topMargin: Style.space(5)
                  anchors.bottomMargin: Style.space(5)
                  radius: 1.5
                  color: kbRoot.currentMeta.color
                }

                MouseArea {
                  anchors.fill: parent
                  cursorShape: Qt.PointingHandCursor
                  onClicked: {
                    kbRoot.cursorCol = colBox.index
                    kbRoot.cursorRow = noteCard.index
                    if (kbRoot.grabbedNoteId === noteCard.modelData.id) kbRoot.grabbedNoteId = ""
                    else kbRoot.grabbedNoteId = noteCard.modelData.id
                    kbRoot.focusBoardKeys()
                  }
                }

                Column {
                  id: noteCol
                  x: Style.space(10)
                  y: Style.space(7)
                  width: parent.width - Style.space(18)
                  spacing: Style.space(4)

                  Text {
                    textFormat: Text.PlainText
                    width: parent.width
                    wrapMode: Text.Wrap
                    text: noteCard.modelData.title
                    color: Commons.Color.popups.text
                    font.family: Style.font.family
                    font.pixelSize: Math.max(10, Style.font.baseSize - 1)
                    font.bold: true
                  }

                  Text {
                    textFormat: Text.PlainText
                    visible: noteCard.modelData.desc !== ""
                    width: parent.width
                    wrapMode: Text.Wrap
                    text: noteCard.modelData.desc
                    color: Commons.Color.popups.text
                    opacity: 0.70
                    font.family: Style.font.family
                    font.pixelSize: Math.max(9, Style.font.baseSize - 2)
                  }

                  Item {
                    width: parent.width
                    height: Style.space(18)

                    Row {
                      anchors.left: parent.left
                      anchors.verticalCenter: parent.verticalCenter
                      spacing: Style.space(4)

                      Rectangle {
                        visible: colBox.index > 0
                        width: Style.space(20)
                        height: Style.space(16)
                        radius: 4
                        color: mvL.containsMouse ? Util.alpha(kbRoot.currentMeta.color, 0.25) : Util.alpha(Commons.Color.popups.text, 0.08)

                        Text {
                          textFormat: Text.PlainText
                          anchors.centerIn: parent
                          text: "\u2190"
                          color: Commons.Color.popups.text
                          font.family: Style.font.family
                          font.pixelSize: Math.max(9, Style.font.baseSize - 2)
                        }

                        MouseArea {
                          id: mvL
                          anchors.fill: parent
                          hoverEnabled: true
                          cursorShape: Qt.PointingHandCursor
                          onClicked: kbRoot.noteMoved(kbRoot.activeBoardMode, noteCard.modelData.id, -1)
                        }
                      }

                      Rectangle {
                        visible: colBox.index < 2
                        width: Style.space(20)
                        height: Style.space(16)
                        radius: 4
                        color: mvR.containsMouse ? Util.alpha(kbRoot.currentMeta.color, 0.25) : Util.alpha(Commons.Color.popups.text, 0.08)

                        Text {
                          textFormat: Text.PlainText
                          anchors.centerIn: parent
                          text: "\u2192"
                          color: Commons.Color.popups.text
                          font.family: Style.font.family
                          font.pixelSize: Math.max(9, Style.font.baseSize - 2)
                        }

                        MouseArea {
                          id: mvR
                          anchors.fill: parent
                          hoverEnabled: true
                          cursorShape: Qt.PointingHandCursor
                          onClicked: kbRoot.noteMoved(kbRoot.activeBoardMode, noteCard.modelData.id, 1)
                        }
                      }
                    }

                    Rectangle {
                      anchors.right: parent.right
                      anchors.verticalCenter: parent.verticalCenter
                      width: Style.space(18)
                      height: Style.space(16)
                      radius: 4
                      color: delM.containsMouse ? Util.alpha(Commons.Color.urgent, 0.25) : "transparent"

                      Text {
                        textFormat: Text.PlainText
                        anchors.centerIn: parent
                        text: "\u{F0156}"
                        color: delM.containsMouse ? Commons.Color.urgent : Commons.Color.popups.text
                        opacity: delM.containsMouse ? 1 : 0.40
                        font.family: Style.font.family
                        font.pixelSize: Math.max(8, Style.font.baseSize - 3)
                      }

                      MouseArea {
                        id: delM
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: kbRoot.noteDeleted(kbRoot.activeBoardMode, noteCard.modelData.id)
                      }
                    }
                  }
                }
              }
            }
          }
        }
      }
    }

    // Compact keyboard shortcut hint footer
    Text {
      textFormat: Text.PlainText
      visible: !kbRoot.archiveOpen
      width: parent.width
      horizontalAlignment: Text.AlignHCenter
      text: kbRoot.addingNote
        ? kbRoot.tr("kanban.editHint", "Tab: title/desc · Esc: save & back")
        : (kbRoot.grabbedNoteId !== ""
          ? kbRoot.tr("kanban.grabHint", "Moving task · Arrows: move/reorder · Enter: edit · Esc: drop")
          : kbRoot.tr("kanban.keyHint", "Arrows: navigate · Enter: move task · N: new · Esc: back"))
      color: (kbRoot.grabbedNoteId !== "" || kbRoot.addingNote) ? kbRoot.currentMeta.color : Commons.Color.popups.text
      opacity: (kbRoot.grabbedNoteId !== "" || kbRoot.addingNote) ? 0.95 : 0.48
      font.family: Style.font.family
      font.pixelSize: Math.max(9, Style.font.baseSize - 3)
    }
  }
}
