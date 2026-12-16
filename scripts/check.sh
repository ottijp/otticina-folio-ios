#!/bin/sh
set -eu

cd "$(dirname "$0")/.."

check_swiftlint() {
  swiftlint lint --strict
}

check_format() {
  swift format lint --strict --recursive OtticinaFolio
}

case "${1:-all}" in
  all)
    check_swiftlint
    check_format
    ;;
  swiftlint) check_swiftlint ;;
  format) check_format ;;
  *)
    printf 'Usage: %s [all|swiftlint|format]\n' "$0" >&2
    exit 2
    ;;
esac
