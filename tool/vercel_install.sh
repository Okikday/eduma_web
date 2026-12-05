#!/bin/sh
set -eu

project_root="$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)"
cd "$project_root"

dart_version="${EDUMA_DART_VERSION:-3.13.7}"

flutter_ver=""
if [ -f "$project_root/.fvmrc" ] && command -v python3 >/dev/null 2>&1; then
  flutter_ver="$(python3 -c '
import json, pathlib, sys
try:
    data = json.loads(pathlib.Path(sys.argv[1]).read_text())
    ver = str(data.get("flutter") or "").strip()
    if ver:
        sys.stdout.write(ver)
except Exception:
    pass
' "$project_root/.fvmrc" || true)"
fi
: "${flutter_ver:=3.47.9}"

fvm_dart="${FVM_CACHE_PATH:-$HOME/fvm}/versions/$flutter_ver/bin/cache/dart-sdk/bin/dart"
os_name="$(uname -s)"
dart_bin=""

if [ "$os_name" = "Darwin" ] && [ -x "$fvm_dart" ]; then
  dart_bin="$fvm_dart"
else
  sdk_dir="$project_root/.vercel_tools/dart-sdk"
  candidate="$sdk_dir/bin/dart"
  current_ver=""
  if [ -x "$candidate" ]; then
    current_ver="$("$candidate" --version 2>/dev/null | sed -n 's/^Dart SDK version: \([^ ]*\).*/\1/p' | head -n 1)"
  fi

  if [ "$current_ver" != "$dart_version" ]; then
    if [ "$os_name" != "Linux" ]; then
      echo "Unsupported host OS ($os_name) without local FVM Dart SDK ($fvm_dart)." >&2
      exit 1
    fi
    machine="$(uname -m)"
    case "$machine" in
      x86_64|amd64) arch="x64" ;;
      aarch64|arm64) arch="arm64" ;;
      *)
        echo "Unsupported Linux architecture for Dart SDK: $machine" >&2
        exit 1
        ;;
    esac

    tools_dir="$project_root/.vercel_tools"
    mkdir -p "$tools_dir"
    zip_path="$tools_dir/dartsdk.zip"
    rm -rf "$sdk_dir" "$zip_path"

    sdk_url="https://storage.googleapis.com/dart-archive/channels/stable/release/${dart_version}/sdk/dartsdk-linux-${arch}-release.zip"
    echo "Installing Dart SDK $dart_version ($arch) from $sdk_url..."
    curl -fsSL "$sdk_url" -o "$zip_path"

    if command -v unzip >/dev/null 2>&1; then
      unzip -q "$zip_path" -d "$tools_dir"
    elif command -v python3 >/dev/null 2>&1; then
      python3 -c '
import pathlib, stat, sys, zipfile
zip_path = pathlib.Path(sys.argv[1])
out_dir = pathlib.Path(sys.argv[2])
with zipfile.ZipFile(zip_path) as zf:
    zf.extractall(out_dir)
for bin_dir in [out_dir / "dart-sdk" / "bin", out_dir / "dart-sdk" / "bin" / "utils"]:
    if bin_dir.is_dir():
        for entry in bin_dir.iterdir():
            if entry.is_file():
                entry.chmod(entry.stat().st_mode | stat.S_IXUSR | stat.S_IXGRP | stat.S_IXOTH)
' "$zip_path" "$tools_dir"
    else
      echo "Neither unzip nor python3 is available to unpack $zip_path." >&2
      exit 1
    fi
    rm -f "$zip_path"
  fi
  dart_bin="$candidate"
fi

if [ ! -x "$dart_bin" ]; then
  echo "Dart SDK binary not found at: $dart_bin" >&2
  exit 1
fi

"$dart_bin" --version
"$dart_bin" pub get --enforce-lockfile
