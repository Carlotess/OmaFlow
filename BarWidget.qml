import QtQuick
import Quickshell
import Quickshell.Io
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import "TiemposModel.js" as Model

BarWidget {
  id: root
  moduleName: "carlos.tiempos"
  implicitWidth: barRow.implicitWidth
  implicitHeight: root.barSize

  // Preview properties for `omarchy agent look plugin --set ...` (never written to disk)
  property string previewMode: ""
  property int previewSeconds: -1
  property bool previewRunning: false
  property bool previewPopup: false
  property bool previewAdding: false

  readonly property bool isPreview: previewMode !== "" || previewSeconds >= 0 || previewRunning || previewPopup || previewAdding

  property var blocks: Model.defaultBlocks()
  property string activeMode: "work"
  property bool running: false
  property string activeDate: Model.dateKey(new Date())
  property var historyDays: ({})
  property var historyMeta: ({})
  property var historySegments: ({})
  property var historyKanban: ({})
  property var historyKanbanArchive: ({})
  property string lastArchiveMonth: ""
  property string birthDate: ""
  property double lastTickMs: 0
  property int unsavedTicks: 0
  property string lastSerialized: ""
  property bool storeLoaded: false

  property bool popupOpen: false
  property bool fullscreenMode: false
  property bool mementoOpen: false
  property bool kanbanOpen: false
  property string kanbanMode: "work"
  property string historyFilter: "all"

  // Main menu keyboard navigation: 0=heatmap, 1=year/memento, 2=kanban, 3=mode chips
  property int focusedSection: 0
  property bool heatmapCursorActive: false
  property bool modeChipsCursorActive: false
  property int modeChipCursorIndex: 0
  property string hoveredDateKey: ""
  property string selectedDateKey: ""

  // Selected day menu (note + sleep clock + add hours)
  property bool dayMenuOpen: false
  property bool sleepClockOpen: false
  property bool addHoursOpen: false
  property bool addHoursRangeOpen: false
  property string addHoursMode: "work"
  property int addStartMin: 9 * 60
  property int addEndMin: 10 * 60
  property string draftNote: ""
  property string pendingNoteKey: ""
  property bool loadingNoteDraft: false

  // Inline "new block" form state
  property bool addingBlock: false
  property string newBlockName: ""
  property string newBlockColor: Model.COLOR_PRESETS[4]
  property string newBlockError: ""

  readonly property bool effectiveAdding: previewAdding || addingBlock
  readonly property string effectiveMode: Model.isValidMode(previewMode, blocks) ? previewMode : activeMode
  readonly property bool effectiveRunning: isPreview ? previewRunning : running
  readonly property bool effectivePopupOpen: previewPopup || previewAdding || popupOpen
  readonly property var modeMeta: Model.modeInfo(effectiveMode, blocks)
  readonly property color modeColor: modeMeta.color
  readonly property color modeInk: modeMeta.ink
  readonly property color barFg: bar ? bar.barForeground : Commons.Color.foreground
  readonly property string normalizedDraftColor: Model.normalizeHexColor(newBlockColor)
  readonly property color draftPreviewColor: normalizedDraftColor !== "" ? normalizedDraftColor : Model.COLOR_PRESETS[4]
  readonly property color draftPreviewInk: Model.contrastInk(draftPreviewColor)

  readonly property string stateDir: (Quickshell.env("XDG_STATE_HOME") || Quickshell.env("HOME") + "/.local/state") + "/omarchy/carlos-tiempos"
  readonly property string storePath: stateDir + "/history.json"

  readonly property var todayEntry: historyDays && historyDays[activeDate] ? Model.cloneDay(historyDays[activeDate], blocks) : Model.emptyDay(blocks)
  readonly property int effectiveModeSeconds: previewSeconds >= 0 ? previewSeconds : Model.clampSeconds(todayEntry[effectiveMode])
  readonly property int todayTotalSeconds: Model.dayTotal(todayEntry)

  readonly property var localeObj: Qt.locale(Commons.I18n.formatLocale)
  readonly property color heatBaseColor: Model.heatBaseColor(historyFilter, blocks)
  readonly property var heatmapData: Model.buildHeatmap(effectiveDaysForView(), historyFilter, activeDate, Model.HEATMAP_WEEKS, blocks, historyMeta)
  readonly property string detailDateKey: (!heatmapCursorActive && hoveredDateKey !== "") ? hoveredDateKey : (selectedDateKey !== "" ? selectedDateKey : activeDate)
  readonly property var detailEntry: {
    var src = effectiveDaysForView()
    return (src && src[detailDateKey]) ? Model.cloneDay(src[detailDateKey], blocks) : Model.emptyDay(blocks)
  }
  readonly property var activeDayMeta: {
    var dk = selectedDateKey !== "" ? selectedDateKey : activeDate
    return (historyMeta && historyMeta[dk]) ? Model.sanitizeMetaEntry(historyMeta[dk]) : Model.emptyMeta()
  }
  readonly property var activeDayEntry: {
    var dk = selectedDateKey !== "" ? selectedDateKey : activeDate
    var src = effectiveDaysForView()
    return (src && src[dk]) ? Model.cloneDay(src[dk], blocks) : Model.emptyDay(blocks)
  }
  readonly property var activeDaySegments: {
    var dk = selectedDateKey !== "" ? selectedDateKey : activeDate
    return (!isPreview && historySegments && historySegments[dk]) ? historySegments[dk] : []
  }
  readonly property int activeSleepDuration: Model.sleepDurationMinutes(activeDayMeta.sleepStart, activeDayMeta.sleepEnd)
  readonly property string targetAddModeId: (historyFilter !== "all" && Model.isValidMode(historyFilter, blocks)) ? historyFilter : effectiveMode
  readonly property var targetAddModeMeta: Model.modeInfo(targetAddModeId, blocks)
  readonly property var addHoursModeMeta: Model.modeInfo(addHoursMode, blocks)
  readonly property int addRangeDurationMin: Model.sleepDurationMinutes(addStartMin, addEndMin)
  readonly property int detailTotalSeconds: Model.dayTotal(detailEntry)
  readonly property string detailDateLabel: formatDateLabel(detailDateKey)
  readonly property string selectedDayDateLabel: formatDateLabel(selectedDateKey !== "" ? selectedDateKey : activeDate)

  readonly property var filterModel: {
    var out = ["all"]
    for (var i = 0; i < blocks.length; i++) out.push(blocks[i].id)
    return out
  }

  // Keep pill width steady when cycling modes, sized for the longest label (capped cleanly)
  readonly property real computedPillWidth: {
    var maxLen = 7 // "FITNESS"
    for (var i = 0; i < blocks.length; i++) {
      var l = blocks[i].label ? blocks[i].label.length : 0
      if (l > maxLen) maxLen = l
    }
    var charPx = Math.max(6, Math.round(Style.font.baseSize * 0.56))
    var target = Math.max(Style.space(72), maxLen * charPx + Style.space(26))
    return Math.min(Style.space(128), target)
  }

  function effectiveDaysForView() {
    if (!isPreview) return historyDays
    if (previewPopup || previewAdding) {
      var out = {}
      var base = Model.parseDateKey(activeDate) || new Date()
      var pattern = [0, 1800, 5400, 3600, 11200, 900, 0, 7200, 4200, 1200, 9600, 2700, 600, 14400]
      for (var i = 0; i < 160; i++) {
        var d = new Date(base.getFullYear(), base.getMonth(), base.getDate() - i, 12, 0, 0, 0)
        var k = Model.dateKey(d)
        var tot = pattern[i % pattern.length]
        if (tot > 0 || i === 0) {
          out[k] = {
            work: Math.round(tot * 0.48),
            study: Math.round(tot * 0.24),
            relax: Math.round(tot * 0.16),
            fitness: Math.round(tot * 0.12)
          }
        }
      }
      if (!out[activeDate] || Model.dayTotal(out[activeDate]) === 0) {
        out[activeDate] = { work: 7800, study: 3600, relax: 1800, fitness: 2700 }
      }
      return out
    }
    return historyDays
  }

  function formatDateLabel(key) {
    var dt = Model.parseDateKey(key)
    if (!dt) return key
    var text = localeObj.toString(dt, "ddd, d MMM yyyy")
    if (key === activeDate) {
      return text + " · " + strings.t("popup.selected.today")
    }
    return text
  }

  function heatColor(level, baseColor) {
    var bg = Commons.Color.popups.background
    var fg = Commons.Color.popups.text
    if (level <= 0) return Util.mix(bg, fg, 0.08)
    if (level === 1) return Util.mix(bg, baseColor, 0.38)
    if (level === 2) return Util.mix(bg, baseColor, 0.58)
    if (level === 3) return Util.mix(bg, baseColor, 0.80)
    return baseColor
  }

  function openAddBlockForm() {
    if (blocks.length >= Model.MAX_BLOCKS) {
      newBlockError = "max"
      addingBlock = true
      return
    }
    newBlockName = ""
    // Pick a preset color not already heavily used, cycling through presets
    var nextColor = Model.COLOR_PRESETS[blocks.length % Model.COLOR_PRESETS.length]
    newBlockColor = nextColor
    blockNameInput.text = ""
    hexColorInput.text = nextColor
    newBlockError = ""
    addingBlock = true
    Qt.callLater(function() {
      blockNameInput.forceActiveFocus()
    })
  }

  function cancelAddBlock() {
    addingBlock = false
    newBlockError = ""
    Qt.callLater(function() {
      popupKeyTarget.forceActiveFocus()
    })
  }

  function submitNewBlock() {
    var res = Model.createBlock(newBlockName, newBlockColor, blocks)
    if (!res.ok) {
      newBlockError = res.error
      if (res.error === "color") hexColorInput.forceActiveFocus()
      else blockNameInput.forceActiveFocus()
      return
    }
    if (isPreview) {
      blocks = res.blocks
      addingBlock = false
      newBlockError = ""
      return
    }
    flushElapsed(false)
    blocks = res.blocks
    activeMode = res.block.id
    if (running) lastTickMs = Date.now()
    historyFilter = res.block.id
    addingBlock = false
    newBlockError = ""
    newBlockName = ""
    saveStore()
    Qt.callLater(function() {
      popupKeyTarget.forceActiveFocus()
    })
  }

  function deleteCustomBlock(blockId) {
    if (isPreview) return
    var res = Model.removeBlock(blockId, blocks)
    if (!res.removed) return
    flushElapsed(false)
    blocks = res.blocks
    if (activeMode === blockId) {
      activeMode = blocks[0].id
      if (running) lastTickMs = Date.now()
    }
    if (historyFilter === blockId) historyFilter = "all"
    saveStore()
  }

  function cloneMetaMap(src) {
    var copy = {}
    if (!src || typeof src !== "object") return copy
    for (var k in src) {
      if (!src.hasOwnProperty(k)) continue
      copy[k] = Model.sanitizeMetaEntry(src[k])
    }
    return copy
  }

  function flushPendingNote(persistNow) {
    noteSaveTimer.stop()
    if (pendingNoteKey === "") return
    var dk = pendingNoteKey
    pendingNoteKey = ""
    if (isPreview) return
    var nextMeta = cloneMetaMap(historyMeta)
    var entry = nextMeta[dk] ? Model.sanitizeMetaEntry(nextMeta[dk]) : Model.emptyMeta()
    entry.note = Model.sanitizeNote(draftNote)
    if (Model.hasMetaContent(entry)) nextMeta[dk] = entry
    else delete nextMeta[dk]
    historyMeta = nextMeta
    if (persistNow) saveStore()
  }

  function setDaySleep(dateKeyStr, startMin, endMin) {
    if (!dateKeyStr || isPreview) return
    flushPendingNote(false)
    var nextMeta = cloneMetaMap(historyMeta)
    var entry = nextMeta[dateKeyStr] ? Model.sanitizeMetaEntry(nextMeta[dateKeyStr]) : Model.emptyMeta()
    entry.sleepStart = Model.clampMinutes(startMin)
    entry.sleepEnd = Model.clampMinutes(endMin)
    if (Model.hasMetaContent(entry)) nextMeta[dateKeyStr] = entry
    else delete nextMeta[dateKeyStr]
    historyMeta = nextMeta
    saveStore()
  }

  function openAddHoursPanel() {
    if (addHoursOpen) {
      addHoursOpen = false
      addHoursRangeOpen = false
      return
    }
    sleepClockOpen = false
    addHoursMode = targetAddModeId
    addHoursRangeOpen = false
    addHoursOpen = true
  }

  function addQuickMinutesToDay(dateKeyStr, modeId, minutes) {
    if (!dateKeyStr || !Model.isValidMode(modeId, blocks) || isPreview) return
    var sec = Math.round(Number(minutes) * 60)
    if (!isFinite(sec) || sec <= 0) return
    addSeconds(dateKeyStr, modeId, sec)
    saveStore()
  }

  function addRangeToDay(dateKeyStr, modeId, startMin, endMin) {
    if (!dateKeyStr || !Model.isValidMode(modeId, blocks) || isPreview) return
    var durMin = Model.sleepDurationMinutes(startMin, endMin)
    if (durMin <= 0) return
    if (startMin < endMin) {
      addSeconds(dateKeyStr, modeId, durMin * 60)
      historySegments = Model.appendSegment(historySegments, dateKeyStr, modeId, startMin * 60, endMin * 60)
    } else {
      // Crosses midnight: split cleanly between selected day and the next day
      var firstPartSec = (1440 - startMin) * 60
      var secondPartSec = endMin * 60
      if (firstPartSec > 0) {
        addSeconds(dateKeyStr, modeId, firstPartSec)
        historySegments = Model.appendSegment(historySegments, dateKeyStr, modeId, startMin * 60, 86400)
      }
      if (secondPartSec > 0) {
        var nextDk = Model.nextDateKey(dateKeyStr)
        addSeconds(nextDk, modeId, secondPartSec)
        historySegments = Model.appendSegment(historySegments, nextDk, modeId, 0, secondPartSec)
      }
    }
    addHoursRangeOpen = false
    addHoursOpen = false
    saveStore()
  }

  function openDayMenu(dateKeyStr) {
    if (!dateKeyStr) return
    if (dayMenuOpen && selectedDateKey === dateKeyStr) {
      closeDayMenu()
      return
    }
    flushPendingNote(true)
    selectedDateKey = dateKeyStr
    var entry = (historyMeta && historyMeta[dateKeyStr]) ? Model.sanitizeMetaEntry(historyMeta[dateKeyStr]) : Model.emptyMeta()
    loadingNoteDraft = true
    draftNote = entry.note
    dayNoteInput.text = entry.note
    loadingNoteDraft = false
    sleepClockOpen = false
    addHoursOpen = false
    addHoursRangeOpen = false
    dayMenuOpen = true
    Qt.callLater(function() {
      dayMenuKeyTarget.forceActiveFocus()
    })
  }

  function closeDayMenu() {
    flushPendingNote(true)
    sleepClockOpen = false
    addHoursOpen = false
    addHoursRangeOpen = false
    dayMenuOpen = false
  }

  function scrollToTop() {
    Qt.callLater(function() {
      popupScroll.contentY = 0
    })
  }

  function cancelPendingReset() {
    resetAfterCloseTimer.stop()
  }

  function toggleFullscreenMode() {
    fullscreenMode = !fullscreenMode
  }

  function setBirthDate(newBirth) {
    var clean = Model.sanitizeBirthDate(newBirth, activeDate)
    if (!clean) return
    birthDate = clean
    saveStore()
  }

  function resetUiState() {
    fullscreenMode = false
    mementoOpen = false
    kanbanOpen = false
    addingBlock = false
    dayMenuOpen = false
    sleepClockOpen = false
    addHoursOpen = false
    addHoursRangeOpen = false
    heatmapCursorActive = false
    modeChipsCursorActive = false
    focusedSection = 0
    newBlockError = ""
    hoveredDateKey = ""
  }

  function runMonthlyArchive(persistIfChanged) {
    var res = Model.archiveDoneIfNewMonth(historyKanban, historyKanbanArchive, lastArchiveMonth, activeDate)
    if (res.lastArchiveMonth !== lastArchiveMonth || res.archivedCount > 0) {
      historyKanban = res.kanban
      historyKanbanArchive = res.archive
      lastArchiveMonth = res.lastArchiveMonth
      if (persistIfChanged && !isPreview) saveStore()
    }
  }

  function openKanbanView(modeId) {
    runMonthlyArchive(true)
    kanbanMode = (modeId && Model.isValidMode(modeId, blocks)) ? modeId : targetAddModeId
    mementoOpen = false
    dayMenuOpen = false
    addingBlock = false
    heatmapCursorActive = false
    modeChipsCursorActive = false
    kanbanOpen = true
    scrollToTop()
  }

  function addKanbanItem(modeId, title, desc) {
    if (isPreview) return
    var res = Model.addKanbanNote(historyKanban, modeId, title, desc, "todo")
    if (!res.ok) return
    historyKanban = res.map
    saveStore()
  }

  function updateKanbanItem(modeId, noteId, title, desc) {
    if (isPreview) return
    var res = Model.updateKanbanNote(historyKanban, modeId, noteId, title, desc)
    if (!res.ok) return
    historyKanban = res.map
    saveStore()
  }

  function moveKanbanItem(modeId, noteId, delta) {
    if (isPreview) return
    historyKanban = Model.moveKanbanNote(historyKanban, modeId, noteId, delta)
    saveStore()
  }

  function reorderKanbanItem(modeId, noteId, delta) {
    if (isPreview) return
    historyKanban = Model.reorderKanbanNote(historyKanban, modeId, noteId, delta)
    saveStore()
  }

  function deleteKanbanItem(modeId, noteId) {
    if (isPreview) return
    historyKanban = Model.removeKanbanNote(historyKanban, modeId, noteId)
    saveStore()
  }

  function restoreArchiveItem(modeId, noteId) {
    if (isPreview) return
    var res = Model.restoreArchivedNote(historyKanban, historyKanbanArchive, modeId, noteId)
    historyKanban = res.kanban
    historyKanbanArchive = res.archive
    saveStore()
  }

  function deleteArchiveItem(modeId, noteId) {
    if (isPreview) return
    historyKanbanArchive = Model.deleteArchivedNote(historyKanbanArchive, modeId, noteId)
    saveStore()
  }

  function focusMainKeys() {
    Qt.callLater(function() {
      popupKeyTarget.forceActiveFocus()
    })
  }

  function visibleSectionsList() {
    return (root.fullscreenMode && !root.dayMenuOpen) ? [0, 1, 2, 3] : [0, 3]
  }

  function handleMainMenuTab(reverse) {
    heatmapCursorActive = false
    modeChipsCursorActive = false
    var secs = visibleSectionsList()
    var idx = secs.indexOf(focusedSection)
    if (idx < 0) idx = 0
    var next = (idx + (reverse ? -1 : 1) + secs.length) % secs.length
    focusedSection = secs[next]
  }

  function shiftHeatmapCursor(dCol, dRow) {
    var weeks = heatmapData && heatmapData.weeks ? heatmapData.weeks : []
    if (!weeks || weeks.length === 0) return
    var curKey = selectedDateKey !== "" ? selectedDateKey : activeDate
    var curCol = -1
    var curRow = -1
    for (var w = 0; w < weeks.length; w++) {
      var days = weeks[w].days
      for (var r = 0; r < days.length; r++) {
        if (days[r].key === curKey) {
          curCol = w
          curRow = r
          break
        }
      }
      if (curCol >= 0) break
    }
    if (curCol < 0) {
      // Fallback to today cell
      for (var w2 = weeks.length - 1; w2 >= 0; w2--) {
        for (var r2 = 6; r2 >= 0; r2--) {
          if (!weeks[w2].days[r2].isFuture) {
            selectedDateKey = weeks[w2].days[r2].key
            hoveredDateKey = ""
            return
          }
        }
      }
      return
    }

    var nextCol = curCol
    var nextRow = curRow
    if (dCol !== 0) {
      var candCol = curCol + dCol
      if (candCol < 0 || candCol >= weeks.length) return
      if (weeks[candCol].days[curRow].isFuture) return
      nextCol = candCol
    } else if (dRow !== 0) {
      var candRow = curRow + dRow
      var candC = curCol
      if (candRow < 0) {
        if (candC === 0) return
        candC -= 1
        candRow = 6
      } else if (candRow > 6) {
        if (candC >= weeks.length - 1) return
        candC += 1
        candRow = 0
      }
      if (weeks[candC].days[candRow].isFuture) return
      nextCol = candC
      nextRow = candRow
    }

    selectedDateKey = weeks[nextCol].days[nextRow].key
    hoveredDateKey = ""
  }

  function handleMainMenuArrow(dx, dy) {
    if (heatmapCursorActive) {
      if (dx < 0) shiftHeatmapCursor(-1, 0)
      else if (dx > 0) shiftHeatmapCursor(1, 0)
      else if (dy < 0) shiftHeatmapCursor(0, -1)
      else if (dy > 0) shiftHeatmapCursor(0, 1)
      return
    }
    if (modeChipsCursorActive) {
      if (blocks.length > 0 && dx !== 0) {
        modeChipCursorIndex = (modeChipCursorIndex + dx + blocks.length) % blocks.length
      } else if (dy !== 0) {
        modeChipsCursorActive = false
        handleMainMenuTab(dy < 0)
      }
      return
    }
    // Spatial movement across the 4 main-menu sections (0=heatmap, 1=year, 2=kanban, 3=chips)
    if (!root.fullscreenMode || root.dayMenuOpen) {
      handleMainMenuTab(dx < 0 || dy < 0)
      return
    }
    if (dy > 0) {
      if (focusedSection === 0) focusedSection = 1
      else if (focusedSection === 1 || focusedSection === 2) focusedSection = 3
      else focusedSection = 0
    } else if (dy < 0) {
      if (focusedSection === 3) focusedSection = 1
      else if (focusedSection === 1 || focusedSection === 2) focusedSection = 0
      else focusedSection = 3
    } else if (dx > 0) {
      if (focusedSection === 1) focusedSection = 2
      else handleMainMenuTab(false)
    } else if (dx < 0) {
      if (focusedSection === 2) focusedSection = 1
      else handleMainMenuTab(true)
    }
  }

  function handleMainMenuEnter() {
    if (focusedSection === 0) {
      if (!heatmapCursorActive) {
        heatmapCursorActive = true
        if (selectedDateKey === "") selectedDateKey = activeDate
        return
      }
      var dk = selectedDateKey !== "" ? selectedDateKey : activeDate
      openDayMenu(dk)
    } else if (focusedSection === 1 && root.fullscreenMode) {
      mementoOpen = true
      scrollToTop()
    } else if (focusedSection === 2 && root.fullscreenMode) {
      openKanbanView(targetAddModeId)
    } else if (focusedSection === 3) {
      if (!modeChipsCursorActive) {
        modeChipsCursorActive = true
        var curIdx = 0
        for (var i = 0; i < blocks.length; i++) {
          if (blocks[i].id === effectiveMode) { curIdx = i; break }
        }
        modeChipCursorIndex = curIdx
        return
      }
      if (modeChipCursorIndex >= 0 && modeChipCursorIndex < blocks.length) {
        switchMode(blocks[modeChipCursorIndex].id)
      }
      modeChipsCursorActive = false
    }
  }

  function close() {
    flushPendingNote(true)
    popupOpen = false
    var ms = Style.duration(160)
    if (ms > 0) {
      resetAfterCloseTimer.interval = ms
      resetAfterCloseTimer.restart()
    } else {
      resetAfterCloseTimer.stop()
      resetUiState()
    }
  }

  function cloneDaysMap(src) {
    var copy = {}
    if (!src || typeof src !== "object") return copy
    for (var k in src) {
      if (!src.hasOwnProperty(k)) continue
      copy[k] = Model.cloneDay(src[k], blocks)
    }
    return copy
  }

  function scheduleMidnightReset() {
    midnightTimer.stop()
    if (isPreview) return
    midnightTimer.interval = Model.msUntilNextMidnight(new Date())
    midnightTimer.start()
  }

  function ensureCurrentDate(persistOnChange) {
    var nowKey = Model.dateKey(new Date())
    if (nowKey !== activeDate) {
      var prev = cloneDaysMap(historyDays)
      activeDate = nowKey
      historyDays = prev
      selectedDateKey = nowKey
      unsavedTicks = 0
      scheduleMidnightReset()
      runMonthlyArchive(false)
      if (persistOnChange && !isPreview) saveStore()
      return true
    }
    return false
  }

  function addSeconds(dateKeyStr, modeId, delta) {
    var amount = Math.floor(Number(delta) || 0)
    if (amount <= 0 || !Model.isValidMode(modeId, blocks)) return
    var nextDays = cloneDaysMap(historyDays)
    var dayObj = nextDays[dateKeyStr] ? Model.cloneDay(nextDays[dateKeyStr], blocks) : Model.emptyDay(blocks)
    dayObj[modeId] = Model.clampSeconds(Model.clampSeconds(dayObj[modeId]) + amount)
    nextDays[dateKeyStr] = dayObj
    historyDays = nextDays
  }

  function flushElapsed(persistNow) {
    if (isPreview || !running) return
    var now = new Date()
    var nowMs = now.getTime()
    var nowKey = Model.dateKey(now)
    if (nowKey !== activeDate) {
      ensureCurrentDate(false)
      lastTickMs = nowMs
      if (persistNow) saveStore()
      return
    }
    if (lastTickMs > 0) {
      var elapsed = Math.floor((nowMs - lastTickMs) / 1000)
      if (elapsed > 0) {
        var credit = elapsed > 15 ? 1 : elapsed
        addSeconds(activeDate, activeMode, credit)
        var endSec = Model.secondsOfDay(now)
        var startSec = Math.max(0, endSec - credit)
        if (endSec > startSec) {
          historySegments = Model.appendSegment(historySegments, activeDate, activeMode, startSec, endSec)
        }
        lastTickMs = elapsed > 15 ? nowMs : (lastTickMs + elapsed * 1000)
        unsavedTicks += credit
      }
    } else {
      lastTickMs = nowMs
    }
    if (persistNow || unsavedTicks >= 10) saveStore()
  }

  function saveStore() {
    if (isPreview) return
    var payload = Model.serializeStore(activeMode, blocks, historyDays, historyMeta, historySegments, birthDate, historyKanban, historyKanbanArchive, lastArchiveMonth)
    if (payload === lastSerialized) {
      unsavedTicks = 0
      return
    }
    lastSerialized = payload
    unsavedTicks = 0
    storeFile.setText(payload)
  }

  function applyLoadedStore(raw) {
    if (typeof raw === "string" && lastSerialized !== "" && raw === lastSerialized) {
      storeLoaded = true
      return
    }
    var parsed = Model.parseStore(raw)
    blocks = parsed.blocks
    historyDays = parsed.days
    historyMeta = parsed.meta || ({})
    historySegments = parsed.segments || ({})
    historyKanban = parsed.kanban || ({})
    historyKanbanArchive = parsed.kanbanArchive || ({})
    lastArchiveMonth = parsed.lastArchiveMonth || Model.monthKey(activeDate)
    birthDate = parsed.birthDate || ""
    if (dayMenuOpen && pendingNoteKey === "") {
      var dk = selectedDateKey !== "" ? selectedDateKey : activeDate
      var loadedEntry = historyMeta[dk] ? Model.sanitizeMetaEntry(historyMeta[dk]) : Model.emptyMeta()
      loadingNoteDraft = true
      draftNote = loadedEntry.note
      dayNoteInput.text = loadedEntry.note
      loadingNoteDraft = false
    }
    if (!running && Model.isValidMode(parsed.activeMode, blocks)) {
      activeMode = parsed.activeMode
    } else if (!Model.isValidMode(activeMode, blocks)) {
      activeMode = blocks[0].id
    }
    if (historyFilter !== "all" && !Model.isValidMode(historyFilter, blocks)) {
      historyFilter = "all"
    }
    storeLoaded = true
    ensureCurrentDate(false)
  }

  function switchMode(newMode) {
    if (!Model.isValidMode(newMode, blocks) || newMode === activeMode) return
    flushElapsed(false)
    activeMode = newMode
    ensureCurrentDate(false)
    if (running) lastTickMs = Date.now()
    saveStore()
  }

  function cycleMode(step) {
    switchMode(Model.nextMode(activeMode, step, blocks))
  }

  function toggleRunning() {
    if (isPreview) return
    ensureCurrentDate(false)
    if (running) {
      flushElapsed(false)
      running = false
      lastTickMs = 0
      saveStore()
    } else {
      running = true
      lastTickMs = Date.now()
      unsavedTicks = 0
    }
  }

  function toggleTodayDayMenu() {
    resetAfterCloseTimer.stop()
    ensureCurrentDate(false)
    if (popupOpen && dayMenuOpen && selectedDateKey === activeDate) {
      close()
      return
    }
    if (!popupOpen) {
      hoveredDateKey = ""
      addingBlock = false
      newBlockError = ""
      popupOpen = true
    }
    // Ensure it opens directly to today's menu (not toggling closed if already on today)
    if (!dayMenuOpen || selectedDateKey !== activeDate) {
      dayMenuOpen = false
      openDayMenu(activeDate)
    }
    Qt.callLater(function() {
      if (popupScroll.contentHeight > popupScroll.height) {
        popupScroll.contentY = Math.max(0, Math.min(dayMenuCard.y - Style.space(8), popupScroll.contentHeight - popupScroll.height))
      }
    })
  }

  function togglePopup() {
    resetAfterCloseTimer.stop()
    ensureCurrentDate(false)
    if (popupOpen) {
      close()
    } else {
      selectedDateKey = activeDate
      hoveredDateKey = ""
      addingBlock = false
      mementoOpen = false
      dayMenuOpen = false
      sleepClockOpen = false
      addHoursOpen = false
      addHoursRangeOpen = false
      fullscreenMode = false
      newBlockError = ""
      popupOpen = true
    }
  }

  function ensureStateDir() {
    if (root.bar && typeof root.bar.run === "function") {
      var quoted = "'" + stateDir.replace(/'/g, "'\\''") + "'"
      root.bar.run("mkdir -p " + quoted)
    }
  }

  Component.onCompleted: {
    selectedDateKey = activeDate
    scheduleMidnightReset()
  }

  Component.onDestruction: {
    if (!isPreview) {
      flushPendingNote(false)
      if (running) flushElapsed(true)
      else saveStore()
    }
  }

  Timer {
    id: noteSaveTimer
    interval: 350
    repeat: false
    onTriggered: root.flushPendingNote(true)
  }

  // Wait for KeyboardPanel's 120ms close fade+scale before resetting view/size,
  // so hiding never snaps or flashes back to compact mid-animation.
  Timer {
    id: resetAfterCloseTimer
    interval: 160
    repeat: false
    onTriggered: {
      if (!root.popupOpen) root.resetUiState()
    }
  }

  Translations { id: strings; directory: Qt.resolvedUrl("i18n") }

  ShellIpc {
    target: "carlos.tiempos"

    function toggleFullscreen(): string {
      var items = root.bar && typeof root.bar.moduleWidgets === "function"
        ? root.bar.moduleWidgets(root.moduleName) : [root]
      var anyOpen = false
      for (var i = 0; i < items.length; i++) {
        if (items[i] && items[i].popupOpen) {
          items[i].toggleFullscreenMode()
          anyOpen = true
        }
      }
      return anyOpen ? "toggled" : "closed"
    }

    function setFullscreen(mode: string): string {
      var want = mode === "on" || mode === "true" || mode === "1"
      var items = root.bar && typeof root.bar.moduleWidgets === "function"
        ? root.bar.moduleWidgets(root.moduleName) : [root]
      var anyOpen = false
      var changed = false
      for (var i = 0; i < items.length; i++) {
        var it = items[i]
        if (it && it.popupOpen) {
          anyOpen = true
          if (it.fullscreenMode !== want) {
            it.fullscreenMode = want
            changed = true
          }
        }
      }
      if (!anyOpen) return "closed"
      return changed ? "toggled" : "already"
    }

    function toggleMainMenu(): string {
      var items = root.bar && typeof root.bar.moduleWidgets === "function"
        ? root.bar.moduleWidgets(root.moduleName) : [root]
      if (!items || items.length === 0) return "inactive"
      var openItem = null
      for (var i = 0; i < items.length; i++) {
        if (items[i] && items[i].popupOpen) { openItem = items[i]; break }
      }
      if (openItem) {
        openItem.close()
        return "closed"
      }
      var target = items[0]
      if (!target) return "inactive"
      target.cancelPendingReset()
      target.ensureCurrentDate(false)
      target.selectedDateKey = target.activeDate
      target.hoveredDateKey = ""
      target.mementoOpen = false
      target.kanbanOpen = false
      target.addingBlock = false
      target.dayMenuOpen = false
      target.sleepClockOpen = false
      target.addHoursOpen = false
      target.addHoursRangeOpen = false
      target.heatmapCursorActive = false
      target.modeChipsCursorActive = false
      target.focusedSection = 0
      target.newBlockError = ""
      target.fullscreenMode = true
      target.popupOpen = true
      target.scrollToTop()
      target.focusMainKeys()
      return "opened"
    }

    function stepDown(): string {
      var items = root.bar && typeof root.bar.moduleWidgets === "function"
        ? root.bar.moduleWidgets(root.moduleName) : [root]
      if (!items || items.length === 0) return "inactive"
      var target = null
      for (var i = 0; i < items.length; i++) {
        if (items[i] && items[i].popupOpen) { target = items[i]; break }
      }
      if (!target) {
        target = items[0]
        if (!target) return "inactive"
        target.cancelPendingReset()
        target.ensureCurrentDate(false)
        target.selectedDateKey = target.activeDate
        target.hoveredDateKey = ""
        target.mementoOpen = false
        target.kanbanOpen = false
        target.addingBlock = false
        target.dayMenuOpen = false
        target.sleepClockOpen = false
        target.addHoursOpen = false
        target.addHoursRangeOpen = false
        target.newBlockError = ""
        target.fullscreenMode = true
        target.popupOpen = true
        target.scrollToTop()
        return "history"
      }
      target.fullscreenMode = true
      if (!target.dayMenuOpen) {
        var dk = target.selectedDateKey !== "" ? target.selectedDateKey : target.activeDate
        target.openDayMenu(dk)
        target.scrollToTop()
        return "dayMenu"
      }
      return "stay"
    }

    function stepUp(): string {
      var items = root.bar && typeof root.bar.moduleWidgets === "function"
        ? root.bar.moduleWidgets(root.moduleName) : [root]
      var target = null
      for (var i = 0; i < items.length; i++) {
        if (items[i] && items[i].popupOpen) { target = items[i]; break }
      }
      if (!target) return "inactive"
      if (target.kanbanOpen) {
        target.kanbanOpen = false
        target.scrollToTop()
        return "history"
      }
      if (target.mementoOpen) {
        target.mementoOpen = false
        target.scrollToTop()
        return "history"
      }
      if (target.dayMenuOpen) {
        target.closeDayMenu()
        target.scrollToTop()
        return "history"
      }
      target.close()
      return "closed"
    }
  }

  FileView {
    id: storeFile
    path: root.storePath
    watchChanges: true
    atomicWrites: true
    printErrors: false
    onLoaded: root.applyLoadedStore(text())
    onLoadFailed: {
      root.storeLoaded = true
      root.ensureStateDir()
    }
    onSaveFailed: {
      root.ensureStateDir()
    }
    onFileChanged: {
      if (!root.isPreview) reload()
    }
  }

  Timer {
    id: tickTimer
    interval: 1000
    repeat: true
    running: root.running && !root.isPreview
    onTriggered: root.flushElapsed(false)
  }

  Timer {
    id: midnightTimer
    repeat: false
    onTriggered: {
      root.ensureCurrentDate(true)
      root.scheduleMidnightReset()
    }
  }

  // ── Horizontal Bar Layout ──────────────────────────────────────────
  Row {
    id: barRow
    anchors.verticalCenter: parent.verticalCenter
    spacing: Style.space(4)

    // 1. Double-capsule mode switcher pill
    Item {
      id: pillSlot
      readonly property real pillHeight: Math.max(Style.space(18), Math.min(root.barSize - Style.space(2), Style.space(20)))
      readonly property real pillWidth: root.computedPillWidth
      width: pillWidth
      height: root.barSize
      anchors.verticalCenter: parent.verticalCenter

      WidgetButton {
        id: pillHit
        anchors.fill: parent
        bar: root.bar
        labelVisible: false
        hasVisualContent: true
        fixedWidth: pillSlot.pillWidth
        fixedHeight: root.barSize
        tooltipText: Model.neutralizeMarkup(
          strings.t("tooltip.pill")
            .arg(root.modeMeta.label)
            .arg(Model.formatClock(root.effectiveModeSeconds))
        )
        onPressed: function(mouseButton) {
          if (mouseButton === Qt.RightButton) root.cycleMode(-1)
          else root.cycleMode(1)
        }
      }

      // Outer ring capsule (crisp light stroke with visible gap around inner pill)
      Rectangle {
        id: outerCapsule
        anchors.centerIn: parent
        width: pillSlot.pillWidth
        height: pillSlot.pillHeight
        radius: height / 2
        color: "transparent"
        border.width: 1
        border.color: root.effectiveRunning
          ? Util.mix(root.barFg, root.modeColor, 0.50)
          : Util.alpha(root.barFg, 0.85)
        scale: pillHit.pressScale

        Behavior on border.color {
          ColorAnimation { duration: Style.duration(180); easing.type: Easing.OutCubic }
        }

        // Inner solid colored capsule separated by a clean 2px gap
        Rectangle {
          id: innerCapsule
          anchors.fill: parent
          anchors.margins: 3
          radius: height / 2
          color: root.modeColor

          Behavior on color {
            ColorAnimation { duration: Style.duration(180); easing.type: Easing.OutCubic }
          }

          Text {
            textFormat: Text.PlainText
            anchors.verticalCenter: parent.verticalCenter
            anchors.horizontalCenter: parent.horizontalCenter
            width: Math.max(0, parent.width - Style.space(10))
            horizontalAlignment: Text.AlignHCenter
            elide: Text.ElideRight
            text: root.modeMeta.label
            color: root.modeInk
            font.family: Style.font.family
            font.pixelSize: Math.max(9, Style.font.baseSize - 3)
            font.bold: true
            font.letterSpacing: 0.6
            renderType: Text.NativeRendering
          }
        }
      }
    }

    // 2. Today's accumulated timer readout for the active mode
    WidgetButton {
      id: timeLabel
      anchors.verticalCenter: parent.verticalCenter
      bar: root.bar
      text: Model.formatClock(root.effectiveModeSeconds)
      fontFamily: Style.font.family
      fontSize: Math.max(10, Style.font.baseSize - 1)
      horizontalMargin: 4
      foreground: root.effectiveRunning ? root.barFg : Util.alpha(root.barFg, 0.78)
      tooltipText: Model.neutralizeMarkup(
        strings.t("tooltip.timer")
          .arg(root.modeMeta.label)
          .arg(Model.formatClock(root.effectiveModeSeconds))
          .arg(strings.t(root.effectiveRunning ? "action.pause" : "action.start"))
      )
      onPressed: root.toggleRunning()
    }

    // 3. Play / Pause button
    WidgetButton {
      id: playBtn
      anchors.verticalCenter: parent.verticalCenter
      bar: root.bar
      text: root.effectiveRunning ? "\u{F03E4}" : "\u{F040A}"
      active: root.effectiveRunning
      activeColor: root.modeColor
      fixedWidth: Math.max(Style.space(18), Style.bar.iconSlot - Style.space(6))
      tooltipText: Model.neutralizeMarkup(
        strings.t(root.effectiveRunning ? "tooltip.pause" : "tooltip.play")
          .arg(root.modeMeta.label)
      )
      onPressed: root.toggleRunning()
    }

    // 4. History button (opens GitHub-style heatmap panel)
    WidgetButton {
      id: historyBtn
      anchors.verticalCenter: parent.verticalCenter
      bar: root.bar
      text: "\u{F02DA}"
      active: root.effectivePopupOpen && !root.dayMenuOpen
      activeColor: Commons.Color.accent
      fixedWidth: Math.max(Style.space(18), Style.bar.iconSlot - Style.space(6))
      tooltipText: Model.neutralizeMarkup(strings.t("tooltip.history"))
      onPressed: root.togglePopup()
    }

    // 5. Today's Day Menu button (ring, + add hours, note & sleep clock)
    WidgetButton {
      id: dayMenuBtn
      anchors.verticalCenter: parent.verticalCenter
      bar: root.bar
      text: "\u{F11D7}"
      active: root.effectivePopupOpen && root.dayMenuOpen
      activeColor: Model.SLEEP_COLOR
      fixedWidth: Math.max(Style.space(18), Style.bar.iconSlot - Style.space(6))
      tooltipText: Model.neutralizeMarkup(strings.t("tooltip.dayMenu"))
      onPressed: root.toggleTodayDayMenu()
    }
  }

  // ── History & Block Manager Panel (KeyboardPanel for text input focus) ──
  KeyboardPanel {
    id: popup
    anchorItem: root
    bar: root.bar
    owner: root
    open: root.effectivePopupOpen
    centerOnBar: root.fullscreenMode
    focusTarget: root.effectiveAdding ? blockNameInput : popupKeyTarget
    contentWidth: popup.fittedContentWidth(root.fullscreenMode ? Math.min(popup.availableCardWidth, Style.space(1060)) : Style.space(468))
    contentHeight: root.fullscreenMode
      ? popup.fittedContentHeight(Math.max(popupCol.implicitHeight, popup.availableCardHeight - popup.verticalContentInset - Style.space(16)))
      : popup.fittedContentHeight(popupCol.implicitHeight)

    readonly property int cellGap: root.fullscreenMode ? Style.space(4) : Style.space(3)
    readonly property int dayLabelWidth: root.fullscreenMode ? Style.space(22) : Style.space(16)
    readonly property int cellSize: root.fullscreenMode
      ? Math.max(Style.space(18), Math.min(Style.space(30), Math.floor((popupScroll.width - Style.space(24) - dayLabelWidth - Style.space(6) - 25 * cellGap) / 26)))
      : Style.space(12)

    Item {
      id: popupKeyTarget
      focus: !root.effectiveAdding && !root.dayMenuOpen && !root.mementoOpen && !root.kanbanOpen
      Keys.onTabPressed: function(event) {
        if (!root.mementoOpen && !root.kanbanOpen && !root.dayMenuOpen && !root.effectiveAdding) {
          root.handleMainMenuTab(false)
          event.accepted = true
        }
      }
      Keys.onBacktabPressed: function(event) {
        if (!root.mementoOpen && !root.kanbanOpen && !root.dayMenuOpen && !root.effectiveAdding) {
          root.handleMainMenuTab(true)
          event.accepted = true
        }
      }
      Keys.onLeftPressed: function(event) {
        if (!root.mementoOpen && !root.kanbanOpen && !root.dayMenuOpen && !root.effectiveAdding) {
          root.handleMainMenuArrow(-1, 0)
          event.accepted = true
        }
      }
      Keys.onRightPressed: function(event) {
        if (!root.mementoOpen && !root.kanbanOpen && !root.dayMenuOpen && !root.effectiveAdding) {
          root.handleMainMenuArrow(1, 0)
          event.accepted = true
        }
      }
      Keys.onUpPressed: function(event) {
        if (!root.mementoOpen && !root.kanbanOpen && !root.dayMenuOpen && !root.effectiveAdding) {
          root.handleMainMenuArrow(0, -1)
          event.accepted = true
        }
      }
      Keys.onDownPressed: function(event) {
        if (!root.mementoOpen && !root.kanbanOpen && !root.dayMenuOpen && !root.effectiveAdding) {
          root.handleMainMenuArrow(0, 1)
          event.accepted = true
        }
      }
      Keys.onReturnPressed: function(event) {
        if (!root.mementoOpen && !root.kanbanOpen && !root.dayMenuOpen && !root.effectiveAdding) {
          root.handleMainMenuEnter()
          event.accepted = true
        }
      }
      Keys.onEnterPressed: function(event) {
        if (!root.mementoOpen && !root.kanbanOpen && !root.dayMenuOpen && !root.effectiveAdding) {
          root.handleMainMenuEnter()
          event.accepted = true
        }
      }
      Keys.onEscapePressed: {
        if (root.kanbanOpen) { root.kanbanOpen = false; root.focusMainKeys() }
        else if (root.mementoOpen) { root.mementoOpen = false; root.focusMainKeys() }
        else if (root.sleepClockOpen) root.sleepClockOpen = false
        else if (root.addHoursOpen) { root.addHoursOpen = false; root.addHoursRangeOpen = false }
        else if (root.dayMenuOpen) { root.closeDayMenu(); root.focusMainKeys() }
        else if (root.heatmapCursorActive) root.heatmapCursorActive = false
        else if (root.modeChipsCursorActive) root.modeChipsCursorActive = false
        else if (root.fullscreenMode) root.fullscreenMode = false
        else root.close()
      }
      Keys.onPressed: function(event) {
        if (event.key === Qt.Key_F && (event.modifiers & Qt.AltModifier) && ((event.modifiers & Qt.MetaModifier) || (event.modifiers & Qt.SuperModifier))) {
          root.toggleFullscreenMode()
          event.accepted = true
        }
      }
    }

    Flickable {
      id: popupScroll
      anchors.fill: parent
      contentWidth: width
      contentHeight: popupCol.implicitHeight
      clip: true
      boundsBehavior: Flickable.StopAtBounds

      Column {
        id: popupCol
        width: popupScroll.width
        spacing: Style.space(12)

      // Full 80-year Memento Mori calendar view
      MementoMori {
        id: mementoView
        visible: root.mementoOpen
        opacity: root.mementoOpen ? 1 : 0
        scale: root.mementoOpen ? 1 : 0.97
        width: parent.width
        birthDate: root.birthDate
        todayKey: root.activeDate
        daysMap: root.historyDays
        catalog: strings
        onBirthDateSaved: function(newBirth) { root.setBirthDate(newBirth) }
        onBackClicked: {
          root.mementoOpen = false
          root.scrollToTop()
          root.focusMainKeys()
        }

        Behavior on opacity { NumberAnimation { duration: Style.duration(180); easing.type: Easing.OutCubic } }
        Behavior on scale {
          NumberAnimation { duration: Style.duration(180); easing.type: Easing.Bezier; easing.bezierCurve: Style.easeOut }
        }
      }

      // Minimalist Kanban board (quick notes with title & description only, per mode)
      KanbanBoard {
        id: kanbanView
        visible: root.kanbanOpen
        opacity: root.kanbanOpen ? 1 : 0
        scale: root.kanbanOpen ? 1 : 0.97
        width: parent.width
        blocks: root.blocks
        activeBoardMode: root.kanbanMode
        kanbanMap: root.historyKanban
        archiveMap: root.historyKanbanArchive
        catalog: strings
        onModeSelected: function(modeId) { root.kanbanMode = modeId }
        onNoteAdded: function(modeId, title, desc) { root.addKanbanItem(modeId, title, desc) }
        onNoteUpdated: function(modeId, noteId, title, desc) { root.updateKanbanItem(modeId, noteId, title, desc) }
        onNoteMoved: function(modeId, noteId, delta) { root.moveKanbanItem(modeId, noteId, delta) }
        onNoteReordered: function(modeId, noteId, delta) { root.reorderKanbanItem(modeId, noteId, delta) }
        onNoteDeleted: function(modeId, noteId) { root.deleteKanbanItem(modeId, noteId) }
        onArchiveRestored: function(modeId, noteId) { root.restoreArchiveItem(modeId, noteId) }
        onArchiveDeleted: function(modeId, noteId) { root.deleteArchiveItem(modeId, noteId) }
        onBackClicked: {
          root.kanbanOpen = false
          root.scrollToTop()
          root.focusMainKeys()
        }

        Behavior on opacity { NumberAnimation { duration: Style.duration(180); easing.type: Easing.OutCubic } }
        Behavior on scale {
          NumberAnimation { duration: Style.duration(180); easing.type: Easing.Bezier; easing.bezierCurve: Style.easeOut }
        }
      }

      // Header
      Item {
        visible: !root.mementoOpen && !root.kanbanOpen
        width: parent.width
        height: Math.max(titleRow.implicitHeight, dayMenuToggleBtn.height, closeBtn.height)

        Row {
          id: titleRow
          anchors.left: parent.left
          anchors.verticalCenter: parent.verticalCenter
          spacing: Style.space(8)

          Text {
            textFormat: Text.PlainText
            text: strings.t("popup.title")
            color: Commons.Color.popups.text
            font.family: Style.font.family
            font.pixelSize: Style.font.subtitle
            font.bold: true
            anchors.verticalCenter: parent.verticalCenter
          }

          Rectangle {
            radius: height / 2
            color: Util.mix(Commons.Color.popups.background, Commons.Color.popups.text, 0.10)
            height: todayBadgeText.implicitHeight + Style.space(4)
            width: todayBadgeText.implicitWidth + Style.space(12)
            anchors.verticalCenter: parent.verticalCenter

            Text {
              id: todayBadgeText
              textFormat: Text.PlainText
              anchors.centerIn: parent
              text: strings.t("popup.today").arg(Model.formatCompact(root.todayTotalSeconds))
              color: Commons.Color.popups.text
              font.family: Style.font.family
              font.pixelSize: Math.max(10, Style.font.baseSize - 2)
              opacity: 0.85
            }
          }
        }

        Rectangle {
          id: dayMenuToggleBtn
          anchors.right: fullscreenBtn.left
          anchors.rightMargin: Style.space(6)
          anchors.verticalCenter: parent.verticalCenter
          height: Style.space(22)
          width: dayMenuToggleRow.implicitWidth + Style.space(16)
          radius: height / 2
          color: root.dayMenuOpen
            ? Util.mix(Commons.Color.popups.background, Model.SLEEP_COLOR, 0.28)
            : (dayMenuToggleMouse.containsMouse
              ? Util.mix(Commons.Color.popups.background, Model.SLEEP_COLOR, 0.20)
              : Util.mix(Commons.Color.popups.background, Model.SLEEP_COLOR, 0.12))
          border.width: 1
          border.color: root.dayMenuOpen
            ? Model.SLEEP_COLOR
            : Util.alpha(Model.SLEEP_COLOR, 0.65)

          Row {
            id: dayMenuToggleRow
            anchors.centerIn: parent
            spacing: Style.space(5)

            Text {
              textFormat: Text.PlainText
              text: "\u{F11D7}"
              color: Model.SLEEP_COLOR
              font.family: Style.font.family
              font.pixelSize: Math.max(10, Style.font.baseSize - 2)
              anchors.verticalCenter: parent.verticalCenter
            }

            Text {
              textFormat: Text.PlainText
              text: strings.t("day.menu.button") + (root.dayMenuOpen ? " \u25B4" : " \u25BE")
              color: Commons.Color.popups.text
              font.family: Style.font.family
              font.pixelSize: Math.max(9, Style.font.baseSize - 2)
              font.bold: true
              anchors.verticalCenter: parent.verticalCenter
            }
          }

          MouseArea {
            id: dayMenuToggleMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: {
              var dk = root.selectedDateKey !== "" ? root.selectedDateKey : root.activeDate
              if (root.dayMenuOpen) {
                root.closeDayMenu()
              } else {
                root.openDayMenu(dk)
                Qt.callLater(function() {
                  if (popupScroll.contentHeight > popupScroll.height) {
                    popupScroll.contentY = Math.max(0, Math.min(dayMenuCard.y - Style.space(8), popupScroll.contentHeight - popupScroll.height))
                  }
                })
              }
            }
          }
        }

        Rectangle {
          id: fullscreenBtn
          anchors.right: closeBtn.left
          anchors.rightMargin: Style.space(4)
          anchors.verticalCenter: parent.verticalCenter
          width: Style.space(22)
          height: Style.space(22)
          radius: height / 2
          color: root.fullscreenMode
            ? Util.mix(Commons.Color.popups.background, Commons.Color.accent, 0.22)
            : (fsMouse.containsMouse
              ? Util.mix(Commons.Color.popups.background, Commons.Color.popups.text, 0.16)
              : "transparent")

          Text {
            textFormat: Text.PlainText
            anchors.centerIn: parent
            text: root.fullscreenMode ? "\u{F0294}" : "\u{F0293}"
            color: root.fullscreenMode ? Commons.Color.accent : Commons.Color.popups.text
            font.family: Style.font.family
            font.pixelSize: Style.font.body
            opacity: root.fullscreenMode || fsMouse.containsMouse ? 1 : 0.7
          }

          MouseArea {
            id: fsMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: root.toggleFullscreenMode()
          }
        }

        Rectangle {
          id: closeBtn
          anchors.right: parent.right
          anchors.verticalCenter: parent.verticalCenter
          width: Style.space(22)
          height: Style.space(22)
          radius: height / 2
          color: closeMouse.containsMouse
            ? Util.mix(Commons.Color.popups.background, Commons.Color.popups.text, 0.16)
            : "transparent"

          Text {
            textFormat: Text.PlainText
            anchors.centerIn: parent
            text: "\u{F0156}"
            color: Commons.Color.popups.text
            font.family: Style.font.family
            font.pixelSize: Style.font.body
            opacity: closeMouse.containsMouse ? 1 : 0.7
          }

          MouseArea {
            id: closeMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: root.close()
          }
        }
      }

      // Filter pills (wraps cleanly for custom blocks) + "+ Nuevo" button
      Flow {
        id: filterRow
        visible: !root.mementoOpen && !root.kanbanOpen && !(root.fullscreenMode && root.dayMenuOpen)
        width: parent.width
        spacing: Style.space(6)

        Repeater {
          model: root.filterModel

          delegate: Rectangle {
            id: filterPill
            required property string modelData
            readonly property bool selected: root.historyFilter === modelData
            readonly property bool isMode: modelData !== "all"
            readonly property var meta: isMode ? Model.modeInfo(modelData, root.blocks) : null
            readonly property color accentCol: isMode ? meta.color : Model.ALL_HEAT_COLOR
            readonly property color selectedInk: isMode ? meta.ink : "#052E16"

            radius: height / 2
            height: Style.space(22)
            width: filterContent.implicitWidth + Style.space(16)
            color: selected ? accentCol
              : (filterMouse.containsMouse
                ? Util.mix(Commons.Color.popups.background, Commons.Color.popups.text, 0.14)
                : Util.mix(Commons.Color.popups.background, Commons.Color.popups.text, 0.07))
            border.width: 1
            border.color: selected ? accentCol : Util.alpha(Commons.Color.popups.text, 0.14)

            Behavior on color {
              ColorAnimation { duration: Style.duration(140); easing.type: Easing.OutCubic }
            }

            Row {
              id: filterContent
              anchors.centerIn: parent
              spacing: Style.space(5)

              Rectangle {
                visible: filterPill.isMode && !filterPill.selected
                width: Style.space(6)
                height: Style.space(6)
                radius: 3
                color: filterPill.accentCol
                anchors.verticalCenter: parent.verticalCenter
              }

              Text {
                textFormat: Text.PlainText
                text: filterPill.isMode ? filterPill.meta.label : strings.t("filter.all")
                color: filterPill.selected ? filterPill.selectedInk : Commons.Color.popups.text
                font.family: Style.font.family
                font.pixelSize: Math.max(9, Style.font.baseSize - 2)
                font.bold: filterPill.selected
                anchors.verticalCenter: parent.verticalCenter
              }
            }

            MouseArea {
              id: filterMouse
              anchors.fill: parent
              hoverEnabled: true
              cursorShape: Qt.PointingHandCursor
              onClicked: root.historyFilter = filterPill.modelData
            }
          }
        }

        // "+ Nuevo" pill button
        Rectangle {
          id: addTriggerBtn
          radius: height / 2
          height: Style.space(22)
          width: addTriggerText.implicitWidth + Style.space(16)
          color: root.effectiveAdding
            ? Util.mix(Commons.Color.popups.background, Commons.Color.accent, 0.28)
            : (addTriggerMouse.containsMouse
              ? Util.mix(Commons.Color.popups.background, Commons.Color.accent, 0.20)
              : Util.mix(Commons.Color.popups.background, Commons.Color.accent, 0.12))
          border.width: 1
          border.color: root.effectiveAdding
            ? Commons.Color.accent
            : Util.alpha(Commons.Color.accent, 0.65)

          Text {
            id: addTriggerText
            textFormat: Text.PlainText
            anchors.centerIn: parent
            text: "+ " + strings.t("popup.add.button")
            color: Commons.Color.popups.text
            font.family: Style.font.family
            font.pixelSize: Math.max(9, Style.font.baseSize - 2)
            font.bold: true
          }

          MouseArea {
            id: addTriggerMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: {
              if (root.addingBlock) root.cancelAddBlock()
              else root.openAddBlockForm()
            }
          }
        }
      }

      // Inline "New block" creation form
      Rectangle {
        id: addFormCard
        visible: root.effectiveAdding && !root.mementoOpen && !root.kanbanOpen
        width: parent.width
        radius: Style.space(8)
        color: Util.mix(Commons.Color.popups.background, Commons.Color.popups.text, 0.06)
        border.width: 1
        border.color: Util.alpha(Commons.Color.popups.text, 0.16)
        implicitHeight: addFormCol.implicitHeight + Style.space(20)

        Column {
          id: addFormCol
          x: Style.space(12)
          y: Style.space(10)
          width: parent.width - Style.space(24)
          spacing: Style.space(10)

          // Form header + live capsule preview
          Item {
            width: parent.width
            height: Math.max(addFormTitle.implicitHeight, previewOuter.height)

            Text {
              id: addFormTitle
              textFormat: Text.PlainText
              anchors.left: parent.left
              anchors.verticalCenter: parent.verticalCenter
              text: strings.t("popup.add.title")
              color: Commons.Color.popups.text
              font.family: Style.font.family
              font.pixelSize: Math.max(10, Style.font.baseSize - 1)
              font.bold: true
            }

            // Live double-capsule preview of the new block
            Rectangle {
              id: previewOuter
              anchors.right: parent.right
              anchors.verticalCenter: parent.verticalCenter
              height: Style.space(20)
              width: Math.max(Style.space(72), Math.min(Style.space(128), previewInnerText.implicitWidth + Style.space(24)))
              radius: height / 2
              color: "transparent"
              border.width: 1
              border.color: Util.alpha(Commons.Color.popups.text, 0.80)

              Rectangle {
                anchors.fill: parent
                anchors.margins: 3
                radius: height / 2
                color: root.draftPreviewColor

                Text {
                  id: previewInnerText
                  textFormat: Text.PlainText
                  anchors.centerIn: parent
                  width: Math.max(0, parent.width - Style.space(10))
                  horizontalAlignment: Text.AlignHCenter
                  elide: Text.ElideRight
                  text: Model.normalizeBlockLabel(root.newBlockName) !== ""
                    ? Model.normalizeBlockLabel(root.newBlockName).toUpperCase()
                    : strings.t("popup.add.preview")
                  color: root.draftPreviewInk
                  font.family: Style.font.family
                  font.pixelSize: Math.max(9, Style.font.baseSize - 3)
                  font.bold: true
                  font.letterSpacing: 0.6
                }
              }
            }
          }

          // Name input row
          Row {
            width: parent.width
            spacing: Style.space(8)

            Text {
              textFormat: Text.PlainText
              width: Style.space(52)
              text: strings.t("popup.add.name")
              color: Commons.Color.popups.text
              opacity: 0.78
              font.family: Style.font.family
              font.pixelSize: Math.max(10, Style.font.baseSize - 2)
              anchors.verticalCenter: parent.verticalCenter
            }

            Rectangle {
              width: parent.width - Style.space(60)
              height: Style.space(26)
              radius: Style.space(6)
              color: Commons.Color.popups.background
              border.width: 1
              border.color: blockNameInput.activeFocus
                ? Commons.Color.accent
                : Util.alpha(Commons.Color.popups.text, 0.22)

              Text {
                textFormat: Text.PlainText
                anchors.verticalCenter: parent.verticalCenter
                anchors.left: parent.left
                anchors.leftMargin: Style.space(8)
                visible: blockNameInput.text === ""
                text: strings.t("popup.add.namePlaceholder")
                color: Commons.Color.popups.text
                opacity: 0.38
                font.family: Style.font.family
                font.pixelSize: Math.max(10, Style.font.baseSize - 2)
              }

              TextInput {
                id: blockNameInput
                anchors.fill: parent
                anchors.leftMargin: Style.space(8)
                anchors.rightMargin: Style.space(8)
                verticalAlignment: TextInput.AlignVCenter
                color: Commons.Color.popups.text
                selectionColor: Util.alpha(Commons.Color.accent, 0.45)
                selectedTextColor: Commons.Color.popups.text
                font.family: Style.font.family
                font.pixelSize: Math.max(10, Style.font.baseSize - 2)
                maximumLength: Model.MAX_LABEL_LEN
                clip: true
                text: root.newBlockName
                onTextEdited: {
                  root.newBlockName = text
                  if (root.newBlockError === "name" || root.newBlockError === "duplicate") root.newBlockError = ""
                }
                onAccepted: root.submitNewBlock()
                Keys.onEscapePressed: root.cancelAddBlock()
              }
            }
          }

          // Color swatches + custom hex input row
          Row {
            width: parent.width
            spacing: Style.space(8)

            Text {
              textFormat: Text.PlainText
              width: Style.space(52)
              text: strings.t("popup.add.color")
              color: Commons.Color.popups.text
              opacity: 0.78
              font.family: Style.font.family
              font.pixelSize: Math.max(10, Style.font.baseSize - 2)
              anchors.verticalCenter: parent.verticalCenter
            }

            Column {
              width: parent.width - Style.space(60)
              spacing: Style.space(6)

              // Preset color dots
              Flow {
                width: parent.width
                spacing: Style.space(6)

                Repeater {
                  model: Model.COLOR_PRESETS

                  delegate: Rectangle {
                    id: swatch
                    required property string modelData
                    readonly property bool selected: root.normalizedDraftColor === modelData
                    width: Style.space(18)
                    height: Style.space(18)
                    radius: height / 2
                    color: modelData
                    border.width: selected ? 2 : 1
                    border.color: selected
                      ? Commons.Color.popups.text
                      : Util.alpha(Commons.Color.popups.text, 0.25)

                    MouseArea {
                      anchors.fill: parent
                      cursorShape: Qt.PointingHandCursor
                      onClicked: {
                        root.newBlockColor = swatch.modelData
                        hexColorInput.text = swatch.modelData
                        if (root.newBlockError === "color") root.newBlockError = ""
                      }
                    }
                  }
                }
              }

              // Custom hex input
              Row {
                spacing: Style.space(6)

                Rectangle {
                  width: Style.space(96)
                  height: Style.space(24)
                  radius: Style.space(6)
                  color: Commons.Color.popups.background
                  border.width: 1
                  border.color: hexColorInput.activeFocus
                    ? Commons.Color.accent
                    : (root.newBlockError === "color"
                      ? Commons.Color.urgent
                      : Util.alpha(Commons.Color.popups.text, 0.22))

                  TextInput {
                    id: hexColorInput
                    anchors.fill: parent
                    anchors.leftMargin: Style.space(8)
                    anchors.rightMargin: Style.space(8)
                    verticalAlignment: TextInput.AlignVCenter
                    color: Commons.Color.popups.text
                    selectionColor: Util.alpha(Commons.Color.accent, 0.45)
                    selectedTextColor: Commons.Color.popups.text
                    font.family: Style.font.family
                    font.pixelSize: Math.max(10, Style.font.baseSize - 2)
                    maximumLength: 7
                    text: root.newBlockColor
                    onTextEdited: {
                      root.newBlockColor = text
                      if (root.newBlockError === "color" && Model.normalizeHexColor(text) !== "") {
                        root.newBlockError = ""
                      }
                    }
                    onAccepted: root.submitNewBlock()
                    Keys.onEscapePressed: root.cancelAddBlock()
                  }
                }

                Rectangle {
                  width: Style.space(18)
                  height: Style.space(18)
                  radius: Style.space(4)
                  color: root.normalizedDraftColor !== "" ? root.normalizedDraftColor : "transparent"
                  border.width: 1
                  border.color: Util.alpha(Commons.Color.popups.text, 0.25)
                  anchors.verticalCenter: parent.verticalCenter
                }
              }
            }
          }

          // Validation error (if any)
          Text {
            textFormat: Text.PlainText
            visible: root.newBlockError !== ""
            width: parent.width
            wrapMode: Text.Wrap
            text: root.newBlockError !== "" ? strings.t("popup.add.error." + root.newBlockError) : ""
            color: Commons.Color.urgent
            font.family: Style.font.family
            font.pixelSize: Math.max(9, Style.font.baseSize - 2)
          }

          // Action buttons
          Row {
            anchors.right: parent.right
            spacing: Style.space(6)

            Rectangle {
              height: Style.space(24)
              width: cancelBtnText.implicitWidth + Style.space(18)
              radius: Style.space(6)
              color: cancelMouse.containsMouse
                ? Util.mix(Commons.Color.popups.background, Commons.Color.popups.text, 0.14)
                : "transparent"
              border.width: 1
              border.color: Util.alpha(Commons.Color.popups.text, 0.20)

              Text {
                id: cancelBtnText
                textFormat: Text.PlainText
                anchors.centerIn: parent
                text: strings.t("popup.add.cancel")
                color: Commons.Color.popups.text
                font.family: Style.font.family
                font.pixelSize: Math.max(9, Style.font.baseSize - 2)
              }

              MouseArea {
                id: cancelMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: root.cancelAddBlock()
              }
            }

            Rectangle {
              height: Style.space(24)
              width: saveBtnText.implicitWidth + Style.space(20)
              radius: Style.space(6)
              color: root.draftPreviewColor
              opacity: saveMouse.containsMouse ? 0.90 : 1.0

              Text {
                id: saveBtnText
                textFormat: Text.PlainText
                anchors.centerIn: parent
                text: strings.t("popup.add.save")
                color: root.draftPreviewInk
                font.family: Style.font.family
                font.pixelSize: Math.max(9, Style.font.baseSize - 2)
                font.bold: true
              }

              MouseArea {
                id: saveMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: root.submitNewBlock()
              }
            }
          }
        }
      }

      // Heatmap container (Section 0 for Tab keyboard navigation)
      Rectangle {
        visible: !root.mementoOpen && !root.kanbanOpen && !(root.fullscreenMode && root.dayMenuOpen)
        width: parent.width
        radius: Style.space(8)
        color: Util.mix(Commons.Color.popups.background, Commons.Color.popups.text, 0.04)
        border.width: (root.focusedSection === 0 || root.heatmapCursorActive) ? 2 : 1
        border.color: root.heatmapCursorActive
          ? root.heatBaseColor
          : (root.focusedSection === 0
            ? Commons.Color.accent
            : Util.alpha(Commons.Color.popups.text, 0.10))
        implicitHeight: heatmapInner.implicitHeight + Style.space(20)

        Column {
          id: heatmapInner
          x: Style.space(10)
          y: Style.space(10)
          width: parent.width - Style.space(20)
          spacing: Style.space(5)

          // Month labels row
          Item {
            width: parent.width
            height: Style.space(14)

            Row {
              x: popup.dayLabelWidth + Style.space(4)
              spacing: popup.cellGap

              Repeater {
                model: root.heatmapData.weeks

                delegate: Item {
                  required property var modelData
                  width: popup.cellSize
                  height: Style.space(14)

                  Text {
                    textFormat: Text.PlainText
                    visible: modelData.monthIndex >= 0
                    text: modelData.monthIndex >= 0
                      ? root.localeObj.monthName(modelData.monthIndex, Locale.ShortFormat)
                      : ""
                    color: Commons.Color.popups.text
                    opacity: 0.60
                    font.family: Style.font.family
                    font.pixelSize: Math.max(9, Style.font.baseSize - 3)
                  }
                }
              }
            }
          }

          // Weekday labels + 26-week grid
          Row {
            spacing: Style.space(4)

            Column {
              width: popup.dayLabelWidth
              spacing: popup.cellGap

              Repeater {
                model: 7

                delegate: Item {
                  required property int index
                  width: popup.dayLabelWidth
                  height: popup.cellSize

                  Text {
                    textFormat: Text.PlainText
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    text: index === 0 ? strings.t("weekday.mon")
                      : (index === 2 ? strings.t("weekday.wed")
                        : (index === 4 ? strings.t("weekday.fri") : ""))
                    color: Commons.Color.popups.text
                    opacity: 0.55
                    font.family: Style.font.family
                    font.pixelSize: Math.max(8, Style.font.baseSize - 3)
                  }
                }
              }
            }

            Row {
              spacing: popup.cellGap

              Repeater {
                model: root.heatmapData.weeks

                delegate: Column {
                  required property var modelData
                  spacing: popup.cellGap

                  Repeater {
                    model: modelData.days

                    delegate: Rectangle {
                      id: cellRect
                      required property var modelData
                      readonly property bool isSelected: root.detailDateKey === modelData.key && !modelData.isFuture
                      width: popup.cellSize
                      height: popup.cellSize
                      radius: Style.space(2)
                      visible: !modelData.isFuture
                      opacity: modelData.isFuture ? 0 : 1
                      color: root.heatColor(modelData.level, root.heatBaseColor)
                      border.width: isSelected ? 1.5 : (modelData.isToday ? 1 : 0)
                      border.color: isSelected
                        ? Commons.Color.popups.text
                        : Util.alpha(Commons.Color.popups.text, 0.55)

                      // Tiny corner dot indicating note or sleep logged
                      Rectangle {
                        visible: cellRect.modelData.hasMeta
                        anchors.right: parent.right
                        anchors.bottom: parent.bottom
                        anchors.rightMargin: 1
                        anchors.bottomMargin: 1
                        width: 3
                        height: 3
                        radius: 1.5
                        color: Model.SLEEP_COLOR
                      }

                      MouseArea {
                        anchors.fill: parent
                        enabled: !cellRect.modelData.isFuture
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onEntered: {
                          if (!root.heatmapCursorActive) root.hoveredDateKey = cellRect.modelData.key
                        }
                        onExited: {
                          if (root.hoveredDateKey === cellRect.modelData.key) {
                            root.hoveredDateKey = ""
                          }
                        }
                        onClicked: root.openDayMenu(cellRect.modelData.key)
                      }
                    }
                  }
                }
              }
            }
          }

          // Stats + Legend footer
          Item {
            width: parent.width
            height: Math.max(statsText.implicitHeight, legendRow.implicitHeight) + Style.space(4)

            Text {
              id: statsText
              textFormat: Text.PlainText
              anchors.left: parent.left
              anchors.bottom: parent.bottom
              text: strings.tn("popup.stats.streak", root.heatmapData.streak).arg(Commons.I18n.formatNumber(root.heatmapData.streak))
                + " · "
                + strings.tn("popup.stats.active", root.heatmapData.activeDays).arg(Commons.I18n.formatNumber(root.heatmapData.activeDays))
                + " · "
                + strings.t("popup.stats.total").arg(Model.formatCompact(root.heatmapData.totalSeconds))
              color: Commons.Color.popups.text
              opacity: 0.65
              font.family: Style.font.family
              font.pixelSize: Math.max(9, Style.font.baseSize - 3)
            }

            Row {
              id: legendRow
              anchors.right: parent.right
              anchors.bottom: parent.bottom
              spacing: Style.space(3)

              Text {
                textFormat: Text.PlainText
                text: strings.t("popup.less")
                color: Commons.Color.popups.text
                opacity: 0.55
                font.family: Style.font.family
                font.pixelSize: Math.max(9, Style.font.baseSize - 3)
                anchors.verticalCenter: parent.verticalCenter
              }

              Repeater {
                model: [0, 1, 2, 3, 4]

                delegate: Rectangle {
                  required property int modelData
                  width: Style.space(10)
                  height: Style.space(10)
                  radius: Style.space(2)
                  color: root.heatColor(modelData, root.heatBaseColor)
                  anchors.verticalCenter: parent.verticalCenter
                }
              }

              Text {
                textFormat: Text.PlainText
                text: strings.t("popup.more")
                color: Commons.Color.popups.text
                opacity: 0.55
                font.family: Style.font.family
                font.pixelSize: Math.max(9, Style.font.baseSize - 3)
                anchors.verticalCenter: parent.verticalCenter
              }
            }
          }
        }
      }

      // Interactive day menu (notes + hours slept + pressable clock picker)
      Rectangle {
        id: dayMenuCard
        visible: root.dayMenuOpen && !root.mementoOpen && !root.kanbanOpen
        opacity: root.dayMenuOpen && !root.mementoOpen && !root.kanbanOpen ? 1 : 0
        scale: root.dayMenuOpen && !root.mementoOpen && !root.kanbanOpen ? 1 : 0.97
        width: parent.width
        radius: Style.space(8)
        color: Util.mix(Commons.Color.popups.background, Commons.Color.popups.text, 0.06)
        border.width: 1
        border.color: Util.alpha(Model.SLEEP_COLOR, 0.42)
        implicitHeight: dayMenuCol.implicitHeight + Style.space(20)

        Item {
          id: dayMenuKeyTarget
          focus: root.dayMenuOpen && !root.mementoOpen && !root.kanbanOpen && !dayNoteInput.activeFocus
          Keys.onEscapePressed: {
            if (root.sleepClockOpen) root.sleepClockOpen = false
            else if (root.addHoursOpen) { root.addHoursOpen = false; root.addHoursRangeOpen = false }
            else { root.closeDayMenu(); root.focusMainKeys() }
          }
        }

        Behavior on opacity { NumberAnimation { duration: Style.duration(180); easing.type: Easing.OutCubic } }
        Behavior on scale {
          NumberAnimation { duration: Style.duration(180); easing.type: Easing.Bezier; easing.bezierCurve: Style.easeOut }
        }

        Column {
          id: dayMenuCol
          x: Style.space(12)
          y: Style.space(10)
          width: parent.width - Style.space(24)
          spacing: Style.space(10)

          // Drawer header
          Item {
            width: parent.width
            height: Math.max(dayMenuTitle.implicitHeight, dayMenuClose.height)

            Row {
              id: dayMenuTitle
              anchors.left: parent.left
              anchors.verticalCenter: parent.verticalCenter
              spacing: Style.space(6)

              Text {
                textFormat: Text.PlainText
                text: "\u{F11D7}"
                color: Model.SLEEP_COLOR
                font.family: Style.font.family
                font.pixelSize: Style.font.body
                anchors.verticalCenter: parent.verticalCenter
              }

              Text {
                textFormat: Text.PlainText
                text: root.selectedDayDateLabel
                color: Commons.Color.popups.text
                font.family: Style.font.family
                font.pixelSize: Math.max(10, Style.font.baseSize - 1)
                font.bold: true
                anchors.verticalCenter: parent.verticalCenter
              }
            }

            Rectangle {
              id: dayMenuClose
              anchors.right: parent.right
              anchors.verticalCenter: parent.verticalCenter
              width: Style.space(20)
              height: Style.space(20)
              radius: height / 2
              color: dayCloseMouse.containsMouse
                ? Util.mix(Commons.Color.popups.background, Commons.Color.popups.text, 0.16)
                : "transparent"

              Text {
                textFormat: Text.PlainText
                anchors.centerIn: parent
                text: "\u{F0156}"
                color: Commons.Color.popups.text
                font.family: Style.font.family
                font.pixelSize: Math.max(9, Style.font.baseSize - 2)
                opacity: dayCloseMouse.containsMouse ? 1 : 0.65
              }

              MouseArea {
                id: dayCloseMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: root.closeDayMenu()
              }
            }
          }

          // 24h circular day ring (00:00 top, clockwise to 23:59, sleep in purple)
          DayRing {
            id: dayRing
            width: parent.width
            expanded: root.fullscreenMode
            dayEntry: root.activeDayEntry
            daySegments: root.activeDaySegments
            blocks: root.blocks
            sleepStart: root.activeDayMeta.sleepStart
            sleepEnd: root.activeDayMeta.sleepEnd
            sleepColor: Model.SLEEP_COLOR
            addButtonLabel: strings.t("day.addHours.button").arg(root.targetAddModeMeta.label)
            addButtonColor: root.targetAddModeMeta.color
            addActive: root.addHoursOpen
            catalog: strings
            onAddHoursClicked: root.openAddHoursPanel()
          }

          // Inline "Add hours" panel (quick buttons + optional exact clock range)
          Rectangle {
            id: addHoursCard
            visible: root.addHoursOpen
            width: parent.width
            radius: Style.space(6)
            color: Util.mix(Commons.Color.popups.background, root.addHoursModeMeta.color, 0.08)
            border.width: 1
            border.color: Util.alpha(root.addHoursModeMeta.color, 0.40)
            implicitHeight: addHoursCol.implicitHeight + Style.space(16)

            Column {
              id: addHoursCol
              x: Style.space(10)
              y: Style.space(8)
              width: parent.width - Style.space(20)
              spacing: Style.space(8)

              Item {
                width: parent.width
                height: addHoursTitleText.implicitHeight

                Text {
                  id: addHoursTitleText
                  textFormat: Text.PlainText
                  anchors.left: parent.left
                  text: strings.t("day.addHours.title").arg(root.addHoursModeMeta.label)
                  color: Commons.Color.popups.text
                  font.family: Style.font.family
                  font.pixelSize: Math.max(9, Style.font.baseSize - 2)
                  font.bold: true
                }

                Text {
                  textFormat: Text.PlainText
                  anchors.right: parent.right
                  text: strings.t("day.addHours.done")
                  color: root.addHoursModeMeta.color
                  font.family: Style.font.family
                  font.pixelSize: Math.max(9, Style.font.baseSize - 2)
                  font.bold: true

                  MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                      root.addHoursOpen = false
                      root.addHoursRangeOpen = false
                    }
                  }
                }
              }

              // Mode selector pills
              Flow {
                width: parent.width
                spacing: Style.space(5)

                Repeater {
                  model: root.blocks

                  delegate: Rectangle {
                    id: ahModePill
                    required property var modelData
                    readonly property bool sel: root.addHoursMode === modelData.id
                    height: Style.space(20)
                    radius: height / 2
                    width: ahModeTxt.implicitWidth + Style.space(14)
                    color: sel ? modelData.color : Util.mix(Commons.Color.popups.background, Commons.Color.popups.text, 0.08)
                    border.width: 1
                    border.color: sel ? modelData.color : Util.alpha(Commons.Color.popups.text, 0.16)

                    Text {
                      id: ahModeTxt
                      textFormat: Text.PlainText
                      anchors.centerIn: parent
                      text: ahModePill.modelData.label
                      color: ahModePill.sel ? ahModePill.modelData.ink : Commons.Color.popups.text
                      font.family: Style.font.family
                      font.pixelSize: Math.max(8, Style.font.baseSize - 3)
                      font.bold: ahModePill.sel
                    }

                    MouseArea {
                      anchors.fill: parent
                      cursorShape: Qt.PointingHandCursor
                      onClicked: root.addHoursMode = ahModePill.modelData.id
                    }
                  }
                }
              }

              // Quick add chips (+15m, +30m, +1h, +2h) + exact clock toggle
              Flow {
                width: parent.width
                spacing: Style.space(6)

                Repeater {
                  model: [
                    { label: "+15m", mins: 15 },
                    { label: "+30m", mins: 30 },
                    { label: "+1h",  mins: 60 },
                    { label: "+2h",  mins: 120 }
                  ]

                  delegate: Rectangle {
                    id: quickBtn
                    required property var modelData
                    height: Style.space(24)
                    width: quickTxt.implicitWidth + Style.space(16)
                    radius: Style.space(6)
                    color: quickMouse.containsMouse
                      ? Util.mix(Commons.Color.popups.background, root.addHoursModeMeta.color, 0.28)
                      : Util.mix(Commons.Color.popups.background, Commons.Color.popups.text, 0.10)
                    border.width: 1
                    border.color: Util.alpha(root.addHoursModeMeta.color, 0.45)

                    Text {
                      id: quickTxt
                      textFormat: Text.PlainText
                      anchors.centerIn: parent
                      text: quickBtn.modelData.label
                      color: Commons.Color.popups.text
                      font.family: Style.font.family
                      font.pixelSize: Math.max(9, Style.font.baseSize - 2)
                      font.bold: true
                    }

                    MouseArea {
                      id: quickMouse
                      anchors.fill: parent
                      hoverEnabled: true
                      cursorShape: Qt.PointingHandCursor
                      onClicked: {
                        var dk = root.selectedDateKey !== "" ? root.selectedDateKey : root.activeDate
                        root.addQuickMinutesToDay(dk, root.addHoursMode, quickBtn.modelData.mins)
                      }
                    }
                  }
                }

                // Exact clock range toggle button
                Rectangle {
                  height: Style.space(24)
                  width: rangeToggleTxt.implicitWidth + Style.space(14)
                  radius: Style.space(6)
                  color: root.addHoursRangeOpen
                    ? Util.mix(Commons.Color.popups.background, root.addHoursModeMeta.color, 0.25)
                    : "transparent"
                  border.width: 1
                  border.color: Util.alpha(Commons.Color.popups.text, 0.22)

                  Text {
                    id: rangeToggleTxt
                    textFormat: Text.PlainText
                    anchors.centerIn: parent
                    text: "\u{F0150} " + strings.t("day.addHours.range")
                    color: Commons.Color.popups.text
                    font.family: Style.font.family
                    font.pixelSize: Math.max(9, Style.font.baseSize - 3)
                  }

                  MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.addHoursRangeOpen = !root.addHoursRangeOpen
                  }
                }
              }

              // Optional exact range clock picker (reuses SleepClock!)
              SleepClock {
                id: addRangeClock
                visible: root.addHoursRangeOpen
                width: parent.width
                expanded: root.fullscreenMode
                sleepStart: root.addStartMin
                sleepEnd: root.addEndMin
                accentColor: root.addHoursModeMeta.color
                catalog: strings
                onTimesChanged: function(newStart, newEnd) {
                  if (newStart >= 0) root.addStartMin = newStart
                  if (newEnd >= 0) root.addEndMin = newEnd
                }
                onDoneClicked: {
                  var dk = root.selectedDateKey !== "" ? root.selectedDateKey : root.activeDate
                  root.addRangeToDay(dk, root.addHoursMode, root.addStartMin, root.addEndMin)
                }
              }
            }
          }

          // Subtle separator before note & sleep controls
          Rectangle {
            width: parent.width
            height: 1
            color: Util.alpha(Commons.Color.popups.text, 0.08)
          }

          // Note editor
          Column {
            width: parent.width
            spacing: Style.space(4)

            Item {
              width: parent.width
              height: noteLabelText.implicitHeight

              Text {
                id: noteLabelText
                textFormat: Text.PlainText
                anchors.left: parent.left
                text: strings.t("day.note.label")
                color: Commons.Color.popups.text
                opacity: 0.72
                font.family: Style.font.family
                font.pixelSize: Math.max(9, Style.font.baseSize - 2)
              }

              Text {
                textFormat: Text.PlainText
                anchors.right: parent.right
                text: root.draftNote.length + "/" + Model.MAX_NOTE_LEN
                color: Commons.Color.popups.text
                opacity: 0.42
                font.family: Style.font.family
                font.pixelSize: Math.max(8, Style.font.baseSize - 3)
              }
            }

            Rectangle {
              width: parent.width
              height: Math.max(Style.space(52), Math.min(Style.space(96), dayNoteInput.contentHeight + Style.space(14)))
              radius: Style.space(6)
              color: Commons.Color.popups.background
              border.width: 1
              border.color: dayNoteInput.activeFocus
                ? Model.SLEEP_COLOR
                : Util.alpha(Commons.Color.popups.text, 0.20)

              Text {
                textFormat: Text.PlainText
                visible: dayNoteInput.text === ""
                anchors.left: parent.left
                anchors.top: parent.top
                anchors.margins: Style.space(8)
                text: strings.t("day.note.placeholder")
                color: Commons.Color.popups.text
                opacity: 0.36
                font.family: Style.font.family
                font.pixelSize: Math.max(10, Style.font.baseSize - 2)
              }

              TextEdit {
                id: dayNoteInput
                anchors.fill: parent
                anchors.margins: Style.space(8)
                textFormat: TextEdit.PlainText
                wrapMode: TextEdit.Wrap
                color: Commons.Color.popups.text
                selectionColor: Util.alpha(Model.SLEEP_COLOR, 0.40)
                selectedTextColor: Commons.Color.popups.text
                font.family: Style.font.family
                font.pixelSize: Math.max(10, Style.font.baseSize - 2)
                clip: true
                onTextChanged: {
                  if (root.loadingNoteDraft) return
                  if (text.length > Model.MAX_NOTE_LEN) {
                    var cursor = cursorPosition
                    text = text.slice(0, Model.MAX_NOTE_LEN)
                    cursorPosition = Math.min(cursor, text.length)
                    return
                  }
                  root.draftNote = text
                  root.pendingNoteKey = root.selectedDateKey !== "" ? root.selectedDateKey : root.activeDate
                  noteSaveTimer.restart()
                }
                Keys.onEscapePressed: {
                  if (root.sleepClockOpen) root.sleepClockOpen = false
                  else root.closeDayMenu()
                }
              }
            }
          }

          // Sleep hours clickable row (expands pressable clock picker)
          Rectangle {
            id: sleepRowBtn
            width: parent.width
            height: Style.space(34)
            radius: Style.space(6)
            color: root.sleepClockOpen
              ? Util.mix(Commons.Color.popups.background, Model.SLEEP_COLOR, 0.22)
              : (sleepRowMouse.containsMouse
                ? Util.mix(Commons.Color.popups.background, Model.SLEEP_COLOR, 0.14)
                : Util.mix(Commons.Color.popups.background, Commons.Color.popups.text, 0.08))
            border.width: 1
            border.color: root.sleepClockOpen
              ? Model.SLEEP_COLOR
              : Util.alpha(Commons.Color.popups.text, 0.18)

            Row {
              anchors.left: parent.left
              anchors.leftMargin: Style.space(10)
              anchors.verticalCenter: parent.verticalCenter
              spacing: Style.space(7)

              Text {
                textFormat: Text.PlainText
                text: "\u{F0594}"
                color: Model.SLEEP_COLOR
                font.family: Style.font.family
                font.pixelSize: Style.font.body
                anchors.verticalCenter: parent.verticalCenter
              }

              Text {
                textFormat: Text.PlainText
                text: strings.t("day.sleep.label")
                color: Commons.Color.popups.text
                font.family: Style.font.family
                font.pixelSize: Math.max(10, Style.font.baseSize - 2)
                font.bold: true
                anchors.verticalCenter: parent.verticalCenter
              }
            }

            Row {
              anchors.right: parent.right
              anchors.rightMargin: Style.space(10)
              anchors.verticalCenter: parent.verticalCenter
              spacing: Style.space(8)

              Text {
                textFormat: Text.PlainText
                text: root.activeSleepDuration > 0
                  ? (Model.formatSleepDuration(root.activeSleepDuration) + " (" + Model.formatTimeOfDay(root.activeDayMeta.sleepStart) + " → " + Model.formatTimeOfDay(root.activeDayMeta.sleepEnd) + ")")
                  : (root.activeDayMeta.sleepStart >= 0 || root.activeDayMeta.sleepEnd >= 0
                    ? (Model.formatTimeOfDay(root.activeDayMeta.sleepStart) + " → " + Model.formatTimeOfDay(root.activeDayMeta.sleepEnd))
                    : strings.t("day.sleep.unset"))
                color: Commons.Color.popups.text
                opacity: root.activeSleepDuration > 0 ? 0.95 : 0.58
                font.family: Style.font.family
                font.pixelSize: Math.max(9, Style.font.baseSize - 2)
                anchors.verticalCenter: parent.verticalCenter
              }

              Text {
                textFormat: Text.PlainText
                text: "\u{F0150}"
                color: Model.SLEEP_COLOR
                font.family: Style.font.family
                font.pixelSize: Style.font.body
                anchors.verticalCenter: parent.verticalCenter
              }
            }

            MouseArea {
              id: sleepRowMouse
              anchors.fill: parent
              hoverEnabled: true
              cursorShape: Qt.PointingHandCursor
              onClicked: {
                root.sleepClockOpen = !root.sleepClockOpen
                if (root.sleepClockOpen) {
                  root.addHoursOpen = false
                  root.addHoursRangeOpen = false
                  sleepClock.activeTarget = "start"
                  sleepClock.dialStep = "hour"
                }
              }
            }
          }

          // Pressable 24h Sleep Clock Picker
          SleepClock {
            id: sleepClock
            visible: root.sleepClockOpen
            width: parent.width
            expanded: root.fullscreenMode
            sleepStart: root.activeDayMeta.sleepStart
            sleepEnd: root.activeDayMeta.sleepEnd
            accentColor: Model.SLEEP_COLOR
            catalog: strings
            onTimesChanged: function(newStart, newEnd) {
              var dk = root.selectedDateKey !== "" ? root.selectedDateKey : root.activeDate
              root.setDaySleep(dk, newStart, newEnd)
            }
            onDoneClicked: root.sleepClockOpen = false
          }
        }
      }

      // Fullscreen mini dashboard row: Year progress (~1/8) + Minimalist Kanban (~1/8)
      Row {
        id: miniCardsRow
        visible: root.fullscreenMode && !root.dayMenuOpen && !root.mementoOpen && !root.kanbanOpen
        width: parent.width
        spacing: Style.space(12)

        YearMiniCard {
          id: yearMiniCard
          width: (parent.width - Style.space(12)) / 2
          todayKey: root.activeDate
          catalog: strings
          focused: root.fullscreenMode && !root.dayMenuOpen && !root.mementoOpen && !root.kanbanOpen && root.focusedSection === 1
          onClicked: {
            root.mementoOpen = true
            root.scrollToTop()
          }
        }

        KanbanMiniCard {
          id: kanbanMiniCard
          width: (parent.width - Style.space(12)) / 2
          modeMeta: root.targetAddModeMeta
          kanbanMap: root.historyKanban
          catalog: strings
          focused: root.fullscreenMode && !root.dayMenuOpen && !root.mementoOpen && !root.kanbanOpen && root.focusedSection === 2
          onClicked: root.openKanbanView(root.targetAddModeId)
        }
      }

      // Selected / Hovered day breakdown + clickable mode cards (wrapping Flow)
      Column {
        visible: !root.mementoOpen && !root.kanbanOpen
        width: parent.width
        spacing: Style.space(8)

        Item {
          width: parent.width
          height: detailDateText.implicitHeight

          Text {
            id: detailDateText
            textFormat: Text.PlainText
            anchors.left: parent.left
            text: root.detailDateLabel
            color: Commons.Color.popups.text
            font.family: Style.font.family
            font.pixelSize: Math.max(10, Style.font.baseSize - 1)
            font.bold: true
          }

          Text {
            textFormat: Text.PlainText
            anchors.right: parent.right
            text: root.detailTotalSeconds > 0
              ? Model.formatCompact(root.detailTotalSeconds)
              : strings.t("popup.selected.empty")
            color: Commons.Color.popups.text
            opacity: root.detailTotalSeconds > 0 ? 0.90 : 0.50
            font.family: Style.font.family
            font.pixelSize: Math.max(10, Style.font.baseSize - 1)
          }
        }

        // Stacked proportional bar
        Rectangle {
          width: parent.width
          height: Style.space(7)
          radius: height / 2
          color: Util.mix(Commons.Color.popups.background, Commons.Color.popups.text, 0.09)
          clip: true

          Row {
            anchors.fill: parent
            visible: root.detailTotalSeconds > 0

            Repeater {
              model: root.blocks

              delegate: Rectangle {
                required property var modelData
                readonly property int secs: Model.clampSeconds(root.detailEntry[modelData.id])
                width: root.detailTotalSeconds > 0 ? parent.width * (secs / root.detailTotalSeconds) : 0
                height: parent.height
                color: modelData.color
                Behavior on width { NumberAnimation { duration: Style.duration(160); easing.type: Easing.OutCubic } }
              }
            }
          }
        }

        // Clickable mode summary chips (4 per row, wraps for custom blocks)
        Flow {
          id: chipsFlow
          width: parent.width
          spacing: Style.space(6)

          Repeater {
            model: root.blocks

            delegate: Rectangle {
              id: modeChip
              required property var modelData
              required property int index
              readonly property bool isCurrent: root.effectiveMode === modelData.id
              readonly property bool isKeyFocused: root.focusedSection === 3 && root.modeChipsCursorActive && root.modeChipCursorIndex === index
              readonly property int secs: Model.clampSeconds(root.detailEntry[modelData.id])

              width: Math.floor((chipsFlow.width - Style.space(18)) / 4)
              height: root.fullscreenMode ? Style.space(56) : Style.space(42)
              radius: Style.space(7)
              color: isCurrent
                ? Util.mix(Commons.Color.popups.background, modelData.color, 0.16)
                : (chipMouse.containsMouse
                  ? Util.mix(Commons.Color.popups.background, Commons.Color.popups.text, 0.10)
                  : Util.mix(Commons.Color.popups.background, Commons.Color.popups.text, 0.05))
              border.width: (isCurrent || isKeyFocused) ? 2 : 1
              border.color: isKeyFocused
                ? Commons.Color.popups.text
                : (isCurrent ? modelData.color : (root.focusedSection === 3 ? Util.alpha(Commons.Color.accent, 0.55) : Util.alpha(Commons.Color.popups.text, 0.10)))

              Behavior on color {
                ColorAnimation { duration: Style.duration(140); easing.type: Easing.OutCubic }
              }

              MouseArea {
                id: chipMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: root.switchMode(modeChip.modelData.id)
              }

              Column {
                anchors.centerIn: parent
                width: parent.width - Style.space(10)
                spacing: Style.space(2)

                Row {
                  anchors.horizontalCenter: parent.horizontalCenter
                  spacing: Style.space(4)

                  Rectangle {
                    width: Style.space(6)
                    height: Style.space(6)
                    radius: 3
                    color: modeChip.modelData.color
                    anchors.verticalCenter: parent.verticalCenter
                  }

                  Text {
                    textFormat: Text.PlainText
                    text: modeChip.modelData.label
                    color: Commons.Color.popups.text
                    font.family: Style.font.family
                    font.pixelSize: Math.max(9, Style.font.baseSize - 3)
                    font.bold: true
                    opacity: 0.80
                    elide: Text.ElideRight
                    width: Math.min(implicitWidth, modeChip.width - Style.space(28))
                    anchors.verticalCenter: parent.verticalCenter
                  }
                }

                Text {
                  textFormat: Text.PlainText
                  anchors.horizontalCenter: parent.horizontalCenter
                  text: Model.formatClock(modeChip.secs)
                  color: Commons.Color.popups.text
                  font.family: Style.font.family
                  font.pixelSize: Math.max(10, Style.font.baseSize - 1)
                }
              }

              // Small delete button for custom (non-builtin) blocks
              Rectangle {
                visible: !modeChip.modelData.builtin
                anchors.top: parent.top
                anchors.right: parent.right
                anchors.topMargin: Style.space(2)
                anchors.rightMargin: Style.space(2)
                width: Style.space(14)
                height: Style.space(14)
                radius: height / 2
                color: removeMouse.containsMouse
                  ? Util.alpha(Commons.Color.urgent, 0.25)
                  : "transparent"

                Text {
                  textFormat: Text.PlainText
                  anchors.centerIn: parent
                  text: "\u{F0156}"
                  color: removeMouse.containsMouse ? Commons.Color.urgent : Commons.Color.popups.text
                  opacity: removeMouse.containsMouse ? 1 : (chipMouse.containsMouse ? 0.65 : 0.25)
                  font.family: Style.font.family
                  font.pixelSize: Math.max(8, Style.font.baseSize - 4)
                }

                MouseArea {
                  id: removeMouse
                  anchors.fill: parent
                  hoverEnabled: true
                  cursorShape: Qt.PointingHandCursor
                  onClicked: root.deleteCustomBlock(modeChip.modelData.id)
                }
              }
            }
          }
        }

        // Compact keyboard navigation hint footer
        Text {
          textFormat: Text.PlainText
          visible: !root.dayMenuOpen
          width: parent.width
          horizontalAlignment: Text.AlignHCenter
          text: root.heatmapCursorActive
            ? strings.t("nav.gridHint")
            : strings.t("nav.hint")
          color: root.heatmapCursorActive ? root.heatBaseColor : Commons.Color.popups.text
          opacity: root.heatmapCursorActive ? 0.90 : 0.42
          font.family: Style.font.family
          font.pixelSize: Math.max(9, Style.font.baseSize - 3)
        }
      }
      }
    }
  }
}
