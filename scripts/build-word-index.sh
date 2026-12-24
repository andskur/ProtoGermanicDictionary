#!/usr/bin/env bash
set -euo pipefail

# Builds ProtoGermanicDictionary/Resources/Packs/word-index.json from the
# signed lexicon and inscriptions packs using the Swift WordIndexGenerator tool.
# The output includes packSha256 so the app verifies the index belongs to the
# exact lexicon pack bundled with the app.

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
PACKS_DIR="${WURDA_PACKS_DIR:-${REPO_ROOT}/ProtoGermanicDictionary/Resources/Packs}"
TOOL_DIR="${REPO_ROOT}/Tools/WordIndexGenerator"

if [[ ! -d "${PACKS_DIR}" ]]; then
  echo "error: packs directory missing at ${PACKS_DIR}; run ./scripts/fetch-packs.sh first." >&2
  exit 1
fi

LEXICON_WPK="$(find "${PACKS_DIR}" -maxdepth 1 -name 'wurda-lexicon-*.wpk' -type f | sort | head -n 1)"
INSCRIPTIONS_WPK="$(find "${PACKS_DIR}" -maxdepth 1 -name 'wurda-inscriptions-*.wpk' -type f | sort | head -n 1)"

if [[ -z "${LEXICON_WPK}" ]]; then
  echo "error: no wurda-lexicon-*.wpk found in ${PACKS_DIR}" >&2
  exit 1
fi
if [[ -z "${INSCRIPTIONS_WPK}" ]]; then
  echo "error: no wurda-inscriptions-*.wpk found in ${PACKS_DIR}" >&2
  exit 1
fi

OUT_PATH="${PACKS_DIR}/word-index.json"
swift run --disable-keychain --package-path "${TOOL_DIR}" WordIndexGenerator \
  --lexicon "${LEXICON_WPK}" \
  --inscriptions "${INSCRIPTIONS_WPK}" \
  --out "${OUT_PATH}"
