# Linux setup

This Linux port has separate paths for the two emulators. It does not use the Windows HTML setup assistant.

## DeSmuME 0.9.13

Install a native Linux build of DeSmuME 0.9.13 (or a compatible build whose command-line help includes the options below) and xdelta3. On Debian/Ubuntu:

~~~sh
sudo apt install desmume xdelta3
desmume --help
~~~

The build must accept --console-type DEBUG and --3d-render SW. The first selects DeSmuME's debug-console profile; the second selects the software 3D renderer. The launcher intentionally does not pass --jit-enable, so JIT remains disabled.

Prepare Water.nds from your own clean European YDQP revision 0 dump and the published xdelta patch:

~~~sh
./linux/setup-desmume.sh \
  --rom /path/to/clean.nds \
  --patch /path/to/DQIX-Waters-Edition-v0.11.4.xdelta \
  --save /path/to/Water.dsv \
  --output "$HOME/Games/Waters-Edition-DeSmuME"
~~~

The `--save` argument is optional. It imports an existing DeSmuME `.dsv` save as `Water.dsv` into the isolated profile at `.profile/desmume/config/desmume/`. This matches DeSmuME 0.9.13's Linux XDG configuration path; the source save is left untouched. Leave the option out for a new game.

Launch:

~~~sh
"$HOME/Games/Waters-Edition-DeSmuME/launch-desmume.sh"
~~~

This installation redirects HOME and XDG_CONFIG_HOME/DATA_HOME/CACHE_HOME to a per-game profile. DeSmuME's Linux configuration, battery saves and savestates therefore remain separate from the user's normal profile. Flatpak is not handled by this launcher because its filesystem sandbox requires a separate wrapper and test pass.

## melonDS 1.1 — dedicated Water 8 MiB build

Do not use the stock upstream Linux melonDS binary with Water.nds. The standard DS memory mask is 4 MiB. This repository provides a source-build path that creates a dedicated Water-compatible binary:

- Pins upstream melonDS 1.1 to commit 068ef39083b4983819ee4ee25c748ff4be59f049.
- Applies linux/melonds-water-8mib.patch to change the DS main-RAM mask from 4 MiB to 8 MiB. It does not switch the machine into DSi mode.
- Verifies that the source still allocates 16 MiB of backing RAM and that ARM7's memory classifier recognises the second 8 MiB window.
- Compiles with ENABLE_JIT=OFF, so JIT cannot be enabled accidentally.
- Creates a portable directory beside the executable with DS mode and software rendering selected.

### Build dependencies

Follow the official melonDS 1.1 Linux build dependencies. On Ubuntu 24.04, for example:

~~~sh
sudo apt update
sudo apt install cmake extra-cmake-modules libcurl4-gnutls-dev libpcap0.8-dev \
  libsdl2-dev libarchive-dev libenet-dev libzstd-dev libfaad-dev \
  qt6-base-dev qt6-base-private-dev qtmultimedia6-dev qt6-svg-dev
~~~

For Ubuntu 22.04, Fedora, Arch Linux or Qt 5, use the package list in the upstream [melonDS 1.1 BUILD.md](https://github.com/melonDS-emu/melonDS/blob/1.1/BUILD.md). The build script does not install system dependencies or change system configuration.

### Build and prepare the game

Build the emulator into a new per-game directory:

~~~sh
./linux/build-melonds-water.sh --output "$HOME/Games/Waters-Edition-melonDS"
~~~

Then prepare the game using your own clean dump and xdelta patch:

~~~sh
./linux/setup-melonds-game.sh \
  --rom /path/to/clean.nds \
  --patch /path/to/DQIX-Waters-Edition-v0.11.4.xdelta \
  --output "$HOME/Games/Waters-Edition-melonDS"
~~~

To import an existing melonDS raw save, add --save /path/to/Water.sav. Only a raw 64 KiB save is accepted by this initial script; DeSmuME .dsv files are not copied blindly.

Launch:

~~~sh
"$HOME/Games/Waters-Edition-melonDS/launch-melonds.sh"
~~~

melonDS uses its portable directory for configuration. The game save is Water.sav beside Water.nds. Keep the game folder and any imported save private.

## Verification

Run the local shell checks:

~~~sh
./linux/tests/run.sh
~~~

The DeSmuME and melonDS launcher tests use fake emulator executables. The setup tests mock xdelta3 and sha256sum and verify output hashes, save handling, no-overwrite behavior and that private source inputs are not copied. The melonDS patch test applies the source patch to a small fixture matching the pinned upstream code.

These tests do not replace a full melonDS Qt/SDL compile or an in-game play test. The build script performs a pinned-source check and validates the memory-map assumptions before compiling; the full GUI build still needs to be run on a Linux host with the dependencies above.
