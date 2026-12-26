#!/bin/bash
#
# Verification gates for this repository, sourced by tools/dev/verify.bash.
# Each gate is a gate_<name> function that runs from the repository root in its own subshell;
# its exit code is the result and its output goes to the gate's log.
#
# shellcheck disable=SC2034

gates_default=(syntax shellcheck shfmt unit unit_alpine qi qi_alpine)
gates_optional=(smoke live live_patches) # Need network access and pull or build real artifacts: run only when named

error_pattern='\[FAIL\]|^ERROR|: error|: line [0-9]+: |^[+-]{3} |^In .* line |SC[0-9]+ \((error|warning)\)'
summary_pattern='passed, [0-9]+ failed|passed: [0-9]+, failed: [0-9]+'

# NUL-separated tracked and new shell scripts; fails when there are none so a gate cannot pass on nothing
shell_files() {
	local file found=1
	while IFS= read -r -d '' file; do
		[[ -f ${file} ]] || continue
		printf '%s\0' "${file}"
		found=0
	done < <(git ls-files -z -co --exclude-standard -- '*.bash' '*.sh')
	return "${found}"
}

gate_syntax() {
	set -o pipefail
	shell_files | xargs -0 -n 1 bash -n
}

# One process per file, because the build scripts and unit tests are about 5,000 lines each
gate_shellcheck() {
	set -o pipefail
	shell_files | xargs -0 -n 1 -P 4 shellcheck -s bash --severity=warning -e SC2034,SC1091
}

gate_shfmt() {
	set -o pipefail
	shell_files | xargs -0 shfmt -d -s -bn -ci -sr -i 0
}

# Run an offline test suite (default: the unit tests) in a container image that caches the packages it needs.
# Keep the default network, as in CI: without one the unit tests still pass but wait on retries (about 100s instead of 15s on Alpine)
run_unit_tests() {
	local base_image="${1}" install_command="${2}" test_script="${3:-tests/unit_tests.bash}" tag="qbt-verify:${1//[:.]/-}" host_root
	host_root="$(pwd -W 2> /dev/null || pwd)"
	printf 'FROM %s\nRUN %s\n' "${base_image}" "${install_command}" | docker build -q -t "${tag}" - || return 1
	# Not as root: root ignores file modes, which would make the read-only cache tests pass without the code they cover
	MSYS_NO_PATHCONV=1 docker run --rm --user 1000:1000 -e HOME=/tmp -v "${host_root}:/workspace:ro" -w /workspace "${tag}" bash "${test_script}"
}

# The install commands are shared so that the qi.bash gates reuse the unit test images
ubuntu_install='apt-get update && apt-get install -y --no-install-recommends git jq patch'
alpine_install='apk add --no-cache bash git jq patch'

gate_unit() {
	run_unit_tests ubuntu:26.04 "${ubuntu_install}"
}

gate_unit_alpine() {
	run_unit_tests alpine:edge "${alpine_install}"
}

# Offline qi.bash suite: the download, package manager and gh commands are PATH shims, so it needs no network
gate_qi() {
	run_unit_tests ubuntu:26.04 "${ubuntu_install}" tests/qi_tests.bash
}

gate_qi_alpine() {
	run_unit_tests alpine:edge "${alpine_install}" tests/qi_tests.bash
}

gate_smoke() {
	bash tests/smoke_build_tests.bash
}

gate_live() {
	bash tests/live_sdu_tests.bash
}

# Applies every shipped patches/<module>/<version> to its upstream source. Runs in a container because it needs GNU patch and a Linux bash
gate_live_patches() {
	local tag="qbt-verify:live-patches" host_root
	host_root="$(pwd -W 2> /dev/null || pwd)"
	printf 'FROM ubuntu:26.04\nRUN apt-get update && apt-get install -y --no-install-recommends ca-certificates curl git jq patch\n' | docker build -q -t "${tag}" - || return 1
	MSYS_NO_PATHCONV=1 docker run --rm --user 1000:1000 -e HOME=/tmp -v "${host_root}:/workspace:ro" -w /workspace "${tag}" bash tests/live_patch_tests.bash
}
