#!/usr/bin/env bash
set -euo pipefail

# Builds Resources/Packs/word-index.json from the signed lexicon and inscriptions
# packs using WordIndexGenerator from wurda-dictionary-ui (pinned to 2.3.0).
# The output includes packSha256 so the app verifies the index belongs to the
# exact lexicon pack bundled with the app.

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
PACKS_DIR="${WURDA_PACKS_DIR:-${REPO_ROOT}/Resources/Packs}"
TOOL_TAG="2.3.0"
TOOL_DIR="${WURDA_UI_PACKAGE_DIR:-${REPO_ROOT}/.build/wurda-dictionary-ui-${TOOL_TAG}}"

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

if [[ ! -d "${TOOL_DIR}" ]]; then
  mkdir -p "$(dirname "${TOOL_DIR}")"
  git clone --depth 1 --branch "${TOOL_TAG}" https://github.com/wurdanet/wurda-dictionary-ui.git "${TOOL_DIR}"
fi

OUT_PATH="${PACKS_DIR}/word-index.json"
swift run --disable-keychain --package-path "${TOOL_DIR}" WordIndexGenerator \
  --lexicon "${LEXICON_WPK}" \
  --inscriptions "${INSCRIPTIONS_WPK}" \
  --alphabet-mode pgmc \
  --primary-language gem-pro \
  --out "${OUT_PATH}"
