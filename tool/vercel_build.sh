#!/bin/sh
set -eu

project_root="$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)"
cd "$project_root"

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

fvm_cache="${FVM_CACHE_PATH:-$HOME/fvm}"
dart_bin=""
for candidate in \
  "$project_root/.vercel_tools/dart-sdk/bin/dart" \
  "$project_root/.fvm/flutter_sdk/bin/cache/dart-sdk/bin/dart" \
  "$fvm_cache/versions/$flutter_ver/bin/cache/dart-sdk/bin/dart" \
  "$(command -v dart || true)"; do
  if [ -n "$candidate" ] && [ -x "$candidate" ]; then
    dart_bin="$candidate"
    break
  fi
done

if [ -z "$dart_bin" ]; then
  echo "Unable to locate Dart SDK binary for Vercel build." >&2
  exit 1
fi

dart_dir="$(CDPATH= cd -- "$(dirname -- "$dart_bin")" && pwd)"
PATH="$dart_dir:$PATH"
export PATH

dart2js_args="$(python3 -c '
import json, os

args = ["-Djaspr.flags.release=true", "-O2"]

api_base = os.environ.get("EDUMA_API_BASE_URL", "").strip()
if api_base:
    args.append(f"-DEDUMA_API_BASE_URL={api_base}")

google_client_id = (
    os.environ.get("EDUMA_GOOGLE_WEB_CLIENT_ID", "").strip()
    or os.environ.get("WEB_CLIENT_ID", "").strip()
)
if google_client_id:
    args.append(f"-DEDUMA_GOOGLE_WEB_CLIENT_ID={google_client_id}")

flutter_app_url = os.environ.get("EDUMA_FLUTTER_APP_URL", "").strip()
if flutter_app_url:
    args.append(f"-DEDUMA_FLUTTER_APP_URL={flutter_app_url}")

print(json.dumps(args))
')"

echo "Building Eduma Web with $("$dart_bin" --version 2>&1)"
rm -rf "$project_root/build/jaspr"
"$dart_bin" run build_runner build --release \
  --define=build_web_compilers:entrypoint=compiler=dart2js \
  "--define=build_web_compilers:entrypoint=dart2js_args=$dart2js_args" \
  --output=web:build/jaspr

rm -rf \
  "$project_root/build/jaspr/.dart_tool" \
  "$project_root/build/jaspr/.build.manifest" \
  "$project_root/build/jaspr/packages"

if [ ! -s "$project_root/build/jaspr/index.html" ] || [ ! -s "$project_root/build/jaspr/main.client.dart.js" ]; then
  echo "Vercel build failed: missing build/jaspr/index.html or build/jaspr/main.client.dart.js." >&2
  exit 1
fi

echo "Vercel output ready at build/jaspr."
