## genbu - generate one real Nim module per bu utility for the bu multi-call
## binary.  Run from the repository root:
##
##   nimble genbu     # write bu_gen/<cmd>.nim + bu_gen/registry.nim
##   nimble bu        # generate, then build bin/bu
##
## Generated modules keep each utility's original imports and module-level code
## in its own scope, so name collisions between utilities cannot happen.
## To wrap another utility, append its source path to `utils` below and rerun
## `nimble bu`.  `linuxOnly`, `delegated`, and `preprocess` hold the small set
## of source-specific exceptions.
import std/[algorithm, macros, os, strutils, wordwrap]

const
  outDir = "bu_gen"
  repoUrl = "https://github.com/c-blake/bu"
  linuxOnly = ["dfr"]            # module init reads /proc; stub elsewhere
  delegated = ["vip"]           # curses init at import; exec standalone binary
  utils = @[                    # source paths, relative to the repo root
    "catz", "ft", "only", "fkindc", "notIn",
    "dfr", "lncs", "du", "rr", "dups", "fpr", "mova",
    "cbtm", "dirt", "fage", "newest", "since", "saft", "bu/tmath", "mk1",
    "memlat", "fread", # "ru",     # C-level argc/argv; no buRun generated
    "etr", "bu/eve", "tim", "bu/emin", "edplot", "keydowns",
    "align", "flow", "tails", "cols", "adorn", "k1st", "rp", "crp",
    "bu/colSort", "cstats",
    "cfold", "unfold", "ww", "widths", "jointr", "ndelta", "nLoc", "tmpls",
    "topn", "oft", "uce",
    "holes", "fsids", "chom", "thermctl", "pid2", "sr",
    "vip", "noc", "tw", "tslice", "tattr", "wsz",
    "noa", "okpaths", "zeh", "nrel",
    # "dirq",                     # custom dispatchGen/setByParse CLI; TODO
    "funnel", "stripe", "bu/rs", "wgt", "bu/zipf", "niom", "ac",
  ]
  categories = [                  # help/`buCommands` order, by README heading
    ("File Typology (What/Whether)",
      @["ft", "only", "fkindc", "notIn", "catz"]),
    ("Space Management (How Much/Where)",
      @["dfr", "lncs", "du", "rr", "dups", "fpr", "mova"]),
    ("File Time Related (When)",
      @["cbtm", "dirt", "fage", "newest", "since", "saft", "tmath", "mk1"]),
    ("Benchmarking Related Utilities (How Long)",
      @["memlat", "fread", "etr", "eve", "tim", "emin", "edplot", "keydowns"]),
    ("Row/Column/Text Table Things",
      @["align", "flow", "tails", "cols", "adorn", "k1st", "rp", "crp",
        "colSort", "cstats"]),
    ("Freeform Text Things",
      @["cfold", "unfold", "ww", "widths", "jointr", "ndelta", "nLoc", "tmpls"]),
    ("Pipeline Calculation Tools", @["topn", "oft", "uce"]),
    ("System Administration on Unix/POSIX/Linux",
      @["holes", "fsids", "chom", "thermctl", "pid2", "sr"]),
    ("Terminal/Rich Text Handling",
      @["vip", "noc", "tw", "tslice", "tattr", "wsz"]),
    ("Miscellaneous/Islands Unto Themselves",
      @["noa", "okpaths", "zeh", "nrel", "funnel", "stripe", "rs", "wgt",
        "zipf", "niom", "ac"]),
  ]

# ------------------------- compile-time helpers -------------------------
proc stmtsOf(n: NimNode): seq[NimNode] {.compileTime.} =
  if n.kind == nnkStmtList:
    for k in n: result.add k
  else:
    result.add n

proc isImportStmt(n: NimNode): bool {.compileTime.} =
  n.kind in {nnkImportStmt, nnkImportExceptStmt, nnkFromStmt, nnkIncludeStmt}

proc importOnly(n: NimNode): bool {.compileTime.} =
  case n.kind
  of nnkImportStmt, nnkImportExceptStmt, nnkFromStmt, nnkIncludeStmt: true
  of nnkStmtList:
    var any = false
    for s in n:
      if not importOnly(s): return false
      any = true
    any
  of nnkWhenStmt:
    var any = false
    for br in n:
      let body = if br.kind == nnkElifBranch: br[1] else: br[0]
      if not importOnly(body): return false
      any = true
    any
  else: false

proc whenHasImports(n: NimNode): bool {.compileTime.} =
  if isImportStmt(n): return true
  if n.kind == nnkWhenStmt:
    for br in n:
      let b = if br.kind == nnkElifBranch: br[1] else: br[0]
      for s in stmtsOf(b):
        if whenHasImports(s): return true

proc isMainWhen(n: NimNode): bool {.compileTime.} =
  n.kind == nnkWhenStmt and n.len > 0 and n[0].kind == nnkElifBranch and
    n[0].len == 2 and n[0][0].kind == nnkIdent and n[0][0].eqIdent("isMainModule")

proc isDispatch(n: NimNode): bool {.compileTime.} =
  n.kind in {nnkCall, nnkCommand} and n.len > 0 and n[0].kind == nnkIdent and
    n[0].eqIdent("dispatch")

proc isDispatchMulti(n: NimNode): bool {.compileTime.} =
  n.kind in {nnkCall, nnkCommand} and n.len > 0 and n[0].kind == nnkIdent and
    n[0].eqIdent("dispatchMulti")

proc firstPara(s: string): string {.compileTime.} =
  for line in s.splitLines:
    let t = line.strip
    if t.len == 0: break
    if result.len > 0: result.add ' '
    result.add t

proc moduleDocText(top: NimNode): string {.compileTime.} =
  var parts: seq[string]
  for stmt in top:
    if stmt.kind == nnkCommentStmt: parts.add stmt.strVal
    else: break
  result = parts.join("\n").strip
  if result.len > 0: result.add "\n\n"

proc findDispatchStmt(n: NimNode): NimNode {.compileTime.} =
  if isDispatch(n) or isDispatchMulti(n): return n
  for k in n:
    let r = findDispatchStmt(k)
    if r != nil: result = r

proc categoryOf(cmd: string): string {.compileTime.} =
  ## Heading of the `categories` group holding `cmd`, or "" if none.
  for (title, cmds) in categories:
    for c in cmds:
      if c == cmd: return title

proc orderByCategory(rows: seq[(string, string)]): seq[(string, string)]
    {.compileTime.} =
  ## Put `rows` in `categories` order; append any command without a group.
  var seen: seq[string]
  for (_, cmds) in categories:
    for c in cmds:
      for (nm, ds) in rows:
        if nm == c and nm notin seen:
          result.add (nm, ds); seen.add nm
  for (nm, ds) in rows:
    if nm notin seen: result.add (nm, ds)

proc seqOfString(): NimNode {.compileTime.} =
  newTree(nnkBracketExpr, ident "seq", ident "string")


# ------------------------- manual CLI support -------------------------
proc whenBranch(cond: NimNode; parts: seq[NimNode]): NimNode {.compileTime.} =
  result = if cond == nil: newTree(nnkElse, newStmtList())
           else: newTree(nnkElifBranch, cond, newStmtList())
  let b = result[^1]
  for s in parts: b.add s
  if parts.len == 0: b.add newTree(nnkDiscardStmt, newEmptyNode())

proc splitWhenImports(n: NimNode): (NimNode, NimNode) {.compileTime.} =
  var hi = newTree(nnkWhenStmt)
  var bi = newTree(nnkWhenStmt)
  var anyH, anyB = false
  for br in n:
    let isElif = br.kind == nnkElifBranch
    let cond = if isElif: br[0] else: nil
    let body = if isElif: br[1] else: br[0]
    var imps, rest: seq[NimNode]
    for s in stmtsOf(body):
      if isImportStmt(s) or (s.kind == nnkWhenStmt and importOnly(s)):
        imps.add s
      else:
        rest.add s
    hi.add whenBranch(cond, imps)
    bi.add whenBranch(cond, rest)
    if imps.len > 0: anyH = true
    if rest.len > 0: anyB = true
  result = ((if anyH: hi else: nil), (if anyB: bi else: nil))

proc collectManual(n: NimNode; imports, body: var seq[NimNode]) {.compileTime.} =
  case n.kind
  of nnkStmtList:
    for s in n: collectManual(s, imports, body)
  of nnkImportStmt, nnkImportExceptStmt, nnkFromStmt, nnkIncludeStmt:
    imports.add n
  of nnkWhenStmt:
    if isMainWhen(n):
      for s in stmtsOf(n[0][1]): collectManual(s, imports, body)
    elif importOnly(n):
      imports.add n
    elif whenHasImports(n):
      let (hi, bi) = splitWhenImports(n)
      if hi != nil: imports.add hi
      if bi != nil: body.add bi
    else:
      body.add n
  else:
    body.add n

proc definesName(n: NimNode; name: string): bool {.compileTime.} =
  case n.kind
  of nnkIdentDefs:
    for i in 0 ..< n.len - 2:
      if n[i].kind == nnkIdent and n[i].eqIdent(name): return true
  of nnkVarTuple:
    for i in 0 ..< n.len - 1:
      if n[i].kind == nnkIdent and n[i].eqIdent(name): return true
  of nnkForStmt:
    if n.len > 0 and n[0].kind == nnkIdent and n[0].eqIdent(name): return true
  else: discard
  for k in n:
    if definesName(k, name): return true

proc stripSelfQual(n: NimNode; cmd: string): NimNode {.compileTime.} =
  if n.kind == nnkDotExpr and n.len == 2 and n[0].kind == nnkIdent and
     n[0].eqIdent(cmd):
    return copyNimTree(n[1])
  result = copyNimNode(n)
  for k in n: result.add stripSelfQual(k, cmd)

proc rewriteArgs(n: NimNode; cmd: string; argsId: NimNode): NimNode {.compileTime.} =
  if n.kind in {nnkCall, nnkCommand} and n.len >= 1 and n[0].kind == nnkIdent:
    if n[0].eqIdent("commandLineParams") and n.len == 1:
      return argsId
    if n[0].eqIdent("paramCount") and n.len == 1:
      return newTree(nnkDotExpr, argsId, ident "len")
    if n[0].eqIdent("paramStr") and n.len == 2:
      let i = n[1]
      if i.kind in nnkIntLit .. nnkUInt64Lit and i.intVal == 0:
        return newLit("bu " & cmd)
      return newTree(nnkBracketExpr, argsId,
        newTree(nnkInfix, ident "-", copyNimTree(i), newLit 1))
  if n.kind == nnkIdent and n.eqIdent("cmdCount"):
    return newTree(nnkInfix, ident "+",
      newTree(nnkDotExpr, argsId, ident "len"), newLit 1)
  if n.kind == nnkBracketExpr and n.len == 2 and n[0].kind == nnkIdent and
     n[0].eqIdent("cmdLine"):
    return newTree(nnkBracketExpr, argsId,
      newTree(nnkInfix, ident "-", copyNimTree(n[1]), newLit 1))
  result = copyNimNode(n)
  for k in n: result.add rewriteArgs(k, cmd, argsId)

# ------------------------- dispatch module preamble -------------------------
proc dispatchPreamble(cmd, doc: string): string {.compileTime.} =
  ## Shadow cligen's dispatch/dispatchMulti with macros that emit buRun.
  result = """
# --- bu dispatch shims (generated) ---
import std/macros
import cligen

const buCmdName = """ & escape(cmd) & "\n" & """
const buModuleDoc = """ & escape(doc) & "\n\n" & """

proc buCfg() =
  """ & (if cmd == "uce":
          "clCfg.hTabCols = @[clOptKeys, clDflVal, clDescrip]"
        else: "discard") & """

macro buDispatch(args: varargs[untyped]): untyped =
  var call = newCall(ident"dispatchCf")
  var hasCmd = false
  call.add args[0]
  for i in 1 ..< args.len:
    let a = args[i]
    call.add a
    if a.kind == nnkExprEqExpr and a.len == 2 and a[0].kind == nnkIdent and
       a[0].eqIdent("cmdName"):
      hasCmd = true
  if not hasCmd:
    call.add newTree(nnkExprEqExpr, ident"cmdName", newLit buCmdName)
  call.add newTree(nnkExprEqExpr, ident"cmdLine", ident"args")
  result = newProc(newTree(nnkPostfix, ident"*", ident"buRun"), [newEmptyNode(),
    newIdentDefs(ident"args", newTree(nnkBracketExpr, ident"seq", ident"string"))],
    newStmtList(newCall(ident"buCfg"), call))

macro buDispatchMulti(args: varargs[untyped]): untyped =
  var mdoc = buModuleDoc
  for i in 0 ..< args.len:
    let b = args[i]
    if b.kind == nnkBracket and b.len > 0 and b[0].kind == nnkStrLit:
      for j in 1 ..< b.len:
        let e = b[j]
        if e.kind == nnkExprEqExpr and e.len == 2 and e[0].kind == nnkIdent and
           e[0].eqIdent("doc") and e[1].kind in {nnkStrLit, nnkTripleStrLit}:
          mdoc = e[1].strVal.strip & "\n\n"
  let first = newTree(nnkBracket, newLit "multi",
    newTree(nnkExprEqExpr, ident"cmdName", newLit buCmdName),
    newTree(nnkExprEqExpr, ident"doc", newLit mdoc))
  var gen = newCall(ident"dispatchMultiGen", first)
  for i in 0 ..< args.len:
    let b = args[i]
    if b.kind == nnkBracket and b.len > 0 and b[0].kind == nnkStrLit: continue
    gen.add b
  let body = quote do:
    buCfg()
    `gen`
    if args.len > 0 and args[0] in ["-h", "--help", "--helpsyntax"]:
      multi(@["help"])
    else:
      multi(args)
  result = newProc(newTree(nnkPostfix, ident"*", ident"buRun"), [newEmptyNode(),
    newIdentDefs(ident"args", newTree(nnkBracketExpr, ident"seq", ident"string"))],
    body)

# --- original source follows ---
"""

# ------------------------- descriptions -------------------------
proc nimbleBinDescs(src: string): seq[(string, string)] {.compileTime.} =
  for line in src.splitLines:
    let t = line.strip
    if not t.startsWith("\""): continue
    let q = t.find('"', 1)
    if q < 0: continue
    let entry = t[1 ..< q]
    let hash = t.find('#', q)
    if hash < 0: continue
    let key = entry.split('=')[0]
    let ds = t[hash + 1 .. ^1].strip.replace("\\`", "`")
    if key.len > 0 and ds.len > 0: result.add (key, ds)

proc nimbleField(src, key: string): string {.compileTime.} =
  ## Value of string `key` in a .nimble file's contents.
  for line in src.splitLines:
    let t = line.strip
    if t.len > key.len and t.startsWith(key) and t[key.len] in {' ', '\t'} and
       '=' in t:
      var v = t.split('=', 1)[1].strip
      if v.len >= 2 and v[0] in {'"', '\''} and v[^1] == v[0]:
        v = v[1 .. ^2]
      return v

proc binDesc(descs: seq[(string, string)]; u: string): string {.compileTime.} =
  for (nm, ds) in descs:
    if nm == u: return ds

proc preprocess(cmd, src: string): string {.compileTime.} =
  ## Small source-level fixes for script-style utilities.
  if cmd == "noa":
    result = src.replace("a[1] == '-' and a[2] == '\\0'", "a == \"--\"")
  else:
    result = src

proc emit(path, content: string) {.compileTime.} =
  let old = if fileExists(path): readFile(path) else: ""
  if old != content: writeFile(path, content)

# ------------------------- driver macro -------------------------
macro generate(): untyped =
  if not fileExists("bu.nimble"):
    error("genbu: run from the bu repository root")
  if not dirExists(outDir): createDir(outDir)
  let nimble = readFile("bu.nimble")
  let descs = nimbleBinDescs(nimble)
  var seen: seq[string]
  var rows: seq[(string, string)]
  var cases: seq[string]
  var imports: seq[string]
  var generated = 0

  for u in utils:
    let cmd = u.split('/')[^1]
    # `notIn`/`not_in` lex as the `notin` keyword in an import statement.
    let modName = if cmd == "notIn": "notin_cmd" else: cmd
    if cmd in seen:
      error("genbu: duplicate command name `" & cmd & "`")
    seen.add cmd
    let src = preprocess(cmd, readFile(u & ".nim"))
    let top = parseStmt(src, u & ".nim")
    let header = "# Generated by tools/genbu.nim from " & u &
                 ".nim. Do not edit.\n"
    var stub = false
    when not defined(linux):
      stub = u in linuxOnly
    let delegate = u in delegated
    var moduleSrc: string
    if delegate:
      moduleSrc = header & "\nimport std/[os, osproc]\n\n" &
        "proc buRun*(args: seq[string]) =\n" &
        "  let exe = findExe(" & escape(cmd) & ")\n" &
        "  if exe.len == 0:\n" &
        "    quit \"bu " & cmd & ": standalone `" & cmd & "` not found in PATH\", 1\n" &
        "  quit execCmd(exe & \" \" & quoteShellCommand(args))\n"
    elif stub:
      moduleSrc = header & "\nproc buRun*(args: seq[string]) =\n" &
        "  quit \"bu " & cmd & ": Linux only\", 1\n"
    elif findDispatchStmt(top) != nil:
      var bodySrc = src
      bodySrc = bodySrc.replace("dispatchMulti", "buDispatchMulti")
      bodySrc = bodySrc.replace("dispatch ", "buDispatch ")
      bodySrc = bodySrc.replace("dispatch(", "buDispatch(")
      bodySrc = bodySrc.replace("isMainModule", "true")
      if "haveMagic" in src:
        # fkindc's standalone else-branch quits at module init; the stub below
        # handles the no-libmagic build instead.
        bodySrc = bodySrc.replace(
          "else: quit \"libmagic from file was not found when this program was built.\", 1",
          "else: discard")
        bodySrc.add "\nwhen not haveMagic:\n" &
          "  proc buRun*(args: seq[string]) =\n" &
          "    quit \"bu " & cmd &
          ": libmagic support was not available when bu was built\", 1\n"
      if cmd == "vip":
        discard  # delegated; see `delegated`
      if cmd == "uce":
        # Deferred into buCfg(); otherwise it would remove the type column
        # from every command's help in the combined binary.
        bodySrc = bodySrc.replace(
          "clCfg.hTabCols = @[clOptKeys, clDflVal, clDescrip]", "")
      moduleSrc = header & dispatchPreamble(cmd, moduleDocText(top)) & "\n" &
                  bodySrc
    else:
      # Script-style utility: splice its top-level code into `buRun` at compile
      # time.  `repr` cannot be used here: compiler renderTree writes an
      # `nnkStmtListExpr` (Nim's inline `(a; b)` form) back as a bare statement
      # list, so constructs like `if (x = f(); x)` no longer parse.  See
      # tools/splice.nim.
      moduleSrc = header & "\nimport tools/splice\n\n" &
                  "buModule(" & escape(u & ".nim") & ", " & escape(cmd) & ")\n"
    emit(outDir / (modName & ".nim"), moduleSrc)
    imports.add "import ./" & modName
    var desc = binDesc(descs, u)
    if desc.len == 0: desc = firstPara(moduleDocText(top))
    if desc.len == 0: desc = cmd
    rows.add (cmd, desc)
    cases.add "  of " & escape(cmd) & ": " & modName & ".buRun(args); true"
    inc generated

  rows = orderByCategory(rows)
  cases.sort()

  # Build the top-level help/usage text here so cligen can serve it as a usage
  # template.  Fixed 80 columns keeps it a compile-time constant.
  let version = nimbleField(nimble, "version")
  let author = nimbleField(nimble, "author")
  let license = nimbleField(nimble, "license")
  if version.len == 0:
    error("genbu: could not read `version` from bu.nimble")
  var lic = license
  var link = ""
  let bar = lic.find(" | ")
  if bar >= 0:
    link = lic[bar + 3 .. ^1].strip
    lic = lic[0 ..< bar].strip
  if link.len == 0: link = repoUrl
  var meta = version & " | " & lic & " | " & author
  if link.len > 0: meta.add " | " & link
  var help = "bu: B)asic|But-For U)tility Code/Programs\n" & meta & "\n\n" &
             "Usage: bu {SUBCMD} [subcommand-opts & args]\n\nSubcommands:\n"
  const nameCol = 9
  const maxWidth = 80
  let indent = repeat(' ', 2 + nameCol)
  let descW = max(20, maxWidth - indent.len)
  var lastCat = ""
  for (nm, ds) in rows:
    var cat = categoryOf(nm)
    if cat.len == 0: cat = "Other"
    if cat != lastCat:                  # one label per category, like a header
      help.add "\n" & cat & ":\n"
      lastCat = cat
    let lines = wrapWords(ds, descW, splitLongWords = false).splitLines
    help.add "  " & nm.alignLeft(nameCol) & lines[0] & "\n"
    for i in 1 ..< lines.len:
      help.add indent & lines[i] & "\n"

  var stopWords: seq[string]
  for (nm, _) in rows: stopWords.add nm
  stopWords.add "help"
  stopWords.sort()

  var reg = "# Generated by tools/genbu.nim. Do not edit.\n"
  for i in imports: reg.add i & "\n"
  reg.add "\nconst buCommands* = [\n"
  for (nm, ds) in rows:
    reg.add "  (" & escape(nm) & ", " & escape(ds) & "),\n"
  reg.add "]\n\nconst buHelpText* = " & escape(help) & "\n"
  reg.add "\nconst buUsage* = " & escape(help.replace("$", "$$")) & "\n"
  reg.add "\nconst buVersion* = " & escape(version) & "\n"
  reg.add "\nconst buStopWords* = @[\n"
  for w in stopWords: reg.add "  " & escape(w) & ",\n"
  reg.add "]\n\nproc runGenerated*(name: string; args: seq[string]): bool =\n"
  reg.add "  case name\n"
  for c in cases: reg.add c & "\n"
  reg.add "  else: false\n"
  emit(outDir / "registry.nim", reg)

  echo "genbu: generated ", generated, " modules in ", outDir, "/"
  result = newStmtList()

generate()
