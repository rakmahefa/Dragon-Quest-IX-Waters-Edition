#!/usr/bin/env python3
"""Build the pinned, browser-local xdelta patcher used by GitHub Pages.

The upstream project is built from pinned commits. Its optional secondary
compression support is deliberately removed: Water's distributed xdelta patch
uses xdelta3 standard VCDIFF format with secondary compression set to none.
No game ROM is an input to this build.
"""
from __future__ import annotations

import json
from pathlib import Path
import shutil
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]
DEFAULT_ENGINE_DEST = ROOT / "docs" / "prepare-engine" / "app"
UPSTREAM = "https://github.com/kotcrab/xdelta-wasm.git"
UPSTREAM_COMMIT = "007c6b45ef10ac4121aff3dfa445ab47c78c60cd"
XDELTA_COMMIT = "0525275fe4b553a10f38e455d30c60dc6ed9b45d"
BUFFER_CACHE_SIZE = 8

# No liblzma dependency and no xdelta secondary compressors. The standard
# VCDIFF decoder remains compatible with the project's -S none patch format.
PLAIN_VCDIFF_BUILD = r"""#!/usr/bin/env bash
set -Eeuo pipefail

BASE="./native"
OBJS="./native/out"
FLAGS="-O2"
CFLAGS="$FLAGS -I $BASE/xdelta/xdelta3 -D XD3_USE_LARGEFILE64=1 \
  -D SIZEOF_SIZE_T=4 -D SIZEOF_UNSIGNED_INT=4 -D SIZEOF_UNSIGNED_LONG=4 \
  -D SIZEOF_UNSIGNED_LONG_LONG=8"

mkdir -p "$OBJS"
emcc -c "$BASE/xdelta/xdelta3/xdelta3.c" -o "$OBJS/xdelta3.o" $CFLAGS
emcc -c "$BASE/xdelta3-wasm.c" -o "$OBJS/xdelta3-wasm.o" $CFLAGS
emcc -o public/xdelta3.js \
  "$OBJS/xdelta3.o" "$OBJS/xdelta3-wasm.o" \
  $FLAGS \
  -s ENVIRONMENT="worker" \
  -s EXPORTED_RUNTIME_METHODS="['callMain', 'UTF8ToString', 'HEAP8']" \
  -s EXPORTED_FUNCTIONS="['_main']" \
  -s INVOKE_RUN=0 \
  -s INITIAL_MEMORY="32mb" \
  -s ALLOW_MEMORY_GROWTH=1 \
  -s ABORTING_MALLOC=1 \
  -s MODULARIZE=1 \
  -s EXPORT_ES6=1 \
  -s EXPORT_NAME=createXdelta3Module
"""

PATCH_FORM = r'''import React, {useState} from "react"
import {
  Alert,
  AlertDescription,
  AlertIcon,
  Box,
  Button,
  Flex,
  FormControl,
  FormLabel,
  Heading,
  Progress,
  Text,
  VStack
} from "@chakra-ui/react"
import ModalForm from "./ModalForm"
import streamSaver from "streamsaver"
import * as ponyfill from "web-streams-polyfill/ponyfill"
import {sha256} from "@noble/hashes/sha256"
import {bytesToHex} from "@noble/hashes/utils"

const CLEAN_SHA256 = "f305494b1059b2bea0b253777f660018b4cc5e74c43ac422732de6bbe7a63b1f"
const PATCH_SHA256 = "76f460def32873acb9052d9e6673dc726b9ce5418e0efca27eb92f12cf9527c4"
const OUTPUT_SHA256 = "cb46efdd8df4cc66e914101937a70bed1a8068fec10de6bfd9642895b7d46d66"
const HASH_CHUNK_SIZE = 4 * 1024 * 1024

async function hashLocalFile(file, onProgress) {
  const hash = sha256.create()
  if (!file || file.size <= 0) {
    throw new Error("The selected file is empty.")
  }
  for (let offset = 0; offset < file.size; offset += HASH_CHUNK_SIZE) {
    const buffer = await file.slice(offset, Math.min(offset + HASH_CHUNK_SIZE, file.size)).arrayBuffer()
    hash.update(new Uint8Array(buffer))
    onProgress(Math.min(100, Math.round(((offset + buffer.byteLength) / file.size) * 100)))
  }
  return bytesToHex(hash.digest())
}

export default function PatchForm() {
  const [sourceFile, setSourceFile] = useState(null)
  const [patchFile, setPatchFile] = useState(null)
  const [running, setRunning] = useState(false)
  const [phase, setPhase] = useState("")
  const [progress, setProgress] = useState(0)
  const [outputMiB, setOutputMiB] = useState(0)
  const [errorMessage, setErrorMessage] = useState("")
  const [success, setSuccess] = useState(false)

  const handleSubmit = async (event) => {
    event.preventDefault()
    setErrorMessage("")
    setSuccess(false)
    setOutputMiB(0)
    setProgress(0)

    if (!sourceFile || !patchFile) {
      setErrorMessage("Select both your clean European .nds file and the v0.11.4 .xdelta patch.")
      return
    }
    if (!/\.nds$/i.test(sourceFile.name) || !/\.xdelta$/i.test(patchFile.name)) {
      setErrorMessage("Choose a clean .nds game file and a .xdelta patch.")
      return
    }

    setRunning(true)
    let worker = null
    let writer = null
    let writeChain = Promise.resolve()
    let bytesWritten = 0
    const outputHash = sha256.create()

    try {
      setPhase("Checking the selected files locally…")
      const cleanHash = await hashLocalFile(sourceFile, setProgress)
      if (cleanHash !== CLEAN_SHA256) {
        throw new Error("The selected game does not match the required clean European YDQP revision 0 SHA-256. Nothing was patched.")
      }

      setProgress(0)
      setPhase("Checking the patch locally…")
      const patchHash = await hashLocalFile(patchFile, setProgress)
      if (patchHash !== PATCH_SHA256) {
        throw new Error("The selected patch is not the verified Water’s Edition v0.11.4 patch. Download the patch linked on this page.")
      }

      setPhase("Applying the patch in a local Web Worker…")
      streamSaver.WritableStream = ponyfill.WritableStream
      streamSaver.mitm = "mitm.html"
      worker = new Worker("./xdelta3.worker.js", {type: "module"})

      const abortOutput = async (reason) => {
        if (writer) {
          try {
            await writer.abort(reason)
          } catch (_) {
            // The browser may already have closed the aborted download.
          }
        }
      }

      const finish = async (data) => {
        try {
          await writeChain
          if (data.error) {
            throw new Error(data.errorMessage || "The xdelta decoder rejected this file or patch.")
          }
          const outputDigest = bytesToHex(outputHash.digest())
          if (outputDigest !== OUTPUT_SHA256) {
            throw new Error("The patched output SHA-256 is incorrect. The incomplete download has been cancelled.")
          }
          if (!writer) {
            throw new Error("The patcher produced no output.")
          }
          await writer.close()
          setSuccess(true)
          setPhase("Water.nds was verified and saved by your browser.")
        } catch (error) {
          await abortOutput(error)
          setErrorMessage(error instanceof Error ? error.message : String(error))
          setPhase("Preparation failed.")
        } finally {
          if (worker) {
            worker.terminate()
            worker = null
          }
          setRunning(false)
        }
      }

      worker.onmessage = (message) => {
        const data = message.data
        if (!data) {
          return
        }
        if (data.final) {
          void finish(data)
          return
        }
        try {
          const chunk = data.bytes instanceof Uint8Array ? data.bytes : new Uint8Array(data.bytes)
          outputHash.update(chunk)
          bytesWritten += chunk.byteLength
          setOutputMiB(Math.round((bytesWritten / (1024 * 1024)) * 10) / 10)
          if (!writer) {
            const fileStream = streamSaver.createWriteStream("Water.nds")
            writer = fileStream.getWriter()
          }
          writeChain = writeChain.then(() => writer.write(chunk))
        } catch (error) {
          void abortOutput(error).finally(() => {
            setErrorMessage(error instanceof Error ? error.message : String(error))
            setPhase("Preparation failed.")
            if (worker) {
              worker.terminate()
              worker = null
            }
            setRunning(false)
          })
        }
      }

      worker.onerror = (message) => {
        void abortOutput(message.message).finally(() => {
          setErrorMessage("The local patch worker failed: " + message.message)
          setPhase("Preparation failed.")
          if (worker) {
            worker.terminate()
            worker = null
          }
          setRunning(false)
        })
      }

      worker.postMessage({
        command: "start",
        sourceFile,
        patchFile,
        disableChecksum: false
      })
    } catch (error) {
      if (writer) {
        try {
          await writer.abort(error)
        } catch (_) {
          // Ignore abort errors after a failed local validation.
        }
      }
      if (worker) {
        worker.terminate()
      }
      setErrorMessage(error instanceof Error ? error.message : String(error))
      setPhase("Preparation failed.")
      setRunning(false)
    }
  }

  return (
    <ModalForm>
      <Flex width="full" align="center" justifyContent="center" px={2}>
        <Box p={6} width="full" maxWidth="620px" borderWidth={1} borderRadius={8} boxShadow="lg">
          <VStack align="stretch" spacing={4}>
            <Box textAlign="center">
              <Heading size="lg">Water’s Edition ROM patcher</Heading>
              <Text mt={2} color="gray.500">
                Prepare your own clean European game copy. Processing stays in this browser.
              </Text>
            </Box>
            {errorMessage ? (
              <Alert status="error" borderRadius={4}>
                <AlertIcon />
                <AlertDescription>{errorMessage}</AlertDescription>
              </Alert>
            ) : null}
            {success ? (
              <Alert status="success" borderRadius={4}>
                <AlertIcon />
                <AlertDescription>
                  Water.nds passed the expected SHA-256 check. Your browser saved the file locally.
                </AlertDescription>
              </Alert>
            ) : null}
            <form onSubmit={handleSubmit}>
              <FormControl isRequired mb={4}>
                <FormLabel>1. Clean European game (.nds)</FormLabel>
                <input
                  type="file"
                  accept=".nds,application/octet-stream"
                  disabled={running}
                  onChange={(event) => setSourceFile(event.target.files && event.target.files[0] ? event.target.files[0] : null)}
                />
                <Text fontSize="xs" color="gray.500" mt={1}>Required SHA-256: {CLEAN_SHA256}</Text>
              </FormControl>
              <FormControl isRequired mb={4}>
                <FormLabel>2. Water’s Edition patch (.xdelta)</FormLabel>
                <input
                  type="file"
                  accept=".xdelta,application/octet-stream"
                  disabled={running}
                  onChange={(event) => setPatchFile(event.target.files && event.target.files[0] ? event.target.files[0] : null)}
                />
                <Text fontSize="xs" color="gray.500" mt={1}>Required patch SHA-256: {PATCH_SHA256}</Text>
              </FormControl>
              <Button type="submit" width="full" colorScheme="blue" isLoading={running} isDisabled={running}>
                Verify and prepare Water.nds
              </Button>
            </form>
            {running ? (
              <Box>
                <Text fontSize="sm" mb={2}>{phase}</Text>
                <Progress value={phase.indexOf("Checking") === 0 ? progress : undefined} isIndeterminate={phase.indexOf("Applying") === 0} />
                {outputMiB > 0 ? <Text fontSize="xs" mt={2}>Output streamed locally: {outputMiB} MiB</Text> : null}
              </Box>
            ) : null}
            <Box borderTopWidth={1} pt={3}>
              <Text fontSize="sm">
                The clean game and patch are read as local browser files. The Web Worker creates Water.nds in chunks; SHA-256 is checked before and after patching. No ROM bytes are uploaded to this site or a third-party server.
              </Text>
            </Box>
          </VStack>
        </Box>
      </Flex>
    </ModalForm>
  )
}
'''

MODAL_FORM = r'''import React from "react"
import ColorModeSwitcher from "./ColorModeSwitcher"
import {Flex, HStack, Icon, Link, Spacer, Text, VStack} from "@chakra-ui/react"
import {FaGithub, FaLock} from "react-icons/all"

export default function ModalForm({children}) {
  return (
    <Flex minH="100svh" direction="column" p={3}>
      <Flex width="full" justifyContent="flex-end">
        <ColorModeSwitcher/>
      </Flex>
      <Spacer/>
      {children}
      <Spacer/>
      <VStack alignSelf="center">
        <HStack>
          <Icon as={FaLock}/>
          <Text>Files are processed locally in your browser; they are never uploaded.</Text>
        </HStack>
        <Link href="https://github.com/kotcrab/xdelta-wasm" isExternal>
          <Icon as={FaGithub} mx="2px"/> xdelta-wasm source code
        </Link>
      </VStack>
    </Flex>
  )
}
'''

def run(command: list[str], cwd: Path | None = None) -> str:
    print("+", " ".join(command), flush=True)
    completed = subprocess.run(
        command,
        cwd=cwd,
        check=True,
        stdout=subprocess.PIPE,
        stderr=subprocess.STDOUT,
        text=True,
    )
    if completed.stdout:
        print(completed.stdout, end="", flush=True)
    return completed.stdout


def collect_npm_licenses(project: Path) -> str:
    records: list[str] = []
    node_modules = project / "node_modules"
    seen: set[tuple[str, str]] = set()
    for manifest in sorted(node_modules.rglob("package.json")):
        if ".cache" in manifest.parts:
            continue
        try:
            package = json.loads(manifest.read_text(encoding="utf-8"))
        except (OSError, json.JSONDecodeError):
            continue
        name = package.get("name")
        version = package.get("version", "unknown")
        license_value = package.get("license", "See package metadata")
        if isinstance(license_value, dict):
            license_value = license_value.get("type", "See package metadata")
        if not name:
            continue

        license_file = None
        for candidate in ("LICENSE", "LICENSE.md", "LICENSE.txt", "LICENCE", "COPYING", "NOTICE"):
            if (manifest.parent / candidate).is_file():
                license_file = manifest.parent / candidate
                break

        if license_file is not None:
            key = (name, license_file.name)
            if key in seen:
                continue
            seen.add(key)
            try:
                license_text = license_file.read_text(encoding="utf-8", errors="replace")
            except OSError:
                license_text = ""
            records.append(
                f"\n{'=' * 78}\n{name}@{version} — {license_value}\n"
                f"File: {license_file.relative_to(project).as_posix()}\n{'=' * 78}\n{license_text}"
            )
        else:
            records.append(f"{name}@{version} — {license_value} (see package registry metadata)")

    return "\n".join(records)


def verify_upstream(project: Path) -> None:
    run(["git", "clone", "--no-checkout", UPSTREAM, str(project)])
    run(["git", "checkout", "--detach", UPSTREAM_COMMIT], cwd=project)
    run(["git", "submodule", "update", "--init", "--recursive"], cwd=project)
    actual_upstream = run(["git", "rev-parse", "HEAD"], cwd=project).strip()
    actual_xdelta = run(["git", "-C", "native/xdelta", "rev-parse", "HEAD"], cwd=project).strip()
    if actual_upstream != UPSTREAM_COMMIT:
        raise RuntimeError(f"Unexpected xdelta-wasm revision: {actual_upstream}")
    if actual_xdelta != XDELTA_COMMIT:
        raise RuntimeError(f"Unexpected xdelta3 revision: {actual_xdelta}")


def build(project: Path, engine_dest: Path) -> None:
    verify_upstream(project)

    worker = project / "public" / "xdelta3.worker.js"
    worker_text = worker.read_text(encoding="utf-8")
    if worker_text.count("const cacheSize = 32") != 1:
        raise RuntimeError("Pinned xdelta-wasm worker cache declaration changed; inspect before updating.")
    worker_text = worker_text.replace("const cacheSize = 32", f"const cacheSize = {BUFFER_CACHE_SIZE}")
    transfer_call = "postMessage({final: false, bytes: data})"
    if worker_text.count(transfer_call) != 1:
        raise RuntimeError("Pinned xdelta-wasm output call changed; inspect before updating.")
    worker_text = worker_text.replace(transfer_call, "postMessage({final: false, bytes: data}, [data.buffer])")
    worker.write_text(worker_text, encoding="utf-8")

    # StreamSaver's pinned upstream bridge is a script-only HTML fragment.
    # Wrap it in a minimal accessible document so the generated site passes
    # the same metadata checks as the rest of Pages.
    mitm = project / "public" / "mitm.html"
    mitm_text = mitm.read_text(encoding="utf-8")
    if "<html" not in mitm_text.lower():
        if mitm_text.count("<script>") != 1:
            raise RuntimeError("Pinned StreamSaver bridge markup changed; inspect before wrapping.")
        mitm_text = (
            '<!doctype html>\n<html lang="en">\n<head>\n'
            '<meta charset="utf-8">\n'
            '<meta name="viewport" content="width=device-width, initial-scale=1">\n'
            '<title>Local download bridge — Water’s Edition</title>\n'
            '</head>\n<body>\n'
            + mitm_text
            + '\n</body>\n</html>\n'
        )
        mitm.write_text(mitm_text, encoding="utf-8")

    (project / "native" / "build.sh").write_text(PLAIN_VCDIFF_BUILD, encoding="utf-8")
    (project / "src" / "PatchForm.js").write_text(PATCH_FORM, encoding="utf-8")
    (project / "src" / "ModalForm.js").write_text(MODAL_FORM, encoding="utf-8")

    package_json = project / "package.json"
    package = json.loads(package_json.read_text(encoding="utf-8"))
    package["homepage"] = "."
    package_json.write_text(json.dumps(package, indent=2) + "\n", encoding="utf-8")

    run(["npm", "ci", "--no-audit", "--no-fund"], cwd=project)
    run(["npm", "install", "--save-exact", "--no-audit", "--no-fund", "@noble/hashes@1.8.0"], cwd=project)

    # The upstream npm build only bundles the React application. Run the
    # pinned xdelta3 Emscripten build explicitly so the worker's imported
    # JavaScript module and WebAssembly binary are present in public/.
    run(["bash", "native/build.sh"], cwd=project)
    for required in ("xdelta3.js", "xdelta3.wasm", "xdelta3.worker.js"):
        if not (project / "public" / required).is_file():
            raise RuntimeError(f"Emscripten build did not generate public/{required}.")

    public = project / "public"
    wasm_license = project / "LICENSE"
    xdelta_license = project / "native" / "xdelta" / "xdelta3" / "LICENSE"
    if not wasm_license.is_file() or not xdelta_license.is_file():
        raise RuntimeError("Expected Apache-2.0 license files are missing from pinned upstream sources.")
    (public / "THIRD-PARTY-LICENSES.txt").write_text(
        "Water's Edition local xdelta patcher\n"
        f"xdelta-wasm source commit: {UPSTREAM_COMMIT}\n"
        f"xdelta3 source submodule commit: {XDELTA_COMMIT}\n"
        "The browser build was modified to disable secondary compression codecs; "
        "the xdelta3 worker cache is reduced to limit memory usage.\n"
        "The xdelta-wasm and xdelta3 source projects are licensed under Apache-2.0.\n"
        "\nAPACHE LICENSE — xdelta-wasm\n"
        + wasm_license.read_text(encoding="utf-8", errors="replace")
        + "\n\nAPACHE LICENSE — xdelta3\n"
        + xdelta_license.read_text(encoding="utf-8", errors="replace")
        + "\n\nTHIRD-PARTY NPM DEPENDENCIES\n"
        + collect_npm_licenses(project),
        encoding="utf-8",
    )

    run(["npm", "run", "build"], cwd=project)
    build_dir = project / "build"
    if not (build_dir / "index.html").is_file():
        raise RuntimeError("React build did not produce build/index.html.")
    for required in ("xdelta3.js", "xdelta3.wasm", "xdelta3.worker.js", "mitm.html"):
        if not (build_dir / required).is_file():
            raise RuntimeError(f"React production build did not copy required public/{required}.")

    if engine_dest.exists():
        shutil.rmtree(engine_dest)
    shutil.copytree(build_dir, engine_dest)
    shutil.copy2(public / "THIRD-PARTY-LICENSES.txt", engine_dest / "THIRD-PARTY-LICENSES.txt")


def main() -> int:
    import argparse

    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--output", type=Path, default=DEFAULT_ENGINE_DEST)
    args = parser.parse_args()
    engine_dest = args.output.resolve()
    engine_dest.parent.mkdir(parents=True, exist_ok=True)

    with tempfile.TemporaryDirectory(prefix="water-xdelta-wasm-") as temp:
        project = Path(temp) / "xdelta-wasm"
        build(project, engine_dest)

    print(f"Browser patcher built at: {engine_dest}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
