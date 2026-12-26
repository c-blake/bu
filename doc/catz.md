# Motivation
There are many "quality of life" decoders - `zcat`, `bzcat`, `xzcat`, `lz4cat`,
`zstdcat`, the list goes on.  For each one (aping a pattern established by
`gzip`) there are "sometimes" variously some subset of `z[fe]*grep`, `zdiff`,
`zcmp`, `zless`, `zmore`, etc. analogues totaling like 8 programs per format.
Adapter duplication sucks & coding diversity isn't going away.  A general
decoder tool + one per-use-case tool is far better.[^1]  That's `catz`.

Briefly, `catz` generalizes `zcat` to many encodings, not merely `gzip`.  Tools
like `zgrep` are diverse - more or less by definition - and not yet distributed
here.  `s/zcat/catz/` is not a bad way to start, though.

# Usage
```
[CATZ=..] catz [ -l ] [ -d ] [ -v STDIN_NAME_VAR ] [ FILES [ - ] [ < FILE ] ]
```

`catz` classifies by first matching filename extension if any & by magic numbers
if not.  (So `.ps.gz` must precede `.gz` in the table.  Such stacked encodings &
`exec`-able dispatch mandate priority to extensions.)

`catz -l` lists `catz` classification data.[^2]

It is easy to say `catz<input.xz` to force extension ignoring.  Conversely, `-v`
indicates the path for stdin is `$STDIN_NAME_VAR`.  Other paths are available
from the `catz` argument list.  Paths are only needed if chosen decoder programs
need them or if magic number recognition fails.

Just as with `cat(1)`, a lone minus sign ("-") path indicates how stdin should
be ordered within the emitted catenation. { Due to limitations in utilities to
deal with the format, .zip files given as paths will have all members catenated,
while only first members are extracted from unseekable zip inputs. }

A leading "-d" option is ignored for compatibility with GNU `tar -I`.

# Small Examples
```sh
catz a.gz b.bz2 c.xz d.zs > /dev/null
catz < foo.tar.anyz | tar xpf -
export LESSOPEN="|-catz %s"
rg -l --pre=catz pattern /usr/share/man/man?
etc., etc.
```

# Implementation Notes
A one-file, seekable-input case allows simple replacement of the `catz` process
with a decoder process simply using the early bytes to decide dispatch to an
appropriate decoder exec(2) inheriting the needed file descriptors.  This avoids
any unnecessary context switching or copying.  Of course, relative to a library
solution, `exec` overhead still exists.[^3]

The N-file, named-argument case requires a 2-process setup in order to produce
an ordered, integrated output stream.  `catz` essentially does a `popen`-like
setup for each such named argument.

If no path name is available (e.g., stdin) or if the pathname does not have a
standard filename extension for compressed files, then an early byte magic is
the only way to identify decoders.  A decoder itself will (usually) also insist
on this magic number being present.  "Un-reading" data from a pipe buffer while
maybe theoretically possible (especially before the other side has written) is
not generally available.  So, unseekable inputs require an IO copy loop to
replace the magic number bytes.  `catz` forks a new process to do this on a new
pipe buffer and in this case cannot replace itself with a decoder.

# Related Work
Simple dispatch via file extension such as what
[`anycat`](https://github.com/eruffaldi/anycat/blob/master/anycat.sh) does is
likely a learning exercise in many university courses. So, a file/libmagic-based
work probably exists, but libmagic is also kinda slow.  In a `...|catz` setting
only `libarchive`'s `bsdcat` & C++zutils.zcat work, but only for a compile-time
list of formats, not user magics + user external commands like `catz`.[^4]

[^1]: Of course, zero decoders and the original utilities are even better *and*
this can be done with compressed/encoded block devices, file systems, and FUSE
auto-decoder filesystem wrappers.  A "file" system is the OG [narrow
waist](https://www.oilshell.org/cross-ref.html?tag=narrow-waist#narrow-waist).
These ideas post-date what most folks think of as minimum viable OS services &
one often wants more portable tools for reasons.

[^2]: The table is made from `config/catz` in the source distribution which
describes its format in a top-of-file comment.  `$CATZ` names a replacement.

[^3]: That can be minimized by static linking of catz, decoders, or both.  A way
to specify `.so:open/decode/close` transformers could make for 1-exec not 2. The
ideal 0-exec would need an in-end-requesting-process `zopen` meta-library (but
that entails either dynamic linking & `LD_PRELOAD` tricks or a PL-specific API).

[^4]: `catz` does do an extra `exec(2)` over `bsdcat` which is needed for any
non-library encodings, such as the OG bzip.  Whether this overhead matters to
you will depend on the file size distribution.  Whether user format flexibility
matters depends on encodings. { I also got to use this tool from mid-2002 until
2009/2016 long before `zutils`/`bsdcat` existed, but that's personal. ;-) }
