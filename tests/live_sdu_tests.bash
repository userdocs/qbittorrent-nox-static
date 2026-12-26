#!/bin/bash
#
# Live -sdu (--script-debug-urls) tag, version, and URL reachability test suite for qbt-nox-static.bash
# Exercises real upstream git ls-remote tag discovery, qbt-workflow-files JSON resolution,
# Alpine install_test + -sdu, and HTTP reachability of resolved source/workflow/toolchain/host-deps URLs.
#
# shellcheck disable=SC2030,SC2031,SC2317,SC2329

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
	printf 'Usage: %s [--os all|ubuntu|alpine] [--self-test-only]\n' "${script_path##*/}"
}

os_target="all"
self_test_only="no"
while (($#)); do
	case "${1}" in
		--os)
			if [[ -z ${2:-} ]]; then
				printf 'ERROR: --os requires a value (all|ubuntu|alpine)\n' >&2
				usage >&2
				exit 1
			fi
			os_target="${2}"
			shift 2
			;;
		--os=*)
			os_target="${1#--os=}"
			shift
			;;
		--self-test-only)
			self_test_only="yes"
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

case "${os_target}" in
	all | ubuntu | alpine) ;;
	*)
		printf 'ERROR: Invalid --os value "%s" (expected all, ubuntu, or alpine)\n' "${os_target}" >&2
		exit 1
		;;
esac

test_root="$(mktemp -d)"
ubuntu_cid=""
alpine_cid=""

cleanup() {
	[[ -n ${ubuntu_cid} ]] && docker rm -f "${ubuntu_cid}" > /dev/null 2>&1
	[[ -n ${alpine_cid} ]] && docker rm -f "${alpine_cid}" > /dev/null 2>&1
	rm -rf -- "${test_root}"
}
trap cleanup EXIT

passed=0
failed=0

pass() {
	((passed++))
	printf '  [PASS] %s\n' "${1}"
}

fail() {
	((failed++))
	printf '  [FAIL] %s: %s\n' "${1}" "${2:-assertion failed}" >&2
}

assert_eq() {
	local name="${1}" expected="${2}" actual="${3}"
	if [[ ${actual} == "${expected}" ]]; then
		pass "${name}"
	else
		fail "${name}" "expected '${expected}', got '${actual}'"
	fi
}

assert_match() {
	local name="${1}" actual="${2}" pattern="${3}"
	if [[ ${actual} =~ ${pattern} ]]; then
		pass "${name}"
	else
		fail "${name}" "expected '${actual}' to match '${pattern}'"
	fi
}

assert_exit() {
	local name="${1}" expected="${2}" actual="${3}"
	if [[ ${actual} -eq ${expected} ]]; then
		pass "${name}"
	else
		fail "${name}" "expected exit code ${expected}, got ${actual}"
	fi
}

map_get() {
	local map_file="${1}" key="${2}" line
	[[ -f ${map_file} ]] || return 1
	while IFS= read -r line || [[ -n ${line} ]]; do
		if [[ ${line} == "${key}="* ]]; then
			printf '%s' "${line#*=}"
			return 0
		fi
	done < "${map_file}"
	return 1
}

parse_sdu_output() {
	local raw_file="${1}" out_dir="${2}"
	local line trimmed current_section="" key val
	[[ -f ${raw_file} ]] || return 1
	rm -rf -- "${out_dir}"
	mkdir -p -- "${out_dir}"

	while IFS= read -r line || [[ -n ${line} ]]; do
		line="${line%$'\r'}"
		trimmed="${line#"${line%%[![:space:]]*}"}"
		trimmed="${trimmed%"${trimmed##*[![:space:]]}"}"
		[[ -n ${trimmed} ]] || continue

		if [[ ${trimmed} != *": "* ]]; then
			case "${trimmed}" in
				"github_url" | *" github_url") current_section="github_url" ;;
				"github_tag" | *" github_tag") current_section="github_tag" ;;
				"app_version" | *" app_version") current_section="app_version" ;;
				"source_archive_url" | *" source_archive_url") current_section="source_archive_url" ;;
				"qbt_workflow_archive_url" | *" qbt_workflow_archive_url") current_section="qbt_workflow_archive_url" ;;
				"qbt_workflow_versions" | *" qbt_workflow_versions") current_section="qbt_workflow_versions" ;;
				"source_default" | *" source_default") current_section="source_default" ;;
				"Tests" | *" Tests") current_section="tests" ;;
				*) ;;
			esac
			continue
		fi

		if [[ -n ${current_section} && ${trimmed} =~ ^[a-zA-Z0-9_-]+:\ .+$ ]]; then
			key="${trimmed%%: *}"
			val="${trimmed#*: }"
			printf '%s=%s\n' "${key}" "${val}" >> "${out_dir}/${current_section}"
		fi
	done < <(sed $'s/\e\\[[0-9;]*m//g' "${raw_file}")

	[[ -s "${out_dir}/github_tag" && -s "${out_dir}/tests" ]]
}

printf '\n=== 1. SDU Parser & CLI Self-Tests ===\n'
bash "${script_path}" --os invalid > /dev/null 2>&1
assert_exit "rejects invalid --os value with exit 1" 1 "$?"
bash "${script_path}" --bogus-flag > /dev/null 2>&1
assert_exit "rejects unsupported CLI flag with exit 1" 1 "$?"
bash "${script_path}" --os > /dev/null 2>&1
assert_exit "rejects missing --os argument with exit 1" 1 "$?"

sample_raw="${test_root}/sample_sdu.raw"
sample_parsed="${test_root}/sample_parsed"
{
	printf '\n \e[35m\U2B24\e[0m \e[93mgithub_url\e[0m\n\n'
	printf ' \e[92mzlib\e[0m: \e[94mhttps://github.com/madler/zlib.git\e[0m\n'
	printf '\n \e[35m\U2B24\e[0m \e[93mgithub_tag\e[0m\n\n'
	printf ' \e[92mzlib\e[0m: \e[94mv1.3.2\e[0m\n'
	printf '\n \e[35m\U2B24\e[0m \e[93mapp_version\e[0m\n\n'
	printf ' \e[92mzlib\e[0m: \e[94m1.3.2\e[0m\n'
	printf '\n \e[35m\U2B24\e[0m \e[93msource_archive_url\e[0m\n\n'
	printf ' \e[92mzlib\e[0m: \e[94mhttps://github.com/madler/zlib/releases/download/v1.3.2/zlib-1.3.2.tar.gz\e[0m\n'
	printf '\n \e[35m\U2B24\e[0m \e[93mqbt_workflow_archive_url\e[0m\n\n'
	printf ' \e[92mzlib\e[0m: \e[94mhttps://github.com/userdocs/qbt-workflow-files/releases/latest/download/zlib.tar.xz\e[0m\n'
	printf '\n \e[35m\U2B24\e[0m \e[93mqbt_workflow_versions\e[0m\n\n'
	printf ' \e[92mzlib\e[0m: \e[94m1.3.2\e[0m\n'
	printf '\n \e[35m\U2B24\e[0m \e[93msource_default\e[0m\n\n'
	printf ' \e[92mzlib\e[0m: \e[94mfile\e[0m\n'
	printf '\n \e[35m\U2B24\e[0m \e[93mTests\e[0m\n'
	printf '\n \e[92mboost_url_status:\e[0m \e[94m200\e[0m\n'
	printf ' \e[92mtest_url_status:\e[0m \e[94m200\e[0m\n'
} > "${sample_raw}"

parse_sdu_output "${sample_raw}" "${sample_parsed}"
assert_exit "parse_sdu_output succeeds on ANSI/UTF-8 _debug output" 0 "$?"
assert_eq "parse_sdu_output strips ANSI codes from source_archive_url" "https://github.com/madler/zlib/releases/download/v1.3.2/zlib-1.3.2.tar.gz" "$(map_get "${sample_parsed}/source_archive_url" "zlib")"
assert_eq "parse_sdu_output extracts boost_url_status" "200" "$(map_get "${sample_parsed}/tests" "boost_url_status")"
assert_eq "parse_sdu_output extracts test_url_status" "200" "$(map_get "${sample_parsed}/tests" "test_url_status")"

check_nonempty_archive_url() {
	local url="${1}"
	[[ -n ${url} && ${url} == https://* ]]
}

check_wf_tag_alignment() {
	local gtag="${1}" wf_ver="${2}"
	[[ -n ${gtag} && -n ${wf_ver} && ${gtag} == *"${wf_ver}" ]]
}

record_active_url() {
	local label="${1}" url="${2}"
	if check_nonempty_archive_url "${url}"; then
		active_urls["${url}"]=1
		pass "${label}: recorded active archive URL"
		return 0
	else
		fail "${label}: active archive URL" "expected https:// URL, got '${url}'"
		return 1
	fi
}

check_nonempty_archive_url ""
assert_exit "rejects empty archive URL in override scenario" 1 "$?"
check_nonempty_archive_url "https://example.com/a.tar.gz"
assert_exit "accepts non-empty https archive URL" 0 "$?"
check_wf_tag_alignment "v9.9.9" "1.3.2"
assert_exit "rejects misaligned -wf github_tag vs qbt_workflow_versions" 1 "$?"
check_wf_tag_alignment "openssl-3.5.9" "3.5.9"
assert_exit "accepts aligned -wf github_tag vs qbt_workflow_versions" 0 "$?"

if [[ ${self_test_only} == "yes" ]]; then
	printf '\n========================================\n'
	printf 'Live SDU Summary: %d passed, %d failed\n' "${passed}" "${failed}"
	printf '========================================\n'
	((failed == 0 && passed > 0))
	exit $?
fi

declare -A active_urls=()
ubuntu_mode="docker"

host_os_id=""
host_codename=""
host_ver=""
if [[ -r /etc/os-release ]]; then
	host_os_id="$(. /etc/os-release && printf '%s' "${ID:-}")"
	host_codename="$(. /etc/os-release && printf '%s' "${VERSION_CODENAME:-}")"
	host_ver="$(. /etc/os-release && printf '%s' "${VERSION_ID:-}")"
fi

install_git_tls_retry_shim() {
	local dest_bin="${1}" real_git="${2}"
	cat > "${dest_bin}" <<- EOF
		#!/bin/bash
		attempt=1
		while ((attempt <= 4)); do
			err_file="\$(mktemp)"
			"${real_git}" "\$@" 2> "\${err_file}"
			rc=\$?
			err_txt="\$(< "\${err_file}")"
			rm -f -- "\${err_file}"
			if ((rc == 128)) && [[ \${err_txt} != *"404"* && (\${err_txt} == *"TLS"* || \${err_txt} == *"SSL"* || \${err_txt} == *"Recv failure"* || \${err_txt} == *"gnutls"* || \${err_txt} == *"500"* || \${err_txt} == *"502"* || \${err_txt} == *"503"* || \${err_txt} == *"504"* || \${err_txt} == *"429"* || \${err_txt} == *"timed out"* || \${err_txt} == *"reset by peer"*) ]]; then
				if ((attempt < 4)); then
					sleep "\$((attempt * 2))"
					((attempt++))
					continue
				fi
			fi
			[[ -n \${err_txt} ]] && printf '%s\n' "\${err_txt}" >&2
			exit "\${rc}"
		done
	EOF
	chmod +x -- "${dest_bin}"
}

setup_ubuntu_runner() {
	if [[ (${host_os_id} == "ubuntu" && ${host_codename} == "resolute") || (${host_os_id} == "debian" && ${host_codename} == "trixie") ]]; then
		if command -v curl > /dev/null 2>&1 && command -v git > /dev/null 2>&1 && { [[ $(id -u) -eq 0 ]] || sudo -n true > /dev/null 2>&1; }; then
			ubuntu_mode="native"
			mkdir -p -- "${test_root}/ubuntu_work" "${test_root}/ubuntu_bin"
			install_git_tls_retry_shim "${test_root}/ubuntu_bin/git" "$(command -v git)"
			cp -f -- "${target_script}" "${test_root}/ubuntu_work/qbt-nox-static.bash"
			chmod +x -- "${test_root}/ubuntu_work/qbt-nox-static.bash"
			return 0
		fi
	fi

	if ! command -v docker > /dev/null 2>&1; then
		fail "ubuntu runner setup" "host is not trixie/resolute and docker is unavailable"
		return 1
	fi

	mkdir -p -- "${test_root}/shim"
	install_git_tls_retry_shim "${test_root}/shim/git" "/usr/bin/git"

	ubuntu_cid="qbt-live-sdu-ub-$$"
	if ! docker run -d --rm --name "${ubuntu_cid}" -e DEBIAN_FRONTEND=noninteractive -v "${repo_root}:/repo:ro" -v "${test_root}/shim/git:/usr/local/bin/git:ro" ubuntu:resolute sleep 600 > /dev/null; then
		ubuntu_cid=""
		fail "ubuntu runner setup" "failed to start ubuntu:resolute container"
		return 1
	fi
	if ! docker exec "${ubuntu_cid}" sh -c 'printf "Acquire::Retries \"3\";\nAcquire::http::Pipeline-Depth \"0\";\nAcquire::http::No-Cache \"true\";\nAcquire::BrokenProxy \"true\";\n" > /etc/apt/apt.conf.d/99-resilience && mkdir -p /tmp/work && cp -f /repo/qbt-nox-static.bash /tmp/work/qbt-nox-static.bash && chmod +x /tmp/work/qbt-nox-static.bash && apt-get update > /dev/null && apt-get install -y --no-install-recommends ca-certificates curl git jq > /dev/null'; then
		fail "ubuntu runner setup" "failed to bootstrap curl/git/jq in ubuntu:resolute"
		return 1
	fi
	return 0
}

has_empty_tag_entry() {
	local raw_file="${1}" in_tag=0 line trimmed
	while IFS= read -r line || [[ -n ${line} ]]; do
		line="${line%$'\r'}"
		trimmed="${line#"${line%%[![:space:]]*}"}"
		trimmed="${trimmed%"${trimmed##*[![:space:]]}"}"
		[[ -n ${trimmed} ]] || continue
		if [[ ${trimmed} != *":"* ]]; then
			if [[ ${trimmed} == "github_tag" || ${trimmed} == *" github_tag" ]]; then
				in_tag=1
			else
				in_tag=0
			fi
			continue
		fi
		if ((in_tag == 1)) && [[ ${trimmed} =~ ^[a-zA-Z0-9_-]+:$ ]]; then
			return 0
		fi
	done < <(sed $'s/\e\\[[0-9;]*m//g' "${raw_file}")
	return 1
}

run_ubuntu_sdu() {
	local out_file="${1}"
	shift
	local -a env_args=() cmd_args=()
	while (($#)); do
		if [[ ${1} == *=* && ${1} != -* ]]; then
			env_args+=("${1}")
		else
			cmd_args+=("${1}")
		fi
		shift
	done

	local attempt=1 rc=1
	while ((attempt <= 2)); do
		if [[ ${ubuntu_mode} == "native" ]]; then
			(
				cd "${test_root}/ubuntu_work" || exit 1
				PATH="${test_root}/ubuntu_bin:${PATH}" env "${env_args[@]}" bash "${test_root}/ubuntu_work/qbt-nox-static.bash" "${cmd_args[@]}"
			) > "${out_file}" 2>&1
			rc=$?
		else
			local -a docker_env=()
			local kv
			for kv in "${env_args[@]}"; do
				docker_env+=("-e" "${kv}")
			done
			docker exec -w /tmp/work "${docker_env[@]}" "${ubuntu_cid}" bash /tmp/work/qbt-nox-static.bash "${cmd_args[@]}" > "${out_file}" 2>&1
			rc=$?
		fi
		if ((rc == 0)) && ! has_empty_tag_entry "${out_file}"; then
			return 0
		fi
		((attempt < 2)) && sleep 2
		((attempt++))
	done
	return "${rc}"
}

setup_alpine_runner() {
	if [[ ${host_os_id} == "alpine" ]] && command -v apk > /dev/null 2>&1 && [[ "$(apk version -t "${host_ver%_*}" "3.18")" != "<" ]]; then
		alpine_cid=""
		mkdir -p -- "${test_root}/alpine_work" "${test_root}/alpine_bin"
		if command -v git > /dev/null 2>&1; then
			install_git_tls_retry_shim "${test_root}/alpine_bin/git" "$(command -v git)"
		fi
		cp -f -- "${target_script}" "${test_root}/alpine_work/qbt-nox-static.bash"
		chmod +x -- "${test_root}/alpine_work/qbt-nox-static.bash"
		return 0
	fi

	if ! command -v docker > /dev/null 2>&1; then
		fail "alpine runner setup" "host is not Alpine and docker is unavailable"
		return 1
	fi

	mkdir -p -- "${test_root}/alp_shim"
	install_git_tls_retry_shim "${test_root}/alp_shim/git" "/usr/bin/git"

	alpine_cid="qbt-live-sdu-alp-$$"
	if ! docker run -d --rm --name "${alpine_cid}" -v "${repo_root}:/repo:ro" -v "${test_root}/alp_shim/git:/tmp/git-shim:ro" alpine:edge sleep 600 > /dev/null; then
		alpine_cid=""
		fail "alpine runner setup" "failed to start alpine:edge container"
		return 1
	fi
	if ! docker exec "${alpine_cid}" sh -c 'sed -i "s|https://|http://|g" /etc/apk/repositories && mkdir -p /tmp/work && cp -f /repo/qbt-nox-static.bash /tmp/work/qbt-nox-static.bash && chmod +x /tmp/work/qbt-nox-static.bash && apk add --no-cache bash ca-certificates > /dev/null'; then
		fail "alpine runner setup" "failed to stage script in alpine:edge"
		return 1
	fi
	return 0
}

run_alpine_sdu() {
	local out_file="${1}"
	shift
	local attempt=1 rc=1
	while ((attempt <= 2)); do
		if [[ -z ${alpine_cid} ]]; then
			(
				cd "${test_root}/alpine_work" || exit 1
				PATH="${test_root}/alpine_bin:${PATH}" bash "${test_root}/alpine_work/qbt-nox-static.bash" "$@"
			) > "${out_file}" 2>&1
			rc=$?
		else
			# Note: do NOT put /tmp/git-shim on PATH before install_test runs so install_test genuinely installs /usr/bin/git via apk first!
			docker exec -w /tmp/work "${alpine_cid}" sh -c 'bash /tmp/work/qbt-nox-static.bash install_test -h > /dev/null && cp -f /tmp/git-shim /usr/local/bin/git && chmod +x /usr/local/bin/git && bash /tmp/work/qbt-nox-static.bash "$@"' _ "$@" > "${out_file}" 2>&1
			rc=$?
		fi
		if ((rc == 0)) && ! has_empty_tag_entry "${out_file}"; then
			return 0
		fi
		((attempt < 2)) && sleep 2
		((attempt++))
	done
	return "${rc}"
}

verify_module_invariants() {
	local label="${1}" parsed_dir="${2}" mode="${3}"
	shift 3
	local -a mods=("$@")
	local mod gurl gtag aver surl wurl sdef bstatus tstatus

	tstatus="$(map_get "${parsed_dir}/tests" "test_url_status")"
	assert_eq "${label}: test_url_status is 200" "200" "${tstatus}"

	bstatus="$(map_get "${parsed_dir}/tests" "boost_url_status")"
	sdef="$(map_get "${parsed_dir}/source_default" "boost")"
	if [[ ${bstatus} == "200" ]]; then
		assert_eq "${label}: boost HTTP 200 pairs with source_default=file" "file" "${sdef}"
	elif [[ ${bstatus} == "403" ]]; then
		assert_eq "${label}: boost HTTP 403 rate-limit falls back to source_default=folder" "folder" "${sdef}"
	else
		fail "${label}: boost_url_status" "expected 200 or 403, got '${bstatus}'"
	fi

	for mod in "${mods[@]}"; do
		gurl="$(map_get "${parsed_dir}/github_url" "${mod}")"
		gtag="$(map_get "${parsed_dir}/github_tag" "${mod}")"
		aver="$(map_get "${parsed_dir}/app_version" "${mod}")"
		surl="$(map_get "${parsed_dir}/source_archive_url" "${mod}")"
		wurl="$(map_get "${parsed_dir}/qbt_workflow_archive_url" "${mod}")"
		sdef="$(map_get "${parsed_dir}/source_default" "${mod}")"

		if [[ -z ${gurl} || -z ${gtag} || -z ${aver} || -z ${surl} || -z ${wurl} || -z ${sdef} ]]; then
			fail "${label}: ${mod} maps populated" "missing entry (url='${gurl}' tag='${gtag}' ver='${aver}')"
			continue
		fi
		if [[ ${gtag} == *"error_tag"* || ${gtag} == *"error_22"* ]]; then
			fail "${label}: ${mod} tag valid" "got error tag '${gtag}'"
			continue
		fi
		if [[ ${aver} =~ ^(v[0-9]|glibc-|openssl-|boost-|release-) || ${aver} == *"-lts-lgpl"* ]]; then
			fail "${label}: ${mod} clean app_version" "unstripped affix in '${aver}'"
			continue
		fi
		pass "${label}: ${mod} resolved tag=${gtag} version=${aver}"

		if [[ ${mode} == "workflow" ]]; then
			active_urls["${wurl}"]=1
		else
			if [[ ${mod} == "boost" && ${bstatus} == "403" && ${sdef} == "folder" ]]; then
				continue
			fi
			active_urls["${surl}"]=1
		fi
	done
}

ubuntu_mods=(glibc zlib iconv icu double_conversion openssl boost libtorrent qtbase qttools qbittorrent)
alpine_mods=(zlib iconv icu double_conversion openssl boost libtorrent qtbase qttools qbittorrent)

if [[ ${os_target} == "all" || ${os_target} == "ubuntu" ]]; then
	printf '\n=== 2. Ubuntu/Debian Live -sdu Scenarios (11 Modules incl. glibc) ===\n'
	if setup_ubuntu_runner; then
		# 2a. Default upstream git ls-remote discovery
		raw_def="${test_root}/ub_default.raw"
		dir_def="${test_root}/ub_default"
		run_ubuntu_sdu "${raw_def}" -sdu
		rc_def=$?
		assert_exit "ubuntu default -sdu exits 0" 0 "${rc_def}"
		if ((rc_def == 0)) && parse_sdu_output "${raw_def}" "${dir_def}"; then
			verify_module_invariants "ubuntu default" "${dir_def}" "source" "${ubuntu_mods[@]}"
		else
			fail "ubuntu default -sdu parse" "failed to parse output"
		fi

		# 2b. Workflow files JSON mode (-wf -sdu)
		raw_wf="${test_root}/ub_wf.raw"
		dir_wf="${test_root}/ub_wf"
		run_ubuntu_sdu "${raw_wf}" -wf -sdu
		rc_wf=$?
		assert_exit "ubuntu -wf -sdu exits 0" 0 "${rc_wf}"
		if ((rc_wf == 0)) && parse_sdu_output "${raw_wf}" "${dir_wf}"; then
			verify_module_invariants "ubuntu -wf" "${dir_wf}" "workflow" "${ubuntu_mods[@]}"
			for wf_mod in "${ubuntu_mods[@]}"; do
				wf_val="$(map_get "${dir_wf}/qbt_workflow_versions" "${wf_mod}")"
				wf_gtag="$(map_get "${dir_wf}/github_tag" "${wf_mod}")"
				if check_wf_tag_alignment "${wf_gtag}" "${wf_val}"; then
					pass "ubuntu -wf aligns qbt_workflow_versions[${wf_mod}]=${wf_val} with tag=${wf_gtag}"
				else
					fail "ubuntu -wf qbt_workflow_versions[${wf_mod}] alignment" "version='${wf_val}' tag='${wf_gtag}'"
				fi
			done
		else
			fail "ubuntu -wf -sdu parse" "failed to parse output"
		fi

		# 2c. zlib-ng upstream & workflow modes
		raw_zng="${test_root}/ub_zng.raw"
		dir_zng="${test_root}/ub_zng"
		run_ubuntu_sdu "${raw_zng}" "qbt_zlib_type=zlib-ng" -sdu
		rc_zng=$?
		assert_exit "ubuntu qbt_zlib_type=zlib-ng -sdu exits 0" 0 "${rc_zng}"
		if ((rc_zng == 0)) && parse_sdu_output "${raw_zng}" "${dir_zng}"; then
			assert_eq "zlib-ng github_url" "https://github.com/zlib-ng/zlib-ng.git" "$(map_get "${dir_zng}/github_url" "zlib")"
			assert_eq "zlib-ng default tag is develop" "develop" "$(map_get "${dir_zng}/github_tag" "zlib")"
			assert_match "zlib-ng parses clean X.Y.Z from zlib.h.in" "$(map_get "${dir_zng}/app_version" "zlib")" '^[0-9]+\.[0-9]+\.[0-9]+$'
			record_active_url "zlib-ng source" "$(map_get "${dir_zng}/source_archive_url" "zlib")"
		else
			fail "ubuntu zlib-ng -sdu parse" "failed to parse output"
		fi

		raw_zng_wf="${test_root}/ub_zng_wf.raw"
		dir_zng_wf="${test_root}/ub_zng_wf"
		run_ubuntu_sdu "${raw_zng_wf}" "qbt_zlib_type=zlib-ng" -wf -sdu
		rc_zng_wf=$?
		assert_exit "ubuntu qbt_zlib_type=zlib-ng -wf -sdu exits 0" 0 "${rc_zng_wf}"
		if ((rc_zng_wf == 0)) && parse_sdu_output "${raw_zng_wf}" "${dir_zng_wf}"; then
			assert_eq "zlib-ng -wf archive URL" "https://github.com/userdocs/qbt-workflow-files/releases/latest/download/zlib-ng.tar.xz" "$(map_get "${dir_zng_wf}/qbt_workflow_archive_url" "zlib")"
			record_active_url "zlib-ng -wf" "$(map_get "${dir_zng_wf}/qbt_workflow_archive_url" "zlib")"
		else
			fail "ubuntu zlib-ng -wf -sdu parse" "failed to parse output"
		fi

		# 2d. libtorrent 1.2 and 2.0 series (upstream & workflow)
		for lt_series in 1.2 2.0; do
			raw_lt="${test_root}/ub_lt_${lt_series}.raw"
			dir_lt="${test_root}/ub_lt_${lt_series}"
			run_ubuntu_sdu "${raw_lt}" "qbt_libtorrent_version=${lt_series}" -sdu
			rc_lt=$?
			assert_exit "ubuntu libtorrent ${lt_series} -sdu exits 0" 0 "${rc_lt}"
			if ((rc_lt == 0)) && parse_sdu_output "${raw_lt}" "${dir_lt}"; then
				assert_match "libtorrent ${lt_series} resolves v${lt_series}.* tag" "$(map_get "${dir_lt}/github_tag" "libtorrent")" "^v${lt_series//./\\.}\\.[0-9]+"
				record_active_url "libtorrent ${lt_series} source" "$(map_get "${dir_lt}/source_archive_url" "libtorrent")"
			else
				fail "ubuntu libtorrent ${lt_series} -sdu parse" "failed to parse output"
			fi

			raw_lt_wf="${test_root}/ub_lt_${lt_series}_wf.raw"
			dir_lt_wf="${test_root}/ub_lt_${lt_series}_wf"
			run_ubuntu_sdu "${raw_lt_wf}" "qbt_libtorrent_version=${lt_series}" -wf -sdu
			rc_lt_wf=$?
			assert_exit "ubuntu libtorrent ${lt_series} -wf -sdu exits 0" 0 "${rc_lt_wf}"
			if ((rc_lt_wf == 0)) && parse_sdu_output "${raw_lt_wf}" "${dir_lt_wf}"; then
				assert_match "libtorrent ${lt_series} -wf resolves v${lt_series}.* tag" "$(map_get "${dir_lt_wf}/github_tag" "libtorrent")" "^v${lt_series//./\\.}\\.[0-9]+"
				record_active_url "libtorrent ${lt_series} -wf" "$(map_get "${dir_lt_wf}/qbt_workflow_archive_url" "libtorrent")"
			else
				fail "ubuntu libtorrent ${lt_series} -wf -sdu parse" "failed to parse output"
			fi
		done

		# 2e. OpenSSL LTS (-ot lts) and Master branch (-m) overrides (combined with -wf to avoid redundant Savannah hammering while testing qbt_workflow_override)
		raw_lts="${test_root}/ub_ot_lts.raw"
		dir_lts="${test_root}/ub_ot_lts"
		run_ubuntu_sdu "${raw_lts}" -wf -ot lts -sdu
		rc_lts=$?
		assert_exit "ubuntu -wf -ot lts -sdu exits 0" 0 "${rc_lts}"
		if ((rc_lts == 0)) && parse_sdu_output "${raw_lts}" "${dir_lts}"; then
			assert_match "-ot lts resolves openssl-3.5.* tag" "$(map_get "${dir_lts}/github_tag" "openssl")" '^openssl-3\.5\.[0-9]+'
			assert_eq "-ot lts sets source_default[openssl]=file" "file" "$(map_get "${dir_lts}/source_default" "openssl")"
			record_active_url "-ot lts openssl" "$(map_get "${dir_lts}/source_archive_url" "openssl")"
		else
			fail "ubuntu -ot lts -sdu parse" "failed to parse output"
		fi

		raw_master="${test_root}/ub_master.raw"
		dir_master="${test_root}/ub_master"
		run_ubuntu_sdu "${raw_master}" -wf -m -sdu
		rc_master=$?
		assert_exit "ubuntu -wf -m -sdu exits 0" 0 "${rc_master}"
		if ((rc_master == 0)) && parse_sdu_output "${raw_master}" "${dir_master}"; then
			assert_eq "-m sets libtorrent tag RC_2_1" "RC_2_1" "$(map_get "${dir_master}/github_tag" "libtorrent")"
			assert_eq "-m sets qbittorrent tag master" "master" "$(map_get "${dir_master}/github_tag" "qbittorrent")"
			assert_eq "-m sets source_default[libtorrent]=folder" "folder" "$(map_get "${dir_master}/source_default" "libtorrent")"
			assert_eq "-m sets source_default[qbittorrent]=folder" "folder" "$(map_get "${dir_master}/source_default" "qbittorrent")"
			assert_match "-m sets libtorrent refs/heads/RC_2_1.tar.gz URL" "$(map_get "${dir_master}/source_archive_url" "libtorrent")" '/archive/refs/heads/RC_2_1\.tar\.gz$'
			assert_match "-m sets qbittorrent refs/heads/master.tar.gz URL" "$(map_get "${dir_master}/source_archive_url" "qbittorrent")" '/archive/refs/heads/master\.tar\.gz$'
			record_active_url "-m libtorrent" "$(map_get "${dir_master}/source_archive_url" "libtorrent")"
			record_active_url "-m qbittorrent" "$(map_get "${dir_master}/source_archive_url" "qbittorrent")"
		else
			fail "ubuntu -m -sdu parse" "failed to parse output"
		fi
	fi
fi

if [[ ${os_target} == "all" || ${os_target} == "alpine" ]]; then
	printf '\n=== 3. Alpine Live install_test + -sdu Scenario (10 Modules, No glibc) ===\n'
	if setup_alpine_runner; then
		raw_alp="${test_root}/alp_default.raw"
		dir_alp="${test_root}/alp_default"
		run_alpine_sdu "${raw_alp}" install_test -sdu
		rc_alp=$?
		assert_exit "alpine install_test -sdu exits 0" 0 "${rc_alp}"
		if ((rc_alp == 0)) && parse_sdu_output "${raw_alp}" "${dir_alp}"; then
			verify_module_invariants "alpine default" "${dir_alp}" "source" "${alpine_mods[@]}"
			assert_eq "alpine omits glibc from github_url" "" "$(map_get "${dir_alp}/github_url" "glibc" || true)"
			assert_eq "alpine omits glibc from github_tag" "" "$(map_get "${dir_alp}/github_tag" "glibc" || true)"
		else
			fail "alpine install_test -sdu parse" "failed to parse output"
		fi
	fi
fi

printf '\n=== 4. Live Upstream & Companion URL Reachability Probes ===\n'
companion_urls=(
	"https://github.com/userdocs/qbt-workflow-files/releases/latest/download/dependency-version.json"
	"https://github.com/userdocs/musl-cross-make/releases/latest/download/x86_64-aarch64-linux-musl.tar.xz"
	"https://github.com/userdocs/musl-cross-make/releases/latest/download/aarch64-x86_64-linux-musl.tar.xz"
	"https://github.com/userdocs/qbt-musl-cross-make/releases/latest/download/x86_64-aarch64-linux-musl.tar.xz"
	"https://github.com/userdocs/qbt-host-deps/releases/latest/download/x86_64-host-deps.tar.xz"
	"https://github.com/userdocs/qbt-host-deps/releases/latest/download/aarch64-host-deps.tar.xz"
	"https://github.com/userdocs/qbt-host-deps/releases/latest/download/x86_64-icu-host-deps.tar.xz"
	"https://github.com/userdocs/qbt-host-deps/releases/latest/download/aarch64-icu-host-deps.tar.xz"
)
for comp_url in "${companion_urls[@]}"; do
	active_urls["${comp_url}"]=1
done

min_urls=25
[[ ${os_target} == "alpine" ]] && min_urls=15
url_count="${#active_urls[@]}"
if ((url_count >= min_urls)); then
	pass "collected ${url_count} unique URLs (>= ${min_urls} threshold)"
else
	fail "unique URL count" "expected >= ${min_urls}, got ${url_count}"
fi

probe_url() {
	local target_url="${1}" code="" attempt=1 hdr_file
	while ((attempt <= 4)); do
		if command -v curl > /dev/null 2>&1; then
			code="$(curl -sSLI --retry 2 --retry-all-errors --connect-timeout 10 --max-time 20 -o /dev/null -w '%{http_code}' -- "${target_url}" 2> /dev/null || true)"
			if [[ ${code} != "200" ]]; then
				hdr_file="$(mktemp "${test_root}/hdr.XXXXXX")"
				curl -sSL --connect-timeout 10 --max-time 20 -r 0-0 -D "${hdr_file}" -- "${target_url}" 2> /dev/null | head -c 1 > /dev/null
				code="$(awk '/^HTTP\//{c=$2} END{print c}' "${hdr_file}")"
				rm -f -- "${hdr_file}"
			fi
		elif [[ -n ${ubuntu_cid} ]]; then
			code="$(docker exec "${ubuntu_cid}" curl -sSLI --retry 2 --retry-all-errors --connect-timeout 10 --max-time 20 -o /dev/null -w '%{http_code}' -- "${target_url}" 2> /dev/null || true)"
		elif [[ -n ${alpine_cid} ]]; then
			code="$(docker exec "${alpine_cid}" curl -sSLI --retry 2 --retry-all-errors --connect-timeout 10 --max-time 20 -o /dev/null -w '%{http_code}' -- "${target_url}" 2> /dev/null || true)"
		fi
		if [[ ${code} == "200" || ${code} == "206" || ${code} == "404" ]]; then
			break
		fi
		((attempt < 4)) && sleep 1
		((attempt++))
	done
	printf '%s' "${code}"
}

probe_results_dir="${test_root}/probe_results"
mkdir -p -- "${probe_results_dir}"
mapfile -t sorted_urls < <(printf '%s\n' "${!active_urls[@]}" | sort)

running_jobs=0
for idx in "${!sorted_urls[@]}"; do
	live_url="${sorted_urls[${idx}]}"
	[[ -n ${live_url} ]] || continue
	(
		printf '%s\n' "$(probe_url "${live_url}")" > "${probe_results_dir}/${idx}.code"
	) &
	((running_jobs++))
	if ((running_jobs >= 6)); then
		wait
		running_jobs=0
	fi
done
wait

for idx in "${!sorted_urls[@]}"; do
	live_url="${sorted_urls[${idx}]}"
	[[ -n ${live_url} ]] || continue
	http_status=""
	[[ -f "${probe_results_dir}/${idx}.code" ]] && http_status="$(< "${probe_results_dir}/${idx}.code")"
	if [[ ${http_status} == "200" || ${http_status} == "206" ]]; then
		pass "HTTP ${http_status}: ${live_url}"
	else
		fail "HTTP reachability ${live_url}" "expected 200/206, got '${http_status}'"
	fi
done

printf '\n========================================\n'
printf 'Live SDU Summary: %d passed, %d failed\n' "${passed}" "${failed}"
printf '========================================\n'

if ((failed > 0 || passed == 0)); then
	exit 1
fi
exit 0
