#!/bin/zsh
set -euo pipefail

project_dir="${0:A:h:h}"
build_dir="$project_dir/.build/quota-reader-tests"
module_cache="$project_dir/.build/module-cache"

mkdir -p "$build_dir" "$module_cache"
clang \
  -fobjc-arc \
  -fmodules \
  -fmodules-cache-path="$module_cache" \
  -mmacosx-version-min=13.0 \
  -Wall \
  -Wextra \
  -Werror \
  -framework Foundation \
  -I "$project_dir/Sources" \
  "$project_dir/Sources/QuotaReader.m" \
  "$project_dir/Tests/QuotaReaderTests.m" \
  -o "$build_dir/QuotaReaderTests"

"$build_dir/QuotaReaderTests" "$@"
