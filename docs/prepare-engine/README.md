# Generated browser patcher engine

The Pages workflow builds the actual WebAssembly app into this directory's `app/` subfolder from pinned upstream source. The generated JavaScript, WebAssembly and npm dependency notices are ignored by Git and are included in the Pages deployment artifact.

For a local preview, run from the repository root:

~~~sh
python scripts/build_rom_patcher.py
python3 -m http.server 8000 --directory docs
~~~

Then open http://localhost:8000/prepare.html. The build script requires Git, Emscripten 5.0.3, Node.js/npm and network access to the pinned upstream source and npm registry. It does not need or read a ROM, patch, save, BIOS or firmware file.

The patcher uses xdelta-wasm and the xdelta3 source submodule at pinned commits. The build intentionally omits optional secondary compression codecs: Water's v0.11.4 patch is encoded as standard VCDIFF with secondary compression disabled. The worker cache is reduced to limit memory use.

The generated app is a static site component. The ROM and patch are selected from local disk and read in the browser; the result is streamed to a browser download. No server-side endpoint handles the selected files.
