# Linux setup

This Linux port has separate native build paths for DeSmuME and melonDS. It does not use the Windows HTML setup assistant.

## DeSmuME 0.9.13 — dedicated Water GTK3 build

The pinned DeSmuME 0.9.13 source already includes a native GTK3 frontend. The Water build uses that frontend and Meson; it does not require GTK2 or the old Autotools build path. Water's Edition needs DeSmuME's debug-console memory map (8 MiB), so the build applies a small patch to the GTK3 startup code. Do not point the launcher at the distribution's standard desmume executable.

### Build dependencies

On Debian/Ubuntu, install the native compiler and GTK3/SDL development dependencies:

~~~sh
sudo apt update
sudo apt install build-essential git meson ninja-build pkg-config gettext intltool \
  libgtk-3-dev libglib2.0-dev libsdl2-dev libpcap-dev zlib1g-dev \
  libx11-dev libgl1-mesa-dev libglu1-mesa-dev
~~~

The GTK3 frontend requires GTK 3.24 or newer.

Build the dedicated DeSmuME executable:

~~~sh
./linux/build-desmume-water.sh --output "$HOME/Build/DeSmuME-Water"
~~~

This fetches the pinned DeSmuME 0.9.13 source, enables the debug-console memory map in the GTK3 startup path, and builds the native GTK3 frontend with Meson. The dedicated binary uses the internal software rasterizer and interpreter by default.

### Prepare and launch Water's Edition

~~~
./linux/setup-desmume.sh \
  --rom /path/to/clean.nds \
  --patch /path/to/DQIX-Waters-Edition-v0.11.4.xdelta \
  --emulator-build "$HOME/Build/DeSmuME-Water" \
  --save /path/to/Water.dsv \
  --output "$HOME/Games/Waters-Edition-DeSmuME"
~~~

The --save argument is optional. It imports an existing DeSmuME .dsv save as Water.dsv into the isolated XDG profile. Leave it out for a new game.

Launch:

~~~
"$HOME/Games/Waters-Edition-DeSmuME/launch-desmume.sh"
~~~

The game folder includes the dedicated DeSmuME executable. Its config, battery saves and savestates remain separate from the user's normal profile. The launcher creates a per-game GTK3 configuration with JIT disabled and the internal software 3D renderer selected. The GTK3 frontend stores this configuration in the XDG config directory under desmume/config.cfg. Flatpak is not handled by this initial port.

## melonDS 1.1 — dedicated Water 8 MiB build

Do not use the stock upstream Linux melonDS binary with Water.nds. The standard DS memory mask is 4 MiB. This repository provides a source-build path that creates a dedicated Water-compatible binary:

- Pins the official upstream melonDS 1.1 tag to commit b86390e4428bf38ce4c1ce0e9ca446d6d25955e8.
- Applies linux/melonds-water-8mib.patch to change the DS main-RAM mask from 4 MiB to 8 MiB. It does not switch the machine into DSi mode.
- Verifies that the source still allocates 16 MiB of backing RAM and that ARM7's memory classifier recognises the second 8 MiB window.
- Compiles with ENABLE_JIT=OFF, so JIT cannot be enabled accidentally.
- Configures CMAKE_INSTALL_PREFIX at build time so the upstream absolute Linux install destinations land in the staging directory.
- Creates a portable directory beside the executable with DS mode and software rendering selected.

### Build dependencies

Follow the official melonDS 1.1 Linux build dependencies. On Ubuntu 24.04, for example:

~~~
sudo apt update
sudo apt install cmake extra-cmake-modules libcurl4-gnutls-dev libpcap0.8-dev \
  libsdl2-dev libarchive-dev libenet-dev libzstd-dev libfaad-dev \
  qt6-base-dev qt6-base-private-dev qtmultimedia6-dev qt6-svg-dev
~~~

For Ubuntu 22.04, Fedora, Arch Linux or Qt 5, use the package list in the upstream melonDS 1.1 BUILD.md. The build script does not install system dependencies or change system configuration.

### Build and prepare the game

Build the emulator into a new per-game directory:

~~~
./linux/build-melonds-water.sh --output "$HOME/Games/Waters-Edition-melonDS"
~~~

Then prepare the game using your own clean dump and xdelta patch:

~~~
./linux/setup-melonds-game.sh \
  --rom /path/to/clean.nds \
  --patch /path/to/DQIX-Waters-Edition-v0.11.4.xdelta \
  --output "$HOME/Games/Waters-Edition-melonDS"
~~~

To import an existing melonDS raw save, add --save /path/to/Water.sav. Only a raw 64 KiB save is accepted by this initial script; DeSmuME .dsv files are not copied blindly.

Launch:

~~~
"$HOME/Games/Waters-Edition-melonDS/launch-melonds.sh"
~~~

melonDS uses its portable directory for configuration. The game save is Water.sav beside Water.nds. Keep the game folder and any imported save private.

## Verification

Run the local shell checks:

~~~
./linux/tests/run.sh
~~~

The launcher tests use fake emulator executables. The setup tests mock xdelta3 and SHA-256 tools and verify output hashes, save handling, no-overwrite behaviour and that private source inputs are not copied. The two source patches are applied to fixtures matching their pinned upstream contexts. The build orchestration tests mock Git, Meson/Ninja and CMake; they verify source pinning, patch application, build-system configuration, install-prefix wiring and staging, but they do not replace a real upstream build.

A full DeSmuME and melonDS GUI compile plus an in-game test still needs to be performed on a Linux host with the development dependencies installed.
USAGE