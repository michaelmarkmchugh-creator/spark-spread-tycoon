#!/usr/bin/env bash
# Upload one previously built test file to the live experience.
# The file must be passed explicitly. There are no default ids and no default key.

set -euo pipefail

file=""
while [[ $# -gt 0 ]]; do
	case "$1" in
	--file)
		if [[ $# -lt 2 ]]; then
			echo "Usage: promote-to-live.sh --file <path>" >&2
			exit 1
		fi
		file="$2"
		shift 2
		;;
	*)
		echo "Unknown argument. Usage: promote-to-live.sh --file <path>" >&2
		exit 1
		;;
	esac
done

if [[ -z "${file}" || ! -f "${file}" ]]; then
	echo "Pass --file pointing at a previously built test rbxl." >&2
	exit 1
fi

if [[ -z "${ROBLOX_LIVE_PUBLISH_KEY:-}" || -z "${SST_LIVE_UNIVERSE_ID:-}" || -z "${SST_LIVE_PLACE_ID:-}" ]]; then
	echo "Refusing to publish. Set ROBLOX_LIVE_PUBLISH_KEY, SST_LIVE_UNIVERSE_ID, and SST_LIVE_PLACE_ID." >&2
	exit 1
fi

if ! [[ "${SST_LIVE_UNIVERSE_ID}" =~ ^[0-9]+$ && "${SST_LIVE_PLACE_ID}" =~ ^[0-9]+$ ]]; then
	echo "SST_LIVE_UNIVERSE_ID and SST_LIVE_PLACE_ID must be numeric." >&2
	exit 1
fi

if ! command -v curl >/dev/null 2>&1; then
	echo "curl is required to upload the place." >&2
	exit 1
fi

if [[ ! -t 0 ]]; then
	echo "Refusing to publish live without an interactive terminal." >&2
	exit 1
fi

echo "This uploads $(basename "${file}") to LIVE place ${SST_LIVE_PLACE_ID} in universe ${SST_LIVE_UNIVERSE_ID}."
echo "Type PUBLISH LIVE to continue."
read -r confirm
if [[ "${confirm}" != "PUBLISH LIVE" ]]; then
	echo "Cancelled." >&2
	exit 1
fi

url="https://apis.roblox.com/universes/v1/${SST_LIVE_UNIVERSE_ID}/places/${SST_LIVE_PLACE_ID}/versions?versionType=Published"
body="$(mktemp)"
code="$(
	curl --silent --show-error --output "${body}" --write-out "%{http_code}" \
		-X POST \
		-H "x-api-key: ${ROBLOX_LIVE_PUBLISH_KEY}" \
		-H "Content-Type: application/octet-stream" \
		--data-binary "@${file}" \
		"${url}"
)"

if [[ "${code}" != "200" && "${code}" != "201" ]]; then
	echo "Live publish failed with HTTP ${code}." >&2
	cat "${body}" >&2 || true
	rm -f "${body}"
	exit 1
fi

rm -f "${body}"
echo "Published ${file} to live place ${SST_LIVE_PLACE_ID}."
