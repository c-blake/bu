## Turn a script-style utility's top-level code into `buRun` for the `bu`
## multi-call binary, at compile time.
##
## `tools/genbu.nim` must *not* write such a module back out with `repr`: the
## macro `repr` uses compiler `renderTree`, which renders an `nnkStmtListExpr`
## -- Nim's inline `(a; b)` form, used by these utilities in conditions and
## operands -- as a bare newline-separated statement list.  That is only valid
## in statement position, so `if (x = f(); x)` and `m*(if c: a else: b)` come
## back mangled and the generated module no longer parses.  Returning the AST
## from this macro hands it straight to the compiler, with no rendering at all.
##
## The utilities' `argv` accessors (`paramStr` etc.) are provided as local
## templates that read the `args` passed to `buRun` instead, so the spliced
## body keeps its original spelling.
import std/[macros, os, strutils]

const repoRoot = currentSourcePath().parentDir.parentDir
  ## Directory holding the utility sources; `splice.nim` lives in `tools/`.

type BuCmdLine* = object
  ## `argv`-like view over `buRun`'s `args`, with index 0 the command name.
  ## A plain object avoids capturing a local in the utilities' inline iterators.
  cmd*: string
  args*: seq[string]

proc `[]`*(l: BuCmdLine; i: int): string =
  if i == 0: l.cmd else: l.args[i - 1]

proc len*(l: BuCmdLine): int = l.args.len + 1

proc isImportLike(n: NimNode): bool {.compileTime.} =
  n.kind in {nnkImportStmt, nnkImportExceptStmt, nnkFromStmt, nnkIncludeStmt}

proc importOnly(n: NimNode): bool {.compileTime.} =
  ## True if `n` contains only imports, possibly nested in `when` branches.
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
      let b = if br.kind == nnkElifBranch: br[1] else: br[0]
      if not importOnly(b): return false
      any = true
    any
  else: false

proc isMainWhen(n: NimNode): bool {.compileTime.} =
  n.kind == nnkWhenStmt and n.len > 0 and n[0].kind == nnkElifBranch and
    n[0].len == 2 and n[0][0].kind == nnkIdent and n[0][0].eqIdent("isMainModule")

proc stmtsOf(n: NimNode): seq[NimNode] {.compileTime.} =
  if n.kind == nnkStmtList:
    for k in n: result.add k
  else:
    result.add n

proc whenHasImports(n: NimNode): bool {.compileTime.} =
  if isImportLike(n): return true
  if n.kind == nnkWhenStmt:
    for br in n:
      let b = if br.kind == nnkElifBranch: br[1] else: br[0]
      for s in stmtsOf(b):
        if whenHasImports(s): return true

proc whenBranch(cond: NimNode; parts: seq[NimNode]): NimNode {.compileTime.} =
  result = if cond == nil: newTree(nnkElse, newStmtList())
           else: newTree(nnkElifBranch, cond, newStmtList())
  let b = result[^1]
  for s in parts: b.add s
  if parts.len == 0: b.add newTree(nnkDiscardStmt, newEmptyNode())

proc splitWhenImports(n: NimNode): (NimNode, NimNode) {.compileTime.} =
  ## Split a `when` that mixes imports and statements, as in pid2.nim's
  ## `when defined(linux): import cligen/osUt; setAffinity(..)`, into an
  ## import-only `when` (hoisted to module scope) and a statement `when`.
  var hi = newTree(nnkWhenStmt)
  var bi = newTree(nnkWhenStmt)
  var anyH, anyB = false
  for br in n:
    let isElif = br.kind == nnkElifBranch
    let cond = if isElif: br[0] else: nil
    let body = if isElif: br[1] else: br[0]
    var imps, rest: seq[NimNode]
    for s in stmtsOf(body):
      if isImportLike(s) or (s.kind == nnkWhenStmt and importOnly(s)):
        imps.add s
      else:
        rest.add s
    hi.add whenBranch(cond, imps)
    bi.add whenBranch(cond, rest)
    if imps.len > 0: anyH = true
    if rest.len > 0: anyB = true
  result = ((if anyH: hi else: nil), (if anyB: bi else: nil))

proc preprocess(cmd, src: string): string {.compileTime.} =
  ## Small source-level fixes for script-style utilities.
  if cmd == "noa":
    # Reads past the end of "-" | "--" relying on C-string NUL termination.
    result = src.replace("a[1] == '-' and a[2] == '\\0'", "a == \"--\"")
  else:
    result = src

macro buModule*(srcPath: static[string]; cmd: static[string]): untyped =
  ## Emit the module for one script-style utility: its imports, a `buCmdName`
  ## constant, and `buRun*` wrapping the utility body.
  let top = parseStmt(preprocess(cmd, readFile(repoRoot / srcPath)))
  var imps = newStmtList()
  var body = newStmtList()
  for s in top:
    if isImportLike(s) or (s.kind == nnkWhenStmt and importOnly(s)):
      imps.add s
    elif isMainWhen(s):
      for x in s[0][1]: body.add x
    elif s.kind == nnkWhenStmt and whenHasImports(s):
      let (hi, bi) = splitWhenImports(s)
      if hi != nil: imps.add hi
      if bi != nil: body.add bi
    else:
      body.add s

  let shims = quote do:
    template cmdLine: BuCmdLine = BuCmdLine(cmd: buCmdName, args: args)
    template cmdCount: int = args.len + 1
    template paramCount(): int = args.len
    template paramStr(i: int): string =
      (if i == 0: buCmdName else: args[i - 1])
    template commandLineParams(): seq[string] = args

  var runBody = newStmtList()
  for s in shims: runBody.add s
  for s in body: runBody.add s

  let run = newProc(newTree(nnkPostfix, ident"*", ident"buRun"),
    [newEmptyNode(), newIdentDefs(ident"args",
      newTree(nnkBracketExpr, ident"seq", ident"string"))], runBody)
  let cst = newTree(nnkConstSection,
    newTree(nnkConstDef, ident"buCmdName", newEmptyNode(), newLit(cmd)))
  result = newStmtList(imps, cst, run)
