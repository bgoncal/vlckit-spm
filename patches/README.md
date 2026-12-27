# Patches

Each fix is one `git format-patch` file. `Scripts/build-from-source.sh` applies them in name
order, so number them: `0001-short-name.patch`, `0002-…`.

| Folder | Applies to | Base |
|---|---|---|
| `vlckit/` | VLCKit, the Objective-C layer | the tag in `upstream.env` |
| `libvlc/` | libvlc, the player underneath | the commit VLCKit pins (`TESTEDHASH` in its `buildMobileVLCKit.sh`), after VLCKit's own patches |

## Writing one

Build once, so the sources are checked out under `$VLCKIT_WORK/source/VLCKit`. Then:

**VLCKit.** Edit and commit in `source/VLCKit`, on top of the `build` branch, and export:

```bash
git -C "$VLCKIT_WORK/source/VLCKit" format-patch -1 -o <this repo>/patches/vlckit
```

**libvlc.** Edit and commit in `source/VLCKit/libvlc/vlc`, on top of `localBranch` (the pinned
commit plus VideoLAN's patches), and export:

```bash
git -C "$VLCKIT_WORK/source/VLCKit/libvlc/vlc" format-patch -1 --start-number 9001 -o <this repo>/patches/libvlc
```

Number libvlc patches from `9001`. VLCKit applies its own `0001`–`00xx` patches and ours in one
pass, by name, and ours must come last.

## Rules

- One fix per patch, with a commit message that says what a viewer saw go wrong and why the
  change fixes it. That message is the only record of why the patch exists.
- Add a line to `CHANGELOG.md` for every patch that ships.
- A fix that is not specific to our apps belongs upstream too. Note in the patch whether it was
  sent to VideoLAN, so it can be dropped when a release carries it.
- When `upstream.env` moves to a new VideoLAN release, every patch is re-applied. One that no
  longer applies is either upstream now (delete it) or needs rebasing (fix it); never skip it.
