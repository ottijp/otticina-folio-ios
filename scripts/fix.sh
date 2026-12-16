#!/bin/sh
set -eu

cd "$(dirname "$0")/.."

fix_swiftlint() {
  swiftlint lint --fix OtticinaFolio
}

fix_format() {
  swift format --in-place --recursive OtticinaFolio
}

case "${1:-all}" in
  all)
    fix_swiftlint
    fix_format
    ;;
  swiftlint) fix_swiftlint ;;
  format) fix_format ;;
  *)
    printf 'Usage: %s [all|swiftlint|format]\n' "$0" >&2
    exit 2
    ;;
esac
