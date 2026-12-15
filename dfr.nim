import std/[os, posix, tables, sets, strformat, strutils],
       cligen, cligen/[osUt, sysUt, humanUt]
when not declared(stdout): import std/[syncio, formatfloat]
proc er(a: varargs[string, `$`]) = stderr.write(a); stderr.write("\n") #alias

var levels: seq[(int,string)] = @[(0, "purple"), (5, "blue"), (25, "cyan"),
  (50, "green"), (75, "yellow"),        # Default colors: violet->red rainbow
  (85, "bold"),                         # Orange on my hacked `st` terminals
  (95, "bold red"), (100, "BLACK")]     # Critical & Weird >100% values
var attrHeader = "inverse"

proc parseColor(color: seq[string], plain=false) =
  for spec in color:
    let cols = spec.strip.splitWhitespace(1)
    if cols.len < 2: Value !! "bad color line: \"" & spec & "\""
    let key = cols[0].optionNormalize
    if key == "header": attrHeader = cols[1]
    elif key.startsWith("pct") and (let thr = parseInt(key[3..^1]); thr >= 0):
      if levels.len > 0 and thr < levels[^1][0]:
        levels.setLen 0
      levels.add (thr, cols[1])
    else: Value !! "expected header|pctINT; got \""&spec&"\""
  for kv in mitems(levels): kv[1] = textAttrOn(kv[1].split, plain)
  levels.add (int.high, "")
  attrHeader = textAttrOn(attrHeader.split, plain)

proc on(f: float): string =
  for i in 1..levels.high:
    if 100*f < levels[i][0].float: return levels[i-1][1]
  levels[^1][1]

var devNmOf = initTable[string, string]()
var devLenMx = len("Filesystem")  # max over ALL MOUNTED, no matter what printed
proc getMounts(): seq[tuple[devNm, mntPt, fsType: string]] =
  for (dev, mPt, fsT) in mounted():
    result.add (dev, mPt, fsT)
    devLenMx = devLenMx.max(dev.len)
    devNmOf[mPt] = dev
let mtab = getMounts()

proc pct(f: float): string = fmt"{f * 100.0:5.2f} "

var didHeader = false                   # Guard to only print header once.
proc outputRow(mp: string, fi: FsInfo, unit: float, plain=false, avl=0.0): int =
  proc o(a: varargs[string, `$`]) = stdout.write(a)
  if not didHeader:
    didHeader = true                    # Output column headers (once)
    if not plain: o attrHeader
    o alignLeft("Filesystem", devLenMx + 1)
    o fmt"""{"Total":>8} {"Used":>8} {"Avail":>8} {"Use%":>5} {"IUse%":>5}"""
    o " MntOn", (if plain: "" else: textAttrOff), "\n"
  let used = float(fi.bTotal - fi.bFree)    # Output disk free stats
  if not plain:
    o on(if fi.bTotal.int > 0: used/fi.bTotal.float else: 0.0)
  o alignLeft(devNmOf[mp], devLenMx + 1)
  o fmt"{float(fi.bTotal*fi.bSize) / unit:8.2f} "
  o fmt"{used*fi.bSize.float       / unit:8.2f} "
  o fmt"{float(fi.bAvail*fi.bSize) / unit:8.2f} "
  if fi.bTotal.int > 0: o pct(used/fi.bTotal.float)
  else: o "    - "
  if fi.files.int > 0: o pct(float(fi.files - fi.fFree)/fi.files.float)
  else: o "    - "
  o mp, (if plain: "" else: textAttrOff), "\n"
  if avl == 0.0 or 100.0*(1.0 - used/fi.bTotal.float) > avl: 0 else: 1

proc filter(devs: seq[string], fs: seq[string]): seq[string] =
  devLenMx = len("Filesystem")          # Shrink devLenMx based on filtration
  for e in mtab:
    if e.devNm notin devs and e.fsType notin fs:
      result.add(e.mntPt)
      devLenMx = max(devLenMx, e.devNm.len)

proc matchPrefix(path: string): string =
  var lenMax = 0
  result = ""
  for e in mtab:
    if path == e.mntPt or (path.startsWith(e.mntPt&"/") and e.mntPt.len>lenMax):
      lenMax = e.mntPt.len
      result = e.mntPt
  if result.len == 0: result = "/"

proc dfr(devs = @["cgroup_root"], fs = @["devtmpfs"], unit=float(1 shl 30),
         pseudo=false, avail=0.0, Dups=false, colors: seq[string] = @[],
         color: seq[string] = @[], plain=false, paths: seq[string]): int =
  ## Print disk free stats for paths in user-specified units (GiB by default).
  when defined windows: (var did = initHashSet[string]()) # Suppress Dup/bindMts
  else                : (var did = initHashSet[int]())
  let plain = plain or existsEnv("NO_COLOR")
  if not plain:
    colors.textAttrRegisterAliases      # colors => registered aliases
    color.parseColor
  var st: Stat                          # NOTE: THIS LOOP IS 1-PASS (both stat/
  var fi: FsInfo                        #       statvfs can hang on NFS/etc.)
  for path in (if paths.len > 0: paths else: filter(devs, fs)):
    var rp: string                      # Fully symlink-resolved path
    try:
      rp = expandFilename(path)         # POSIX realpath
    except CatchableError:
      er "dfr: expandFilename(\"", path, "\"): ", osErrorMsg(osLastError())
      continue
    let mp = matchPrefix(rp)
    if not Dups and paths.len == 0:     # Dups mode nicer w/hung NFS mounts
      if stat(mp.cstring, st) < 0:
        er "dfr: stat(\"", mp, "\"): ", osErrorMsg(osLastError())
        continue
      when defined windows:
        if (let dn = devNmOf[mp]; dn notin did): did.incl dn
        else: continue                  # Suppress duplicates from mtab by name
      else:
        if (let dn = st.st_dev.int; dn notin did): did.incl dn
        else: continue                  # Suppress duplicates from mtab by numb
    try   : fi = mp.getFsInfo
    except: er "dfr: FsInfo(\"", mp, "\"): ", osLastError().osErrorMsg; continue
    when defined windows:
      if paths.len == 0 and not pseudo and (mp.len < 2 or mp[1] != ':'): continue
    if paths.len == 0 and not pseudo and fi.bTotal == 0:
      continue                          # Suppress pseudo FSes (unless listed)
    result += outputRow(mp, fi, unit, plain, avail)

include cligen/mergeCfgEnv
dispatch dfr, short = {"pseudo": 's', "color": 'c'},
         help = {"devs"  : "devices to EXCLUDE",
                 "fs"    : "FS types to EXCLUDE",
                 "unit"  : "unit of measure in bytes",
                 "pseudo": "list pseudo FSes",
                 "avail" : "exit N if this % is unavailable on N args",
                 "colors": "color aliases; Syntax: name = ATTR1 ATTR2..",
                 "color" : "text attrs for syntax elts; Like lc/etc.",
                 "plain" : "do not colorize",
                 "Dups"  : "skip dup-suppressing stat"}
