.pragma library

var DEFAULT_BLOCKS = [
  { id: "work",    label: "WORK",    color: "#38BDF8", ink: "#082032", builtin: true },
  { id: "study",   label: "STUDY",   color: "#E846B8", ink: "#FFFFFF", builtin: true },
  { id: "relax",   label: "RELAX",   color: "#4ADE80", ink: "#052E16", builtin: true },
  { id: "fitness", label: "FITNESS", color: "#FACC15", ink: "#2B1E00", builtin: true }
]

var COLOR_PRESETS = [
  "#38BDF8", // celeste
  "#E846B8", // fucsia
  "#4ADE80", // verde
  "#FACC15", // amarillo
  "#A78BFA", // violeta
  "#FB923C", // naranja
  "#F87171", // coral
  "#2DD4BF", // turquesa
  "#60A5FA", // azul
  "#F472B6"  // rosa
]

var ALL_HEAT_COLOR = "#39D353"
var SLEEP_COLOR = "#A855F7"
var MAX_DAYS = 400
var MAX_BLOCKS = 16
var MAX_SEGMENTS_PER_DAY = 120
var MAX_LABEL_LEN = 16
var MAX_NOTE_LEN = 500
var MAX_RAW_CHARS = 750000
var HEATMAP_WEEKS = 26

function defaultBlocks() {
  var out = []
  for (var i = 0; i < DEFAULT_BLOCKS.length; i++) {
    var b = DEFAULT_BLOCKS[i]
    out.push({ id: b.id, label: b.label, color: b.color, ink: b.ink, builtin: true })
  }
  return out
}

function isValidHexColor(str) {
  return typeof str === "string" && /^#[0-9A-Fa-f]{6}$/.test(str.trim())
}

function normalizeHexColor(raw) {
  if (typeof raw !== "string") return ""
  var s = raw.trim()
  if (s.charAt(0) === "#") s = s.slice(1)
  if (/^[0-9A-Fa-f]{3}$/.test(s)) {
    s = s.charAt(0) + s.charAt(0) + s.charAt(1) + s.charAt(1) + s.charAt(2) + s.charAt(2)
  }
  if (!/^[0-9A-Fa-f]{6}$/.test(s)) return ""
  return "#" + s.toUpperCase()
}

function contrastInk(hexColor) {
  var hex = normalizeHexColor(hexColor)
  if (!hex) return "#FFFFFF"
  var r = parseInt(hex.slice(1, 3), 16) / 255
  var g = parseInt(hex.slice(3, 5), 16) / 255
  var b = parseInt(hex.slice(5, 7), 16) / 255
  var lum = 0.299 * r + 0.587 * g + 0.114 * b
  return lum >= 0.56 ? "#0B1018" : "#FFFFFF"
}

function normalizeBlockLabel(raw) {
  if (typeof raw !== "string") return ""
  var s = raw.replace(/[\u0000-\u001F\u007F]/g, "").replace(/\s+/g, " ").trim()
  if (s.length > MAX_LABEL_LEN) s = s.slice(0, MAX_LABEL_LEN).trim()
  return s
}

function sanitizeNote(raw) {
  if (typeof raw !== "string") return ""
  var s = raw.replace(/\r\n?/g, "\n").replace(/[\u0000-\u0009\u000B-\u001F\u007F]/g, "")
  if (s.length > MAX_NOTE_LEN) s = s.slice(0, MAX_NOTE_LEN)
  return s
}

function clampMinutes(val) {
  if (val === undefined || val === null || val === "") return -1
  var n = Number(val)
  if (!isFinite(n) || n < 0 || n >= 1440) return -1
  return Math.floor(n)
}

function emptyMeta() {
  return { note: "", sleepStart: -1, sleepEnd: -1 }
}

function sanitizeMetaEntry(entry) {
  var out = emptyMeta()
  if (!entry || typeof entry !== "object") return out
  out.note = sanitizeNote(entry.note)
  out.sleepStart = clampMinutes(entry.sleepStart)
  out.sleepEnd = clampMinutes(entry.sleepEnd)
  return out
}

function hasMetaContent(entry) {
  if (!entry || typeof entry !== "object") return false
  var noteText = typeof entry.note === "string" ? entry.note.trim() : ""
  return noteText.length > 0 || clampMinutes(entry.sleepStart) >= 0 || clampMinutes(entry.sleepEnd) >= 0
}

function sleepDurationMinutes(startMin, endMin) {
  var s = clampMinutes(startMin)
  var e = clampMinutes(endMin)
  if (s < 0 || e < 0) return 0
  var diff = (e - s + 1440) % 1440
  return diff
}

function formatTimeOfDay(minutes) {
  var m = clampMinutes(minutes)
  if (m < 0) return "--:--"
  return pad2(Math.floor(m / 60)) + ":" + pad2(m % 60)
}

function formatSleepDuration(minutes) {
  var m = Math.max(0, Math.floor(Number(minutes) || 0))
  if (m <= 0) return "--"
  var h = Math.floor(m / 60)
  var rem = m % 60
  if (h > 0 && rem > 0) return h + "h " + rem + "m"
  if (h > 0) return h + "h"
  return rem + "m"
}

function isValidBlockId(id) {
  return typeof id === "string" && id !== "all" && /^[a-z0-9][a-z0-9_-]{0,31}$/.test(id)
}

function stripDiacritics(str) {
  var map = {
    "á": "a", "à": "a", "ä": "a", "â": "a", "ã": "a",
    "é": "e", "è": "e", "ë": "e", "ê": "e",
    "í": "i", "ì": "i", "ï": "i", "î": "i",
    "ó": "o", "ò": "o", "ö": "o", "ô": "o", "õ": "o",
    "ú": "u", "ù": "u", "ü": "u", "û": "u",
    "ñ": "n", "ç": "c"
  }
  var lower = String(str || "").toLowerCase()
  var out = ""
  for (var i = 0; i < lower.length; i++) {
    var ch = lower.charAt(i)
    out += map.hasOwnProperty(ch) ? map[ch] : ch
  }
  return out
}

function slugifyBlockId(label, existingIds) {
  var base = stripDiacritics(label)
    .replace(/[^a-z0-9]+/g, "-")
    .replace(/^-+|-+$/g, "")
  if (!base || base === "all") base = "block"
  if (base.length > 26) base = base.slice(0, 26).replace(/-+$/g, "")
  var used = {}
  if (Array.isArray(existingIds)) {
    for (var i = 0; i < existingIds.length; i++) used[existingIds[i]] = true
  }
  if (!used[base]) return base
  for (var n = 2; n < 200; n++) {
    var cand = base + "-" + n
    if (!used[cand]) return cand
  }
  return base + "-" + Date.now()
}

function sanitizeBlocks(rawBlocks) {
  var result = defaultBlocks()
  var seen = {}
  for (var i = 0; i < result.length; i++) seen[result[i].id] = true

  if (!Array.isArray(rawBlocks)) return result
  for (var j = 0; j < rawBlocks.length; j++) {
    if (result.length >= MAX_BLOCKS) break
    var item = rawBlocks[j]
    if (!item || typeof item !== "object") continue
    var id = typeof item.id === "string" ? item.id.trim().toLowerCase() : ""
    if (!isValidBlockId(id) || seen[id]) continue
    var label = normalizeBlockLabel(item.label)
    var color = normalizeHexColor(item.color)
    if (!label || !color) continue
    seen[id] = true
    result.push({
      id: id,
      label: label.toUpperCase(),
      color: color,
      ink: contrastInk(color),
      builtin: false
    })
  }
  return result
}

function blockIds(blocks) {
  var list = Array.isArray(blocks) && blocks.length > 0 ? blocks : DEFAULT_BLOCKS
  var out = []
  for (var i = 0; i < list.length; i++) out.push(list[i].id)
  return out
}

function isValidMode(id, blocks) {
  if (typeof id !== "string" || !id) return false
  var list = Array.isArray(blocks) && blocks.length > 0 ? blocks : DEFAULT_BLOCKS
  for (var i = 0; i < list.length; i++) {
    if (list[i].id === id) return true
  }
  return false
}

function modeInfo(id, blocks) {
  var list = Array.isArray(blocks) && blocks.length > 0 ? blocks : DEFAULT_BLOCKS
  for (var i = 0; i < list.length; i++) {
    if (list[i].id === id) return list[i]
  }
  return list[0]
}

function nextMode(id, step, blocks) {
  var list = Array.isArray(blocks) && blocks.length > 0 ? blocks : DEFAULT_BLOCKS
  var idx = 0
  for (var i = 0; i < list.length; i++) {
    if (list[i].id === id) { idx = i; break }
  }
  var n = list.length
  return list[((idx + step) % n + n) % n].id
}

function createBlock(rawLabel, rawColor, existingBlocks) {
  var list = sanitizeBlocks(existingBlocks)
  if (list.length >= MAX_BLOCKS) {
    return { ok: false, error: "max" }
  }
  var label = normalizeBlockLabel(rawLabel)
  if (!label) {
    return { ok: false, error: "name" }
  }
  var color = normalizeHexColor(rawColor)
  if (!color) {
    return { ok: false, error: "color" }
  }
  var upper = label.toUpperCase()
  for (var i = 0; i < list.length; i++) {
    if (list[i].label.toUpperCase() === upper) {
      return { ok: false, error: "duplicate" }
    }
  }
  var id = slugifyBlockId(label, blockIds(list))
  var block = {
    id: id,
    label: upper,
    color: color,
    ink: contrastInk(color),
    builtin: false
  }
  list.push(block)
  return { ok: true, block: block, blocks: list }
}

function removeBlock(blockId, existingBlocks) {
  var list = sanitizeBlocks(existingBlocks)
  var out = []
  var removed = false
  for (var i = 0; i < list.length; i++) {
    var b = list[i]
    if (b.id === blockId && !b.builtin) {
      removed = true
      continue
    }
    out.push(b)
  }
  return { removed: removed, blocks: out }
}

function pad2(n) {
  return n < 10 ? "0" + n : String(n)
}

function dateKey(dateObj) {
  var d = dateObj || new Date()
  return d.getFullYear() + "-" + pad2(d.getMonth() + 1) + "-" + pad2(d.getDate())
}

function parseDateKey(key) {
  if (typeof key !== "string" || !/^\d{4}-\d{2}-\d{2}$/.test(key)) return null
  var parts = key.split("-")
  var y = parseInt(parts[0], 10)
  var m = parseInt(parts[1], 10) - 1
  var d = parseInt(parts[2], 10)
  var dt = new Date(y, m, d, 12, 0, 0, 0)
  if (isNaN(dt.getTime())) return null
  if (dt.getFullYear() !== y || dt.getMonth() !== m || dt.getDate() !== d) return null
  return dt
}

function msUntilNextMidnight(nowObj) {
  var now = nowObj || new Date()
  var next = new Date(now.getFullYear(), now.getMonth(), now.getDate() + 1, 0, 0, 1, 0)
  return Math.max(1000, next.getTime() - now.getTime())
}

function nextDateKey(key) {
  var dt = parseDateKey(key)
  if (!dt) return key
  var nxt = new Date(dt.getFullYear(), dt.getMonth(), dt.getDate() + 1, 12, 0, 0, 0)
  return dateKey(nxt)
}

function clampSeconds(val) {
  var n = Number(val)
  if (!isFinite(n) || n < 0) return 0
  if (n > 86400) return 86400
  return Math.floor(n)
}

function emptyDay(blocks) {
  var ids = blockIds(blocks)
  var out = {}
  for (var i = 0; i < ids.length; i++) out[ids[i]] = 0
  return out
}

function cloneDay(entry, blocks) {
  var out = emptyDay(blocks)
  if (!entry || typeof entry !== "object") return out
  var count = 0
  for (var k in entry) {
    if (!entry.hasOwnProperty(k)) continue
    if (!isValidBlockId(k)) continue
    var sec = clampSeconds(entry[k])
    if (out.hasOwnProperty(k)) {
      out[k] = sec
    } else if (sec > 0 && count < MAX_BLOCKS * 2) {
      out[k] = sec
      count++
    }
  }
  return out
}

function dayTotal(entry) {
  if (!entry || typeof entry !== "object") return 0
  var sum = 0
  for (var k in entry) {
    if (!entry.hasOwnProperty(k)) continue
    if (!isValidBlockId(k)) continue
    sum += clampSeconds(entry[k])
  }
  return sum
}

function dayValue(entry, filter, blocks) {
  if (!entry || typeof entry !== "object") return 0
  if (filter && filter !== "all" && isValidBlockId(filter)) {
    return clampSeconds(entry[filter])
  }
  return dayTotal(entry)
}

function sanitizeMetaMap(rawMeta) {
  var meta = {}
  if (!rawMeta || typeof rawMeta !== "object" || Array.isArray(rawMeta)) return meta
  var keys = []
  for (var k in rawMeta) {
    if (!rawMeta.hasOwnProperty(k)) continue
    if (!parseDateKey(k)) continue
    keys.push(k)
  }
  keys.sort()
  if (keys.length > MAX_DAYS) {
    keys = keys.slice(keys.length - MAX_DAYS)
  }
  for (var i = 0; i < keys.length; i++) {
    var dk = keys[i]
    var entry = sanitizeMetaEntry(rawMeta[dk])
    if (hasMetaContent(entry)) {
      var compact = {}
      if (entry.note.trim().length > 0) compact.note = entry.note
      if (entry.sleepStart >= 0) compact.sleepStart = entry.sleepStart
      if (entry.sleepEnd >= 0) compact.sleepEnd = entry.sleepEnd
      meta[dk] = compact
    }
  }
  return meta
}

function secondsOfDay(dateObj) {
  var d = dateObj || new Date()
  return d.getHours() * 3600 + d.getMinutes() * 60 + d.getSeconds()
}

function clampDaySeconds(val) {
  var n = Number(val)
  if (!isFinite(n) || n < 0) return 0
  if (n > 86400) return 86400
  return Math.floor(n)
}

function sanitizeSegmentsList(rawList) {
  if (!Array.isArray(rawList)) return []
  var out = []
  for (var i = 0; i < rawList.length; i++) {
    var seg = rawList[i]
    if (!seg || typeof seg !== "object") continue
    var m = typeof seg.m === "string" ? seg.m.trim().toLowerCase() : ""
    if (!isValidBlockId(m)) continue
    var s = clampDaySeconds(seg.s)
    var e = clampDaySeconds(seg.e)
    if (e <= s) continue
    out.push({ m: m, s: s, e: e })
  }
  out.sort(function(a, b) { return a.s - b.s || a.e - b.e })
  if (out.length > MAX_SEGMENTS_PER_DAY) {
    out = out.slice(out.length - MAX_SEGMENTS_PER_DAY)
  }
  return out
}

function sanitizeSegmentsMap(rawMap) {
  var out = {}
  if (!rawMap || typeof rawMap !== "object" || Array.isArray(rawMap)) return out
  var keys = []
  for (var k in rawMap) {
    if (!rawMap.hasOwnProperty(k)) continue
    if (!parseDateKey(k)) continue
    keys.push(k)
  }
  keys.sort()
  if (keys.length > MAX_DAYS) {
    keys = keys.slice(keys.length - MAX_DAYS)
  }
  for (var i = 0; i < keys.length; i++) {
    var dk = keys[i]
    var list = sanitizeSegmentsList(rawMap[dk])
    if (list.length > 0) out[dk] = list
  }
  return out
}

function appendSegment(segmentsMap, dateKeyStr, modeId, startSec, endSec) {
  var copy = {}
  if (segmentsMap && typeof segmentsMap === "object") {
    for (var k in segmentsMap) {
      if (segmentsMap.hasOwnProperty(k)) {
        copy[k] = sanitizeSegmentsList(segmentsMap[k])
      }
    }
  }
  if (!parseDateKey(dateKeyStr) || !isValidBlockId(modeId)) return copy
  var s = clampDaySeconds(startSec)
  var e = clampDaySeconds(endSec)
  if (e <= s) return copy
  var arr = copy[dateKeyStr] ? copy[dateKeyStr].slice() : []
  if (arr.length > 0) {
    var last = arr[arr.length - 1]
    if (last.m === modeId && s >= last.s && s <= last.e + 5) {
      arr[arr.length - 1] = { m: modeId, s: last.s, e: Math.max(last.e, e) }
      copy[dateKeyStr] = arr
      return copy
    }
  }
  arr.push({ m: modeId, s: s, e: e })
  if (arr.length > MAX_SEGMENTS_PER_DAY) {
    arr = arr.slice(arr.length - MAX_SEGMENTS_PER_DAY)
  }
  copy[dateKeyStr] = arr
  return copy
}

function buildRingArcs(dayEntry, daySegments, sleepStart, sleepEnd, blocks, sleepColorHex) {
  var arcs = []
  var sleepCol = sleepColorHex || SLEEP_COLOR
  var sleepRanges = []

  // 1. Sleep arcs (purple), splitting cleanly across midnight if needed
  var sMin = clampMinutes(sleepStart)
  var eMin = clampMinutes(sleepEnd)
  if (sMin >= 0 && eMin >= 0 && sMin !== eMin) {
    var sFrac = sMin / 1440
    var eFrac = eMin / 1440
    if (sFrac < eFrac) {
      sleepRanges.push([sFrac, eFrac])
      arcs.push({ startFrac: sFrac, endFrac: eFrac, color: sleepCol, kind: "sleep", seconds: (eMin - sMin) * 60 })
    } else {
      sleepRanges.push([sFrac, 1.0])
      sleepRanges.push([0.0, eFrac])
      arcs.push({ startFrac: sFrac, endFrac: 1.0, color: sleepCol, kind: "sleep", seconds: (1440 - sMin) * 60 })
      if (eFrac > 0) {
        arcs.push({ startFrac: 0.0, endFrac: eFrac, color: sleepCol, kind: "sleep", seconds: eMin * 60 })
      }
    }
  }

  // 2. Exact timestamped activity segments
  var segList = sanitizeSegmentsList(daySegments)
  var coveredByMode = {}
  for (var i = 0; i < segList.length; i++) {
    var seg = segList[i]
    var info = modeInfo(seg.m, blocks)
    var sf = seg.s / 86400
    var ef = seg.e / 86400
    arcs.push({
      startFrac: sf,
      endFrac: ef,
      color: info.color,
      kind: "block",
      seconds: seg.e - seg.s
    })
    coveredByMode[seg.m] = (coveredByMode[seg.m] || 0) + (seg.e - seg.s)
  }

  // 3. Fallback for legacy totals not yet covered by timestamped segments:
  //    place sequentially clockwise starting right after sleepEnd (or 00:00),
  //    jumping over sleep ranges so the purple sleep arc stays clean.
  var cursor = (sleepRanges.length > 0 && eMin >= 0) ? (eMin / 1440) : 0.0
  var blockList = Array.isArray(blocks) && blocks.length > 0 ? blocks : DEFAULT_BLOCKS
  var isInsideSleep = function(f) {
    for (var sr = 0; sr < sleepRanges.length; sr++) {
      if (f >= sleepRanges[sr][0] && f < sleepRanges[sr][1]) return sleepRanges[sr][1]
    }
    return -1
  }

  for (var bi = 0; bi < blockList.length; bi++) {
    var blk = blockList[bi]
    var totalSec = dayEntry && dayEntry[blk.id] ? clampSeconds(dayEntry[blk.id]) : 0
    var remSec = Math.max(0, totalSec - (coveredByMode[blk.id] || 0))
    if (remSec <= 0) continue

    var remFrac = remSec / 86400
    var guard = 0
    while (remFrac > 0.00001 && guard < 8) {
      guard++
      if (cursor >= 1.0) cursor = cursor % 1.0
      var jump = isInsideSleep(cursor)
      if (jump >= 0) {
        cursor = jump
        continue
      }
      // Distance to end of day or start of next sleep range
      var limit = 1.0
      for (var sr2 = 0; sr2 < sleepRanges.length; sr2++) {
        if (sleepRanges[sr2][0] > cursor && sleepRanges[sr2][0] < limit) {
          limit = sleepRanges[sr2][0]
        }
      }
      var chunk = Math.min(remFrac, limit - cursor)
      if (chunk > 0.00001) {
        arcs.push({
          startFrac: cursor,
          endFrac: cursor + chunk,
          color: blk.color,
          kind: "block",
          seconds: Math.round(chunk * 86400)
        })
        cursor += chunk
        remFrac -= chunk
      } else {
        break
      }
    }
  }

  return arcs
}

function isLeapYear(y) {
  return (y % 4 === 0 && y % 100 !== 0) || (y % 400 === 0)
}

function yearProgressStats(todayKeyStr) {
  var today = parseDateKey(todayKeyStr) || new Date()
  var y = today.getFullYear()
  var jan1 = new Date(y, 0, 1, 12, 0, 0, 0)
  var diffDays = Math.floor((today.getTime() - jan1.getTime()) / 86400000)
  var totalDays = isLeapYear(y) ? 366 : 365
  var dayOfYear = Math.max(1, Math.min(totalDays, diffDays + 1))
  var remainingDays = Math.max(0, totalDays - dayOfYear)
  var percent = (dayOfYear / totalDays) * 100
  var jan1Dow = (jan1.getDay() + 6) % 7 // 0 = Mon, 6 = Sun
  return {
    year: y,
    dayOfYear: dayOfYear,
    totalDays: totalDays,
    remainingDays: remainingDays,
    percent: percent,
    jan1Dow: jan1Dow
  }
}

function sanitizeBirthDate(raw, todayKeyStr) {
  var dt = parseDateKey(raw)
  if (!dt) return ""
  var today = parseDateKey(todayKeyStr) || new Date()
  if (dt.getTime() > today.getTime()) return ""
  if (today.getFullYear() - dt.getFullYear() > 120) return ""
  return dateKey(dt)
}

function mementoStats(birthDateKey, todayKeyStr) {
  var totalYears = 80
  var weeksPerYear = 52
  var totalWeeks = totalYears * weeksPerYear
  var today = parseDateKey(todayKeyStr) || new Date()
  var birthKey = sanitizeBirthDate(birthDateKey, todayKeyStr)
  if (!birthKey) {
    return {
      valid: false,
      birthKey: "",
      totalYears: totalYears,
      weeksPerYear: weeksPerYear,
      totalWeeks: totalWeeks,
      ageYears: 0,
      ageMonths: 0,
      weeksLived: 0,
      weeksRemaining: totalWeeks,
      daysLived: 0,
      daysRemaining: totalYears * 365,
      percentLived: 0,
      currentYearRow: -1,
      currentWeekCol: -1
    }
  }
  var birth = parseDateKey(birthKey)
  var daysLived = Math.max(0, Math.floor((today.getTime() - birth.getTime()) / 86400000))
  var ageYears = today.getFullYear() - birth.getFullYear()
  var ageMonths = today.getMonth() - birth.getMonth()
  if (today.getDate() < birth.getDate()) ageMonths--
  if (ageMonths < 0) {
    ageYears--
    ageMonths += 12
  }
  if (ageYears < 0) { ageYears = 0; ageMonths = 0 }

  // Position within the 80x52 grid (exact year row + week-of-year-since-birthday column)
  var lastBday = new Date(birth.getFullYear() + ageYears, birth.getMonth(), birth.getDate(), 12, 0, 0, 0)
  var daysSinceBday = Math.max(0, Math.floor((today.getTime() - lastBday.getTime()) / 86400000))
  var currentWeekCol = Math.min(weeksPerYear - 1, Math.floor(daysSinceBday / 7))
  var currentYearRow = Math.min(totalYears - 1, ageYears)

  var weeksLived = Math.min(totalWeeks, ageYears * weeksPerYear + currentWeekCol)
  if (ageYears >= totalYears) weeksLived = totalWeeks
  var weeksRemaining = Math.max(0, totalWeeks - weeksLived)
  var eightyDate = new Date(birth.getFullYear() + totalYears, birth.getMonth(), birth.getDate(), 12, 0, 0, 0)
  var daysRemaining = Math.max(0, Math.floor((eightyDate.getTime() - today.getTime()) / 86400000))
  var percentLived = Math.min(100, (weeksLived / totalWeeks) * 100)

  return {
    valid: true,
    birthKey: birthKey,
    totalYears: totalYears,
    weeksPerYear: weeksPerYear,
    totalWeeks: totalWeeks,
    ageYears: ageYears,
    ageMonths: ageMonths,
    weeksLived: weeksLived,
    weeksRemaining: weeksRemaining,
    daysLived: daysLived,
    daysRemaining: daysRemaining,
    percentLived: percentLived,
    currentYearRow: ageYears < totalYears ? currentYearRow : -1,
    currentWeekCol: ageYears < totalYears ? currentWeekCol : -1
  }
}

function loggedWeeksMap(daysMap, birthDateKey, todayKeyStr) {
  var map = {}
  var birthKey = sanitizeBirthDate(birthDateKey, todayKeyStr)
  if (!birthKey || !daysMap || typeof daysMap !== "object") return map
  var birth = parseDateKey(birthKey)
  for (var dk in daysMap) {
    if (!daysMap.hasOwnProperty(dk)) continue
    if (dayTotal(daysMap[dk]) <= 0) continue
    var dt = parseDateKey(dk)
    if (!dt || dt.getTime() < birth.getTime()) continue
    var ageY = dt.getFullYear() - birth.getFullYear()
    var mDiff = dt.getMonth() - birth.getMonth()
    if (mDiff < 0 || (mDiff === 0 && dt.getDate() < birth.getDate())) ageY--
    if (ageY < 0 || ageY >= 80) continue
    var bday = new Date(birth.getFullYear() + ageY, birth.getMonth(), birth.getDate(), 12, 0, 0, 0)
    var wCol = Math.min(51, Math.max(0, Math.floor((dt.getTime() - bday.getTime()) / (7 * 86400000))))
    map[ageY + ":" + wCol] = true
  }
  return map
}

var KANBAN_COLS = ["todo", "doing", "done"]
var MAX_KANBAN_PER_MODE = 60
var MAX_KANBAN_TITLE = 80
var MAX_KANBAN_DESC = 400

function sanitizeKanbanTitle(raw) {
  if (typeof raw !== "string") return ""
  var s = raw.replace(/[\u0000-\u001F\u007F]/g, "").replace(/\s+/g, " ").trim()
  if (s.length > MAX_KANBAN_TITLE) s = s.slice(0, MAX_KANBAN_TITLE).trim()
  return s
}

function sanitizeKanbanDesc(raw) {
  if (typeof raw !== "string") return ""
  var s = raw.replace(/\r\n?/g, "\n").replace(/[\u0000-\u0009\u000B-\u001F\u007F]/g, "").trim()
  if (s.length > MAX_KANBAN_DESC) s = s.slice(0, MAX_KANBAN_DESC)
  return s
}

function sanitizeKanbanCol(col) {
  if (typeof col === "string" && KANBAN_COLS.indexOf(col) >= 0) return col
  return "todo"
}

function sanitizeKanbanList(rawList) {
  if (!Array.isArray(rawList)) return []
  var out = []
  var seen = {}
  for (var i = 0; i < rawList.length; i++) {
    if (out.length >= MAX_KANBAN_PER_MODE) break
    var item = rawList[i]
    if (!item || typeof item !== "object") continue
    var title = sanitizeKanbanTitle(item.title)
    if (!title) continue
    var id = (typeof item.id === "string" && /^[a-zA-Z0-9_-]{1,36}$/.test(item.id) && !seen[item.id])
      ? item.id
      : ("n" + i + "_" + Math.abs(title.length * 31))
    seen[id] = true
    out.push({
      id: id,
      col: sanitizeKanbanCol(item.col),
      title: title,
      desc: sanitizeKanbanDesc(item.desc)
    })
  }
  return out
}

function sanitizeKanbanMap(rawMap) {
  var out = {}
  if (!rawMap || typeof rawMap !== "object" || Array.isArray(rawMap)) return out
  for (var k in rawMap) {
    if (!rawMap.hasOwnProperty(k)) continue
    if (!isValidBlockId(k)) continue
    var list = sanitizeKanbanList(rawMap[k])
    if (list.length > 0) out[k] = list
  }
  return out
}

function cloneKanbanMap(src) {
  var copy = {}
  if (!src || typeof src !== "object") return copy
  for (var k in src) {
    if (!src.hasOwnProperty(k)) continue
    if (!isValidBlockId(k)) continue
    copy[k] = sanitizeKanbanList(src[k])
  }
  return copy
}

function addKanbanNote(kanbanMap, modeId, rawTitle, rawDesc, col) {
  if (!isValidBlockId(modeId)) return { ok: false, error: "mode", map: cloneKanbanMap(kanbanMap) }
  var title = sanitizeKanbanTitle(rawTitle)
  if (!title) return { ok: false, error: "title", map: cloneKanbanMap(kanbanMap) }
  var map = cloneKanbanMap(kanbanMap)
  var list = map[modeId] ? map[modeId].slice() : []
  if (list.length >= MAX_KANBAN_PER_MODE) return { ok: false, error: "max", map: map }
  var note = {
    id: "k" + Date.now().toString(36) + "_" + Math.floor(Math.random() * 1000),
    col: sanitizeKanbanCol(col),
    title: title,
    desc: sanitizeKanbanDesc(rawDesc)
  }
  list.unshift(note)
  map[modeId] = list
  return { ok: true, note: note, map: map }
}

function monthKey(dateKeyStr) {
  var dt = parseDateKey(dateKeyStr) || new Date()
  return dt.getFullYear() + "-" + pad2(dt.getMonth() + 1)
}

function sanitizeKanbanArchiveList(rawList) {
  if (!Array.isArray(rawList)) return []
  var out = []
  var seen = {}
  for (var i = 0; i < rawList.length; i++) {
    if (out.length >= 200) break
    var item = rawList[i]
    if (!item || typeof item !== "object") continue
    var title = sanitizeKanbanTitle(item.title)
    if (!title) continue
    var id = (typeof item.id === "string" && /^[a-zA-Z0-9_-]{1,36}$/.test(item.id) && !seen[item.id])
      ? item.id
      : ("a" + i + "_" + Math.abs(title.length * 31))
    seen[id] = true
    var m = (typeof item.month === "string" && /^\d{4}-\d{2}$/.test(item.month)) ? item.month : ""
    var at = parseDateKey(item.archivedAt) ? item.archivedAt : ""
    out.push({
      id: id,
      title: title,
      desc: sanitizeKanbanDesc(item.desc),
      month: m,
      archivedAt: at
    })
  }
  return out
}

function sanitizeKanbanArchiveMap(rawMap) {
  var out = {}
  if (!rawMap || typeof rawMap !== "object" || Array.isArray(rawMap)) return out
  for (var k in rawMap) {
    if (!rawMap.hasOwnProperty(k)) continue
    if (!isValidBlockId(k)) continue
    var list = sanitizeKanbanArchiveList(rawMap[k])
    if (list.length > 0) out[k] = list
  }
  return out
}

function cloneKanbanArchiveMap(src) {
  var copy = {}
  if (!src || typeof src !== "object") return copy
  for (var k in src) {
    if (!src.hasOwnProperty(k)) continue
    if (!isValidBlockId(k)) continue
    copy[k] = sanitizeKanbanArchiveList(src[k])
  }
  return copy
}

function archiveDoneIfNewMonth(kanbanMap, archiveMap, lastArchiveMonth, todayKeyStr) {
  var currentMonth = monthKey(todayKeyStr)
  var last = (typeof lastArchiveMonth === "string" && /^\d{4}-\d{2}$/.test(lastArchiveMonth)) ? lastArchiveMonth : ""
  var cleanKanban = cloneKanbanMap(kanbanMap)
  var cleanArchive = cloneKanbanArchiveMap(archiveMap)

  if (!last) {
    return { archivedCount: 0, lastArchiveMonth: currentMonth, kanban: cleanKanban, archive: cleanArchive }
  }
  if (last >= currentMonth) {
    return { archivedCount: 0, lastArchiveMonth: last, kanban: cleanKanban, archive: cleanArchive }
  }

  var archivedCount = 0
  for (var modeId in cleanKanban) {
    if (!cleanKanban.hasOwnProperty(modeId)) continue
    var list = cleanKanban[modeId]
    if (!Array.isArray(list) || list.length === 0) continue
    var keep = []
    var arch = cleanArchive[modeId] ? cleanArchive[modeId].slice() : []
    for (var i = 0; i < list.length; i++) {
      var n = list[i]
      if (n.col === "done") {
        arch.unshift({
          id: n.id,
          title: n.title,
          desc: n.desc,
          month: last,
          archivedAt: todayKeyStr
        })
        archivedCount++
      } else {
        keep.push(n)
      }
    }
    if (keep.length > 0) cleanKanban[modeId] = keep
    else delete cleanKanban[modeId]
    if (arch.length > 0) {
      if (arch.length > 200) arch = arch.slice(0, 200)
      cleanArchive[modeId] = arch
    }
  }
  return { archivedCount: archivedCount, lastArchiveMonth: currentMonth, kanban: cleanKanban, archive: cleanArchive }
}

function reorderKanbanNote(kanbanMap, modeId, noteId, delta) {
  var map = cloneKanbanMap(kanbanMap)
  var list = map[modeId]
  if (!Array.isArray(list) || delta === 0) return map
  // Find target note and its column indices
  var targetIdx = -1
  var targetCol = ""
  for (var i = 0; i < list.length; i++) {
    if (list[i].id === noteId) {
      targetIdx = i
      targetCol = list[i].col
      break
    }
  }
  if (targetIdx < 0) return map
  var sameColIndices = []
  var posInCol = -1
  for (var j = 0; j < list.length; j++) {
    if (list[j].col === targetCol) {
      if (j === targetIdx) posInCol = sameColIndices.length
      sameColIndices.push(j)
    }
  }
  var nextPos = posInCol + delta
  if (nextPos < 0 || nextPos >= sameColIndices.length) return map
  var swapIdx = sameColIndices[nextPos]
  var tmp = list[targetIdx]
  list[targetIdx] = list[swapIdx]
  list[swapIdx] = tmp
  map[modeId] = list
  return map
}

function restoreArchivedNote(kanbanMap, archiveMap, modeId, noteId) {
  var km = cloneKanbanMap(kanbanMap)
  var am = cloneKanbanArchiveMap(archiveMap)
  var archList = am[modeId]
  if (!Array.isArray(archList)) return { kanban: km, archive: am }
  var keepArch = []
  var restored = null
  for (var i = 0; i < archList.length; i++) {
    if (archList[i].id === noteId && !restored) restored = archList[i]
    else keepArch.push(archList[i])
  }
  if (keepArch.length > 0) am[modeId] = keepArch
  else delete am[modeId]
  if (restored) {
    var activeList = km[modeId] ? km[modeId].slice() : []
    activeList.unshift({ id: restored.id, col: "todo", title: restored.title, desc: restored.desc })
    km[modeId] = activeList
  }
  return { kanban: km, archive: am }
}

function deleteArchivedNote(archiveMap, modeId, noteId) {
  var am = cloneKanbanArchiveMap(archiveMap)
  var archList = am[modeId]
  if (!Array.isArray(archList)) return am
  var out = []
  for (var i = 0; i < archList.length; i++) {
    if (archList[i].id !== noteId) out.push(archList[i])
  }
  if (out.length > 0) am[modeId] = out
  else delete am[modeId]
  return am
}

function kanbanArchiveCount(archiveMap, modeId) {
  if (!archiveMap || !modeId || !Array.isArray(archiveMap[modeId])) return 0
  return archiveMap[modeId].length
}

function updateKanbanNote(kanbanMap, modeId, noteId, rawTitle, rawDesc) {
  var title = sanitizeKanbanTitle(rawTitle)
  if (!title) return { ok: false, error: "title", map: cloneKanbanMap(kanbanMap) }
  var map = cloneKanbanMap(kanbanMap)
  var list = map[modeId]
  if (!Array.isArray(list)) return { ok: false, error: "missing", map: map }
  var found = false
  var out = []
  for (var i = 0; i < list.length; i++) {
    var n = list[i]
    if (n.id === noteId) {
      found = true
      out.push({ id: n.id, col: n.col, title: title, desc: sanitizeKanbanDesc(rawDesc) })
    } else {
      out.push(n)
    }
  }
  if (!found) return { ok: false, error: "missing", map: map }
  map[modeId] = out
  return { ok: true, map: map }
}

function moveKanbanNote(kanbanMap, modeId, noteId, delta) {
  var map = cloneKanbanMap(kanbanMap)
  var list = map[modeId]
  if (!Array.isArray(list)) return map
  var out = []
  for (var i = 0; i < list.length; i++) {
    var n = list[i]
    if (n.id === noteId) {
      var idx = KANBAN_COLS.indexOf(n.col)
      if (idx < 0) idx = 0
      var nextIdx = Math.max(0, Math.min(KANBAN_COLS.length - 1, idx + delta))
      out.push({ id: n.id, col: KANBAN_COLS[nextIdx], title: n.title, desc: n.desc })
    } else {
      out.push(n)
    }
  }
  map[modeId] = out
  return map
}

function removeKanbanNote(kanbanMap, modeId, noteId) {
  var map = cloneKanbanMap(kanbanMap)
  var list = map[modeId]
  if (!Array.isArray(list)) return map
  var out = []
  for (var i = 0; i < list.length; i++) {
    if (list[i].id !== noteId) out.push(list[i])
  }
  if (out.length > 0) map[modeId] = out
  else delete map[modeId]
  return map
}

function kanbanCounts(kanbanMap, modeId) {
  var c = { todo: 0, doing: 0, done: 0, total: 0 }
  if (!kanbanMap || !modeId || !Array.isArray(kanbanMap[modeId])) return c
  var list = kanbanMap[modeId]
  for (var i = 0; i < list.length; i++) {
    var col = sanitizeKanbanCol(list[i].col)
    c[col]++
    c.total++
  }
  return c
}

function parseStore(raw) {
  var defBlocks = defaultBlocks()
  var todayStr = dateKey(new Date())
  var empty = {
    version: 7, activeMode: "work", blocks: defBlocks, days: {}, meta: {}, segments: {},
    birthDate: "", kanban: {}, kanbanArchive: {}, lastArchiveMonth: monthKey(todayStr)
  }
  if (typeof raw !== "string" || raw.length === 0 || raw.length > MAX_RAW_CHARS) return empty
  var parsed = null
  try {
    parsed = JSON.parse(raw)
  } catch (e) {
    return empty
  }
  if (!parsed || typeof parsed !== "object") return empty
  var blocks = sanitizeBlocks(parsed.blocks)
  var active = isValidMode(parsed.activeMode, blocks) ? parsed.activeMode : blocks[0].id
  var validKeys = []
  var rawDays = (parsed.days && typeof parsed.days === "object" && !Array.isArray(parsed.days)) ? parsed.days : {}
  for (var k in rawDays) {
    if (!rawDays.hasOwnProperty(k)) continue
    if (!parseDateKey(k)) continue
    validKeys.push(k)
  }
  validKeys.sort()
  if (validKeys.length > MAX_DAYS) {
    validKeys = validKeys.slice(validKeys.length - MAX_DAYS)
  }
  var days = {}
  for (var i = 0; i < validKeys.length; i++) {
    var dk = validKeys[i]
    var entry = cloneDay(rawDays[dk], blocks)
    if (dayTotal(entry) > 0) days[dk] = entry
  }
  var meta = sanitizeMetaMap(parsed.meta)
  var segments = sanitizeSegmentsMap(parsed.segments)
  var birthDate = sanitizeBirthDate(parsed.birthDate, todayStr)
  var kanban = sanitizeKanbanMap(parsed.kanban)
  var kanbanArchive = sanitizeKanbanArchiveMap(parsed.kanbanArchive)
  var archRes = archiveDoneIfNewMonth(kanban, kanbanArchive, parsed.lastArchiveMonth, todayStr)
  return {
    version: 7,
    activeMode: active,
    blocks: blocks,
    days: days,
    meta: meta,
    segments: segments,
    birthDate: birthDate,
    kanban: archRes.kanban,
    kanbanArchive: archRes.archive,
    lastArchiveMonth: archRes.lastArchiveMonth
  }
}

function serializeStore(activeMode, blocks, days, metaMap, segmentsMap, birthDate, kanbanMap, kanbanArchiveMap, lastArchiveMonth) {
  var cleanBlocks = sanitizeBlocks(blocks)
  var cleanDays = {}
  var keys = []
  if (days && typeof days === "object") {
    for (var k in days) {
      if (!days.hasOwnProperty(k)) continue
      if (!parseDateKey(k)) continue
      keys.push(k)
    }
  }
  keys.sort()
  if (keys.length > MAX_DAYS) {
    keys = keys.slice(keys.length - MAX_DAYS)
  }
  for (var i = 0; i < keys.length; i++) {
    var dk = keys[i]
    var entry = cloneDay(days[dk], cleanBlocks)
    if (dayTotal(entry) > 0) {
      var compact = {}
      for (var mk in entry) {
        if (entry.hasOwnProperty(mk) && entry[mk] > 0) compact[mk] = entry[mk]
      }
      cleanDays[dk] = compact
    }
  }
  var cleanMeta = sanitizeMetaMap(metaMap)
  var cleanSegments = sanitizeSegmentsMap(segmentsMap)
  var cleanBirth = sanitizeBirthDate(birthDate, dateKey(new Date()))
  var cleanKanban = sanitizeKanbanMap(kanbanMap)
  var cleanArchive = sanitizeKanbanArchiveMap(kanbanArchiveMap)
  var cleanMonth = (typeof lastArchiveMonth === "string" && /^\d{4}-\d{2}$/.test(lastArchiveMonth))
    ? lastArchiveMonth
    : monthKey(dateKey(new Date()))
  return JSON.stringify({
    version: 7,
    activeMode: isValidMode(activeMode, cleanBlocks) ? activeMode : cleanBlocks[0].id,
    birthDate: cleanBirth,
    lastArchiveMonth: cleanMonth,
    blocks: cleanBlocks,
    days: cleanDays,
    meta: cleanMeta,
    segments: cleanSegments,
    kanban: cleanKanban,
    kanbanArchive: cleanArchive
  }, null, 2) + "\n"
}

function formatClock(totalSeconds) {
  var s = Math.max(0, Math.floor(Number(totalSeconds) || 0))
  var h = Math.floor(s / 3600)
  var m = Math.floor((s % 3600) / 60)
  var sec = s % 60
  if (h > 0) return h + ":" + pad2(m) + ":" + pad2(sec)
  return pad2(m) + ":" + pad2(sec)
}

function formatCompact(totalSeconds) {
  var s = Math.max(0, Math.floor(Number(totalSeconds) || 0))
  if (s === 0) return "0m"
  if (s < 60) return s + "s"
  var h = Math.floor(s / 3600)
  var m = Math.floor((s % 3600) / 60)
  if (h > 0 && m > 0) return h + "h " + m + "m"
  if (h > 0) return h + "h"
  return m + "m"
}

function levelForSeconds(seconds, filter, blocks) {
  var s = Math.max(0, Number(seconds) || 0)
  if (s <= 0) return 0
  if (isValidMode(filter, blocks)) {
    if (s < 900) return 1
    if (s < 2700) return 2
    if (s < 5400) return 3
    return 4
  }
  if (s < 900) return 1
  if (s < 3600) return 2
  if (s < 10800) return 3
  return 4
}

function heatBaseColor(filter, blocks) {
  if (isValidMode(filter, blocks)) return modeInfo(filter, blocks).color
  return ALL_HEAT_COLOR
}

function buildHeatmap(daysMap, filter, todayKeyStr, weekCount, blocks, metaMap) {
  var weeksTotal = weekCount > 0 ? weekCount : HEATMAP_WEEKS
  var todayDate = parseDateKey(todayKeyStr) || new Date()
  var todayIso = dateKey(todayDate)
  var todayDow = (todayDate.getDay() + 6) % 7

  var currentWeekMon = new Date(todayDate.getFullYear(), todayDate.getMonth(), todayDate.getDate() - todayDow, 12, 0, 0, 0)
  var startDate = new Date(currentWeekMon.getFullYear(), currentWeekMon.getMonth(), currentWeekMon.getDate() - (weeksTotal - 1) * 7, 12, 0, 0, 0)

  var weeks = []
  var activeDays = 0
  var totalSeconds = 0

  for (var w = 0; w < weeksTotal; w++) {
    var colDays = []
    var monthForCol = -1
    for (var row = 0; row < 7; row++) {
      var d = new Date(startDate.getFullYear(), startDate.getMonth(), startDate.getDate() + w * 7 + row, 12, 0, 0, 0)
      var k = dateKey(d)
      var isFuture = k > todayIso
      var entry = (!isFuture && daysMap && daysMap[k]) ? cloneDay(daysMap[k], blocks) : emptyDay(blocks)
      var val = isFuture ? 0 : dayValue(entry, filter, blocks)
      var hasMeta = !isFuture && metaMap && metaMap[k] ? hasMetaContent(metaMap[k]) : false
      if (!isFuture && val > 0) {
        activeDays++
        totalSeconds += val
      }
      if (!isFuture && d.getDate() === 1) {
        monthForCol = d.getMonth()
      }
      colDays.push({
        key: k,
        day: d.getDate(),
        month: d.getMonth(),
        year: d.getFullYear(),
        isFuture: isFuture,
        isToday: k === todayIso,
        seconds: val,
        level: isFuture ? 0 : levelForSeconds(val, filter, blocks),
        modes: entry,
        hasMeta: hasMeta
      })
    }
    var monthLabelIndex = -1
    if (monthForCol >= 0) {
      monthLabelIndex = monthForCol
    } else if (w === 0) {
      monthLabelIndex = colDays[0].month
    }
    if (w === 0 && monthLabelIndex >= 0) {
      var nextFirst = colDays[6].month
      if (nextFirst !== monthLabelIndex) monthLabelIndex = -1
    }
    weeks.push({
      index: w,
      monthIndex: monthLabelIndex,
      days: colDays
    })
  }

  var streak = 0
  var cursor = new Date(todayDate.getFullYear(), todayDate.getMonth(), todayDate.getDate(), 12, 0, 0, 0)
  var todayVal = daysMap && daysMap[todayIso] ? dayValue(daysMap[todayIso], filter, blocks) : 0
  if (todayVal <= 0) {
    cursor = new Date(cursor.getFullYear(), cursor.getMonth(), cursor.getDate() - 1, 12, 0, 0, 0)
  }
  for (var step = 0; step < MAX_DAYS; step++) {
    var ck = dateKey(cursor)
    var cv = daysMap && daysMap[ck] ? dayValue(daysMap[ck], filter, blocks) : 0
    if (cv > 0) {
      streak++
      cursor = new Date(cursor.getFullYear(), cursor.getMonth(), cursor.getDate() - 1, 12, 0, 0, 0)
    } else {
      break
    }
  }

  return {
    weeks: weeks,
    activeDays: activeDays,
    totalSeconds: totalSeconds,
    streak: streak
  }
}

function neutralizeMarkup(value) {
  return String(value === undefined || value === null ? "" : value)
    .replace(/&/g, "&amp;")
    .replace(/</g, "&lt;")
    .replace(/>/g, "&gt;")
}
