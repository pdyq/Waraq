#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."

TAG="${QVP_TAG:-data-v0.7.0}"
FILE="quran-engine-pages-hafs-kfgqpc.tar.gz"
BASE="https://github.com/quran-ws/quran-engine/releases/download/${TAG}"
CACHE=".cache/qvp"
STAGE="${CACHE}/extract"

echo "Waraq: fetching mushaf page data (${TAG})"

mkdir -p "${CACHE}" assets/qvp/pages assets/qvp/letters

if [ ! -f "${CACHE}/${FILE}" ]; then
  curl -fL --retry 3 --retry-delay 2 -o "${CACHE}/${FILE}" "${BASE}/${FILE}"
fi

curl -fL --retry 3 -o "${CACHE}/${FILE}.sha256" "${BASE}/${FILE}.sha256"
(
  cd "${CACHE}"
  if command -v sha256sum >/dev/null 2>&1; then
    check_cmd=(sha256sum -c)
  else
    check_cmd=(shasum -a 256 -c)
  fi
  if ! "${check_cmd[@]}" "${FILE}.sha256" >/dev/null 2>&1; then
    echo "checksum mismatch for ${FILE}; deleting the cached download" >&2
    rm -f "${FILE}"
    exit 1
  fi
)

rm -rf "${STAGE}"
mkdir -p "${STAGE}"
tar -xzf "${CACHE}/${FILE}" -C "${STAGE}"

ATLAS="$(find "${STAGE}" -type f -name 'atlas.qva' | head -n 1)"
if [ -z "${ATLAS}" ]; then
  echo "atlas.qva not found in the release archive" >&2
  exit 1
fi
cp "${ATLAS}" assets/qvp/atlas.qva

SIDECARS="${CACHE}/sidecars"
rm -rf "${SIDECARS}"
mkdir -p "${SIDECARS}"

count=0
while IFS= read -r -d '' page; do
  name="$(basename "${page}")"
  cp "${page}" "assets/qvp/pages/${name}"
  count=$((count + 1))
done < <(find "${STAGE}" -type f -name '[0-9][0-9][0-9].qvp' -not -path '*surah-names*' -print0)

if [ "${count}" -ne 604 ]; then
  echo "expected 604 pages, found ${count}" >&2
  exit 1
fi

LETTERS="assets/qvp/letters"
rm -rf "${LETTERS}"
mkdir -p "${LETTERS}"
letter_count=0
while IFS= read -r -d '' layer; do
  cp "${layer}" "${LETTERS}/$(basename "${layer}")"
  letter_count=$((letter_count + 1))
done < <(find "${STAGE}" -type f -name '[0-9][0-9][0-9].qvl' -print0)
if [ "${letter_count}" -ne 604 ]; then
  echo "expected 604 letter layers, found ${letter_count}" >&2
  exit 1
fi

while IFS= read -r -d '' sidecar; do
  cp "${sidecar}" "${SIDECARS}/$(basename "${sidecar}")"
done < <(find "${STAGE}" -type f -name '[0-9][0-9][0-9].words.json' -print0)

VERSION_SRC="$(find "${STAGE}" -type f -name 'VERSION.json' | head -n 1)"
if [ -n "${VERSION_SRC}" ]; then
  cp "${VERSION_SRC}" assets/qvp/VERSION.json
else
  printf '{"source":"%s","asset":"%s","pages":604}\n' "${TAG}" "${FILE}" > assets/qvp/VERSION.json
fi

echo "Waraq: ${count} pages, ${letter_count} letter layers and atlas.qva installed in assets/qvp"
echo "Waraq: sidecars staged in ${SIDECARS}"
echo "Next: fvm dart run tool/build_search_index.dart (writes search_index.json and qpc page forms)"
