# Mr Review protocol checks

Each model asks one question about event order. Open its README for the source revision, assumptions, bounds, controls, observed state counts and links to software tests. A clean search applies to those choices. If a change moves a check, callback or commit, compare the implementation with the model before relying on the result.

| Model | Question |
| --- | --- |
| [InboxPublication](InboxPublication/README.md) | Can a late refresh restore an inbox after the phone learns that its pairing, source or store has changed? |
| [StoreReplacement](StoreReplacement/README.md) | Can an upload carrying a retired identity commit after a reset, or a lost reply prevent safe retry? |
| [DiscussionAccess](DiscussionAccess/README.md) | When a GitHub read fails, may the mini still return saved discussion or drafts? |
| [ReviewDispatch](ReviewDispatch/README.md) | When can a caller cancel a prepared write, and when must a retry stop to avoid a second mutation? |
| [ReviewReceiptRecovery](ReviewReceiptRecovery/README.md) | Can separate GitHub reads establish publication for different comments in the same review? |
| [DiscussionOrdering](DiscussionOrdering/README.md) | Can responses arriving out of order hide a saved draft after the phone removes its queued copy? |
| [DiscussionWithdrawal](DiscussionWithdrawal/README.md) | Can a sync pass send a comment after the owner returns it to drafts? |
| [EditorDurability](EditorDurability/README.md) | Can navigating away, a late save or a second window lose an edit? |

## Reproduce from the repository root

Choose a folder name from the table. The ordinary `./tla-check` search covers Where. For Mr Review, run the same [manifest checker](../../../../../Tools/TLA/tla_check.py) against the chosen folder. These checks are opt-in. A first run needs network access for TLA+ Tools and Temurin. The tool cache and each isolated run stay under `.build/tla/`.

```sh
(
  set -eu
  name=ReviewReceiptRecovery
  spec="$PWD/Apple/Apps/MrReview/Tools/Specifications/$name"
  cache="$PWD/.build/tla"
  jar="$cache/v1.7.4/tla2tools.jar"
  sha=936a262061c914694dfd669a543be24573c45d5aa0ff20a8b96b23d01e050e88
  jdk=temurin-21.0.8+9.0.LTS
  mkdir -p "$(dirname "$jar")" "$cache/runs"
  if [ ! -f "$jar" ]; then
    download=$(mktemp "$jar.download.XXXXXX")
    curl --fail --location --retry 3 --output "$download" \
      https://github.com/tlaplus/tlaplus/releases/download/v1.7.4/tla2tools.jar
    printf '%s  %s\n' "$sha" "$download" | shasum -a 256 -c -
    mv "$download" "$jar"
  fi
  printf '%s  %s\n' "$sha" "$jar" | shasum -a 256 -c -

  export MISE_DATA_DIR="$cache/mise/data" MISE_CACHE_DIR="$cache/mise/cache"
  export MISE_STATE_DIR="$cache/mise/state" MISE_CONFIG_DIR="$cache/mise/config"
  unset TLA_JAVA
  if [ -x "$MISE_DATA_DIR/installs/java/$jdk/bin/java" ]; then
    export TLA_JAVA="$MISE_DATA_DIR/installs/java/$jdk/bin/java"
  fi

  run=$(mktemp -d "$cache/runs/$name.XXXXXX")
  echo "$run"
  python3 Tools/TLA/tla_check.py "$spec/manifest.json" "$spec" "$run" \
    "$jar" 1.7.4 1.11 "$jdk" "$sha"
)
```

The runner asks `mise` for Temurin 21.0.8+9 when the cached executable is absent. TLA+ Tools 1.7.4 supplies PlusCal 1.11 and TLC 2.19. Translation runs only on the copy in `generated/`. Keep that generated module with the run logs.

A successful run requires each passing case to finish cleanly and each expected failure to name the invariant in its manifest. Some expected failures expose a broken policy. Others deliberately negate an event to show that TLC reached it. Inspect the event sequence in `logs/<case>.log` alongside `summary.json`. A search stopped at a witness can leave states on the queue.
