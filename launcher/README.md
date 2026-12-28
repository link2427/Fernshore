# The launcher

A small WPF program for .NET Framework 4.8, which Windows 10 and 11 already have.

- It reads `latest.json` from the newest GitHub release. That is a plain download, so GitHub's API limits do not apply.
- The game's zip is downloaded, checked against its SHA-256 and unpacked next to the old version. Only then does the
  launcher switch over, so a broken or canceled download leaves the old version playable.
- Without internet, the installed version can still be played.
- If the release has a newer launcher, it replaces itself and starts again. Its version is the number of commits that
  touched this folder, so there is nothing to raise by hand.

`MainWindow` is the window and `Updater` does the work.

## Trying a release before publishing it

`FERNSHORE_SOURCE` replaces `https://github.com/link2427/Fernshore`, and `FERNSHORE_HOME` replaces
`%LOCALAPPDATA%\Fernshore`. Serve the files from `dist` at `/releases/latest/download/` and `/releases/download/v<version>/`.
