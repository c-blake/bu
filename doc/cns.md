# Command Namespaces (`cns`)
`cns` was motivated by [bu issue 13](https://github.com/c-blake/bu/issues/13):
how can a collection of independently executable programs be conveniently
exposed under one command namespace that also aids discoverability if there are
many such commands?  Many workarounds exist (see Related Work) with various
trade-offs.  If you like an existing one, have at it.  The `cns` answer is a
simple, config-file-driven multi-command dispatcher -- essentially a dynamically
reconfigurable namespace maker with help generation & dispatch to separately
executable programs, rather than a framework for implementing subcommands.

# Usage
Can be run either by `{[/../bin/]NS -> cns} subCommand` where the namespace
stub, `NS` is taken from the `argv[0]` under which `cns` itself is run or by
`cns NS subCommand` (the latter if installing under a hard/symbolic
link/whole file copy is a problem for you).

The namespace is defined by a `NS[.ini]` file within dirs of `PathSep`-separated
`CNSPATH`(`${XDG_CONFIG_HOME-$HOME/.config}/cns/` if unset/"") with format like:
```
doc  = """*bu*: *B*)asic | *B*)ut-For *U*)tility Programs"""
path = "~/libexec/bu/"          # Try this dir first..
path = "/usr/local/bin/foo/"    # ..then this dir, then $PATH
["Benchmarking (How Long)"]     # help group header; quote if has ()&+ etc.
tm   = "{tim}Uncertain time comparison via repeated sampling & `eve`"
```
Then `bu tm` runs `tim`.  When you run just *NS* (e.g. just `bu` in the above
eg.), you get a dump of descriptions with optional group headers.  (`NS -h` or
`NS --help` or `NS help` all produce this same message.)

Each `key` in `key = "[{program}]description"` is matched to style-insensitive
unique prefixes (e.g. `bu v` works if unambiguous).  `doc` & descriptions go
through `clCfg.render` which uses [`cligen` color configuration](
https://github.com/c-blake/cligen/wiki/Example-Config-File).  `cns` also honors
[`CLSYNTAX`](https://github.com/c-blake/clsyntax) (full & exact, anyway).

`program` defaults to be `key` but can be overridden inline in the description
as shown.  Only a `{program}` starting with `/`, `./` or `../` bypasses `path=`
directories and `$PATH` lookup; other names, even with a `'/'`, are searched.

`cns` exec(2)s the subcommand, replacing itself:[^1] no `cns` process lingers,
and signals, tty and exit status are the subcommand's own.  `cns` itself exits 1
on a usage error, 2 on a config error, and 127 if the program isn't found.

Just as `git-foo` & Zsh `PATH_DIRS` allow multi-source `NS/sub`s for multiple
`NS[-/]` in `PATH`, `cns` provides this for `NS<space>` by taking its keys (&
helps & group membership) from the first `NS` in `CNSPATH` where a command key
appears. `path=` entries accumulate. First nonempty `doc=` wins.  Set `CNSWHICH`
to follow each command's help with the result of a `path=` & `$PATH` search.  If
`${#CNSWHICH}` is 0, only the first find shows, else each shows on its own line.
(This may be a superset of choices actually available.)

# Example: Configuring for bu/ itself
```sh
r=${XDG_CONFIG_HOME-$HOME/.config}/cns
mkdir -p "$r"
(echo 'doc = """*bu*: *B*)asic | *B*)ut-For *U*)tility Programs""" '
 awk '/^#/{ sub(/^#+ */, ""); print "[\"" $0 "\"]" }
     /^\[/{ sub(/^\[(bu\/)?/, ""); sub(/\]\(.*$/, "")
            gsub(/\\`/, "`"); gsub(/"/, "\\\""); sub(/ - /, " = \"")
            print $0 "\"" }' < README.md) > "$r"/bu
```
You may be able to run this by piping the output of this to a shell:
`sed -n '/cns$/,/bu$/p' < doc/cns.md #| sh`

Similar code is in `bu.nimble` run in the after install hook unless you opt-out
with, e.g. `CNS= nimble install bu` (which if you set `CNS_ALL_BU` includes all
`bu` utilities instead of only the ones for your OS).  To avoid clobbering
possibly user-edited data, the default install may make `bu.1`, `bu.2`, etc. (or
`b.1`, `b.2` if you install with `CNS=b` like me) as `README.md` evolves which
may then require manual clean-up.  NOTE: The installer *DOES NOT* `ln -s
$(command -v cns) $HOME/bin/bu` since `~/bin` is not a universal convention.
You will need to do that once manually if you want to run things as `bu tim ...`
rather than `cns bu tim ...`.

# Example: Zsh Completion

You can maybe just manually put this into some _cns file:
```zsh
#compdef cns bu
local cD=${XDG_CONFIG_HOME:-$HOME/.config}/cns nsIx=2 cmdIx cf ns=${words[2]}

[[ ${words[1]:t} == cns ]] || nsIx=1 # Call via NS symLn
((cmdIx = nsIx + 1))
ns=${words[nsIx]}

((nsIx==2 && CURRENT==2)) && { # Complete NS names: cns <TAB>
  local -aU names; local f
  for f in "$cD"/*(N-.); do names+=( "${f:t:r}" ); done
  _describe 'namespace' names
  return; }

cf=$cD/$ns                     # Find namespace configuration
[[ -f $cf ]] || cf=$cf.ini
[[ -f $cf ]] || return 1

((CURRENT==cmdIx)) && {        # Complete command names with descriptions
  local -a cmds=( "${(@f)$(awk -F= 'NF >= 2 {   # NOT A FULL .INI PARSER
    k = $1; v = substr($0, index($0, "=") + 1)
    gsub(/^[[:space:]]+|[[:space:]]+$/, "", k)
    gsub(/^[[:space:]]+|[[:space:]]+$/, "", v)
    sub(/^"/, "", v); sub(/"$/, "", v)
    sub(/^\{[^}]*\}/, "", v)
    if (k != "doc" && k != "path") print k ":" v }' "$cf")}" )
  _describe 'subcommand' cmds
  return; }

shift $((cmdIx - 1)) words     # Delegate arg complete to actual command
((CURRENT -= cmdIx - 1))
_normal
```
but note this doesn't handle any `CNSPATH` overlays yet.

# Related Work
The motivating problem is particularly sad for collections of small, independent
utilities.  Their names can be short & mnemonic within their own collection
without global uniqueness.  `$PATH` order can select among collisions, and tools
like `direnv` or `nix shell` switch `$PATH` per context, but a caller wanting 2+
`tim`s at once must disambiguate somehow - prefix, suffix, infix, etc.

Explicit name extension (via pre/in/suf-fix aliases/shell funcs/wrappers/etc.)
like `ns-tim` is one way, but sacrifices brevity (sort of - recoverable via yet
more work w/alias/symlink forests).  `setopt path_dirs` in `Zsh` allows
old-style directory-qualified names (like `mh/inc` from a `/usr/bin/mh/`
sub-tree), while users can selectively add `/usr/bin/mh/` to their `PATH` --
basically an `ns/` prefix notation.  This is a simple, easy arrangement popular
for `*/include/`s to keep `cc -I` search paths short, but POSIX enshrined a rule
blocking it for commands in shells.[^2]  Another way to express the needed
relaxation is to allow targets to be relative to PATH-entries unless the caller
gives you an FS traversal start point like `/` or `./`.

Beyond explicit name extension (`ns-`) & PATH-controllable dir-qualification
(`"ns/"`) lies the `cns` answer: `"ns "`.  Well known multi-call programs like
[BusyBox](https://www.busybox.net/) & generators like OpenBSD
[`crunchgen`](https://man.openbsd.org/crunchgen.8) relate but are configured at
build-time.  These are also space-saving focused as shown by their use of
symlink farms to alias the multi-command back to its unqualified form ("dual" to
the qualification `cns` provides).  While saving on space, linking into a
monolithic file adds constraints of both buildability & existence.  Meanwhile
`cns` does not even need subcommands to be installed on a system unless they are
run (again, trade-offs, e.g. help dumping does not verify existence).  Parsing a
small file at runtime is unlikely to cost much compared with an extra
[`exec*(2)`](https://man7.org/linux/man-pages/man3/exec.3.html) which seems
necessary for full generality.  `git` goes further often allowing *either* `git
foo` or `git-foo`.

There are also some fairly close problem-adjacent tools, none of which seemed
quite right:

Tool            |Registry  |How it compares
----------------|----------|--------------------------------------------------
command-wrapper[^3] |Dhall file|Help&Completion; `exec`+alias needs no NS-sub
subcommander[^4]|NS.d/     |NS looks for symLn NS, NS.d/ near symLn & ~/.NSrc
jan (Rust)[^5]  |YAML tree |Exec,Argv,Aliases&Help; jan use picks tree, not `$0`
sub[^6]         |libexec/  |Help; Symlinks provide aliases
ahoy[^7]        |.ahoy.yml |Help&Aliases; runs by `bash -c` by default
sd (Zsh)[^8]    |~/sd/ tree|Help&Completion; Using `$0` only unimplemented idea
just[^9]        |justfile  |(maybe `env -S`)-shebang=>file itself nmCmd w/--list

The closest is `command-wrapper`.  Cons relative to `cns`: `command-wrapper` 1)
over 10,000 lines of Haskell vs. 120 lines of Nim, 2) uses a config syntax I
never heard of before hearing of it (Dhall), 3) has a much more ornate config
file in general, 4) cannot just use some existing `cligen` markdown-lite color
set up for help (but has some hard-coded, non-themed ANSI SGR highlight, with
`NO_COLOR` support even), 5) does not support MS Windows, 6) does not have
flexible `CNSPATH` overlays, 7) does not have `CNSWHICH` origin debug, 8) does
not honor `CLSYNTAX`, 9) does not support style or prefix matching, and 10) has
a last commit in late 2020 with 150 TODOs in source tree and a big TODO.md
(i.e. seems more "abandoned" than "finished").

[^1]: Only on POSIX - on Windows it waits for a (**MUST BE .exe!**) kid to die.
[^2]: POSIX makes any slash in command names bypass `PATH` search. The rationale
says it's needed to ensure a specific executable is invoked, given the
precedence of shell built-ins & functions ([Command Search](
https://pubs.opengroup.org/onlinepubs/9799919799/xrat/V4_xcu_chap02.html)).  I
don't personally see how this rationale motivates anything beyond the prefix.
1992plan9/Jan-91 Rakitzis-0.9 `rc`/Zsh `PATH_DIRS` search `PATH` only if names
do not *start* with `/`, `./` or `../`.  To be fair, POSIX did faithfully
document common practice.  The misstep was more said practice (maybe following a
Multics rule stated in AG91, Dec 1975) moving from slash-searching, `PATH`-less
Thompson to Mashey, Bourne & C shells.  I can only guess why Unix command shells
lost power to qualify names with non-local dirs at the very same time the C
include rule's popularity took off.  That seems very weird.  Shell users may
have felt `foo` in `foo/bar` *was* an explicit start.  It may have been changing
attitudes toward trusting users to put `.` or `""` at the start, end, or nowhere
in `PATH`.  It's hard to argue that it was ignorance of afforded namespace power
since it was used for exactly that in C & shells were written in C.  As history
unfolded, conventions even moved to FHS generally prohibiting subdirs in `/bin`
& `/usr/bin` while explicitly providing for `bsd/` in `/usr/include`!
[^3]: https://github.com/trskop/command-wrapper
[^4]: https://github.com/woodworker/subcommander
[^5]: https://docs.rs/jan-cli/latest/jan_cli
[^6]: https://github.com/basecamp/sub or https://github.com/qrush/sub
[^7]: https://github.com/ahoy-cli/ahoy
[^8]: https://github.com/ianthehenry/sd (more a script-directory cmd navigator)
[^9]: https://just.systems/man/en/ (more a recipe runner that could be abused)
