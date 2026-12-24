# Fork of remorses/playwriter

`main` is the latest stable upstream release plus the changes below. The
releases are for the owner's own machines; everyone else should use
[upstream](https://github.com/remorses/playwriter).

## What it adds

| Change | Upstream | Dropped when |
|---|---|---|
| Relay logs leave out scripts, typed text and page content by default (`PLAYWRITER_LOG`) | [`8cf31b9`](https://github.com/remorses/playwriter/commit/8cf31b9eee3d0302bec828b0592a7a1f219336c5), merged after 0.16.0 | a stable release includes it |

When every row is dropped, the fork is retired and installs return to
`npm:playwriter`.

## Commits

A commit that upstream has or could take keeps its normal subject. Anything
only this fork needs starts with `[fork]`.

## Release

Needs macOS with `pnpm`, `npm`, `bun` and `gh`. Once per checkout, run
`git fetch --tags` from upstream and `pnpm bootstrap`.

```bash
scripts/release-fork.sh                              # builds dist/fork-release, publishes nothing
FORK_REMOTE=<remote> scripts/release-fork.sh --publish   # also pushes the tag and creates a prerelease
```

The version is `<upstream>-fork.<date>.g<commit>`. Playwriter treats it as newer
than that upstream version and older than the next one, so the first command
after an upgrade restarts an older relay and ends its browser sessions.

Each archive has the `playwriter` command at its root with its dependencies
beside it, and runs on the host's `node`.
