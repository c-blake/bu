# Package
version     = "0.19.3"
author      = "Charles Blake"
description = "B)asic|But-For U)tility Code/Programs (Usually Nim & With Unix/POSIX/Linux Context)"
license     = "MIT/ISC"

when defined(Windows):
 bin         = @[
# "catz",       # Generalize `zcat` to many encodings, not merely `gzip`
# "ft",         # file typer {i-node type, not file(1)/libmagic(3) type}
# "only",       # file(1)/libmagic tool to emit files whose types match
# "fkindc",     # file(1)/libmagic tool to histogram file types
  "notIn",      # Helper to manage semi-mirrored file trees

  "dfr",        # d)isk fr)ee; `df` with color coding & modern defaults
# "lncs",       # analyze a file tree for hard link structure
# "du",         # Slight improvement on GNU du
# "rr",         # Mostly a short alias for rm -rf but also faster
# "dups",       # Fast finder of exact duplicate files
  "fpr",        # File Pages Resident reporting utility like fincore
# "mova",       # move that remains atomic across EXDEV, but may fail with ENOSPC

# "cbtm",       # Back up & restore new Linux b-time stamps (creation/birth)
# "dirt",       # Recursively set dir time stamp to that of newest entry
  "fage",       # file age according to various timestamps/rules
# "newest",     # b-time supporting \`find -printf|sort|tail\`
# "since",      # b-time supporting \`find -Xnewer\`
# "saft",       # SAve&restore File Times across a command operating on them
  "bu/tmath",   # Convert/do arithmetic directly upon date & time formats
  "mk1",        # Very fast `make` for many 1-to-1 input-output mappings

  "memlat",     # Measure memory latency at various size scales
  "fread",      # Like `cat` but just read data (no writes)
# "ru",         # Resource Usage measurement { high-res/nicer time(1) }
  "etr",        # e)stimate t)ime r)emaining using subcommands for %done
  "bu/eve",     # Extreme Value Estimator (*true* max|min of infinite sample)
  "tim",        # Uncertain time comparison via repeated sampling & `eve`
  "bu/emin",    # tim-compat Min Value Estimator for programs writing own dt's
  "edplot",     # Generate EDF & its confidence bands files & plot scripts
  "keydowns",   # Assess string complexity in terms of a human cost

  "align",      # Align text with better ergonomics than BSD `column`
  "flow",       # Flow text lines into as many columns as fit with aligned output
  "tails",      # Terminal-friendly & generalized head & tail
  "cols",       # Extract just some columns from a text file/stream
  "adorn",      # Add prefix &| suffix to various text file/stream columns
  "k1st",       # De-duplicate records by a delimited key field
  "rp",         # A row processor program-generator maybe replacement for AWK
  "crp",        # C row processor program-generator port of `rp`
  "bu/colSort", # Sort *within* the columns of rows
  "cstats",     # Preserve Context/Compute Column stats filter

  "cfold",      # Context folding (like csplit but to wrap lines)
  "unfold",     # Oft neglected inverse-to-wrapping/folding process
  "ww",         # Dynamic programming based word wrapper
  "widths",     # Compute & emit line widths/lengths | distro
# "jointr",     # Join strace "unfinished ..." with conclusion
  "ndelta",     # Numerical difference between two reports utility
  "nLoc",       # Measure normalized Lines of code
  "tmpls",      # A fast string template interpolater

  "topn",       # Fast, streaming 1-pass top-N over M columns
  "oft",        # Approximately most often items via a low-memory algorithm
  "uce",        # Unique/distinct Count Estimate via a low-memory algorithm

# "holes",      # Show maps of data & in-FS-allocation holes
# "fsids",      # file system user & group id histogram
# "chom",       # Enforce group owner & segregated perms in file trees
# "thermctl",   # Thermal Control for before CPU makers thermally throttled
# "pid2",       # Wrap Linux process PID table to first past target
# "sr",         # System Request Key; Rapidly act on Linux systems

# "vip",        # Visual Interactive Pick; `percol`/`fzf`-like filter
  "noc",        # stdin-out filter to strip ANSI CSI/OSC/SGR color escape seqs
  "tw",         # terminal-width clip/cropper with m-row bounding capability
  "tslice",     # UTF8-ANSI SGR aware text slicer with Python-like ':'
  "tattr",      # Terminal attribute access (like cligen/humanUt)
# "wsz",        # Report terminal size in cells, pixels, and cell size

  "noa",        # "--"-aware Python-like indexing of non-option arguments
  "okpaths",    # Validate/trim PATH-like vars by probing the system
  "zeh",        # Zsh Extended History Manipulations (eg. fast k-way merge)
  "nrel",       # Edit .nimble version, commit, tag, push & maybe release
  "dirq",       # Kind of its own system-building atom thing
# "funnel",     # A reliable, record boundary respecting "FIFO funnel"
# "stripe",     # Run jobs in parallel w/slot key vars/seqNos/shell elision
  "bu/rs",      # Reservoir Subset/Sampler Of Lines In A File/[T] library
  "wgt",        # Weighted random sampler with fancy weighting
  "bu/zipf",    # Random samples according to Zipf distribution
  "niom",       # nio moments w/hard dep on adix efficient histogram/quantiles
  "ac",         # aped commands with aping rules stored in local file tree
  "cns",        # command-namespaces multi-cmd dispatch from simple cfg files
 ]
else:
 bin         = @[
  "catz",       # Generalize `zcat` to many encodings, not merely `gzip`
  "ft",         # file typer {i-node type, not file(1)/libmagic(3) type}
  "only",       # file(1)/libmagic tool to emit files whose types match
  "fkindc",     # file(1)/libmagic tool to histogram file types
  "notIn",      # Helper to manage semi-mirrored file trees

  "dfr",        # d)isk fr)ee; `df` with color coding & modern defaults
  "lncs",       # analyze a file tree for hard link structure
  "du",         # Slight improvement on GNU du
  "rr",         # Mostly a short alias for rm -rf but also faster
  "dups",       # Fast finder of exact duplicate files
  "fpr",        # File Pages Resident reporting utility like fincore
  "mova",       # move that remains atomic across EXDEV, but may fail with ENOSPC

  "cbtm",       # Back up & restore new Linux b-time stamps (creation/birth)
  "dirt",       # Recursively set dir time stamp to that of newest entry
  "fage",       # file age according to various timestamps/rules
  "newest",     # b-time supporting \`find -printf|sort|tail\`
  "since",      # b-time supporting \`find -Xnewer\`
  "saft",       # SAve&restore File Times across a command operating on them
  "bu/tmath",   # Convert/do arithmetic directly upon date & time formats
  "mk1",        # Very fast `make` for many 1-to-1 input-output mappings

  "memlat",     # Measure memory latency at various size scales
  "fread",      # Like `cat` but just read data (no writes)
  "ru",         # Resource Usage measurement { high-res/nicer time(1) }
  "etr",        # e)stimate t)ime r)emaining using subcommands for %done
  "bu/eve",     # Extreme Value Estimator (*true* max|min of infinite sample)
  "tim",        # Uncertain time comparison via repeated sampling & `eve`
  "bu/emin",    # tim-compat Min Value Estimator for programs writing own dt's
  "edplot",     # Generate EDF & its confidence bands files & plot scripts
  "keydowns",   # Assess string complexity in terms of a human cost

  "align",      # Align text with better ergonomics than BSD `column`
  "flow",       # Flow text lines into as many columns as fit with aligned output
  "tails",      # Terminal-friendly & generalized head & tail
  "cols",       # Extract just some columns from a text file/stream
  "adorn",      # Add prefix &| suffix to various text file/stream columns
  "k1st",       # De-duplicate records by a delimited key field
  "rp",         # A row processor program-generator maybe replacement for AWK
  "crp",        # C row processor program-generator port of `rp`
  "bu/colSort", # Sort *within* the columns of rows
  "cstats",     # Preserve Context/Compute Column stats filter

  "cfold",      # Context folding (like csplit but to wrap lines)
  "unfold",     # Oft neglected inverse-to-wrapping/folding process
  "ww",         # Dynamic programming based word wrapper
  "widths",     # Compute & emit line widths/lengths | distro
  "jointr",     # Join strace "unfinished ..." with conclusion
  "ndelta",     # Numerical difference between two reports utility
  "nLoc",       # Measure normalized Lines of code
  "tmpls",      # A fast string template interpolater

  "topn",       # Fast, streaming 1-pass top-N over M columns
  "oft",        # Approximately most often items via a low-memory algorithm
  "uce",        # Unique/distinct Count Estimate via a low-memory algorithm

  "holes",      # Show maps of data & in-FS-allocation holes
  "fsids",      # file system user & group id histogram
  "chom",       # Enforce group owner & segregated perms in file trees
  "thermctl",   # Thermal Control for before CPU makers thermally throttled
  "pid2",       # Wrap Linux process PID table to first past target
  "sr",         # System Request Key; Rapidly act on Linux systems

  "vip",        # Visual Interactive Pick; `percol`/`fzf`-like filter
  "noc",        # stdin-out filter to strip ANSI CSI/OSC/SGR color escape seqs
  "tw",         # terminal-width clip/cropper with m-row bounding capability
  "tslice",     # UTF8-ANSI SGR aware text slicer with Python-like ':'
  "tattr",      # Terminal attribute access (like cligen/humanUt)
  "wsz",        # Report terminal size in cells, pixels, and cell size

  "noa",        # "--"-aware Python-like indexing of non-option arguments
  "okpaths",    # Validate/trim PATH-like vars by probing the system
  "zeh",        # Zsh Extended History Manipulations (eg. fast k-way merge)
  "nrel",       # Edit .nimble version, commit, tag, push & maybe release
  "dirq",       # Kind of its own system-building atom thing
  "funnel",     # A reliable, record boundary respecting "FIFO funnel"
  "stripe",     # Run jobs in parallel w/slot key vars/seqNos/shell elision
  "bu/rs",      # Reservoir Subset/Sampler Of Lines In A File/[T] library
  "wgt",        # Weighted random sampler with fancy weighting
  "bu/zipf",    # Random samples according to Zipf distribution
  "niom",       # nio moments w/hard dep on adix efficient histogram/quantiles
  "ac",         # aped commands with aping rules stored in local file tree
  "cns",        # command-namespaces multi-cmd dispatch from simple cfg files
 ]

# Dependencies
requires "nim >= 2.0.0", "cligen >= 1.13.2",
         "adix >= 0.7.9", "nio >= 0.8.0", "fitl >= 0.6.7", "spfun >= 0.7.7"

installFiles = @["README.md"]
import std/[os, strutils]
after install:  # Maybe in 2026 `uninstall` clean-up works (if even should?)
  let sub = "BU".getEnv                 # BU=bu/ => links in nimble's bin/bu/
  let nbin = thisDir().parentDir.parentDir/"bin"
  if (let base = "CNS".getEnv("bu"); base.len > 0):
    let all = "CNS_ALL_BU".existsEnv
    var have: seq[string]                # `bin` mixes "x" & "bu/x" spellings
    var dropped = 0
    if not all:
      for b in bin: have.add b.splitFile.name
    var o = "# .INI-style file for `cns` in https://github.com/c-blake/bu/\n"
    o.add "doc = \"\"\"*bu*: *B*)asic | *B*)ut-For *U*)tility Programs\"\"\"\n"
    if sub.len > 0: o.add "path = \"" & nbin/sub & "\"\n"
    for ln in readFile("README.md").splitLines: # potato parser for README.md
      if ln.len > 2:
        if ln.startsWith("# "): o.add "[\""; o.add ln[2..^1]; o.add "\"]\n"
        if ln.startsWith("["):
          if (let eoa = ln.find("]("); eoa != -1):        # End Of Anchor text
            if (let fs = ln[1..<eoa].split(" - "); fs.len == 2):  # 2 fields
              let key = fs[0].splitFile.name
              if all or key in have:
                o.add key; o.add " = \""
                o.add fs[1].multiReplace({"\\`":"`", "\\":"\\\\", "\"":"\\\""})
                o.add "\"\n"
              else: inc dropped
    let cD = getConfigDir()/"cns"
    var cf = cD/base
    var n  = 0
    while cf.fileExists:                    # stop re-install from littering
      if readFile(cf) == o: break           # identical copy already exists
      inc n; cf = cD/base & "." & $n
    if not cf.fileExists:
      try:
        if not cD.dirExists: mkDir cD
        cf.writeFile o
        echo "bu: CNS=",base," made ",cf," { CNS=\"\" blocks }"
        if dropped > 0:
          echo "bu: omitted ",dropped," entries not in `bin`; Set CNS_ALL_BU to keep"
      except: echo "bu: COULD NOT CREATE ",base," INI FILE"
  else: echo "bu: CNS=\"\": Not installing \"cns/bu\"."
  if sub.len > 0:
    mkDir nbin/sub
    for b in bin:
      let n = b.splitFile.name          # `cns` stays on $PATH
      let d = if n == "cns": nbin else: nbin/sub
      exec "ln -sf " & quoteShell(thisDir()/b) & " " & quoteShell(d/n)
    echo "bu: linked into ",nbin/sub,"; EXPECT nimble Post-hook error"
    return false                        # Stops nimble making flat links
# rmFile "README.md"    # nimble prompts; Sigh:Not meant for non-interactive use
