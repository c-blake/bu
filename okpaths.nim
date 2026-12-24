import std/[os, posix, strutils, sets]

if paramCount() < 1 or  paramCount() mod 5 != 0: quit """Usage:
  okpaths [VARNM DELIM(:) ITYPE{bcdpfls}(d) PERMS{rwx}(rx) DEDUP{FL*}(F)] [..]

echos re-assembled value for $VARNM delimited by char DELIM where each element
kept is i-node ls-type ITYPE with permissions PERMS & optional de-duplication.

Eg., eval `okpaths PATH : d rx F` keeps only F)irst (r)ead-e(x)ecutable (d)irs
in :-delim PATH.  DEDUP starting with 'L' means keep L)ast PATH-entry instead
& other means no de-dup (this is case-insensitive).

This is nice in rc/init scripts for Unix shells since there are several such
variables (e.g. LD_LIBRARY_PATH) and re-searching perm-blocked, wrong type or
otherwise inaccessible entries every search is wasteful.

Blocks of the 5 params can repeat (since fork&exec add to shell init time).""",0

for shf in countup(0, paramCount()-1, 5):
  let delim = if paramCount()>1+shf: paramStr(2+shf)[0]         else: ':'
  let kinds = if paramCount()>2+shf: paramStr(3+shf)            else: "d"
  let perms = if paramCount()>3+shf: paramStr(4+shf)            else: "rx"
  let dedup = if paramCount()>4+shf: paramStr(5+shf).toUpper[0] else: 'F'

  func kind(mode: Mode): char =
    if   mode.S_ISBLK : 'b'
    elif mode.S_ISCHR : 'c'
    elif mode.S_ISDIR : 'd'
    elif mode.S_ISFIFO: 'p'
    elif mode.S_ISREG : 'f'
    elif (when not defined(windows): mode.S_ISLNK  else: false): 'l'
    elif (when not defined(windows): mode.S_ISSOCK else: false): 's'
    else: '.'

  proc perm(perms: string): cint =
    if 'r' in perms: result = result or R_OK
    if 'w' in perms: result = result or W_OK
    if 'x' in perms: result = result or X_OK

  type Id = (Dev, Ino)
  proc id(st: Stat): Id = (st.st_dev, st.st_ino)
  let prms = perm(perms)
  var res: seq[string]            # Result to output (re-joined with delim)
  var ids: seq[Id]                # i-node identity; [i] tracks res[i]
  var st: Stat
  var did: HashSet[Id]
  for e in paramStr(1+shf).getEnv.split(delim):
    let ec = e.cstring
    if (if 'l' in kinds: lstat(ec, st) else: stat(ec, st)) == 0 and
       st.st_mode.kind in kinds and access(ec, prms) == 0:
      if dedup == 'F':            # F)irst retention
        if st.id     notin did:   # Only add if have not already
          res.add e
          did.incl st.id
      elif dedup == 'L':          # L)ast retention
        if st.id in did:          # Already added; First delete [old]
          let id = ids.find(st.id)
          res.delete id
          ids.delete id
        did.incl st.id            # Add it
        ids.add st.id
        res.add e
      else:                       # Not de-duplicating
        res.add e

  echo paramStr(1+shf),"=",join(res, $delim)
