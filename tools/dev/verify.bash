#!/bin/bash
#
# Run this repository's verification gates in parallel and print only a short summary.
# Shared template file: keep it identical in every repository. Gates live in verify.conf.bash.
#
# Usage: bash tools/dev/verify.bash [--list | gate...]    (no gate: run the default gates)
# Full logs: .superpowers/verify/<gate>.log
# Exit codes: 0 all gates passed, 1 a gate failed, 2 usage or configuration error

script_path="$(readlink -f -- "${BASH_SOURCE[0]}")"
script_dir="${script_path%/*}"
repo_root="$(readlink -f -- "${script_dir}/../..")"
log_dir="${repo_root}/.superpowers/verify"

# Defaults that verify.conf.bash may override
gates_default=()
gates_optional=()
error_pattern='error|\[FAIL\]|^FAIL|not found'
summary_pattern=''

# shellcheck source=tools/dev/verify.conf.bash
if ! source "${script_dir}/verify.conf.bash"; then
	printf 'ERROR: cannot load %s\n' "${script_dir}/verify.conf.bash" >&2
	exit 2
fi

if [[ ${1:-} == "--list" ]]; then
	printf 'default:  %s\n' "${gates_default[*]}"
	printf 'optional: %s\n' "${gates_optional[*]}"
	exit 0
fi

gates=("$@")
(($#)) || gates=("${gates_default[@]}")

if ((${#gates[@]} == 0)); then
	printf 'ERROR: verify.conf.bash defines no default gates\n' >&2
	exit 2
fi

for gate in "${gates[@]}"; do
	if [[ " ${gates_default[*]} ${gates_optional[*]} " != *" ${gate} "* ]] || ! declare -F "gate_${gate}" > /dev/null; then
		printf 'ERROR: unknown gate: %s (valid: %s)\n' "${gate}" "${gates_default[*]} ${gates_optional[*]}" >&2
		exit 2
	fi
done

cd -- "${repo_root}" && mkdir -p -- "${log_dir}" || exit 2

run_gate() {
	local gate="${1}" start="${SECONDS}" gate_rc
	("gate_${gate}") > "${log_dir}/${gate}.log" 2>&1
	gate_rc=$?
	printf '%s %s\n' "${gate_rc}" "$((SECONDS - start))" > "${log_dir}/${gate}.result"
}

report_gate() {
	local gate="${1}" log="${log_dir}/${1}.log" gate_rc="" seconds="" summary=""
	read -r gate_rc seconds < "${log_dir}/${gate}.result"
	[[ -n ${summary_pattern} ]] && summary="$(grep -E -- "${summary_pattern}" "${log}" | tail -n 1)"

	if [[ ${gate_rc} == "0" ]]; then
		printf 'PASS %s (%ss) %s\n' "${gate}" "${seconds}" "${summary}"
		return 0
	fi

	printf 'FAIL %s (%ss, exit %s) %s log: .superpowers/verify/%s.log\n' "${gate}" "${seconds:-?}" "${gate_rc:-unknown}" "${summary}" "${gate}"
	grep -niE -- "${error_pattern}" "${log}" | cut -c 1-240 | head -n 25
	printf -- '--- last lines\n'
	tail -n 5 "${log}" | cut -c 1-240
	return 1
}

for gate in "${gates[@]}"; do
	rm -f -- "${log_dir}/${gate}.result"
	run_gate "${gate}" &
done
wait

exit_code=0
for gate in "${gates[@]}"; do
	report_gate "${gate}" || exit_code=1
done
exit "${exit_code}"
