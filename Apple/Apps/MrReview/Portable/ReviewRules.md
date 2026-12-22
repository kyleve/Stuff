# Review rules

A reviewer can use tracked `.mrreview/review.toml` files to change how much of a diff opens initially. Start at the repository root in the pinned PR base tip. For each changed path, walk down to its containing directory. At each level apply the directory default, then every matching rule in order. The last assignment wins. Without an assignment the level is `regular`.

For example, this policy folds snapshot variants while keeping ordinary light and dark images open. The second rule handles the standard phone and tablet size labels as well.

```toml
version = 1
criticality = "regular"

[[rules]]
name = "Other snapshots"
path = '(^|/)__Snapshots__/.*\.png$'
criticality = "unimportant"

[[rules]]
name = "Standard light and dark pair"
path = '(^|/)__Snapshots__/.*_(iPhone|iPad)(_(phone-compact-regular|tablet-regular-regular))?(_dark)?\.png$'
criticality = "regular"
reason = "Inspect one pair for every screen."
```

A nested file can restore ordinary presentation with just `criticality = "regular"`. An omitted directory default inherits. Sibling directories keep their own settings.

## Supported TOML

Use UTF-8, one assignment or table heading per line, bare field names and optional `#` comments. The only top-level fields are optional `version` (integer `1`) and optional `criticality`. Each `[[rules]]` needs a distinct nonblank `name` within its file, a `criticality`, and at least one of `path` or `content`. A `reason` is optional. The four levels are `critical`, `regular`, `skim` and `unimportant`. Except for the version, use single-line quoted strings. Single quotes preserve backslashes. Double quotes support TOML 1.0 basic string escapes. Unsupported syntax or unknown fields invalidate that file.

A path searches the slash-separated name relative to the directory containing `.mrreview`. A content expression searches each changed source line without its diff marker. It retains indentation. When both selectors appear, both must match. A path alone covers images, binary files and metadata changes.

## Pattern language

The matcher searches case-sensitive Unicode scalar sequences, preserving the spelling in Git. Anchor a complete value with `^` and `$`. Supported operations include literals, dot except LF, bracket classes and ranges, negation such as `[^0-9]`, parentheses, alternation, and `?`, `*`, `+`, `{n}`, `{n,}` and `{n,m}`. Counts go up to 1,024. Escape punctuation with a backslash when it has a pattern meaning. The escapes `\d`, `\w` and `\s` match ASCII digits, ASCII letters/digits/underscore, and ASCII whitespace. Use `\t`, `\r` and `\n` for control characters. Backreferences, lookaround, empty alternatives, flags, lazy repetition and Unicode property classes are unsupported.

## How a decision is made

The service evaluates old and new names and lines separately in the same settings tree. It pairs a single replacement or an equal-length run whose corresponding lines have distinct shared prefixes within the first 256 scalars. A pair takes the more visible level. Ambiguous replacements stay open. The explanation keeps both sides’ ordered matches and the winning assignment before any temporary file override. A focus target, a settings change or a warning can force a fold open. Counts refer to changed source lines on both sides. An image or metadata change can be critical even with no text lines.

Use `PullRules.evaluate` off the UI and HTTP loops. Supply a complete original patch and verified focus targets. For image or binary metadata pass an empty patch. For unavailable input supply an issue. Read only bounded regular blobs by exact Git path. Return nil only for verified absence. Reject symlinks, failures and missing objects. Keep the comparison, settings tree, preview identity and override revision with the result. For a candidate preview, validate every replacement with `validateConfiguration`, then compare the same patch twice with overrides set aside. A preview miss keeps the same presentation. Unavailable inputs have a separate count.

## Limits and recovery

The evaluator checks at most 64 directory levels per side, 4,096 UTF-8 bytes per Git path, 64 KiB and 256 rules per configuration, and 1 KiB per pattern. A non-backtracking automaton visits each active state at most once per scalar position. Compilation allows 32 nested groups, 4,096 states per pattern and 32,768 emitted states across one file. Parsing, compilation and matching share a one-second computation budget after blob reads, with periodic clock checks, a final deadline check and an independent eight-million-operation allowance. Expanded interval explanations have a two-million-byte estimate limit.

On an invalid path, unreadable input, unsupported rule or exhausted budget, the service returns a warning and leaves the affected file open. The original patch and source coordinates stay intact. Fix the named configuration through ordinary Git review or inspect the full change with rules off.
