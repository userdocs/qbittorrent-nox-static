#!/bin/bash
#
# Fast 1-module real container smoke-build suite for qbt-nox-static.bash
# Exercises bootstrap_deps, -bs-a, -cd <dir> bs -> -cd <dir> cache consumption,
# Alpine cross-compilation (musl-cross-make + mold + LTO + CMake/Ninja/Graphviz),
# and Ubuntu Resolute native (-si) + cross (-wf zlib-ng) builds.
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
	printf 'Usage: %s [--os all|alpine|ubuntu] [--self-test-only]\n' "${script_path##*/}"
}

os_target="all"
self_test_only="no"
while (($#)); do
	case "${1}" in
		--os)
			if [[ -z ${2:-} ]]; then
				printf 'ERROR: --os requires a value (all|alpine|ubuntu)\n' >&2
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
	all | alpine | ubuntu) ;;
	*)
		printf 'ERROR: Invalid --os value "%s" (expected all, alpine, or ubuntu)\n' "${os_target}" >&2
		exit 1
		;;
esac

test_root="$(mktemp -d)"
alp_smoke_cid=""
ub_smoke_cid=""

cleanup() {
	[[ -n ${alp_smoke_cid} ]] && docker rm -f "${alp_smoke_cid}" > /dev/null 2>&1
	[[ -n ${ub_smoke_cid} ]] && docker rm -f "${ub_smoke_cid}" > /dev/null 2>&1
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

assert_exit() {
	local name="${1}" expected="${2}" actual="${3}"
	if [[ ${actual} -eq ${expected} ]]; then
		pass "${name}"
	else
		fail "${name}" "expected exit code ${expected}, got ${actual}"
	fi
}

check_elf_readelf_output() {
	local hdr_txt="${1}" sec_txt="${2}" expected_re="${3}" expect_lto="${4:-yes}"
	local line machine_val count=0

	while IFS= read -r line || [[ -n ${line} ]]; do
		if [[ ${line} =~ ^[[:space:]]*Machine:[[:space:]]*(.+)$ ]]; then
			machine_val="${BASH_REMATCH[1]}"
			machine_val="${machine_val%"${machine_val##*[![:space:]]}"}"
			((count++))
			if [[ ! ${machine_val} =~ ${expected_re} ]]; then
				return 1
			fi
		fi
	done <<< "${hdr_txt}"

	((count > 0)) || return 1

	if [[ ${expect_lto} == "yes" ]]; then
		[[ ${sec_txt} == *".gnu.lto_"* ]] || return 1
	fi
	return 0
}

check_png_magic_hex() {
	local hex="${1,,}"
	[[ ${hex} == "89504e47" ]]
}

printf '\n=== 1. Smoke Harness CLI & Artifact Inspector Self-Tests ===\n'
bash "${script_path}" --os invalid > /dev/null 2>&1
assert_exit "rejects invalid --os value with exit 1" 1 "$?"
bash "${script_path}" --unknown-flag > /dev/null 2>&1
assert_exit "rejects unknown CLI flag with exit 1" 1 "$?"
bash "${script_path}" --os > /dev/null 2>&1
assert_exit "rejects missing --os argument with exit 1" 1 "$?"

good_hdr=$'  Machine:                           AArch64\n  Machine:                           AArch64\n'
mixed_hdr=$'  Machine:                           AArch64\n  Machine:                           Advanced Micro Devices X86-64\n'
lto_sec=$'  [ 4] .gnu.lto_.inline.123 PROGBITS\n'

check_elf_readelf_output "${good_hdr}" "${lto_sec}" "AArch64" "yes"
assert_exit "accepts uniform AArch64 archive with .gnu.lto_ sections" 0 "$?"
check_elf_readelf_output "${mixed_hdr}" "${lto_sec}" "AArch64" "yes"
assert_exit "rejects mixed-architecture archive members" 1 "$?"
check_elf_readelf_output "" "${lto_sec}" "AArch64" "yes"
assert_exit "rejects archive with zero Machine headers" 1 "$?"
check_elf_readelf_output "${good_hdr}" "  [ 1] .text PROGBITS" "AArch64" "yes"
assert_exit "rejects archive missing .gnu.lto_ sections when LTO required" 1 "$?"

check_png_magic_hex "89504e47"
assert_exit "accepts valid PNG magic header 89504e47" 0 "$?"
check_png_magic_hex "deadbeef"
assert_exit "rejects invalid PNG magic header" 1 "$?"

if [[ ${self_test_only} == "yes" ]]; then
	printf '\n========================================\n'
	printf 'Smoke Build Summary: %d passed, %d failed\n' "${passed}" "${failed}"
	printf '========================================\n'
	((failed == 0 && passed > 0))
	exit $?
fi

if ! command -v docker > /dev/null 2>&1; then
	fail "docker availability" "docker is required to run container smoke builds"
	exit 1
fi

mkdir -p -- "${test_root}/shim"
cat > "${test_root}/shim/git" << 'EOF'
#!/bin/bash
attempt=1
while ((attempt <= 4)); do
	err_file="$(mktemp)"
	/usr/bin/git "$@" 2> "${err_file}"
	rc=$?
	err_txt="$(< "${err_file}")"
	rm -f -- "${err_file}"
	if ((rc == 128)) && [[ ${err_txt} != *"404"* && (${err_txt} == *"TLS"* || ${err_txt} == *"SSL"* || ${err_txt} == *"Recv failure"* || ${err_txt} == *"gnutls"* || ${err_txt} == *"500"* || ${err_txt} == *"502"* || ${err_txt} == *"503"* || ${err_txt} == *"504"* || ${err_txt} == *"429"* || ${err_txt} == *"timed out"* || ${err_txt} == *"reset by peer"*) ]]; then
		if ((attempt < 4)); then
			sleep "$((attempt * 2))"
			((attempt++))
			continue
		fi
	fi
	[[ -n ${err_txt} ]] && printf '%s\n' "${err_txt}" >&2
	exit "${rc}"
done
EOF
chmod +x -- "${test_root}/shim/git"

run_step_logged() {
	local step_name="${1}" log_file="${2}"
	shift 2
	"$@" > "${log_file}" 2>&1
	local rc=$?
	if ((rc == 0)); then
		pass "${step_name}"
	else
		fail "${step_name}" "command exited with ${rc}"
		tail -n 30 "${log_file}" >&2
	fi
	return "${rc}"
}

verify_elf_archive() {
	local cid="${1}" archive_path="${2}" expected_re="${3}" expect_lto="${4}" label="${5}"
	local hdr_out sec_out
	if ! docker exec "${cid}" test -s "${archive_path}"; then
		fail "${label}" "archive missing or empty: ${archive_path}"
		return 1
	fi
	hdr_out="$(docker exec "${cid}" readelf -h "${archive_path}" 2> /dev/null || true)"
	sec_out="$(docker exec "${cid}" readelf -S "${archive_path}" 2> /dev/null || true)"
	if check_elf_readelf_output "${hdr_out}" "${sec_out}" "${expected_re}" "${expect_lto}"; then
		pass "${label}"
		return 0
	else
		fail "${label}" "ELF Machine/LTO check failed on ${archive_path} (expected '${expected_re}', lto=${expect_lto})"
		return 1
	fi
}

verify_png_in_container() {
	local cid="${1}" png_path="${2}" label="${3}" magic
	if ! docker exec "${cid}" test -s "${png_path}"; then
		fail "${label}" "PNG missing or empty: ${png_path}"
		return 1
	fi
	magic="$(docker exec "${cid}" sh -c 'od -An -tx1 -N4 "$1" | tr -d " \n"' _ "${png_path}" 2> /dev/null || true)"
	if check_png_magic_hex "${magic}"; then
		pass "${label}"
		return 0
	else
		fail "${label}" "expected PNG magic 89504e47, got '${magic}'"
		return 1
	fi
}

resolve_arch_targets() {
	local host_m="${1}"
	case "${host_m}" in
		x86_64)
			cross_arch="aarch64"
			cross_elf_re="^AArch64$"
			native_elf_re="^Advanced Micro Devices X86-64$"
			;;
		aarch64)
			cross_arch="x86_64"
			cross_elf_re="^Advanced Micro Devices X86-64$"
			native_elf_re="^AArch64$"
			;;
		*)
			return 1
			;;
	esac
	return 0
}

if [[ ${os_target} == "all" || ${os_target} == "alpine" ]]; then
	printf '\n=== 2. Alpine Edge Cross-Compile Smoke Build (zlib + zlib-ng, mold + LTO + -cd Cache) ===\n'
	alp_smoke_cid="qbt-smoke-alp-$$"
	if docker run -d --rm --name "${alp_smoke_cid}" -v "${repo_root}:/repo:ro" -v "${test_root}/shim/git:/tmp/git-shim:ro" alpine:edge sleep 1800 > /dev/null; then
		if run_step_logged "alpine container base tools & workspace staging" "${test_root}/alp_stage.log" \
			docker exec "${alp_smoke_cid}" sh -c 'sed -i "s|https://|http://|g" /etc/apk/repositories && apk add --no-cache bash curl git binutils > /dev/null && cp -f /tmp/git-shim /usr/local/bin/git && chmod +x /usr/local/bin/git && mkdir -p /tmp/work && cp -f /repo/qbt-nox-static.bash /tmp/work/qbt-nox-static.bash && chmod +x /tmp/work/qbt-nox-static.bash && if [ -d /repo/patches ]; then cp -rf /repo/patches /tmp/work/patches; fi'; then

			alp_host_m="$(docker exec "${alp_smoke_cid}" uname -m)"
			if resolve_arch_targets "${alp_host_m}"; then
				run_step_logged "alpine bootstrap_deps (-cd /tmp/qbt-cache -ma ${cross_arch})" "${test_root}/alp_bsdeps.log" \
					docker exec -w /tmp/work -e qbt_mcm_url="userdocs/musl-cross-make" -e qbt_linker_mold="yes" "${alp_smoke_cid}" \
					bash /tmp/work/qbt-nox-static.bash -cd /tmp/qbt-cache -ma "${cross_arch}" -wf bootstrap_deps

				if run_step_logged "alpine -bs-a cross toolchain & release_info bootstrap (-ma ${cross_arch})" "${test_root}/alp_bsa.log" \
					docker exec -w /tmp/work -e qbt_mcm_url="userdocs/musl-cross-make" -e qbt_linker_mold="yes" "${alp_smoke_cid}" \
					bash /tmp/work/qbt-nox-static.bash -b /tmp/build-zlib -ma "${cross_arch}" -wf -bs-a; then
					docker exec "${alp_smoke_cid}" test -f /tmp/build-zlib/release_info/tag.md
					assert_exit "alpine -bs-a created release_info/tag.md" 0 "$?"
				fi

				if run_step_logged "alpine -cd /tmp/qbt-cache bs populates cached zlib repo" "${test_root}/alp_cd_bs.log" \
					docker exec -w /tmp/work -e qbt_mcm_url="userdocs/musl-cross-make" -e qbt_linker_mold="yes" -e qbt_zlib_type="zlib" "${alp_smoke_cid}" \
					bash /tmp/work/qbt-nox-static.bash -b /tmp/build-zlib -cd /tmp/qbt-cache bs -ma "${cross_arch}" zlib; then
					docker exec "${alp_smoke_cid}" test -d /tmp/qbt-cache/zlib/.git
					assert_exit "alpine -cd bs created /tmp/qbt-cache/zlib/.git" 0 "$?"
					docker exec "${alp_smoke_cid}" test ! -e /tmp/build-zlib/lib/libz.a
					assert_exit "alpine -cd bs skipped compilation before build run" 0 "$?"
				fi

				if run_step_logged "alpine cross zlib build from -cd cache (-ma ${cross_arch}, mold + LTO)" "${test_root}/alp_zlib.log" \
					docker exec -w /tmp/work -e qbt_mcm_url="userdocs/musl-cross-make" -e qbt_linker_mold="yes" -e qbt_zlib_type="zlib" "${alp_smoke_cid}" \
					bash /tmp/work/qbt-nox-static.bash -b /tmp/build-zlib -cd /tmp/qbt-cache -ma "${cross_arch}" zlib; then
					assert_eq "alpine zlib _fix_static_links created libz.so -> libz.a" "libz.a" "$(docker exec "${alp_smoke_cid}" readlink /tmp/build-zlib/lib/libz.so 2> /dev/null || true)"
					docker exec "${alp_smoke_cid}" test -d /tmp/qbt-cache/zlib/.git
					assert_exit "alpine _delete_function preserved cached /tmp/qbt-cache/zlib" 0 "$?"
					verify_elf_archive "${alp_smoke_cid}" "/tmp/build-zlib/lib/libz.a" "${cross_elf_re}" "yes" "alpine cross zlib libz.a matches ${cross_arch} ELF + LTO IR"
				fi

				if run_step_logged "alpine cross zlib-ng CMake + Ninja + Graphviz build (-ma ${cross_arch} -wf)" "${test_root}/alp_zlibng.log" \
					docker exec -w /tmp/work -e qbt_mcm_url="userdocs/musl-cross-make" -e qbt_linker_mold="yes" -e qbt_zlib_type="zlib-ng" "${alp_smoke_cid}" \
					bash /tmp/work/qbt-nox-static.bash -b /tmp/build-zlibng -ma "${cross_arch}" -wf zlib; then
					verify_elf_archive "${alp_smoke_cid}" "/tmp/build-zlibng/lib/libz.a" "${cross_elf_re}" "yes" "alpine cross zlib-ng libz.a matches ${cross_arch} ELF + LTO IR"
					verify_png_in_container "${alp_smoke_cid}" "/tmp/build-zlibng/completed/zlib-graph.png" "alpine zlib-ng generated valid completed/zlib-graph.png"
				fi
			else
				fail "alpine host arch" "unsupported container host arch '${alp_host_m}'"
			fi
		fi
		docker rm -f "${alp_smoke_cid}" > /dev/null 2>&1
		alp_smoke_cid=""
	else
		alp_smoke_cid=""
		fail "alpine container start" "failed to start alpine:edge container"
	fi
fi

if [[ ${os_target} == "all" || ${os_target} == "ubuntu" ]]; then
	printf '\n=== 3. Ubuntu Resolute Native (-si) & Cross (-wf zlib-ng) Smoke Build ===\n'
	ub_smoke_cid="qbt-smoke-ub-$$"
	if docker run -d --rm --name "${ub_smoke_cid}" -e DEBIAN_FRONTEND=noninteractive -e LANG=C.UTF-8 -e LC_ALL=C.UTF-8 -v "${repo_root}:/repo:ro" -v "${test_root}/shim/git:/tmp/git-shim:ro" ubuntu:resolute sleep 1800 > /dev/null; then
		if run_step_logged "ubuntu:resolute base tools & workspace staging" "${test_root}/ub_stage.log" \
			docker exec "${ub_smoke_cid}" sh -c 'printf "Acquire::Retries \"3\";\nAcquire::http::Pipeline-Depth \"0\";\nAcquire::http::No-Cache \"true\";\nAcquire::BrokenProxy \"true\";\n" > /etc/apt/apt.conf.d/99-resilience && apt-get update > /dev/null && apt-get install -y --no-install-recommends ca-certificates curl git binutils > /dev/null && cp -f /tmp/git-shim /usr/local/bin/git && chmod +x /usr/local/bin/git && mkdir -p /tmp/work && cp -f /repo/qbt-nox-static.bash /tmp/work/qbt-nox-static.bash && chmod +x /tmp/work/qbt-nox-static.bash && if [ -d /repo/patches ]; then cp -rf /repo/patches /tmp/work/patches; fi'; then

			ub_host_m="$(docker exec "${ub_smoke_cid}" uname -m)"
			if resolve_arch_targets "${ub_host_m}"; then
				run_step_logged "ubuntu native bootstrap_deps" "${test_root}/ub_bsdeps_nat.log" \
					docker exec -w /tmp/work -e qbt_linker_mold="yes" "${ub_smoke_cid}" \
					bash /tmp/work/qbt-nox-static.bash -wf bootstrap_deps

				if run_step_logged "ubuntu native -si (static-ish) zlib build (mold + LTO)" "${test_root}/ub_zlib_nat.log" \
					docker exec -w /tmp/work -e qbt_linker_mold="yes" -e qbt_zlib_type="zlib" "${ub_smoke_cid}" \
					bash /tmp/work/qbt-nox-static.bash -b /tmp/build-deb-native -si -wf zlib; then
					assert_eq "ubuntu native zlib _fix_static_links created libz.so -> libz.a" "libz.a" "$(docker exec "${ub_smoke_cid}" readlink /tmp/build-deb-native/lib/libz.so 2> /dev/null || true)"
					verify_elf_archive "${ub_smoke_cid}" "/tmp/build-deb-native/lib/libz.a" "${native_elf_re}" "yes" "ubuntu native -si zlib libz.a matches ${ub_host_m} ELF + LTO IR"
				fi

				run_step_logged "ubuntu cross bootstrap_deps (-ma ${cross_arch})" "${test_root}/ub_bsdeps_cross.log" \
					docker exec -w /tmp/work -e qbt_linker_mold="yes" "${ub_smoke_cid}" \
					bash /tmp/work/qbt-nox-static.bash -ma "${cross_arch}" -wf bootstrap_deps

				if run_step_logged "ubuntu cross zlib-ng CMake + Ninja + Graphviz build (-ma ${cross_arch} -wf)" "${test_root}/ub_zlibng_cross.log" \
					docker exec -w /tmp/work -e qbt_linker_mold="yes" -e qbt_zlib_type="zlib-ng" "${ub_smoke_cid}" \
					bash /tmp/work/qbt-nox-static.bash -b /tmp/build-deb-cross -ma "${cross_arch}" -wf zlib; then
					verify_elf_archive "${ub_smoke_cid}" "/tmp/build-deb-cross/lib/libz.a" "${cross_elf_re}" "yes" "ubuntu cross zlib-ng libz.a matches ${cross_arch} ELF + LTO IR"
					verify_png_in_container "${ub_smoke_cid}" "/tmp/build-deb-cross/completed/zlib-graph.png" "ubuntu cross zlib-ng generated valid completed/zlib-graph.png"
				fi
			else
				fail "ubuntu host arch" "unsupported container host arch '${ub_host_m}'"
			fi
		fi
		docker rm -f "${ub_smoke_cid}" > /dev/null 2>&1
		ub_smoke_cid=""
	else
		ub_smoke_cid=""
		fail "ubuntu container start" "failed to start ubuntu:resolute container"
	fi
fi

printf '\n========================================\n'
printf 'Smoke Build Summary: %d passed, %d failed\n' "${passed}" "${failed}"
printf '========================================\n'

if ((failed > 0 || passed == 0)); then
	exit 1
fi
exit 0
