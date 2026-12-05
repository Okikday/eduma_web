#!/bin/sh
set -eu

project_root="$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)"

flutter_ver="${EDUMA_FLUTTER_VERSION:-}"
if [ -z "$flutter_ver" ] && [ -f "$project_root/.fvmrc" ] && command -v python3 >/dev/null 2>&1; then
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

fvm_cache="${FVM_CACHE_PATH:-$HOME/fvm}"
pinned_flutter_bin=""
pinned_dart_bin=""
if [ -x "$project_root/.fvm/flutter_sdk/bin/cache/dart-sdk/bin/dart" ]; then
  pinned_flutter_bin="$project_root/.fvm/flutter_sdk/bin"
  pinned_dart_bin="$pinned_flutter_bin/cache/dart-sdk/bin"
elif [ -x "$fvm_cache/versions/$flutter_ver/bin/cache/dart-sdk/bin/dart" ]; then
  pinned_flutter_bin="$fvm_cache/versions/$flutter_ver/bin"
  pinned_dart_bin="$pinned_flutter_bin/cache/dart-sdk/bin"
fi

dart_semver() {
  "$1" --version 2>/dev/null | sed -n 's/^Dart SDK version: \([^ ]*\).*/\1/p' | head -n 1
}

host_dart="$(command -v dart || true)"
host_dart_ver=""
if [ -n "$host_dart" ]; then
  host_dart_ver="$(dart_semver "$host_dart")"
fi

pinned_dart_ver=""
if [ -n "$pinned_dart_bin" ]; then
  pinned_dart_ver="$(dart_semver "$pinned_dart_bin/dart")"
  if [ -n "$pinned_flutter_bin" ]; then
    PATH="$pinned_dart_bin:$pinned_flutter_bin:$PATH"
  else
    PATH="$pinned_dart_bin:$PATH"
  fi
  export PATH
elif [ -n "$host_dart_ver" ]; then
  case "$host_dart_ver" in
    3.14.*|3.15.*|3.16.*|4.*)
      echo "Warning: pinned Flutter $flutter_ver not found in FVM; current Dart $host_dart_ver may conflict with pubspec.lock." >&2
      ;;
  esac
fi

# Prevent loopback WebSocket and asset-proxy connections to build_daemon from routing through an HTTP proxy.
if [ -n "${HTTP_PROXY:-}${http_proxy:-}${HTTPS_PROXY:-}${https_proxy:-}" ]; then
  loopback="localhost,127.0.0.1,::1"
  NO_PROXY="${NO_PROXY:+$NO_PROXY,}$loopback"
  no_proxy="${no_proxy:+$no_proxy,}$loopback"
  export NO_PROXY no_proxy
fi

needs_daemon_check=0
for arg in "$@"; do
  case "$arg" in
    serve|build)
      needs_daemon_check=1
      break
      ;;
  esac
done

daemon_dir="$project_root/.dart_tool/build_daemon"
if [ "$needs_daemon_check" -eq 1 ] && [ -d "$daemon_dir" ]; then
  port_file="$daemon_dir/.dart_build_daemon_port"
  daemon_alive=0
  if [ -f "$port_file" ] && command -v python3 >/dev/null 2>&1; then
    daemon_alive="$(python3 -c '
import pathlib, socket, sys
try:
    first_line = pathlib.Path(sys.argv[1]).read_text().splitlines()[0].strip()
    port = int(first_line)
    with socket.create_connection(("127.0.0.1", port), timeout=0.3):
        print("1")
except Exception:
    print("0")
' "$port_file" 2>/dev/null || echo 0)"
  fi
  if [ "$daemon_alive" != "1" ]; then
    rm -rf "$daemon_dir"
  fi
fi

pub_cache="${PUB_CACHE:-$HOME/.pub-cache}"
jaspr_pkg_dir="$pub_cache/global_packages/jaspr_cli"

if [ -n "$pinned_dart_bin" ] && [ -n "$pinned_dart_ver" ] && [ -f "$jaspr_pkg_dir/bin/jaspr.dart-$pinned_dart_ver.snapshot" ]; then
  exec "$pinned_dart_bin/dart" "$jaspr_pkg_dir/bin/jaspr.dart-$pinned_dart_ver.snapshot" "$@"
fi

if [ -n "$pinned_dart_bin" ] && [ -f "$jaspr_pkg_dir/.dart_tool/package_config.json" ] && command -v python3 >/dev/null 2>&1; then
  jaspr_entrypoint="$(python3 -c '
import json, pathlib, sys, urllib.parse
cfg_path = pathlib.Path(sys.argv[1])
data = json.loads(cfg_path.read_text())
for pkg in data.get("packages", []):
    if pkg.get("name") == "jaspr_cli":
        root_uri = pkg.get("rootUri", "")
        parsed = urllib.parse.urlparse(root_uri)
        if parsed.scheme == "file":
            pkg_root = pathlib.Path(urllib.parse.unquote(parsed.path))
        else:
            pkg_root = (cfg_path.parent / root_uri).resolve()
        candidate = pkg_root / "bin" / "jaspr.dart"
        if candidate.is_file():
            sys.stdout.write(str(candidate))
        break
' "$jaspr_pkg_dir/.dart_tool/package_config.json" || true)"
  if [ -n "$jaspr_entrypoint" ]; then
    exec "$pinned_dart_bin/dart" "--packages=$jaspr_pkg_dir/.dart_tool/package_config.json" "$jaspr_entrypoint" "$@"
  fi
fi

exec jaspr "$@"
