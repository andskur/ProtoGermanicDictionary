#!/usr/bin/env bash
set -euo pipefail

# Prepares Resources/Photos/ from the pinned wurda-inscriptions photo release
# using the shared script in wurda-dictionary-ui. Photos are gitignored.

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
PACKS_DIR="${WURDA_PACKS_DIR:-${REPO_ROOT}/Resources/Packs}"
OUT_DIR="${WURDA_PHOTOS_DIR:-${REPO_ROOT}/Resources/Photos}"
UI_REV="46dd3dbed68c75537fba3384e24e0280f8421d64"
TOOL_DIR="${WURDA_UI_PACKAGE_DIR:-${REPO_ROOT}/.build/wurda-dictionary-ui-${UI_REV:0:12}}"
VENV_DIR="${WURDA_PHOTOS_VENV:-${REPO_ROOT}/.build/photos-venv}"
ARCHIVE_CACHE="${WURDA_PHOTOS_ARCHIVE_CACHE:-${REPO_ROOT}/.build/photos-archive}"

if [[ ! -d "${PACKS_DIR}" ]]; then
  echo "error: packs directory missing at ${PACKS_DIR}; run ./scripts/fetch-packs.sh first." >&2
  exit 1
fi

LEXICON_WPK="$(find "${PACKS_DIR}" -maxdepth 1 -name 'wurda-lexicon-*.wpk' -type f | sort | head -n 1)"
INSCRIPTIONS_WPK="$(find "${PACKS_DIR}" -maxdepth 1 -name 'wurda-inscriptions-*.wpk' -type f | sort | head -n 1)"
if [[ -z "${LEXICON_WPK}" || -z "${INSCRIPTIONS_WPK}" ]]; then
  echo "error: missing lexicon or inscriptions .wpk in ${PACKS_DIR}" >&2
  exit 1
fi

if [[ ! -d "${TOOL_DIR}" ]]; then
  mkdir -p "$(dirname "${TOOL_DIR}")"
  git init "${TOOL_DIR}" >/dev/null
  git -C "${TOOL_DIR}" remote add origin https://github.com/andskur/wurda-dictionary-ui.git
  git -C "${TOOL_DIR}" fetch --depth 1 origin "${UI_REV}"
  git -C "${TOOL_DIR}" checkout --detach "${UI_REV}"
fi

if [[ ! -x "${VENV_DIR}/bin/python" ]]; then
  mkdir -p "$(dirname "${VENV_DIR}")"
  python3 -m venv "${VENV_DIR}"
fi
"${VENV_DIR}/bin/pip" install --quiet -r "${TOOL_DIR}/scripts/requirements-photos.txt"

TMP_IDS="$(mktemp)"
trap 'rm -f "${TMP_IDS}"' EXIT

swift run --disable-keychain --package-path "${TOOL_DIR}" WordIndexGenerator \
  --list-inscriptions-only \
  --lexicon "${LEXICON_WPK}" \
  --inscriptions "${INSCRIPTIONS_WPK}" \
  --out "${TMP_IDS}"

ARCHIVE_ARGS=(--archive-cache "${ARCHIVE_CACHE}")
if [[ -n "${WURDA_PHOTOS_ARCHIVE_PATH:-}" ]]; then
  ARCHIVE_ARGS=(--archive-path "${WURDA_PHOTOS_ARCHIVE_PATH}")
fi

"${VENV_DIR}/bin/python" "${TOOL_DIR}/scripts/prepare-photos.py" \
  --mode copy \
  --inscription-ids "${TMP_IDS}" \
  --out "${OUT_DIR}" \
  --expected-photos 152 \
  --expected-inscriptions-with-photos 106 \
  --expected-links-only 165 \
  --max-bytes 12000000 \
  "${ARCHIVE_ARGS[@]}"
