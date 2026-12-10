#!/usr/bin/env bash
# Build this repo and upload that file to the private TEST experience only.
# There is no flag for another universe or place. Live publishing is promote-to-live.sh.

set -euo pipefail

if [[ $# -ne 0 ]]; then
	echo "publish-test.sh takes no arguments. It only publishes to SST_TEST_PLACE_ID." >&2
	exit 1
fi

if [[ -z "${ROBLOX_TEST_PUBLISH_KEY:-}" || -z "${SST_TEST_UNIVERSE_ID:-}" || -z "${SST_TEST_PLACE_ID:-}" ]]; then
	echo "Refusing to publish. Set ROBLOX_TEST_PUBLISH_KEY, SST_TEST_UNIVERSE_ID, and SST_TEST_PLACE_ID." >&2
	exit 1
fi

if ! [[ "${SST_TEST_UNIVERSE_ID}" =~ ^[0-9]+$ && "${SST_TEST_PLACE_ID}" =~ ^[0-9]+$ ]]; then
	echo "SST_TEST_UNIVERSE_ID and SST_TEST_PLACE_ID must be numeric." >&2
	exit 1
fi

if ! command -v rojo >/dev/null 2>&1; then
	echo "rojo is not on PATH. Install it with rokit, then run this again." >&2
	exit 1
fi

if ! command -v curl >/dev/null 2>&1; then
	echo "curl is required to upload the place." >&2
	exit 1
fi

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "${ROOT}"

stamp="$(date -u +%Y%m%d-%H%M%S)"
sha="$(git rev-parse --short HEAD)"
mkdir -p "${ROOT}/builds"
file="${ROOT}/builds/sst-test-${stamp}-${sha}.rbxl"

rojo build -o "${file}"

url="https://apis.roblox.com/universes/v1/${SST_TEST_UNIVERSE_ID}/places/${SST_TEST_PLACE_ID}/versions?versionType=Published"
body="$(mktemp)"
code="$(
	curl --silent --show-error --output "${body}" --write-out "%{http_code}" \
		-X POST \
		-H "x-api-key: ${ROBLOX_TEST_PUBLISH_KEY}" \
		-H "Content-Type: application/octet-stream" \
		--data-binary "@${file}" \
		"${url}"
)"

if [[ "${code}" != "200" && "${code}" != "201" ]]; then
	echo "Test publish failed with HTTP ${code}." >&2
	cat "${body}" >&2 || true
	rm -f "${body}"
	exit 1
fi

rm -f "${body}"
echo "Published ${file} to test place ${SST_TEST_PLACE_ID}."
