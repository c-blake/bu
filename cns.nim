when not stderr.declared: import std/syncio
import std/[os, parsecfg, streams, critbits, strutils], cligen, cligen/textUt
when not defined windows: import std/posix

var doc: string
var groups: seq[tuple[title: string; cmds: seq[tuple[name,prog,desc: string]]]]
var paths: seq[string]
var cmds = toCritBitTree[string](@[("help", "help")])

proc load(path: string) =
  var p: CfgParser
  let stm = path.newFileStream
  if stm == nil: quit path & ": cannot open", 2
  p.open(stm, path)
  var s = ""; var gCount = 0
  while true:
    let e = p.next
    case e.kind
    of cfgEof: break
    of cfgSectionStart: s = e.section; groups.add (e.section, @[])
    of cfgKeyValuePair:
      if   s.len == 0 and e.key=="doc": (if doc.len==0: doc = e.value)
      elif s.len == 0 and e.key=="path": paths.add e.value.expandTilde
      else:
        if s.len == 0 and gCount == 0: groups.add ("Subcommands", @[])
        inc gCount
        var (prog, desc) = (e.key, e.value) # "[{program}]description"
        if (let i = desc.find('}'); i > 1 and desc.startsWith("{")):
          (prog, desc) = (desc[1..<i], desc[i+1..^1])
        if (let k = e.key.optionNormalize(no=clCfg.exact); k notin cmds):
          cmds[k] = prog[0..^1]
          groups[^1].cmds.add (e.key, prog, desc)
    of cfgOption: quit p.errorStr("unexpected --" & e.key), 2
    of cfgError: quit e.msg, 2
  p.close

proc maybeAdd(all: var CritBitTree[seq[string]]; k, exe: string) =
  let x = (when defined windows: exe.findExe
           else: (if exe.cstring.access(X_OK)==0: exe else: ""))
  if x.len > 0: (if k in all: all[k].add x else: all[k] = @[x])

proc explicit(p: string): bool =   # As rc: only /x, ./x, ../x are not searched
  let q = when defined windows: p.replace('\\', '/') else: p
  result = q.startsWith("/") or q.startsWith("./") or q.startsWith("../")
  when defined windows: result = result or (q.len > 1 and q[1] == ':')

proc populate(): CritBitTree[seq[string]] =     # All places; [0] wins
  let dirs = @paths & "PATH".getEnv.split(PathSep)
  for grp in groups:
    for (ek, p, _) in grp.cmds:
      let k = ek.optionNormalize(no=clCfg.exact)
      if p.explicit: result.maybeAdd k, p
      else: (for dir in dirs: result.maybeAdd k, dir/p)

proc help(sub: string): string =
  let on  = @[ha0("cmd"), ha0("doc")]; let off = @[ha1("cmd"), ha1("doc")]
  let which = "CNSWHICH".existsEnv; var wha = "CNSWHICH".getEnv
  var where: CritBitTree[seq[string]]; if which: where = populate()
  var w = 0                             # one name column width for all groups
  for grp in groups:
    for cmd in grp.cmds: w = max(w, cmd.name.len)
  if doc.len > 0:
    let doc = if clCfg.render != nil: clCfg.render(doc) else: doc
    result.add wrap(doc, wrapWidth(clCfg.widthEnv, clCfg.wrapDoc)) & "\n"
  result.add "Usage:\n  " & on[0] & sub & off[0] & " [help | SUBCMD [args]]\n"
  for grp in groups:
    var tab: TextTab
    for (n, _, d) in grp.cmds:
      tab.add @[n.alignLeft(w), if clCfg.render != nil: clCfg.render(d) else: d]
      if which and (let k = n.optionNormalize(no=clCfg.exact); k in where):
        for w in where[k]:
          tab.add @["", w]
          if wha.len == 0: break
    if tab.len > 0:
      result.add grp.title & ":\n" & addPrefix("  ", alignTable(tab, 2,
        attrOn=on,attrOff=off, width=wrapWidth(clCfg.widthEnv,clCfg.wrapTable)))

proc find(arg: string): string =    # style-insensitive unique prefix, UNLESS..
  let key = cmds.lengthen(arg, clCfg.stopPfxOk,clCfg.exact) #CLSYNTAX=full|exact
  if key.len == 0:
    var names = toCritBitTree[string](@[("help", "help")])
    for grp in groups: (for (ek, _, _) in grp.cmds: (
      let k = ek.optionNormalize(no=clCfg.exact); names[k] = ek))
    ambigSubcommand(names, arg.optionNormalize(no=clCfg.exact))
  if key notin cmds:
    var keys = @["help"]
    for grp in groups: (for (ek, _, _) in grp.cmds: (
      let k = ek.optionNormalize(no=clCfg.exact); keys.add k))
    unknownSubcommand(arg, keys)
  cmds[key]

when defined windows:
  import std/osproc
  let ac = paramCount() + 1
  proc a(i: int): string = paramStr(i)
else:
  let ac{.importc:"cmdCount".}: cint        # On POSIX, not a lib; importc..
  let av{.importc:"cmdLine".}: cstringArray #..is both simpler & faster.
  proc a(i: int): string = $av[i]
let (a0, a1) = (a(0), if ac > 1: a(1) else: "")
let bNm = a0.lastPathPart.splitFile.name  # a0 since getAppFilename chases symLn
var nShift = 1
let sub = if bNm == "cns": (inc nShift; a1) else: bNm
if sub.len == 0 or sub in ["-h", "--help"]: quit """Usage:
  cns NS { help .. | [SUBCMD [args]] } with SUBCMDs set by
${CNSPATH:-${XDG_CONFIG_HOME-$HOME/.config}/cns}/NS[.ini]
See: https://github.com/c-blake/bu/blob/main/doc/cns.md""", 1
let key = if ac > nShift: a(nShift) else: ""

var dirs = "CNSPATH".getEnv; if dirs.len == 0: dirs = getConfigDir()/"cns"
for root in dirs.split(PathSep):
  for path in [root/sub, root/(sub & ".ini")]:
    if path.fileExists: load path #; break? As-is, bu & bu.ini if both exist
if cmds.len == 1: quit "cns: no non-empty " & sub & "[.ini] in " & dirs, 2

var prog = ""
if ac == nShift or key in ["-h", "--help"] or (prog = key.find; prog == "help"):
  stdout.write sub.help
else:                                     # Dispatch to program key||die w/err
  when defined windows:
    var exe = ""
    if prog.explicit: exe = prog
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
    let slash = '/' in prog
    if not prog.explicit:                 # `path` dirs; $PATH too if has '/'
      for dir in @paths & (if slash: "PATH".getEnv.split(PathSep) else: @[]):
        av[0] = (let full = dir/prog; full.cstring); discard execv(av[0], av)
    if prog.explicit or not slash:        # else execvp would try ./prog
      av[0] = prog.cstring; discard execvp(av[0], av)
    quit prog & ": " & osErrorMsg(osLastError()), 127
