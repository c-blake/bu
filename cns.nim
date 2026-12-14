when not stderr.declared: import std/syncio
import std/[os, parsecfg, streams, critbits, strutils], cligen, cligen/textUt

type Cfg = object
  doc: string
  groups: seq[tuple[title: string; cmds: seq[tuple[name, prog, desc: string]]]]

proc cfg(sub: string): string =
  let cfd = getConfigDir()
  var roots = @[cfd]
  when defined windows:
    if (let pd = getEnv("ProgramData"); pd.len > 0): roots.add pd
  else: roots.add "/etc"
  for root in roots:
    for path in [root/"cns"/sub, root/"cns"/(sub & ".ini")]:
      if path.fileExists: return path
  quit "cns: no " & sub & "[.ini] in (userRoot|sysRoot)/cns", 2

var paths: seq[string]
proc load(path: string): Cfg =
  var p: CfgParser
  let stm = path.newFileStream
  if stm == nil: quit path & ": cannot open", 2
  p.open(stm, path)
  var s = ""
  while true:
    let e = p.next
    case e.kind
    of cfgEof: break
    of cfgSectionStart: s = e.section; result.groups.add (e.section, @[])
    of cfgKeyValuePair:
      if   s.len == 0 and e.key=="doc": result.doc = e.value
      elif s.len == 0 and e.key=="path": paths.add e.value.expandTilde
      else:
        if result.groups.len == 0: result.groups.add ("Subcommands", @[])
        var (prog, desc) = (e.key, e.value)
        let i = desc.find('}')          # "{program}description"
        if desc.startsWith("{") and i > 1:
          (prog, desc) = (desc[1..<i], desc[i+1..^1])
        result.groups[^1].cmds.add (e.key, prog, desc)
    of cfgOption: quit p.errorStr("unexpected --" & e.key), 2
    of cfgError: quit e.msg, 2
  p.close

proc help(sub: string; cf: Cfg): string =
  let on  = @[ha0("cmd"), ha0("doc")]
  let off = @[ha1("cmd"), ha1("doc")]
  var w = 0                             # one name column width for all groups
  for grp in cf.groups:
    for cmd in grp.cmds: w = max(w, cmd.name.len)
  if cf.doc.len > 0:
    let doc = if clCfg.render != nil: clCfg.render(cf.doc) else: cf.doc
    result.add wrap(doc, wrapWidth(clCfg.widthEnv, clCfg.wrapDoc)) & "\n"
  result.add "Usage:\n  " & on[0] & sub & off[0] & " [help] SUBCMD [args]\n"
  for grp in cf.groups:
    var tab: TextTab
    for (n, _, d) in grp.cmds:
      tab.add @[n.alignLeft(w), if clCfg.render != nil: clCfg.render(d) else: d]
    if tab.len > 0:
      result.add grp.title & ":\n" & addPrefix("  ", alignTable(tab, 2,
        attrOn=on,attrOff=off, width=wrapWidth(clCfg.widthEnv,clCfg.wrapTable)))

var keys = @["help"]
var cmds = toCritBitTree[string](@[("help", "help")])
proc find(arg: string): string =        # style-insensitive unique prefix
  let key = cmds.lengthen(arg, clCfg.stopPfxOk)
  if key.len == 0: ambigSubcommand(cmds, arg)
  if key notin cmds: unknownSubcommand(arg, keys)
  cmds[key]

when defined windows:
  import std/osproc
  let ac = paramCount() + 1
  proc a(i: int): string = paramStr(i)
else:
  import std/posix
  let ac{.importc:"cmdCount".}: cint        # On POSIX, not a lib; importc..
  let av{.importc:"cmdLine".}: cstringArray #..is both simpler & faster.
  proc a(i: int): string = $av[i]
let (a0, a1) = (a(0), if ac > 1: a(1) else: "")
let bNm = a0.lastPathPart.splitFile.name  # a0 since getAppFilename chases symLn
var nShift = 1
let sub = if bNm == "cns": (inc nShift; a1) else: bNm
if sub.len == 0 or sub in ["-h", "--help"]: quit """Usage:
  cns NS { help .. | [SUBCMD [args]] } with SUBCMDs set by
{ ${XDG_CONFIG_HOME-$HOME/.config} | /etc }/cns/NS[.ini]
See: https://github.com/c-blake/bu/blob/main/doc/cns.md""", 1
let key = if ac > nShift: a(nShift) else: ""
let cf  = sub.cfg.load
for grp in cf.groups:
  for (k, p, _) in grp.cmds:
    keys.add k; cmds[k.optionNormalize] = p
var prog = ""
if ac == nShift or key in ["-h", "--help"] or (prog = key.find; prog == "help"):
  stdout.write sub.help(cf)
else:                                     # Dispatch to program key||die w/err
  when defined windows:
    var exe = ""
    if '/' in prog or '\\' in prog: exe = prog
    else:
      for dir in paths:
        exe = findExe(dir/prog)
        if exe.len > 0: break
      if exe.len == 0: exe = findExe(prog)
    if exe.len == 0: quit prog & ": not found", 127
    var args: seq[string]
    for i in nShift+1 ..< ac: args.add a(i)
    try:
      let p = startProcess(exe, args=args, options={poParentStreams})
      let rc = p.waitForExit(); p.close(); quit rc
    except OSError as e: quit prog & ": " & e.msg, 127
  else:
    let av = cast[cstringArray](av[nShift].addr)
    if '/' notin prog:                    # `path` dirs; execvp then try $PATH
      for dir in paths:
        av[0] = (let full = dir/prog; full.cstring); discard execv(av[0], av)
    av[0] = prog.cstring; discard execvp(av[0], av)
    quit prog & ": " & osErrorMsg(osLastError()), 127
