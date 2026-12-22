# Linux setup (first implementation)

This Linux port is intentionally split by emulator because the two upstream emulators do not expose the same hardware profile.

## DeSmuME 0.9.13 — supported launcher path

The launcher supports a native DeSmuME executable installed by the Linux distribution. Install DeSmuME and `xdelta3` with your package manager. On Debian/Ubuntu, for example:

```sh
sudo apt install desmume xdelta3
```

Prepare the game from your own clean European YDQP revision 0 dump and a Water's Edition xdelta patch:

```sh
./linux/setup-desmume.sh \
  --rom /path/to/clean.nds \
  --patch /path/to/DQIX-Waters-Edition-v0.11.4.xdelta \
  --output "$HOME/Games/Waters-Edition"
```

The clean ROM must match the SHA-256 already required by `source/build.py`. The default patched-output hash is Build 129. For a deliberately customized patch, provide its known result hash explicitly with `--expected-output-sha256`.

Launch the prepared copy:

```sh
"$HOME/Games/Waters-Edition/launch-desmume.sh"
```

The launcher invokes DeSmuME with `--console-type DEBUG` and `--3d-render SW`. The DeSmuME 0.9.13 command-line parser defines `DEBUG` as the debug-console profile; it also leaves JIT disabled unless the `--jit-enable` option is explicitly supplied. A per-game `HOME` and XDG directory set keeps this installation's configuration and saves out of the user's normal DeSmuME profile.

`WATERS_DESMUME_BIN=/absolute/path/to/desmume` can select a non-standard executable. `WATERS_PROFILE_DIR=/path/to/profile` can move the isolated profile. Flatpak is not wired into this first launcher: its filesystem permissions and sandbox profile need a dedicated, tested wrapper.

## melonDS 1.1 — compatibility work still required

Official Linux builds of melonDS 1.1 exist for Ubuntu x86_64/ARM64 and as AppImages for x86_64/ARM64. However, the upstream 1.1 configuration and frontend expose DS and DSi console types; they do not expose DeSmuME's `DEBUG` console type or an equivalent Water 8 MiB profile. Merely downloading the official Linux binary and launching `Water.nds` would therefore not reproduce the currently documented Water setup.

Do not treat stock melonDS 1.1 on Linux as a supported Water's Edition configuration yet. The remaining work is to recover/port the emulator-side 8 MiB modification currently applied by the upstream HTML assistant, or implement and regression-test an equivalent source-level melonDS change for Linux. This requires the assistant's source or a precise, reproducible description of its binary transformation. Until then this port marks melonDS Linux as blocked rather than silently launching an incompatible setup.

Relevant upstream references:

- [melonDS 1.1 release assets](https://github.com/melonDS-emu/melonDS/releases/tag/1.1)
- [melonDS 1.1 configuration implementation](https://github.com/melonDS-emu/melonDS/blob/1.1/src/frontend/qt_sdl/Config.cpp)
- [DeSmuME 0.9.13 Linux build guide](https://wiki.desmume.org/index.php?title=Installing_DeSmuME_from_source_on_Linux)
- [DeSmuME 0.9.13 command-line options](https://github.com/TASEmulators/desmume/blob/release_0_9_13/desmume/src/commandline.cpp)

## Tests

Run the local shell checks with:

```sh
./linux/tests/run.sh
```

The launcher test uses a fake emulator executable. It verifies the DEBUG console and software-renderer flags, ROM argument, and per-game XDG profile isolation without requiring a GUI or ROM. The setup test mocks xdelta and SHA-256 tools; it validates packaging logic but does not test a real patch application.
