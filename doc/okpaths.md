# Basics
Usage:
```
okpaths [VARNM DELIM(:) ITYPE{bcdpfls}(d) PERMS{rwx}(rx) DEDUP{FL*}(F)] [..]
```
The [] notation here indicates optionality and defaults are in ().

This program echos re-assembled value for `$VARNM` delimited by ASCII character
`DELIM`.  Each retained element is i-node type `ITYPE` with permissions `PERMS`
& optional de-duplication.

Eg., eval $(okpaths PATH : d rx F) keeps only F)irst (r)ead-e(x)ecutable (d)irs
in :-delim PATH.  DEDUP starting with 'L' means keep L)ast PATH-entry instead
& other means no de-dup (this is case-insensitive).

Blocks of the 5 params can repeat (since fork&exec add to shell init time).

The i-node type abbreviation is the somewhat standard (`ls -l` | `find`):
  * b   (B)lock device
  * c   (C)haracter device
  * d   (D)irectory
  * p   named (P)ipe/FIFO
  * f   Regular (F)ile
  * l   Symbolic (L)ink (implies lstat, not stat for de-dup id)
  * s   Unix domain (S)ocket

# Motivation
`eval $(okpaths PATH : d rx u)` is useful in shell start-up scripts (like
`~/.profile`) where you might assemble a search path or man path or et cetera
from a variety of *possible* locations, but then want to trim the value down to
locations valid at shell init.

This trimming makes `echo $VARNM` less noisy and may prevent annoying extra,
unneeded work during start-up of dependent programs.  Sometimes this extra work
can be quite a lot, (e.g. with a slow NFS automounter), although just running
`okpaths` will have to do it at least once.

Note that login shells can be very long-lived & FS availability can be dynamic.
So, validity at `okpaths`/shell start-up-time can be an imperfect test.
