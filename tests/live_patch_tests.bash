#!/bin/bash
#
# Live patch test suite for qbt-nox-static.bash
# Downloads the upstream source for every patches/<module>/<version> directory and applies the shipped
# patches with the real _apply_patches function. Needs network access.
#
# shellcheck disable=SC2030,SC2031,SC2034,SC2317,SC2329

set -o pipefail

script_path="$(readlink -f -- "${BASH_SOURCE[0]}")"
script_dir="${script_path%/*}"
repo_root="$(readlink -f -- "${script_dir}/..")"
target_script="${repo_root}/qbt-nox-static.bash"

if [[ ! -f ${target_script} ]]; then
	printf 'ERROR: Target script not found: %s\n' "${target_script}" >&2
	exit 1
fi

usage() {
	printf 'Usage: %s [--only <module>/<version>[,<module>/<version>...]]... [-h]\n' "${script_path##*/}"
}

only_dirs=()
while (($#)); do
	case "${1}" in
		--only | --only=*)
			if [[ ${1} == --only=* ]]; then
				only_value="${1#--only=}"
			else
				only_value="${2:-}"
				(($# > 1)) && shift
			fi
			if [[ -z ${only_value} ]]; then
				printf 'ERROR: --only requires a value (<module>/<version>)\n' >&2
				usage >&2
				exit 1
			fi
			IFS=',' read -ra only_values <<< "${only_value}"
			for only_value in "${only_values[@]%/}"; do
				if [[ ${only_value} != ?*/?* || ${only_value} == */*/* || ${only_value} == */. || ${only_value} == */.. ]]; then
					printf 'ERROR: --only takes <module>/<version>, got: %s\n' "${only_value}" >&2
					exit 1
				fi
				only_dirs+=("${only_value}")
			done
			shift
			;;
		-h | --help)
			usage
			exit 0
			;;
		*)
			printf 'ERROR: Unsupported argument: %s\n' "${1}" >&2
			usage >&2
			exit 1
			;;
	esac
done

if ((BASH_VERSINFO[0] < 4)); then
	printf 'ERROR: bash 4 or newer is required, found %s\n' "${BASH_VERSION}" >&2
	exit 1
fi

for dependency in curl tar gzip patch git jq; do
	if ! command -v "${dependency}" > /dev/null 2>&1; then
		printf 'ERROR: Required command not found: %s\n' "${dependency}" >&2
		exit 1
	fi
done

# _apply_patches uses GNU patch options that BusyBox patch does not have
if [[ "$(patch --version 2> /dev/null)" != *"GNU patch"* ]]; then
	printf 'ERROR: GNU patch is required (on Alpine: apk add patch)\n' >&2
	exit 1
fi

test_root="$(mktemp -d)" || {
	printf 'ERROR: Failed to create a temporary directory\n' >&2
	exit 1
}

cleanup() {
	rm -rf -- "${test_root}"
}
trap cleanup EXIT

passed=0
failed=0
tested=0
skipped=0

pass() {
	((passed++))
	printf '  [PASS] %s\n' "${1}"
}

fail() {
	((failed++))
	printf '  [FAIL] %s: %s\n' "${1}" "${2:-assertion failed}" >&2
}

fetch() {
	curl -sSfL --connect-timeout 15 --retry 3 --retry-delay 5 -o "${2}" -- "${1}"
}

# The same archives the build script downloads: release tarballs for libtorrent and openssl hold fewer files than the tag archives.
# Qt uses the GitHub tag archive in place of the download.qt.io tarball, which is removed for older versions.
source_url() {
	local module="${1}" version="${2}" github="https://github.com"

	case "${module}" in
		qbittorrent) printf '%s/qbittorrent/qBittorrent/archive/refs/tags/release-%s.tar.gz' "${github}" "${version}" ;;
		libtorrent)
			if [[ ${version} == RC_* ]]; then
				printf '%s/arvidn/libtorrent/archive/refs/heads/%s.tar.gz' "${github}" "${version}"
			else
				printf '%s/arvidn/libtorrent/releases/download/v%s/libtorrent-rasterbar-%s.tar.gz' "${github}" "${version}" "${version}"
			fi
			;;
		openssl) printf '%s/openssl/openssl/releases/download/openssl-%s/openssl-%s.tar.gz' "${github}" "${version}" "${version}" ;;
		double_conversion) printf '%s/google/double-conversion/archive/refs/tags/v%s.tar.gz' "${github}" "${version}" ;;
		qtbase | qttools) printf '%s/qt/%s/archive/refs/tags/v%s.tar.gz' "${github}" "${module}" "${version}" ;;
		*) return 1 ;;
	esac
}

# Run the real _apply_patches in a subshell so every case starts from a freshly sourced script
run_apply_patches() {
	local module="${1}" version="${2}" case_dir="${3}"

	(
		cd -- "${case_dir}" || exit 1
		# shellcheck source=/dev/null
		source "${target_script}" || exit 1
		qbt_install_dir="${case_dir}/build"
		qbt_dl_folder_path="${case_dir}/source"
		app_version["${module}"]="${version}"
		# No remote patch repo: only what this checkout ships may be applied
		qbt_patches_url=""
		qbt_libtorrent_master_jamfile="no"
		_apply_patches "${module}"
	) < /dev/null
}

# Print why a shipped patch source was not used. Nothing is printed when all of them were.
unused_patch_source() {
	local shipped_dir="${1}" merged="${2}" case_dir="${3}" file name url url_count

	for file in "${shipped_dir}"/{patch,url} "${shipped_dir}"/*.{patch,diff}; do
		[[ -e ${file} || -L ${file} ]] || continue
		name="${file##*/}"

		if [[ -L ${file} || ! -f ${file} || ! -s ${file} ]]; then
			printf '%s is empty or not a regular file' "${name}"
			return
		fi

		if [[ ${name} == "url" ]]; then
			url_count=0
			while IFS= read -r url || [[ -n ${url} ]]; do
				url="${url%$'\r'}"
				url="${url#"${url%%[![:space:]]*}"}"
				url="${url%"${url##*[![:space:]]}"}"
				[[ -z ${url} || ${url} == \#* ]] && continue
				((url_count++))

				if ! grep -Fxq -e "# Merged from URL: ${url}" -e "# Downloaded from URL: ${url}" -- "${merged}"; then
					printf 'url was not merged: %s' "${url}"
					return
				fi
				# A reachable url that returns a web page would be ignored by patch without an error
				if ! fetch "${url}" "${case_dir}/url_content" 2> /dev/null; then
					printf 'patch url not reachable: %s' "${url}"
					return
				fi
				if ! grep -q '^+++ ' -- "${case_dir}/url_content" || ! grep -q '^@@ ' -- "${case_dir}/url_content"; then
					printf 'patch url did not return a diff: %s' "${url}"
					return
				fi
			done < "${file}"

			if ((url_count == 0)); then
				printf 'url file holds no url'
				return
			fi
			continue
		fi

		if ! grep -q '^+++ ' -- "${file}" || ! grep -q '^@@ ' -- "${file}"; then
			printf '%s holds no diff' "${name}"
			return
		fi
		if [[ ${name} != "patch" ]] && ! grep -Fxq -e "# Merged from: ${name}" -e "# From: ${name}" -- "${merged}"; then
			printf '%s was not merged' "${name}"
			return
		fi
	done
}

test_patch_dir() {
	local module="${1}" version="${2}" shipped_dir="${3}"
	local label="${module}/${version}"
	local case_dir="${test_root}/case" url log output rc reason

	if ! url="$(source_url "${module}" "${version}")"; then
		fail "${label}" "no source mapping for module '${module}'"
		return
	fi

	# git does not ship empty directories, and a local source/ tree of them would override the patch files
	rm -rf -- "${case_dir}"
	if ! mkdir -p -- "${case_dir}/source" "${case_dir}/build/patches/${module}" \
		|| ! cp -R -- "${shipped_dir}" "${case_dir}/build/patches/${module}/${version}" \
		|| ! find "${case_dir}/build/patches/${module}/${version}" -mindepth 1 -depth -type d -empty -exec rmdir -- {} \;; then
		fail "${label}" "failed to prepare the work directory"
		return
	fi

	if ! fetch "${url}" "${case_dir}/source.tar.gz"; then
		fail "${label}" "source download failed: ${url}"
		return
	fi
	printf '  source: %s (%d bytes)\n' "${url}" "$(wc -c < "${case_dir}/source.tar.gz")"
	if ! tar -xzf "${case_dir}/source.tar.gz" -C "${case_dir}/source" --strip-components=1; then
		fail "${label}" "source extraction failed: ${url}"
		return
	fi

	log="${case_dir}/apply.log"
	run_apply_patches "${module}" "${version}" "${case_dir}" > "${log}" 2>&1
	rc=$?
	output="$(< "${log}")"

	# _apply_patches returns 0 when a url cannot be downloaded or when it applies nothing
	if [[ ${output} == *"Failed to download from URL"* ]]; then
		reason="patch url not reachable"
	elif ((rc != 0)); then
		reason="_apply_patches returned ${rc}"
	elif [[ ${output} == *"Skipping unsafe patch URL"* ]]; then
		reason="a url line was skipped as unsafe"
	elif [[ ${output} != *"Using local patches method"* ]]; then
		reason="the local patches method was not used"
	elif [[ ${output} != *"Patch applied successfully using"* ]]; then
		reason="no patch was applied"
	else
		reason="$(unused_patch_source "${shipped_dir}" "${case_dir}/build/patches/${module}/${version}/patch" "${case_dir}")"
	fi

	if [[ -z ${reason} ]]; then
		pass "${label}"
	else
		fail "${label}" "${reason}"
		grep -E "FAILED|[Ff]ailed|can't find|[Rr]eversed|malformed|garbage|Skipping" -- "${log}" | head -n 20 | sed "s/^/      /; s/"$'\e'"\[[0-9;]*m//g" >&2
	fi
	rm -rf -- "${case_dir}"
}

is_selected() {
	local label="${1}" wanted
	((${#only_dirs[@]} == 0)) && return 0
	for wanted in "${only_dirs[@]}"; do
		[[ ${wanted} == "${label}" ]] && return 0
	done
	return 1
}

section=0
for patch_dir in "${repo_root}"/patches/*/*/; do
	[[ -d ${patch_dir} ]] || continue
	patch_dir="${patch_dir%/}"
	version="${patch_dir##*/}"
	module="${patch_dir%/*}"
	module="${module##*/}"
	is_selected "${module}/${version}" || continue

	((section++))
	printf '\n=== %d. %s/%s ===\n' "${section}" "${module}" "${version}"

	mapfile -t files < <(find "${patch_dir}" ! -type d)
	has_source="no"
	unexpected_file=""
	for file in "${files[@]}"; do
		case "${file#"${patch_dir}/"}" in
			*/*) unexpected_file="${file#"${patch_dir}/"}" ;;
			patch | url | *.patch | *.diff) has_source="yes" ;;
			Jamfile) ;;
			*) unexpected_file="${file#"${patch_dir}/"}" ;;
		esac
	done

	# A file this test does not apply (a subdirectory, or an unknown name) must not hide behind a pass
	if [[ -n ${unexpected_file} ]]; then
		fail "${module}/${version}" "holds a file this test does not cover: ${unexpected_file}"
		continue
	fi

	if [[ ${has_source} == "no" ]]; then
		if ((${#files[@]} == 0)); then
			((skipped++))
			printf '  [SKIP] %s/%s: holds no files\n' "${module}" "${version}"
		elif ((${#files[@]} == 1)) && [[ ${files[0]} == "${patch_dir}/Jamfile" ]]; then
			((skipped++))
			printf '  [SKIP] %s/%s: Jamfile only, no patch to apply\n' "${module}" "${version}"
		else
			fail "${module}/${version}" "no patch, url, *.patch or *.diff file found"
		fi
		continue
	fi

	((tested++))
	test_patch_dir "${module}" "${version}" "${patch_dir}"
done

for wanted in "${only_dirs[@]}"; do
	[[ -d "${repo_root}/patches/${wanted}" ]] || fail "${wanted}" "no such patch directory"
done

# A full run must test something; with --only, a selected directory that was skipped is a valid result
((tested == 0 && failed == 0)) && ((${#only_dirs[@]} == 0 || skipped == 0)) && fail "patch directories" "none were tested"

printf '\n========================================\n'
printf 'Live Patch Summary: %d passed, %d failed\n' "${passed}" "${failed}"
printf '========================================\n'

if ((failed > 0 || (passed == 0 && skipped == 0))); then
	exit 1
fi
exit 0
