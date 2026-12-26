#!/bin/bash
#
# cSpell:includeRegExp #.*
#
# Copyright 2020 by userdocs and contributors
#
# SPDX-License-Identifier: Apache-2.0
#
# @author - userdocs
#
# @contributors IceCodeNew Stanislas boredazfcuk AdvenT. guillaumedsde inochisa angristan xNihil0 Jercik voidtao
#
# https://github.com/userdocs/qbittorrent-nox-static/graphs/contributors
#
# @credits - https://gist.github.com/notsure2 https://github.com/c0re100/qBittorrent-Enhanced-Edition
#
# Script Formatting - https://marketplace.visualstudio.com/items?itemName=foxundermoon.shell-format
#
#######################################################################################################################################################
# Script version = Major minor patch
#######################################################################################################################################################
script_version="2.2.7"
#######################################################################################################################################################
# Set some script features - https://www.gnu.org/software/bash/manual/html_node/The-Set-Builtin.html
#######################################################################################################################################################
# Note: Removed global 'set -a' for security - variables are now explicitly exported when needed
#######################################################################################################################################################
# Unset some variables to set defaults.
#######################################################################################################################################################
unset qbt_skip_delete qbt_git_proxy qbt_curl_proxy qbt_install_dir qbt_working_dir qbt_modules_test qbt_python_version qbt_build_tool_cli
unset qbt_cflags qbt_cxxflags qbt_cppflags qbt_ldflags qbt_cflags_consumed qbt_cxxflags_consumed qbt_cppflags_consumed qbt_ldflags_consumed
#######################################################################################################################################################
# Declare our associative arrays
#######################################################################################################################################################
# Associative arrays
declare -gA multi_arch_options qbt_test_tools qbt_core_deps qbt_deps_delete
declare -gA qbt_modules_delete skip_modules qbt_modules_install qbt_privileges_required
declare -gA github_url github_tag app_version source_archive_url qbt_workflow_archive_url
declare -gA qbt_workflow_override source_default qbt_activated_modules qbt_workflow_versions
# Indexed arrays
declare -ga qbt_modules_order qbt_modules_install_processed qbt_modules_selected_compare
#######################################################################################################################################################
# Color me up Scotty - define some color values to use as variables in the scripts.
#######################################################################################################################################################
color_red="\e[31m" color_red_light="\e[91m"
color_green="\e[32m" color_green_light="\e[92m"
color_yellow="\e[33m" color_yellow_light="\e[93m"
color_blue="\e[34m" color_blue_light="\e[94m"
color_magenta="\e[35m" color_magenta_light="\e[95m"
color_cyan="\e[36m" color_cyan_light="\e[96m"

text_bold="\e[1m" text_dim="\e[2m" text_underlined="\e[4m" text_blink="\e[5m" text_newline="\n"

unicode_red_circle="\e[31m\U2B24\e[0m" unicode_red_light_circle="\e[91m\U2B24\e[0m"
unicode_green_circle="\e[32m\U2B24\e[0m" unicode_green_light_circle="\e[92m\U2B24\e[0m"
unicode_yellow_circle="\e[33m\U2B24\e[0m" unicode_yellow_light_circle="\e[93m\U2B24\e[0m"
unicode_blue_circle="\e[34m\U2B24\e[0m" unicode_blue_light_circle="\e[94m\U2B24\e[0m"
unicode_magenta_circle="\e[35m\U2B24\e[0m" unicode_magenta_light_circle="\e[95m\U2B24\e[0m"
unicode_cyan_circle="\e[36m\U2B24\e[0m" unicode_cyan_light_circle="\e[96m\U2B24\e[0m"
unicode_grey_circle="\e[37m\U2B24\e[0m" unicode_grey_light_circle="\e[97m\U2B24\e[0m"

color_end="\e[0m"
#######################################################################################################################################################
# Function to test color and show outputs in the terminal
#######################################################################################################################################################
_color_test() {
	# Check if the terminal supports color output
	if [[ -t 1 ]]; then
		local -a color_array formatting_array unicode_array
		local colors
		color_array=("${color_red}red" "${color_red_light}light red" "${color_green}green" "${color_green_light}light green" "${color_yellow}yellow" "${color_yellow_light}light yellow" "${color_blue}blue" "${color_blue_light}light blue" "${color_magenta}magenta" "${color_magenta_light}light magenta" "${color_cyan}cyan" "${color_cyan_light}light cyan")
		formatting_array=("${text_bold}Text Bold" "${text_dim}Text Dim" "${text_underlined}Text Underline" "${text_newline}New line" "${text_blink}Text Blink")
		unicode_array=("${unicode_red_circle}" "${unicode_red_light_circle}" "${unicode_green_circle}" "${unicode_green_light_circle}" "${unicode_yellow_circle}" "${unicode_yellow_light_circle}" "${unicode_blue_circle}" "${unicode_blue_light_circle}" "${unicode_magenta_circle}" "${unicode_magenta_light_circle}" "${unicode_cyan_circle}" "${unicode_cyan_light_circle}" "${unicode_grey_circle}" "${unicode_grey_light_circle}")
		printf '\n'
		for colors in "${color_array[@]}" "${formatting_array[@]}" "${unicode_array[@]}"; do
			printf '%b\n' "${colors}${color_end}"
		done
		printf '\n'
		exit 0
	else
		printf '%s\n' "The terminal does not support color output."
		exit 1
	fi
}
[[ ${BASH_SOURCE[0]} == "${0}" && ${1} == "ctest" ]] && _color_test # ./scriptname.sh ctest
#######################################################################################################################################################
# Get script basename and full path
#######################################################################################################################################################
script_full_path="$(readlink -f -- "${BASH_SOURCE[0]}")"
script_parent_path="${script_full_path%/*}"
[[ -z ${script_parent_path} ]] && script_parent_path="/"
script_basename="${script_full_path##*/}"
#######################################################################################################################################################
# Function to source /etc/os-release and get info from it on demand.
#######################################################################################################################################################
get_os_info() {
	(
		set +u
		# shellcheck source=/dev/null
		if source /etc/os-release &> /dev/null; then
			printf '%s' "${!1%_*}" # the expansion part is specific to the Alpine VERSION_ID format 1.2.3_alpha but won't break anything in Debian based format e.g. 12/24.04
		else
			printf '%s' "unknown" # This will make the script exit on the version check and provide useful reason.
		fi
	)
}
#######################################################################################################################################################
# Checks to see if we are on a supported OS and release.
#######################################################################################################################################################
if [[ ${BASH_SOURCE[0]} == "${0}" ]]; then
	os_id="$(get_os_info ID)"                                    # Get the ID for this OS.
	os_version_codename="$(get_os_info VERSION_CODENAME)"        # Get the codename for this OS. Note, Alpine does not have a unique codename.
	os_version_id="$(get_os_info VERSION_ID)"                    # Get the version number for this codename, for example: 10, 20.04, 3.12.4
	[[ ${os_id} =~ ^(alpine)$ ]] && os_version_codename="alpine" # If alpine, set the codename to alpine. We check for min v3.18 later with codenames.

	if [[ ${os_id} =~ ^(debian|ubuntu)$ ]]; then
		# dpkg --print-architecture give amd64/arm64 and arch gives x86_64/aarch64
		os_arch="$(dpkg --print-architecture 2> /dev/null)"
	elif [[ ${os_id} =~ ^(alpine)$ ]]; then
		# apk --print-arch gives x86_64/aarch64
		os_arch="$(apk --print-arch 2> /dev/null)"
	else
		os_arch="unknown"
	fi

	# Check against allowed codenames or if the codename is alpine version greater than 3.18
	if [[ ! ${os_version_codename} =~ ^(alpine|trixie|resolute)$ ]] || [[ ${os_version_codename} =~ ^(alpine)$ && "$(apk version -t "${os_version_id}" "3.18")" == "<" ]]; then
		printf '\n%b\n\n' " ${unicode_red_circle} ${color_yellow} This is not a supported OS. There is no reason to continue.${color_end}"
		printf '%b\n\n' " id: ${text_dim}${color_yellow_light}${os_id}${color_end} codename: ${text_dim}${color_yellow_light}${os_version_codename}${color_end} version: ${text_dim}${color_red_light}${os_version_id}${color_end}"
		printf '%b\n\n' " ${unicode_yellow_circle} ${text_dim}These are the supported platforms${color_end}"
		printf '%b\n' " ${color_magenta_light}Debian${color_end} - ${color_blue_light}trixie${color_end}"
		printf '%b\n' " ${color_magenta_light}Ubuntu${color_end} - ${color_blue_light}resolute${color_end}"
		printf '%b\n\n' " ${color_magenta_light}Alpine${color_end} - ${color_blue_light}3.18${color_end} ${text_dim}or greater${color_end}"
		exit 1
	fi
	#######################################################################################################################################################
	# Source env vars from a file if it exists but it will be overridden by switches and flags passed to the script
	#######################################################################################################################################################
	if [[ -L "${script_parent_path}/.qbt_env" || (-e "${script_parent_path}/.qbt_env" && ! -f "${script_parent_path}/.qbt_env") ]]; then
		printf '\n%b%s%b\n\n' " ${unicode_red_circle} Refusing to source unsafe .qbt_env path: ${color_cyan_light}" "${script_parent_path}/.qbt_env" "${color_end}" >&2
		exit 1
	elif [[ -f "${script_parent_path}/.qbt_env" ]]; then
		if [[ ! -r "${script_parent_path}/.qbt_env" ]]; then
			printf '\n%b%s%b\n\n' " ${unicode_red_circle} Cannot read .qbt_env file: ${color_cyan_light}" "${script_parent_path}/.qbt_env" "${color_end}" >&2
			exit 1
		fi
		printf '\n%b\n' " ${unicode_magenta_circle} Sourcing ${color_blue_light}.qbt_env${color_end} file - ${color_red_light}This will override your settings!${color_end}"
		qbt_env_content="$(< "${script_parent_path}/.qbt_env")"
		if [[ ${qbt_env_content} == *$'\r'* ]]; then
			# shellcheck source=/dev/null
			source <(printf '%s\n' "${qbt_env_content//$'\r'/}")
		else
			# shellcheck source=/dev/null
			. "${script_parent_path}/.qbt_env"
		fi
		unset qbt_env_content
	fi
fi
#######################################################################################################################################################
# Multi arch stuff - Define all available multi arches we use from here https://github.com/userdocs/qbt-musl-cross-make#readme
#######################################################################################################################################################
multi_arch_options["default"]="default"
multi_arch_options["aarch64"]="aarch64"
multi_arch_options["armel"]="armel"
multi_arch_options["armhf"]="armhf"
multi_arch_options["armv7"]="armv7"
multi_arch_options["x86"]="x86"
multi_arch_options["x86_64"]="x86_64"
multi_arch_options["mips"]="mips"
multi_arch_options["mipsel"]="mipsel"
multi_arch_options["mips64"]="mips64"
multi_arch_options["mips64el"]="mips64el"
multi_arch_options["powerpc"]="powerpc"
multi_arch_options["ppc64el"]="ppc64el"
multi_arch_options["s390x"]="s390x"
multi_arch_options["riscv64"]="riscv64"
multi_arch_options["loongarch64"]="loongarch64"
_short_path() {
	local path="${1}" base="${2}"
	if [[ -n ${base} && ${base} != "/" ]]; then
		if [[ ${path} == "${base}" ]]; then
			printf '~'
			return 0
		elif [[ ${path} == "${base}/"* ]]; then
			printf '%s/%s' '~' "${path#"${base}/"}"
			return 0
		fi
	fi
	printf '%s' "${path}"
}
#######################################################################################################################################################
# This function sets some default values we use but whose values can be overridden by certain flags or exported as variables before running the script
#######################################################################################################################################################
_set_default_values() {
	# For debian based docker deploys to not get prompted to set the timezone.
	if [[ ${os_id} =~ ^(debian|ubuntu)$ ]]; then
		export LANG="C.UTF-8"
		export LANGUAGE="C.UTF-8"
		export LC_ALL="C.UTF-8"
		export DEBIAN_FRONTEND="noninteractive"
		export TZ="Europe/London"
	fi

	# If set to yes the script behaves like qbittorrent-nox-static.sh and automatically install core deps if it has the privileges and any are required.
	qbt_legacy_mode="${qbt_legacy_mode:-yes}"
	# hide certain options by default to not confuse on first run. Lots of options are not really needed for a basic build.
	qbt_advanced_view="${qbt_advanced_view:-yes}"

	# qbt mcm docker images - these env settings tell the script that the host env is the cross build containers
	# Otherwise the script thinks the cross build container host is native and applies the wrong settings.
	QBT_MCM_DOCKER="${QBT_MCM_DOCKER:-}"
	QBT_MCM_TARGET="${QBT_MCM_TARGET:-}"
	QBT_CROSS_NAME="${QBT_CROSS_NAME:-}"

	# Set the working dir to our current location and all things will be relative to this location.
	qbt_working_dir="$(pwd)"

	# Used with printf. Use the qbt_working_dir variable but the ${HOME} path is replaced with a literal ~
	qbt_working_dir_short="$(_short_path "${qbt_working_dir}" "${HOME}")"

	qbt_build_dir="${qbt_build_dir:-qbt-build}" # Build directory
	[[ ${qbt_build_dir} =~ ^~(/|$) ]] && qbt_build_dir="${qbt_build_dir/#\~/${HOME}}"
	while [[ ${qbt_build_dir} != "/" && ${qbt_build_dir} == */ ]]; do
		qbt_build_dir="${qbt_build_dir%/}"
	done

	# Install relative to the current working directory or use absolute path if provided.
	if [[ ${qbt_build_dir} =~ ^/ ]]; then
		qbt_install_dir="${qbt_build_dir}"
	else
		qbt_install_dir="${qbt_working_dir}/${qbt_build_dir}"
	fi

	# Cross toolchain bin directory - Debian/Ubuntu cross builds use /usr/bin (crossbuild-essential-*)
	# Alpine/MCM builds use the downloaded toolchain in ${qbt_mcm_dir}/bin
	if [[ ${os_id} =~ ^(debian|ubuntu)$ ]]; then
		qbt_cross_tool_dir="/usr/bin"
	else
		if [[ ${QBT_MCM_DOCKER} == "YES" ]]; then
			qbt_mcm_dir="/usr/local"
		else
			qbt_mcm_dir="${qbt_install_dir}"
		fi
		qbt_cross_tool_dir="${qbt_mcm_dir}/bin"
	fi

	# Used with printf. Use the qbt_install_dir variable but the ${HOME} path is replaced with a literal ~
	qbt_install_dir_short="$(_short_path "${qbt_install_dir}" "${HOME}")"

	# Default to empty to use host native build tools. This way we can build on native arch on a supported OS and skip cross build toolchains
	# This will override .qbt_env qbt_cross_name setting.
	if [[ -n ${QBT_CROSS_NAME} ]]; then
		qbt_cross_name="${QBT_CROSS_NAME}"
	else
		qbt_cross_name="${qbt_cross_name:-default}"
	fi

	qbt_with_qemu="${qbt_with_qemu:-yes}"

	# module management - We can choose to install normal zlib (motley) or zlib-ng. For now defaulting to zlib due to an arch detection bug in zlib-ng
	qbt_zlib_type=${qbt_zlib_type:-zlib}

	# The default build configuration is cmake + qt6; qbt_build_tool=qmake or -q uses qmake + qt5
	local qbt_build_tool_explicit="${qbt_build_tool:-}"
	qbt_build_tool="${qbt_build_tool:-cmake}"

	# Default to host - we are not really using this for anything other than what it defaults to so no need to set it.
	qbt_cross_target="${qbt_cross_target:-${os_id}}"

	# yes to create debug build to use with gdb - disables stripping - for some reason libtorrent b2 builds are 200MB or larger. qbt_build_debug=yes or -d
	qbt_build_debug="${qbt_build_debug:-no}"

	# github actions workflows - use https://github.com/userdocs/qbt-workflow-files/releases/latest instead of direct downloads from various source locations.
	qbt_workflow_files="${qbt_workflow_files:-no}"

	# Provide a git username and repo in this format - username/repo
	# In this repo the structure needs to be like this /patches/libtorrent/1.2.11/patch and/or /patches/qbittorrent/4.3.1/patch
	# your patch file will be automatically fetched and loaded for those matching tags.
	qbt_patches_url="${qbt_patches_url:-userdocs/qbittorrent-nox-static}"

	# testing = easy way to switch to test qbt-musl-cross-make-test builds via an env in the workflow.
	qbt_mcm_url="${qbt_mcm_url:-userdocs/qbt-musl-cross-make}"
	# provide the github tag and it will use that to download instead of the latest release.
	qbt_mcm_tag="${qbt_mcm_tag:-}"

	# Default to this version of libtorrent if no tag or branch is specified. qbt_libtorrent_version=1.2 or 2.0 or 2.1 or -lt v1.2.18
	qbt_libtorrent_version="${qbt_libtorrent_version:-2.1}"

	# Use release Jamfile unless we need a specific fix from the relevant RC branch.
	# Using this can also break builds when non backported changes are present which will require a custom jamfile
	qbt_libtorrent_master_jamfile="${qbt_libtorrent_master_jamfile:-no}"

	# Strip symbols by default as we need full debug builds to be useful gdb to backtrace so stripping is a sensible default optimization.
	qbt_optimise_strip="${qbt_optimise_strip:-yes}"

	# Github actions specific - Build revisions - The workflow will set this dynamically so that the urls are not hardcoded to a single repo
	qbt_revision_url="${qbt_revision_url:-userdocs/qbittorrent-nox-static}"

	# Provide a path to check for cached local git repos and use those instead. Priority over workflow files.
	[[ ${qbt_cache_dir} =~ ^~(/|$) ]] && qbt_cache_dir="${qbt_cache_dir/#\~/${HOME}}"
	while [[ ${qbt_cache_dir} != "/" && ${qbt_cache_dir} == */ ]]; do
		qbt_cache_dir="${qbt_cache_dir%/}"
	done
	[[ -n ${qbt_cache_dir} && ! ${qbt_cache_dir} =~ ^/ ]] && qbt_cache_dir="${qbt_working_dir}/${qbt_cache_dir}"

	# Env setting for the icu tag
	qbt_skip_icu="${qbt_skip_icu:-yes}"

	# Don't remove the icu module if icu or icu_host_deps was provided as a positional parameter.
	if [[ ${*} =~ ([[:space:]]|^)(icu|icu_host_deps)([[:space:]]|$) ]]; then
		qbt_skip_icu="no"
	fi

	# Default to expecting qemu to be present for cross builds.
	# yes will use the _qbt_host_deps function to pull in this prebuilt dependency package https://github.com/userdocs/qbt-host-deps
	qbt_host_deps="${qbt_host_deps:-no}"
	# Where are the deps installed to relative to qbt_install_dir
	qbt_host_deps_path="${qbt_install_dir}/host_deps"
	# Which repo is hosting them.
	qbt_host_deps_repo="${qbt_host_deps_repo:-userdocs/qbt-host-deps}"

	if [[ ${qbt_with_qemu} == "yes" ]] || [[ ${qbt_with_qemu} == "no" && ${qbt_host_deps} == "yes" ]]; then
		qbt_modules_delete["icu_host_deps"]="true"
		qbt_modules_delete["qtbase_host_deps"]="true"
		qbt_modules_delete["qttools_host_deps"]="true"
	elif [[ ${qbt_cross_name} == "default" ]]; then
		# Native builds don't need the *_host_deps modules, so "all" skips them, but keep any that were provided as a positional parameter.
		# This is how the qbt-host-deps packages are built: native, qbt_with_qemu=no and the modules passed by name.
		local qbt_host_deps_module
		for qbt_host_deps_module in icu_host_deps qtbase_host_deps qttools_host_deps; do
			[[ ${*} =~ ([[:space:]]|^)${qbt_host_deps_module}([[:space:]]|$) ]] || qbt_modules_delete["${qbt_host_deps_module}"]="true"
		done
	fi

	if [[ ${qbt_with_qemu} == "no" ]]; then
		if [[ ${qbt_skip_icu} == "yes" ]]; then
			qbt_modules_delete["icu_host_deps"]="true"
		fi
	fi

	qbt_boost_tag="${qbt_boost_tag:-}"

	# module management - libtorrent v1.2 is the module that requires iconv otherwise it's not needed.
	_libtorrent_v2_iconv_check

	# Env setting for the libtorrent tag
	qbt_libtorrent_tag="${qbt_libtorrent_tag:-}"

	# Env setting for the Qt tag
	qbt_qt_tag="${qbt_qt_tag:-}"

	# Env setting for the qbittorrent tag
	qbt_qbittorrent_tag="${qbt_qbittorrent_tag:-}"

	# Env setting for the openssl tag
	qbt_openssl_tag="${qbt_openssl_tag:-}"
	qbt_openssl_lts="${qbt_openssl_lts:-3.5}"

	# We are only using python3 but it's easier to just change this if we need to for some reason.
	qbt_python_version="3"

	# provide gcc flags for the build - this is not used by default but can be set to provide custom flags for the build.
	qbt_optimise="${qbt_optimise:-no}"

	# The baseline cxx standard is 17. This is dynamically resolved by _set_cxx_standard based on app versions
	qbt_standard="${qbt_standard:-17}"

	# Get the local users $PATH before we isolate the script by setting HOME to the install dir in the _set_build_directory function.
	qbt_local_paths="${PATH}"

	# The Alpine repository we use for package sources
	CDN_URL="http://dl-cdn.alpinelinux.org/alpine/edge/main" # for alpine

	# Determine if LTO can be used and is available
	if [[ ${os_id} =~ ^(alpine)$ && ${qbt_use_lto} != "no" ]] && [[ -z ${qbt_cross_name} || ${qbt_cross_name} == "default" || ${qbt_mcm_url} == "userdocs/musl-cross-make" ]]; then
		qbt_use_lto="yes"
	elif [[ ${os_id} =~ ^(debian|ubuntu)$ && ${qbt_use_lto} != "no" ]]; then
		qbt_use_lto="yes"
	else
		qbt_use_lto="no"
	fi

	# Use mold as the linker - available from qbt-mcm 2614
	qbt_linker_mold="${qbt_linker_mold:-no}"

	# Part 1: a series of # Dynamic tests to change settings based on the use of qmake,cmake,strip and debug
	# Part 2, the compiler options are located in the _custom_flags function.
	if [[ ${qbt_build_debug} == "yes" ]]; then
		qbt_optimise_strip="no"
		qbt_cmake_debug='ON'
		qbt_libtorrent_debug='debug-symbols=on'
		qbt_qbittorrent_debug='--enable-debug'
		qbt_cmake_build_type="Debug"
		qbt_openssl_build_type="--debug"
		qbt_use_lto="no"
	else
		qbt_cmake_debug='OFF'
		qbt_cmake_build_type="Release"
		qbt_openssl_build_type="--release"
	fi

	# module management - staticish builds - remove glibc module so it links to system glibc
	if [[ ${qbt_static_ish:=no} == "yes" ]]; then
		if [[ ${os_id} =~ ^(debian|ubuntu)$ ]]; then qbt_modules_delete["glibc"]="true"; fi
		if [[ ${qbt_cross_name} != "default" ]]; then
			printf '\n%b\n' " ${unicode_red_light_circle} You cannot use the ${color_magenta_light}staticish${color_end} with cross compilation"
			printf '\n%b\n\n' " ${unicode_yellow_light_circle} Provided by ${color_yellow_light}qbt_static_ish=\"${color_end}${color_green_light}yes${color_end}${color_yellow_light}\"${color_end} or ${color_cyan_light}-si${color_end}"
			exit 1
		fi
	fi

	if [[ ${qbt_optimise} == "yes" && ${qbt_cross_name} != "default" ]]; then
		printf '\n%b\n' " ${unicode_red_light_circle} You cannot use ${color_magenta_light}optimise${color_end} with cross compilation"
		printf '\n%b\n\n' " ${unicode_yellow_light_circle} Provided by ${color_yellow_light}qbt_optimise=\"${color_end}${color_green_light}yes${color_end}${color_yellow_light}\"${color_end} or ${color_cyan_light}-o${color_end}"
		exit 1
	fi

	# Dynamic tests to change settings based on the use of qmake,cmake,strip and debug
	case "${qbt_qt_version}" in
		5 | 5.*)
			if [[ ${qbt_build_tool_cli:-} == 'cmake' || ${qbt_build_tool_explicit} == 'cmake' ]]; then
				qbt_build_tool="cmake"
				qbt_qt_version="6"
				qbt_use_qt6="ON"
			else
				qbt_build_tool="qmake"
				qbt_use_qt6="OFF"
			fi
			;;&
		6 | 6.*)
			if [[ ${qbt_build_tool_cli:-} == 'qmake' ]]; then
				qbt_build_tool="qmake"
				qbt_qt_version="5"
				qbt_use_qt6="OFF"
			else
				qbt_build_tool="cmake"
				qbt_use_qt6="ON"
			fi
			;;&
		"")
			if [[ ${qbt_build_tool} == 'cmake' ]]; then
				qbt_qt_version="6"
			else
				qbt_qt_version="5"
				qbt_use_qt6="OFF"
			fi
			;;&
		*)
			[[ ! ${qbt_qt_version} =~ ^(5|6)$ ]] && qbt_workflow_files="no"
			[[ ${qbt_build_tool} == 'qmake' && ${qbt_qt_version} =~ ^6 ]] && qbt_build_tool="cmake"
			[[ ${qbt_build_tool} == 'cmake' && ${qbt_qt_version} =~ ^5 ]] && qbt_build_tool="cmake" qbt_qt_version="6"
			[[ ${qbt_build_tool} == 'cmake' && ${qbt_qt_version} =~ ^6 ]] && qbt_use_qt6="ON"
			;;
	esac

	# If we are cross building then bootstrap the cross build tools we need for the target arch else set native arch and remove the debian cross build tools
	if [[ ${multi_arch_options[${qbt_cross_name}]} == "${qbt_cross_name}" && ${qbt_cross_name} != "default" ]]; then
		_multi_arch info_bootstrap
	else
		cross_arch="$(uname -m)"
		qbt_deps_delete["crossbuild-essential-${cross_arch}"]="true"
	fi
	#######################################################################################################################################################
	# Create some associative arrays to use with checks to establish, modules, dependencies, privileges and required tools for the script to run.
	#######################################################################################################################################################

	# Define our list of available modules in an associative array for checks and an indexed array for order.
	qbt_modules_install["all"]="true" && qbt_modules_order=("all")
	qbt_modules_install["install"]="true" && qbt_modules_order+=("install")
	qbt_modules_install["glibc"]="true" && qbt_modules_order+=("glibc")
	qbt_modules_install["zlib"]="true" && qbt_modules_order+=("zlib")
	qbt_modules_install["iconv"]="true" && qbt_modules_order+=("iconv")
	qbt_modules_install["icu_host_deps"]="true" && qbt_modules_order+=("icu_host_deps")
	qbt_modules_install["icu"]="true" && qbt_modules_order+=("icu")
	qbt_modules_install["openssl"]="true" && qbt_modules_order+=("openssl")
	qbt_modules_install["boost"]="true" && qbt_modules_order+=("boost")
	qbt_modules_install["libtorrent"]="true" && qbt_modules_order+=("libtorrent")
	# qbt_modules_install["double_conversion"]="true" && qbt_modules_order+=("double_conversion")
	qbt_modules_install["qtbase_host_deps"]="true" && qbt_modules_order+=("qtbase_host_deps")
	qbt_modules_install["qtbase"]="true" && qbt_modules_order+=("qtbase")
	qbt_modules_install["qttools_host_deps"]="true" && qbt_modules_order+=("qttools_host_deps")
	qbt_modules_install["qttools"]="true" && qbt_modules_order+=("qttools")
	qbt_modules_install["qbittorrent"]="true" && qbt_modules_order+=("qbittorrent")

	# Define our list of privilege checks
	qbt_privileges_required["root"]="false"
	qbt_privileges_required["sudo"]="false"

	# Define our list of required test tools to perform basic script functions
	qbt_test_tools["curl"]="false"
	qbt_test_tools["bash"]="false"
	qbt_test_tools["git"]="false"

	# Define our list of required dependencies per supported OS for the script to run
	if [[ ${os_id} =~ ^(alpine)$ ]]; then # Alpine specific dependencies
		qbt_modules_delete["glibc"]="true"

		if [[ -z ${qbt_cache_dir} ]]; then
			qbt_deps_delete["coreutils"]="true"
			qbt_deps_delete["gpg"]="true"
		fi

		qbt_core_deps["autoconf"]="false"
		qbt_core_deps["build-base"]="false"
		qbt_core_deps["coreutils"]="false"
		qbt_core_deps["cmake"]="false"
		qbt_core_deps["ninja-build"]="false"
		qbt_core_deps["ninja-is-really-ninja"]="false"
		qbt_core_deps["gpg"]="false"
		qbt_core_deps["linux-headers"]="false"
		qbt_core_deps["pkgconf"]="false"
		qbt_core_deps["py${qbt_python_version}-numpy"]="false"
		qbt_core_deps["py${qbt_python_version}-numpy-dev"]="false"
		qbt_core_deps["ttf-freefont"]="false"
		qbt_core_deps["xz"]="false"

		if [[ ${qbt_cross_name} == "default" && ${qbt_linker_mold} == "yes" ]]; then
			qbt_core_deps["mold"]="false"
		fi

		if [[ ${qbt_cross_name} != "default" ]] && [[ ${qbt_host_deps} == "yes" || ${qbt_with_qemu} == "yes" ]]; then
			qbt_core_deps["file"]="false"
			qbt_core_deps["fortify-headers"]="false"
			qbt_core_deps["libc-dev"]="false"
			qbt_core_deps["make"]="false"
			qbt_core_deps["patch"]="false"

			qbt_deps_delete["build-base"]="true"
		fi
	fi

	if [[ ${os_id} =~ ^(debian|ubuntu)$ ]]; then # Debian specific dependencies
		if [[ -z ${qbt_cache_dir} ]]; then
			qbt_deps_delete["autopoint"]="true"
			qbt_deps_delete["gperf"]="true"
		fi

		qbt_core_deps["autopoint"]="false"
		qbt_core_deps["bison"]="false"
		qbt_core_deps["build-essential"]="false"
		qbt_core_deps["cmake"]="false"
		qbt_core_deps["crossbuild-essential-${cross_arch}"]="false"
		qbt_core_deps["gawk"]="false"
		qbt_core_deps["gettext"]="false"
		qbt_core_deps["gperf"]="false"
		qbt_core_deps["ninja-build"]="false"
		qbt_core_deps["openssl"]="false"
		qbt_core_deps["pkg-config"]="false"
		qbt_core_deps["python${qbt_python_version}-numpy"]="false"
		qbt_core_deps["texinfo"]="false"
		qbt_core_deps["unzip"]="false"
		qbt_core_deps["xz-utils"]="false"

		if [[ ${qbt_linker_mold} == "yes" ]]; then
			qbt_core_deps["mold"]="false"
		fi

		if [[ ${qbt_cross_name} != "default" ]] && [[ ${qbt_host_deps} == "yes" || ${qbt_with_qemu} == "yes" ]]; then
			qbt_core_deps["libc6-dev"]="false"
			qbt_core_deps["make"]="false"
			qbt_core_deps["patch"]="false"

			qbt_deps_delete["build-essential"]="true"
		fi
	fi

	# Deps with same package name across Alpine and Debian based systems

	qbt_core_deps["automake"]="false"
	qbt_core_deps["bash"]="false"
	qbt_core_deps["curl"]="false"
	qbt_core_deps["git"]="false"
	qbt_core_deps["graphviz"]="false"
	qbt_core_deps["libtool"]="false"
	qbt_core_deps["perl"]="false"
	qbt_core_deps["python${qbt_python_version}"]="false"
	qbt_core_deps["python${qbt_python_version}-dev"]="false"
	qbt_core_deps["re2c"]="false"

	# remove this module by default unless provided as a first argument to the script.
	if [[ ${1} != 'install' ]]; then
		qbt_modules_delete["install"]="true"
	fi

	# Skip icu by default unless the -i flag or icu positional parameter is provided.
	if [[ ${qbt_skip_icu} != "no" ]]; then
		qbt_modules_delete["icu"]="true"
	fi

	# Configure default dependencies and modules if cmake is not specified
	if [[ ${qbt_build_tool} != 'cmake' ]]; then
		qbt_deps_delete["cmake"]="true"
		qbt_deps_delete["graphviz"]="true"
		qbt_deps_delete["ninja-build"]="true"
		qbt_deps_delete["ninja-is-really-ninja"]="true"
		qbt_deps_delete["re2c"]="true"
		qbt_deps_delete["ttf-freefont"]="true"
		qbt_deps_delete["unzip"]="true"

		qbt_modules_delete["double_conversion"]="true"
	fi
}

# Version-to-standard thresholds: cxx_version_map["app:threshold_version"]=standard
# These use "Round Up" logic: find the first threshold where version <= threshold_version
# shellcheck disable=SC2034
declare -gA cxx_version_map=(
	["libtorrent:1.1.999"]=14
	["libtorrent:1.2.18"]=17
	["libtorrent:1.2.999"]=20
	["libtorrent:2.0.9"]=17
	["libtorrent:2.0.999"]=17
	["libtorrent:999.999.999.999"]=23
	["qbittorrent:4.3.2"]=14
	["qbittorrent:4.5.999"]=17
	["qbittorrent:5.1.999"]=20
	["qbittorrent:999.999.999.999"]=23
)

# Qt version standard caps: cxx_qt_cap["qt_version"]=max_allowed_standard
declare -gA cxx_qt_cap=(
	["5"]=17
	["6"]=23
)

# OS compiler capability: cxx_os_cap["os_codename"]=max_allowed_standard
# All supported OS versions currently ship with GCC capable of c++23, so the default is 23.
# Add entries here to restrict specific OS versions to a lower standard if needed.
declare -gA cxx_os_cap=(
	["alpine"]=23
	["trixie"]=23
	["resolute"]=23
)

# App-specific ceilings: cxx_version_cap["app:threshold_version"]=standard
# This allows enforcing a hard ceiling for specific app versions (e.g. qbt 4.5 and older support up to c++17)
# shellcheck disable=SC2034
declare -gA cxx_version_cap=(
	["libtorrent:999.999.999.999"]=23
	["qbittorrent:4.5.999"]=17
	["qbittorrent:999.999.999.999"]=23
)

#######################################################################################################################################################
# These functions set some build conditions dynamically based on the libtorrent versions, qt version and qbittorrent combinations
#######################################################################################################################################################

# Resolve the cxx standard value (floor or ceiling) for a given app
_resolve_app_cxx_val() {
	local app="$1" map_name="$2" default_val="$3"
	local tag="${github_tag[${app}]}" version="${app_version[${app}]}"

	if [[ ! ${tag} =~ [0-9] && ! ${version} =~ [0-9] && ! ${tag,,} =~ ^(master|main|latest)$ && ! ${version,,} =~ ^(master|main|latest)$ ]]; then
		printf '%s' "${default_val}"
		return
	fi

	local v_tag v_app v_target
	v_tag="$(_semantic_version "${tag}")"
	v_app="$(_semantic_version "${version}")"
	v_target="${v_tag}"
	((v_app > v_tag)) && v_target="${v_app}"

	local threshold_key threshold_version v_threshold
	declare -n map_ref="${map_name}"

	while IFS=':' read -r _ threshold_version; do
		threshold_key="${app}:${threshold_version}"
		v_threshold="$(_semantic_version "${threshold_version}")"

		if ((v_target <= v_threshold)); then
			printf '%s' "${map_ref[${threshold_key}]}"
			return
		fi
	done < <(printf '%s\n' "${!map_ref[@]}" | grep "^${app}:" | sort -t: -k2,2 -V)

	printf '%s' "${default_val}"
}

## Determine the cxx standard by resolving requirements from libtorrent and qbittorrent
# Flow: Max(Requirements) -> Apply System Caps (Min) -> Validation
_set_cxx_standard() {
	local app app_std app_cap qbt_req_std lt_req_std qbt_cap_std lt_cap_std
	local qt_cap os_cap global_floor global_ceiling

	global_floor=0
	global_ceiling=23

	# Resolve each app's standard range [floor, ceiling]
	for app in libtorrent qbittorrent; do
		app_std="$(_resolve_app_cxx_val "${app}" "cxx_version_map" "17")"
		app_cap="$(_resolve_app_cxx_val "${app}" "cxx_version_cap" "23")"

		# Global floor is the MAX of all minimum requirements (lowest standard that satisfies all)
		((app_std > global_floor)) && global_floor="${app_std}"

		# App ceiling is the MIN of all app capabilities (highest standard that won't break anything)
		((app_cap < global_ceiling)) && global_ceiling="${app_cap}"

		[[ ${app} == "libtorrent" ]] && lt_req_std="${app_std}" lt_cap_std="${app_cap}"
		[[ ${app} == "qbittorrent" ]] && qbt_req_std="${app_std}" qbt_cap_std="${app_cap}"
	done

	# Apply environment ceilings
	qt_cap="${cxx_qt_cap[${qbt_qt_version%%.*}]:-23}"
	os_cap="${cxx_os_cap[${os_version_codename}]:-23}"

	((qt_cap < global_ceiling)) && global_ceiling="${qt_cap}"
	((os_cap < global_ceiling)) && global_ceiling="${os_cap}"

	# Error Trap: If the required Floor exceeds the allowed Ceiling
	if ((global_floor > global_ceiling)); then
		printf '\n%b\n\n' " ${text_blink}${unicode_red_light_circle}${color_end} ${color_yellow}Incompatible C++ standards detected for the selected versions:${color_end}"

		# Detailed error reporting
		printf '   - %-12s : requirement %s , ceiling %s ( %s )\n' "libtorrent" "${lt_req_std}" "${lt_cap_std}" "${github_tag[libtorrent]}"
		printf '   - %-12s : requirement %s , ceiling %s ( %s )\n' "qbittorrent" "${qbt_req_std}" "${qbt_cap_std}" "${github_tag[qbittorrent]}"
		printf '   - %-12s : ceiling %s\n' "Qt${qbt_qt_version}" "${qt_cap}"
		printf '   - %-12s : ceiling %s ( %s )\n' "OS" "${os_cap}" "${os_version_codename}"

		printf '\n%b\n\n' " ${color_red}Error: The minimum requirement (${global_floor}) exceeds the maximum allowed compatibility (${global_ceiling}).${color_end}"

		if [[ -n ${GITHUB_REPOSITORY} && ! -L disable-qt5 ]]; then : > disable-qt5; fi
		if [[ -d ${release_info_dir} && ! -L "${release_info_dir}/disable-qt5" ]]; then : > "${release_info_dir}/disable-qt5"; fi
		exit 1
	fi

	# Selection: Pick the Lowest standard that satisfies all requirements (The Global Floor)
	# This ensures we don't "over-upgrade" if a lower standard is supported by all.
	qbt_standard="${global_floor}"
}

_libtorrent_v2_iconv_check() {
	# iconv is only needed for libtorrent v1.1/v1.2 - delete for everything else
	qbt_modules_delete["iconv"]="true"
	if [[ ${qbt_libtorrent_version} =~ ^1\.[12]$ || ${github_tag[libtorrent]} =~ ^(v1\.[12]\.|RC_1_[12]) ]]; then
		unset 'qbt_modules_delete[iconv]'
	fi
}

#######################################################################################################################################################
# _print_env
#######################################################################################################################################################
_print_env() {
	printf '\n%b\n\n' " ${unicode_yellow_circle} Default env settings${color_end}"
	[[ ${qbt_advanced_view} == "yes" ]] && printf '%b\n' " ${color_yellow_light}  qbt_zlib_type=\"${color_green_light}${qbt_zlib_type}${color_yellow_light}\"${color_end}"
	[[ ${qbt_advanced_view} == "yes" ]] && printf '%b\n' " ${color_yellow_light}  qbt_skip_icu=\"${color_green_light}${qbt_skip_icu}${color_yellow_light}\"${color_end}"
	[[ ${qbt_advanced_view} == "yes" ]] && printf '%b\n' " ${color_yellow_light}  qbt_openssl_tag=\"${color_green_light}${github_tag[openssl]}${color_yellow_light}\"${color_end}"
	[[ ${qbt_advanced_view} == "yes" ]] && printf '%b\n' " ${color_yellow_light}  qbt_boost_tag=\"${color_green_light}${github_tag[boost]}${color_yellow_light}\"${color_end}"
	printf '%b\n' " ${color_yellow_light}  qbt_libtorrent_version=\"${color_green_light}${qbt_libtorrent_version}${color_yellow_light}\"${color_end}"
	[[ ${qbt_advanced_view} == "yes" ]] && printf '%b\n' " ${color_yellow_light}  qbt_libtorrent_tag=\"${color_green_light}${github_tag[libtorrent]}${color_yellow_light}\"${color_end}"
	[[ ${qbt_advanced_view} == "yes" ]] && printf '%b\n' " ${color_yellow_light}  qbt_libtorrent_master_jamfile=\"${color_green_light}${qbt_libtorrent_master_jamfile}${color_yellow_light}\"${color_end}"
	[[ ${qbt_advanced_view} == "yes" ]] && printf '%b\n' " ${color_yellow_light}  qbt_qt_version=\"${color_green_light}${qbt_qt_version}${color_yellow_light}\"${color_end}"
	[[ ${qbt_advanced_view} == "yes" ]] && printf '%b\n' " ${color_yellow_light}  qbt_qt_tag=\"${color_green_light}${github_tag[qtbase]}${color_yellow_light}\"${color_end}"
	printf '%b\n' " ${color_yellow_light}  qbt_qbittorrent_tag=\"${color_green_light}${github_tag[qbittorrent]}${color_yellow_light}\"${color_end}"
	[[ ${qbt_advanced_view} == "yes" ]] && printf '%b\n' " ${color_yellow_light}  qbt_build_dir=\"${color_green_light}${qbt_build_dir}${color_yellow_light}\"${color_end}"
	[[ ${qbt_advanced_view} == "yes" ]] && printf '%b\n' " ${color_yellow_light}  qbt_build_tool=\"${color_green_light}${qbt_build_tool}${color_yellow_light}\"${color_end}"
	printf '%b\n' " ${color_yellow_light}  qbt_cross_name=\"${color_green_light}${qbt_cross_name}${color_yellow_light}\"${color_end}"
	[[ ${qbt_advanced_view} == "yes" ]] && printf '%b\n' " ${color_yellow_light}  qbt_mcm_url=\"${color_green_light}${qbt_mcm_url}${color_yellow_light}\"${color_end}"
	[[ ${qbt_advanced_view} == "yes" ]] && printf '%b\n' " ${color_yellow_light}  qbt_patches_url=\"${color_green_light}${qbt_patches_url}${color_yellow_light}\"${color_end}"
	[[ ${qbt_advanced_view} == "yes" ]] && printf '%b\n' " ${color_yellow_light}  qbt_workflow_files=\"${color_green_light}${qbt_workflow_files}${color_yellow_light}\"${color_end}"
	[[ ${qbt_advanced_view} == "yes" ]] && printf '%b\n' " ${color_yellow_light}  qbt_cache_dir=\"${color_green_light}${qbt_cache_dir}${color_yellow_light}\"${color_end}"
	[[ ${qbt_advanced_view} == "yes" ]] && printf '%b\n' " ${color_yellow_light}  qbt_optimise_strip=\"${color_green_light}${qbt_optimise_strip}${color_yellow_light}\"${color_end}"
	[[ ${qbt_advanced_view} == "yes" ]] && printf '%b\n' " ${color_yellow_light}  qbt_build_debug=\"${color_green_light}${qbt_build_debug}${color_yellow_light}\"${color_end}"
	[[ ${qbt_advanced_view} == "yes" ]] && printf '%b\n' " ${color_yellow_light}  qbt_standard=\"${color_green_light}${qbt_standard}${color_yellow_light}\"${color_end}"
	[[ ${qbt_advanced_view} == "yes" ]] && printf '%b\n' " ${color_yellow_light}  qbt_static_ish=\"${color_green_light}${qbt_static_ish}${color_yellow_light}\"${color_end}"
	[[ ${qbt_advanced_view} == "yes" ]] && printf '%b\n' " ${color_yellow_light}  qbt_optimise=\"${color_green_light}${qbt_optimise}${color_yellow_light}\"${color_end}"
	[[ ${qbt_advanced_view} == "yes" ]] && printf '%b\n' " ${color_yellow_light}  qbt_with_qemu=\"${color_green_light}${qbt_with_qemu}${color_yellow_light}\"${color_end}"
	[[ ${qbt_advanced_view} == "yes" ]] && printf '%b\n' " ${color_yellow_light}  qbt_host_deps=\"${color_green_light}${qbt_host_deps}${color_yellow_light}\"${color_end}"
	[[ ${qbt_advanced_view} == "yes" ]] && printf '%b\n' " ${color_yellow_light}  qbt_host_deps_repo=\"${color_green_light}${qbt_host_deps_repo}${color_yellow_light}\"${color_end}"
	[[ ${qbt_advanced_view} == "yes" ]] && printf '%b\n' " ${color_yellow_light}  qbt_legacy_mode=\"${color_green_light}${qbt_legacy_mode}${color_yellow_light}\"${color_end}"
	[[ ${qbt_advanced_view} == "yes" ]] && printf '%b\n' " ${color_yellow_light}  qbt_use_lto=\"${color_green_light}${qbt_use_lto}${color_yellow_light}\"${color_end}"
	[[ ${qbt_advanced_view} == "yes" ]] && printf '%b\n' " ${color_yellow_light}  qbt_linker_mold=\"${color_green_light}${qbt_linker_mold}${color_yellow_light}\"${color_end}"
	printf '%b\n' " ${color_yellow_light}  qbt_advanced_view=\"${color_green_light}${qbt_advanced_view}${color_yellow_light}\"${color_end}"
	printf '\n'
}
#######################################################################################################################################################
# This function converts a version string to a number for comparison purposes.
#######################################################################################################################################################
_semantic_version() {
	local version_string="${1}"
	# Strip common tag prefixes before version parsing
	version_string="${version_string#release-}"
	version_string="${version_string#boost-}"
	version_string="${version_string#openssl-}"
	version_string="${version_string#libtorrent-}"
	version_string="${version_string#libtorrent_}"
	version_string="${version_string#glibc-}"
	version_string="${version_string#v}" # Strip leading v

	# Replace wildcard 'x' or 'X' with '999' so branches like v5_1_x evaluate higher than released tags like 5.1.4
	version_string="${version_string//.x/.999}"
	version_string="${version_string//_x/_999}"
	version_string="${version_string//.X/.999}"
	version_string="${version_string//_X/_999}"

	# Elevate libtorrent branches like RC_1_2 to evaluate as 1.2.999
	if [[ ${version_string} =~ ^RC_[0-9]+_[0-9]+$ ]]; then
		version_string="${version_string}_999"
	fi

	# Strip RC_ prefix so the remainder is purely numeric segments
	version_string="${version_string#RC_}"

	local base tag tag_num
	local major=0 minor=0 patch=0 build=0 prerelease=999

	# Handle explicitly "master", "main", or "latest" to evaluate to a maximum version
	if [[ ${version_string,,} =~ ^(master|main|latest)$ ]]; then
		printf "10%d%03d%03d%03d%03d" 999 999 999 999 999
		return
	fi

	# Extract version base and pre-release tag
	if [[ ${version_string} =~ ^([0-9]+([._-][0-9]+)*)[._-]?([a-zA-Z]+)[._-]?([0-9]+)?(.*)$ ]]; then
		base="${BASH_REMATCH[1]}"
		tag="${BASH_REMATCH[3]}"
		tag_num="${BASH_REMATCH[4]}"
	else
		base="${version_string}"
		tag=""
		tag_num=""
	fi

	# Convert base safely using Bash parameter expansion
	local clean_base="${base//[._-]/ }"
	clean_base="${clean_base//[^0-9 ]/}"
	local -a base_array
	local IFS=' '
	read -ra base_array <<< "${clean_base}"

	major="$((10#${base_array[0]:-0}))"
	minor="$((10#${base_array[1]:-0}))"
	patch="$((10#${base_array[2]:-0}))"
	build="$((10#${base_array[3]:-0}))"

	# Weigh prerelease tags to ensure they resolve as mathematically lower than final versions
	if [[ -n ${tag} ]]; then
		case "${tag,,}" in
			a | alpha) prerelease=$((100 + 10#${tag_num:-0})) ;;
			b | beta) prerelease=$((200 + 10#${tag_num:-0})) ;;
			r | rc) prerelease=$((300 + 10#${tag_num:-0})) ;;
			*) prerelease=999 ;;
		esac
	fi

	# Use 10# prefix for values to prevent octal interpretation of zero-padded numbers like 08, 09
	# Prepend 10 to the final string to prevent bash `[[ -lt ]]` evaluation from parsing it as octal if major is 0
	printf "10%d%03d%03d%03d%03d" "${major}" "${minor}" "${patch}" "${build}" "${prerelease}"
}
#######################################################################################################################################################
# Script Version check
#######################################################################################################################################################
_script_version() {
	# Fetch remote script content once
	local remote_content
	remote_content="$(
		_curl -sL "${script_url}"
		printf x
	)"
	remote_content="${remote_content%x}"
	if [[ -z ${remote_content} ]]; then
		printf '\n%b\n' " ${unicode_yellow_circle} Could not fetch remote script for version/integrity check. Skipping."
		return
	fi

	local line script_version_remote=""
	while IFS= read -r line || [[ -n ${line} ]]; do
		line="${line%$'\r'}"
		if [[ ${line} =~ ^script_version=\"([0-9]+\.[0-9]+\.[0-9]+([._-][a-zA-Z0-9._-]+)?)\"$ ]]; then
			script_version_remote="${BASH_REMATCH[1]}"
			break
		fi
	done <<< "${remote_content}"
	if [[ -z ${script_version_remote} ]]; then
		printf '\n%b\n' " ${unicode_yellow_circle} Could not parse remote script version. Skipping."
		return
	fi

	# SHA256 integrity check
	local local_sha256 remote_sha256 is_modified=false
	if command -v sha256sum &> /dev/null; then
		read -r local_sha256 _ < <(sha256sum -- "${script_full_path}" 2> /dev/null)
		read -r remote_sha256 _ < <(printf '%s' "${remote_content}" | sha256sum)
		if [[ -n ${local_sha256} && -n ${remote_sha256} && ${local_sha256} != "${remote_sha256}" ]]; then
			is_modified=true
		fi
	fi

	if [[ "$(_semantic_version "${script_version}")" -lt "$(_semantic_version "${script_version_remote}")" ]]; then
		printf '\n%b\n' " ${text_blink}${unicode_red_circle}${color_end} Script update available! Versions - ${color_yellow_light}local:${color_red_light}${script_version}${color_end} ${color_yellow_light}remote:${color_green_light}${script_version_remote}${color_end}"
		if [[ ${script_basename} == "qbittorrent-nox-static.sh" ]]; then
			printf '\n%b\n' " ${unicode_green_circle} curl -sLo ${BASH_SOURCE[0]} ${script_url}${color_end}"
		else
			printf '\n%b\n' " ${unicode_green_circle} curl -sLo ${BASH_SOURCE[0]} usrdx.github.io/s/qbt.bash${color_end}"
		fi
	elif [[ "$(_semantic_version "${script_version}")" -gt "$(_semantic_version "${script_version_remote}")" ]]; then
		printf '\n%b\n' " ${unicode_green_circle} Script version: ${color_red_light}${script_version}-dev${color_end}"
		if [[ ${is_modified} == true ]]; then
			printf '\n%b\n' " ${unicode_yellow_circle} Warning: Local development script has been modified.${color_end}"
		fi
	else
		printf '\n%b\n' " ${unicode_green_circle} Script version: ${color_green_light}${script_version}${color_end}"
		if [[ ${is_modified} == true ]]; then
			printf '\n%b\n' " ${unicode_yellow_circle} Warning: Local script has been modified and differs from the remote version.${color_end}"
			[[ -n ${local_sha256} ]] && printf '\n%b\n' "   ${text_dim}Local  SHA256: ${local_sha256}${color_end}"
			[[ -n ${remote_sha256} ]] && printf '%b\n' "   ${text_dim}Remote SHA256: ${remote_sha256}${color_end}"
		fi
	fi
}
#######################################################################################################################################################
# This function will check for a list of defined dependencies from the qbt_core_deps array. Apps like python3-dev are dynamically set
#######################################################################################################################################################
_check_dependencies() {
	local pkgman=()
	local command_install_deps=()
	local command_update_upgrade_os=()
	local install_simulation=()
	local filtered_params=()

	_privilege_check() {
		command_privilege=()
		printf '\n%b\n' " ${unicode_blue_light_circle} ${text_bold}Checking: ${color_red_light}available privileges${color_end}"

		if [[ "$(id -un 2> /dev/null)" == 'root' ]]; then
			printf '\n%b\n' " ${unicode_green_circle} ${color_red_light}root${color_end}"
			qbt_privileges_required["root"]="true"
			command_privilege=()
		else
			printf '\n%b\n' " ${unicode_red_circle} ${color_red_light}root${color_end}"
		fi

		if sudo -n true &> /dev/null; then
			printf '%b\n' " ${unicode_green_circle} ${color_red_light}sudo${color_end}"
			qbt_privileges_required["sudo"]="true"
			[[ ${qbt_privileges_required["root"]} != "true" ]] && command_privilege=("sudo" "-E")
		else
			printf '%b\n' " ${unicode_red_circle} ${color_red_light}sudo${color_end}"
		fi

		if [[ ${os_id} =~ ^(debian|ubuntu)$ ]]; then
			pkgman+=("${command_privilege[@]}" "dpkg" "-s")
			command_install_deps+=("${command_privilege[@]}" "apt-get" "install" "-y")
			command_update_upgrade_os+=("${command_privilege[@]}" "bash" "-c" "apt-get update && apt-get upgrade -y && apt-get autoremove -y")
			install_simulation+=("${command_privilege[@]}" "apt" "install" "--simulate")
		elif [[ ${os_id} == "alpine" ]]; then
			pkgman+=("${command_privilege[@]}" "apk" "info" "-e" "--no-cache")
			command_install_deps+=("${command_privilege[@]}" "apk" "add" "-u" "--no-cache" "--repository=${CDN_URL}")
			command_update_upgrade_os+=("${command_privilege[@]}" "bash" "-c" "apk update --no-cache && apk upgrade --no-cache --repository=${CDN_URL} && apk fix")
			install_simulation+=("${command_privilege[@]}" "apk" "add" "--simulate" "--no-cache")
		fi
	}

	_check_tools_work() {
		local tool="${1}"
		local tool_type="${2}"
		local run_type="${3}"

		if [[ ${tool_type} == "test_tools" ]] && command -v "${tool}" &> /dev/null; then
			if [[ ${run_type} != "silent" ]]; then
				printf "%b\n" " ${unicode_green_circle} ${color_yellow}${1}${color_end}"
			fi
			return 0
		else
			if [[ ${run_type} != "silent" ]]; then
				printf "%b\n" " ${unicode_red_circle} ${color_yellow}${1}${color_end}"
			fi
			return 1
		fi
	}

	_check_dependency_status() {
		local silent="${1:-}"
		local pparam qbt_tt qbt_dd pkg

		filtered_params=()
		for pparam in "$@"; do
			if [[ ${pparam} != "silent" ]]; then
				filtered_params+=("${pparam}")
			fi
		done

		[[ ${silent} != 'silent' ]] && printf '\n%b\n\n' " ${unicode_blue_light_circle} ${text_bold}Checking: ${color_yellow}test${color_end}"

		while IFS= read -r qbt_tt; do
			[[ -n ${qbt_tt} ]] || continue
			if _check_tools_work "${qbt_tt}" "test_tools" "${silent}"; then
				qbt_test_tools["${qbt_tt}"]="true"
			fi
		done < <(printf '%s\n' "${!qbt_test_tools[@]}" | sort)

		# remove packages in the qbt_deps_delete arrays from the qbt_core_deps array

		for qbt_dd in "${!qbt_deps_delete[@]}"; do
			unset "qbt_core_deps[${qbt_dd}]"
		done

		# remove test_tools packages in the qbt_test_tools array from the qbt_core_deps array if available via command -v
		for qbt_tt in "${!qbt_test_tools[@]}"; do
			if [[ ${qbt_test_tools[${qbt_tt}]} == "true" ]]; then
				unset "qbt_core_deps[${qbt_tt}]"
			fi
		done

		[[ ${silent} != 'silent' ]] && printf '\n%b\n\n' " ${unicode_blue_light_circle} ${text_bold}Checking: ${color_magenta}core${color_end}"

		qbt_core_deps_sorted=()

		# This checks over the qbt_core_deps array for the OS specified dependencies to see if they are installed
		local pkg_out
		while IFS= read -r pkg; do
			[[ -n ${pkg} ]] || continue
			if pkg_out="$("${pkgman[@]}" "${pkg}" 2> /dev/null)" && [[ ${os_id} == "alpine" || ${pkg_out} == *"Status: install ok installed"* ]]; then
				[[ ${silent} != 'silent' ]] && printf '%b\n' " ${unicode_green_circle} ${color_magenta}${pkg}${color_end}"
				qbt_core_deps["${pkg}"]="true"
			else
				[[ ${silent} != 'silent' ]] && printf '%b\n' " ${unicode_red_circle} ${color_magenta}${pkg}${color_end}"
				qbt_core_deps_sorted+=("${pkg}")
				qbt_core_deps["${pkg}"]="false"
			fi
		done < <(printf '%s\n' "${!qbt_core_deps[@]}" | sort)
	}

	_privilege_check

	_check_dependency_status "${@}"

	local needs_privs=false pkg_action
	for pkg_action in "${@}"; do
		case "${pkg_action}" in
			update | install_test | install_core | bootstrap_deps)
				needs_privs=true
				break
				;;
			*) ;;
		esac
	done

	if [[ ${qbt_privileges_required["root"]} == "true" || ${qbt_privileges_required["sudo"]} == "true" ]]; then

		if [[ ${qbt_core_deps[*]} =~ "false" ]]; then
			printf '\n%b\n\n' " ${unicode_blue_circle} ${color_blue}Info:${color_end} ${script_full_path}"

			local -a sim_targets=("${!qbt_test_tools[@]}")
			((${#qbt_core_deps_sorted[@]})) && sim_targets+=("${qbt_core_deps_sorted[@]}")
			local sim_ok=true
			"${install_simulation[@]}" "${sim_targets[@]}" &> /dev/null || sim_ok=false

			if [[ ${sim_ok} == false ]]; then
				printf '%b\n' " ${unicode_blue_circle} ${color_blue_light}${script_basename}${color_end} ${color_magenta}update${color_end} ------------ update host - package simulation failed"
			fi

			if [[ ${qbt_test_tools[*]} =~ "false" ]]; then
				printf '%b\n' " ${unicode_blue_circle} ${color_blue_light}${script_basename}${color_end} ${color_yellow}install_test${color_end} ------ installs minimum required tools to run tests"
			fi

			printf '%b\n' " ${unicode_blue_circle} ${color_blue_light}${script_basename}${color_end} ${color_magenta}install_core${color_end} ------ installs required build tools to use script"

			if [[ ${sim_ok} == false ]]; then
				printf '%b\n' " ${unicode_blue_circle} ${color_blue_light}${script_basename}${color_end} ${color_green_light}bootstrap_deps${color_end} ---- ${color_magenta}update${color_end} + ${color_yellow}install_test${color_end} + ${color_magenta}install_core${color_end}"
			else
				printf '%b\n' " ${unicode_blue_circle} ${color_blue_light}${script_basename}${color_end} ${color_green_light}bootstrap_deps${color_end} ---- ${color_yellow}install_test${color_end} + ${color_magenta}install_core${color_end}"
			fi
		fi
	elif [[ ${qbt_core_deps[*]} =~ "false" || ${qbt_test_tools[*]} =~ "false" || ${needs_privs} == true ]]; then
		printf '\n%b\n\n' " ${unicode_red_circle} ${color_yellow}Warning${color_end}: No root or sudo privileges detected. Nothing to do"
		printf '%b\n' " ${unicode_red_circle} ${color_yellow}Warning${color_end}: ${color_magenta}test_tools${color_end} are required to access basic features of the script."
	fi

	if [[ ${qbt_test_tools[*]} =~ "false" ]]; then
		printf '\n%b\n' " ${unicode_red_circle} ${color_yellow}Warning:${color_end} Missing required ${color_magenta}test_tools${color_end}"
	fi

	if [[ ${qbt_core_deps[*]} =~ "false" ]]; then
		printf '\n%b\n' " ${unicode_red_circle} ${color_yellow}Warning:${color_end} Missing required components of ${color_magenta}install_core${color_end}"
	fi

	# Check if user is able to install the dependencies, if yes then do so, if no then exit.
	if [[ ${qbt_privileges_required["root"]} == "true" || ${qbt_privileges_required["sudo"]} == "true" ]]; then
		local did_update=false

		_update_os() {
			printf '\n%b\n\n' " ${unicode_blue_light_circle} ${color_green}Updating${color_end}"
			"${command_update_upgrade_os[@]}" || exit 1
			did_update=true
		}

		_install_tools() {
			local qbt_tt
			local -a sim_check=("${!qbt_test_tools[@]}")
			[[ ${1} == "core" && ${#qbt_core_deps_sorted[@]} -gt 0 ]] && sim_check=("${qbt_core_deps_sorted[@]}")

			# We don't want to run update every time. Only if the installation command cannot work without an update being run first
			if [[ ${did_update} == false ]] && ! "${install_simulation[@]}" "${sim_check[@]}" &> /dev/null; then
				_update_os
			fi

			if [[ ${1} == "test" ]]; then
				printf '\n%b\n\n' " ${unicode_blue_light_circle}${color_green} Installing test dependencies${color_end}"
			elif [[ ${1} == "core" ]]; then
				printf '\n%b\n\n' " ${unicode_blue_light_circle}${color_green} Installing core dependencies${color_end}"
			fi

			if [[ ${1} == "test" ]]; then
				for qbt_tt in "${!qbt_test_tools[@]}"; do
					if [[ ${qbt_tt} != "root" && ${qbt_tt} != "sudo" && ${qbt_test_tools[${qbt_tt}]} == "false" ]]; then
						"${command_install_deps[@]}" "${qbt_tt}" || exit 1
					fi
				done
			fi

			if [[ ${1} == "core" ]] && ((${#qbt_core_deps_sorted[@]})); then
				"${command_install_deps[@]}" "${qbt_core_deps_sorted[@]}" || exit 1
			fi
		}

		local run_bootstrap_deps=false req_core_install=false
		for pkg_action in "${@}"; do
			case "${pkg_action}" in
				update) _update_os ;;
				install_test) _install_tools test ;;
				install_core)
					req_core_install=true
					_install_tools core
					;;
				bootstrap_deps)
					run_bootstrap_deps=true
					req_core_install=true
					;;
				*) ;;
			esac
		done

		# qbt_legacy_mode = qbittorrent-nox-static.sh emulation and will make this script behave like qbittorrent-nox-static.sh where it does not
		# require user interaction to attempt to install dependencies if it has the required privileges
		if [[ ${qbt_legacy_mode} == "yes" && ${qbt_core_deps[*]} =~ "false" ]] || [[ ${run_bootstrap_deps} == true ]]; then
			req_core_install=true
			[[ ${qbt_test_tools[*]} =~ "false" ]] && _install_tools test
			_install_tools core
		fi

		_check_dependency_status silent "${@}"

		if [[ ${req_core_install} == true && ${qbt_core_deps[*]} =~ "false" ]]; then
			printf '\n'
			exit 1
		fi
	elif [[ ${qbt_core_deps[*]} =~ "false" || ${qbt_test_tools[*]} =~ "false" || ${needs_privs} == true ]]; then
		printf '\n%b\n' " ${text_bold}Please request or install the missing core dependencies before using this script${color_end}"
		if ((${#qbt_core_deps_sorted[@]})); then
			if [[ ${os_id} =~ ^(alpine)$ ]]; then
				printf '\n%b\n\n' " ${color_red_light}apk add${color_end} ${qbt_core_deps_sorted[*]}"
			elif [[ ${os_id} =~ ^(debian|ubuntu)$ ]]; then
				printf '\n%b\n\n' " ${color_red_light}apt-get install -y${color_end} ${qbt_core_deps_sorted[*]}"
			fi
		fi
		exit 1
	fi

	if [[ ${qbt_test_tools[*]} =~ "false" ]]; then
		printf '\n'
		exit 1
	fi

	local qbt_mi fp
	for qbt_mi in "${!qbt_modules_install[@]}"; do
		for fp in "${filtered_params[@]}"; do
			if [[ ${fp} == "${qbt_mi}" && ${qbt_core_deps[*]} =~ "false" ]]; then
				printf '\n'
				exit 1
			fi
		done
	done

	if [[ ! ${qbt_core_deps[*]} =~ "false" ]]; then
		printf '\n%b\n' " ${unicode_green_circle}${text_bold} Dependencies: All checks passed, continuing to build${color_end}"
	fi

	declare -ga filtered_check_dependency_args=()
	local arg
	for arg in "${@}"; do
		case "${arg}" in
			debug | update | install_test | install_core | bootstrap | bootstrap_deps) ;;
			*) filtered_check_dependency_args+=("${arg}") ;;
		esac
	done
}
#######################################################################################################################################################
# This is a command test function: _cmd exit 1
#######################################################################################################################################################
_cmd() {
	if ! "${@}"; then
		printf '\n%b%s%b\n\n' " The command: ${color_red_light}" "${*}" "${color_end} failed"
		exit 1
	fi
}
#######################################################################################################################################################
# This is a command test function to test build commands for failure
#######################################################################################################################################################
# shellcheck disable=SC2317,SC2329
_post_command() {
	local command_type="${1:-tested}"
	shift
	local outcome=("${@}")
	if [[ ${outcome[*]} =~ [1-9] ]]; then
		printf '\n%b\n' " ${unicode_red_circle}${color_red} Error:${color_end} The ${command_type} command produced an exit code greater than 0 - Check the logs"
		printf '\n%b\n' " ${unicode_yellow_circle}${color_yellow} Warning:${color_end} Developers can be easily startled or confused by wild issues, if you are seeing this warning and cannot resolve the issue yourself, please open an issue at this repo first:"
		printf '\n%b\n\n' " ${unicode_blue_circle}${color_blue_light} https://github.com/userdocs/qbittorrent-nox-static/issues ${color_end}"
		exit 1
	fi
}
#######################################################################################################################################################
# This function is to test a directory exists before attempting to cd and fail with an exit code if it doesn't.
#######################################################################################################################################################
_pushd() {
	# folder creation handled in _download function
	if ! pushd -- "$@" &> /dev/null; then
		printf '\n%b\n' "This directory does not exist. There is a problem"
		printf '\n%b%s%b\n\n' "${color_red_light}" "${1}" "${color_end}"
		exit 1
	fi
}

_popd() {
	if ! popd &> /dev/null; then
		printf '%b\n' "This directory does not exist. There is a problem"
		exit 1
	fi
}
#######################################################################################################################################################
# This function makes sure the log directory and path required exists for tee
#######################################################################################################################################################
_tee() {
	local target="${!#}"
	if (($# >= 1)) && [[ ${target} != -* ]]; then
		if [[ -L ${target} || (-e ${target} && ! -f ${target} && ${target} != "/dev/null") ]]; then
			printf '\n%b%s%b\n\n' " ${unicode_red_circle} Refusing to write log to unsafe path: " "${target}" "${color_end}" >&2
			return 1
		fi
		[[ ${target} == */* && -n ${target%/*} ]] && mkdir -p -- "${target%/*}"
	fi
	command tee "$@"
}
#######################################################################################################################################################
# error functions
#######################################################################################################################################################
_error_tag() {
	# If arguments are passed, report the specific error and exit
	if [[ -n ${1} ]]; then
		printf '\n%b%s%b\n\n' " ${unicode_red_circle} ${color_red_light}${1}:${color_end} " "${2:-A tag resolved to error_tag}" ""
		exit 1
	fi

	# Otherwise, iterate the github_tag array and report all error_tag entries
	local error_found="no" tag_key

	for tag_key in "${!github_tag[@]}"; do
		if [[ ${github_tag[${tag_key}]} == "error_tag" ]]; then
			printf '\n%b\n' " ${unicode_red_circle} ${color_red_light}${tag_key}:${color_end} tag resolved to error_tag"
			error_found="yes"
		fi
	done

	if [[ ${error_found} == "yes" ]]; then
		printf '\n'
		exit 1
	fi
}
#######################################################################################################################################################
# _curl test download functions - default is no proxy - _curl is a test function and _curl_curl is the command function
#######################################################################################################################################################
_curl_curl() {
	"$(type -P curl)" -sNL4fq --connect-timeout 5 --retry 5 --retry-delay 5 --retry-max-time 25 "${qbt_curl_proxy[@]}" "${@}"
}

_curl() {
	if ! _curl_curl "${@}"; then
		return 1
	fi
}
#######################################################################################################################################################
# git test download functions - default is no proxy - git is a test function and _git_git is the command function
#######################################################################################################################################################
_git_git() {
	"$(type -P git)" "${qbt_git_proxy[@]}" "${@}"
}

_git() {
	local git_test_url=""
	local arg status

	for arg in "${@}"; do
		if [[ ${arg} =~ ^(https|git):// ]]; then
			git_test_url="${arg}"
			break
		fi
	done

	if [[ -z ${git_test_url} ]]; then
		printf '\n%b\n\n' " ${color_yellow}Git: No URL found in arguments${color_end}"
		exit 1
	fi

	if ! _curl -fIL -- "${git_test_url}" &> /dev/null; then
		printf '\n%b\n\n' " ${color_yellow}Git test 1: There is an issue with your proxy settings or network connection${color_end}" >&2
		# A tag lookup runs in a command substitution, where exit only ends the subshell: return error_tag for _error_tag to catch
		if [[ ${2} == '-t' ]]; then
			printf '%s\n' 'error_tag'
			return 0
		fi
		exit 1
	fi

	if [[ ${2} == '-t' ]]; then
		if [[ -z ${3} || ${3} == -* || ${3} == *[*?\[\]\\]* || ${3} =~ [[:space:][:cntrl:]] ]]; then
			printf '%s\n' 'error_tag'
			return 0
		fi
		status="$(
			_git_git ls-remote -qht --refs --exit-code -- "${1}" "refs/heads/${3}" "refs/tags/${3}" &> /dev/null
			printf "%s" "${?}"
		)"
		if [[ ${status} -eq 0 ]]; then
			printf '%s\n' "${3}"
		else
			printf '%s\n' 'error_tag'
		fi
	else
		if ! _git_git "${@}"; then
			printf '\n%b\n\n' " ${color_yellow}Git test 2: There is an issue with your proxy settings or network connection${color_end}"
			exit 1
		fi
	fi
}

_test_git_output() {
	if [[ ${1} == 'error_tag' ]]; then
		printf '\n%b%s%b\n' " ${text_blink}${unicode_red_light_circle}${color_end} ${color_yellow}The provided ${2} tag ${color_red}" "${3}" "${color_end}${color_yellow} is not valid${color_end}"
	fi
}
#######################################################################################################################################################
# Boost URL test function
#######################################################################################################################################################
_boost_url() {
	if [[ -z ${github_tag[boost]} || ${github_tag[boost]} == "error_tag" ]]; then
		boost_url_status="403"
		source_default[boost]="folder"
		return
	fi

	local boost_asset_type="release"
	local boost_archiveio_asset="${github_tag[boost]//[-\.]/_}"

	if [[ ${github_tag[boost]} =~ \.beta ]]; then
		boost_asset_type="beta"
		boost_archiveio_asset="${boost_archiveio_asset/_beta/_b}"
	fi

	local boost_url_array=(
		"https://github.com/boostorg/boost/releases/download/${github_tag[boost]}/${github_tag[boost]}-b2-nodocs.tar.xz"
		"https://archives.boost.io/${boost_asset_type}/${github_tag[boost]#boost-}/source/${boost_archiveio_asset}.tar.gz"
	)

	local url
	for url in "${boost_url_array[@]}"; do
		if _curl -sfLI "${url}" &> /dev/null; then
			boost_url_status="200"
			source_archive_url[boost]="${url}"
			source_default[boost]="file"
			break
		else
			boost_url_status="403"
			source_default[boost]="folder"
		fi
	done
}
#######################################################################################################################################################
# Debug stuff
#######################################################################################################################################################
_debug() {
	if [[ ${script_debug_urls} == "yes" ]]; then
		local github_url_sorted github_tag_sorted app_version_sorted source_archive_url_sorted
		local qbt_workflow_archive_url_sorted qbt_workflow_version_sorted source_default_sorted
		printf '\n%b\n\n' " ${unicode_magenta_circle} ${color_yellow_light}github_url${color_end}"
		while IFS= read -r github_url_sorted; do
			[[ -n ${github_url_sorted} ]] || continue
			printf '%b\n' " ${color_green_light}${github_url_sorted}${color_end}: ${color_blue_light}${github_url[${github_url_sorted}]}${color_end}"
		done < <(printf '%s\n' "${!github_url[@]}" | sort)

		printf '\n%b\n\n' " ${unicode_magenta_circle} ${color_yellow_light}github_tag${color_end}"
		while IFS= read -r github_tag_sorted; do
			[[ -n ${github_tag_sorted} ]] || continue
			printf '%b\n' " ${color_green_light}${github_tag_sorted}${color_end}: ${color_blue_light}${github_tag[${github_tag_sorted}]}${color_end}"
		done < <(printf '%s\n' "${!github_tag[@]}" | sort)

		printf '\n%b\n\n' " ${unicode_magenta_circle} ${color_yellow_light}app_version${color_end}"
		while IFS= read -r app_version_sorted; do
			[[ -n ${app_version_sorted} ]] || continue
			printf '%b\n' " ${color_green_light}${app_version_sorted}${color_end}: ${color_blue_light}${app_version[${app_version_sorted}]}${color_end}"
		done < <(printf '%s\n' "${!app_version[@]}" | sort)

		printf '\n%b\n\n' " ${unicode_magenta_circle} ${color_yellow_light}source_archive_url${color_end}"
		while IFS= read -r source_archive_url_sorted; do
			[[ -n ${source_archive_url_sorted} ]] || continue
			printf '%b\n' " ${color_green_light}${source_archive_url_sorted}${color_end}: ${color_blue_light}${source_archive_url[${source_archive_url_sorted}]}${color_end}"
		done < <(printf '%s\n' "${!source_archive_url[@]}" | sort)

		printf '\n%b\n\n' " ${unicode_magenta_circle} ${color_yellow_light}qbt_workflow_archive_url${color_end}"
		while IFS= read -r qbt_workflow_archive_url_sorted; do
			[[ -n ${qbt_workflow_archive_url_sorted} ]] || continue
			printf '%b\n' " ${color_green_light}${qbt_workflow_archive_url_sorted}${color_end}: ${color_blue_light}${qbt_workflow_archive_url[${qbt_workflow_archive_url_sorted}]}${color_end}"
		done < <(printf '%s\n' "${!qbt_workflow_archive_url[@]}" | sort)

		printf '\n%b\n\n' " ${unicode_magenta_circle} ${color_yellow_light}qbt_workflow_versions${color_end}"
		while IFS= read -r qbt_workflow_version_sorted; do
			[[ -n ${qbt_workflow_version_sorted} ]] || continue
			printf '%b\n' " ${color_green_light}${qbt_workflow_version_sorted}${color_end}: ${color_blue_light}${qbt_workflow_versions[${qbt_workflow_version_sorted}]}${color_end}"
		done < <(printf '%s\n' "${!qbt_workflow_versions[@]}" | sort)

		printf '\n%b\n\n' " ${unicode_magenta_circle} ${color_yellow_light}source_default${color_end}"
		while IFS= read -r source_default_sorted; do
			[[ -n ${source_default_sorted} ]] || continue
			printf '%b\n' " ${color_green_light}${source_default_sorted}${color_end}: ${color_blue_light}${source_default[${source_default_sorted}]}${color_end}"
		done < <(printf '%s\n' "${!source_default[@]}" | sort)

		printf '\n%b\n' " ${unicode_magenta_circle} ${color_yellow_light}Tests${color_end}"
		printf '\n%b\n' " ${color_green_light}boost_url_status:${color_end} ${color_blue_light}${boost_url_status}${color_end}"
		printf '%b\n' " ${color_green_light}test_url_status:${color_end} ${color_blue_light}${test_url_status}${color_end}"

		printf '\n'
		exit
	fi
}
#######################################################################################################################################################
# This function sets some compiler flags globally - b2 settings are set in the ~/user-config.jam  set in the _installation_modules function
#######################################################################################################################################################
# Define common flag sets - hardening is prioritized over performance.
# https://best.openssf.org/Compiler-Hardening-Guides/Compiler-Options-Hardening-Guide-for-C-and-C++.html#tldr-what-compiler-options-should-i-use
_custom_flags() {

	# Part 2: Dynamic tests to change settings based on the use of qmake,cmake,strip and debug
	if [[ ${qbt_build_debug} == "yes" ]]; then
		# Debug builds always get priority
		qbt_strip_qmake='-nostrip'
		qbt_strip_flags='-g'
		qbt_optimise_gcc="-Og -g" # https://gcc.gnu.org/onlinedocs/gcc/Optimize-Options.html#index-Og
		qbt_optimise_linker="-Wl,-O0"
	elif [[ ${qbt_optimise_strip} == "yes" ]]; then
		# Only strip if not debugging
		qbt_strip_qmake='strip'
		qbt_strip_flags='-s'
		qbt_optimise_gcc="-O3"
		qbt_optimise_linker="-Wl,-O1"
	else
		# defaults if both are set to no
		qbt_strip_qmake='-nostrip'
		qbt_strip_flags=''
		qbt_optimise_gcc="-Og -g" # https://gcc.gnu.org/onlinedocs/gcc/Optimize-Options.html#index-Og
		qbt_optimise_linker="-Wl,-O0"
	fi

	# Compiler optimization flags (for CFLAGS/CXXFLAGS)
	qbt_optimization_flags="${qbt_optimise_gcc} -pipe -fdata-sections -ffunction-sections -fPIC"
	# Preprocessor only flags - _FORTIFY_SOURCE=3 has been in the GNU C Library (glibc) since version 2.34
	qbt_preprocessor_flags="-U_FORTIFY_SOURCE -D_GLIBCXX_ASSERTIONS"

	# If Alpine add it since it does not break anything.
	if [[ ${os_id} =~ ^(alpine)$ ]]; then
		qbt_preprocessor_flags+=" -D_FORTIFY_SOURCE=3"
	fi

	# Glibc 2.41 changed -D_FORTIFY_SOURCE to be internal. Having it breaks the build.
	if [[ ${os_id} =~ ^(debian|ubuntu)$ ]]; then
		# if os is debian based then check glibc version is less than 2.41 to add the flag
		if [[ "$(_semantic_version "${app_version[glibc]}")" -lt "$(_semantic_version "2.41")" ]]; then
			qbt_preprocessor_flags+=" -D_FORTIFY_SOURCE=3"
		fi
	fi

	# Security flags for compiler
	qbt_security_flags="-fstack-clash-protection -fstack-protector-strong -fno-delete-null-pointer-checks -fno-strict-overflow -fno-strict-aliasing -ftrivial-auto-var-init=zero -fexceptions"
	# glibc early startup (ld.so, static PIE) cannot be built with -fno-plt (unrelocated GOT calls; see glibc bug #33261)
	if [[ ${app_name} != "glibc" ]]; then
		qbt_security_flags+=" -fno-plt"
	fi
	# Warning control
	qbt_warning_flags="-w"
	# Linker specific flags
	qbt_linker_flags="${qbt_optimise_linker},--as-needed,--sort-common,-z,nodlopen,-z,noexecstack,-z,now,-z,relro,--no-copy-dt-needed-entries,--build-id"

	#######################################################################################################################################################
	# GCC and CHOST info start
	#######################################################################################################################################################

	local qbt_optimise_march="" gcc_version="0"
	local -a gcc_command

	if [[ ${app_name} =~ _host_deps ]]; then
		gcc_command=("/usr/bin/gcc")
	elif [[ -n ${qbt_cross_host} ]]; then
		# If a valid multiarch target is set qbt_cross_host will not be null and will provide the correct triple for the host platform alpine/debian via the _multi_arch function
		gcc_command=("${qbt_cross_tool_dir:+${qbt_cross_tool_dir}/}${qbt_cross_host}-gcc")
	else
		# else just use the one in the path. Which will also work for native hosts and qbt-mcm docker images.
		gcc_command=("gcc")
	fi

	if "${gcc_command[@]}" -dumpspecs &> /dev/null; then
		gcc_version="$("${gcc_command[@]}" -dumpversion 2> /dev/null)"
		gcc_version="${gcc_version%%.*}"
	fi

	[[ ${gcc_version} =~ ^[0-9]+$ ]] || gcc_version="0"

	# Defaults - if no qbt_cross_host use defaults in path
	export CHOST=""
	export CC="gcc"
	export AR="ar"
	export NM="nm"
	export RANLIB="ranlib"
	export CXX="g++"

	# Defaults - if qbt_cross_host is set then use qbt_cross_host
	if [[ -n ${qbt_cross_host} ]]; then
		export CHOST="${qbt_cross_host}"
		export CC="${qbt_cross_tool_dir}/${qbt_cross_host}-gcc"
		export AR="${qbt_cross_tool_dir}/${qbt_cross_host}-ar"
		export NM="${qbt_cross_tool_dir}/${qbt_cross_host}-nm"
		export RANLIB="${qbt_cross_tool_dir}/${qbt_cross_host}-ranlib"
		export CXX="${qbt_cross_tool_dir}/${qbt_cross_host}-g++"
	fi

	# If cross compiling (qbt_cross_host is set) without qemu make sure the _host_deps modules use host gcc to build native build deps for icu/qtbase cross building
	if [[ ${app_name} =~ "_host_deps" ]]; then
		export CHOST=""
		export CC="/usr/bin/gcc"
		export AR="/usr/bin/ar"
		export NM="/usr/bin/nm"
		export RANLIB="/usr/bin/ranlib"
		export CXX="/usr/bin/g++"
	fi

	#######################################################################################################################################################
	# GCC and CHOST info end
	#######################################################################################################################################################

	if [[ ${gcc_version} -ge 13 ]]; then
		qbt_security_flags+=" -fstrict-flex-arrays=3"
	fi

	if [[ ${os_arch} =~ ^(amd64|x86_64)$ && ${qbt_cross_name} == "default" ]]; then
		qbt_security_flags+=" -fcf-protection=full"
	fi

	if [[ ${os_arch} =~ ^(arm64|aarch64)$ && ${qbt_cross_name} == "default" ]]; then
		qbt_security_flags+=" -mbranch-protection=standard"
	fi

	if [[ ${qbt_use_lto} == "yes" && ! ${app_name} =~ ^(glibc|openssl)$ ]]; then
		qbt_optimization_flags+=" -flto=auto -fno-fat-lto-objects"
		qbt_linker_flags+=" -flto -fuse-linker-plugin"

		# Use GCC wrappers for LTO (host wrappers for _host_deps)
		if [[ ${app_name} =~ _host_deps ]]; then
			export AR="/usr/bin/gcc-ar"
			export NM="/usr/bin/gcc-nm"
			export RANLIB="/usr/bin/gcc-ranlib"
		elif [[ -n ${qbt_cross_host} ]]; then
			export AR="${qbt_cross_tool_dir}/${qbt_cross_host}-gcc-ar"
			export NM="${qbt_cross_tool_dir}/${qbt_cross_host}-gcc-nm"
			export RANLIB="${qbt_cross_tool_dir}/${qbt_cross_host}-gcc-ranlib"
		else
			export AR="gcc-ar"
			export NM="gcc-nm"
			export RANLIB="gcc-ranlib"
		fi
	fi

	# include headers and library search path (isolate *_host_deps from target install dirs)
	local target_include_dir="${include_dir}" target_lib_dir="${lib_dir}"
	if [[ ${app_name} =~ _host_deps$ ]]; then
		target_include_dir="${qbt_host_deps_path}/include"
		target_lib_dir="${qbt_host_deps_path}/lib"
	fi

	if [[ ${os_id} =~ ^(alpine)$ ]]; then
		qbt_include_headers="-isystem /usr/include/fortify -I${target_include_dir}"
	else
		qbt_include_headers="-I${target_include_dir}"
	fi

	# if qbt_optimise=yes then set -march=native for non cross builds - see --o | --optimise
	if [[ ${qbt_optimise} == "yes" && ${qbt_cross_name} == "default" ]]; then
		qbt_optimise_march="-march=native"
	fi

	# Static linking specific
	qbt_crt_dir=""
	if [[ ${qbt_static_ish} == "yes" ]]; then
		qbt_static_flags=""
	else
		qbt_static_flags="-static --static"
		if [[ ${os_id} =~ ^(debian|ubuntu)$ && ! ${app_name} =~ ^(glibc|.*_host_deps)$ ]]; then
			qbt_crt_dir="-B${lib_dir}"
		fi
	fi

	# Mold linker - set -fuse-ld=mold when qbt_linker_mold=yes
	if [[ ${qbt_linker_mold} == "yes" ]]; then
		qbt_mold_flag="-fuse-ld=mold"
	else
		qbt_mold_flag=""
	fi

	# If you set and export your own flags in the env that the script is run, they will be appended to the defaults
	# This is done via these checks and the flags are set in the _custom_flags_set function and it avoids duplication
	[[ -z ${qbt_cflags_consumed} ]] && qbt_cflags="${CFLAGS}" qbt_cflags_consumed="yes"
	[[ -z ${qbt_cxxflags_consumed} ]] && qbt_cxxflags="${CXXFLAGS}" qbt_cxxflags_consumed="yes"
	[[ -z ${qbt_cppflags_consumed} ]] && qbt_cppflags="${CPPFLAGS}" qbt_cppflags_consumed="yes"
	[[ -z ${qbt_ldflags_consumed} ]] && qbt_ldflags="${LDFLAGS}" qbt_ldflags_consumed="yes"

	_custom_flags_set() {
		CFLAGS="${qbt_include_headers} ${qbt_optimization_flags} ${qbt_security_flags} -pthread ${qbt_crt_dir:+${qbt_crt_dir} }${qbt_static_flags} ${qbt_optimise_march} ${qbt_cflags:-}"
		CXXFLAGS="${qbt_include_headers} ${qbt_optimization_flags} ${qbt_security_flags} ${qbt_warning_flags} -std=c++${qbt_standard} -pthread ${qbt_crt_dir:+${qbt_crt_dir} }${qbt_static_flags} ${qbt_optimise_march} ${qbt_cxxflags:-}"
		CPPFLAGS="${qbt_include_headers} ${qbt_preprocessor_flags} ${qbt_warning_flags} ${qbt_cppflags:-}"

		# Only set linker flags for final executables, not for libraries
		if [[ ${app_name} =~ ^(icu|boost|qtbase|qbittorrent)$ ]]; then
			LDFLAGS="${qbt_crt_dir:+${qbt_crt_dir} }-L${target_lib_dir} ${qbt_strip_flags} -pthread ${qbt_optimise_march} ${qbt_static_flags} ${qbt_linker_flags} ${qbt_mold_flag} ${qbt_ldflags:-}"
		else
			LDFLAGS="${qbt_crt_dir:+${qbt_crt_dir} }-L${target_lib_dir} ${qbt_strip_flags} -pthread ${qbt_optimise_march} ${qbt_mold_flag} ${qbt_ldflags:-}"
		fi

		# Export compilation flags for build tools
		export CFLAGS CXXFLAGS CPPFLAGS LDFLAGS
	}

	_custom_flags_reset() {
		CFLAGS="${qbt_optimization_flags} ${qbt_security_flags} ${qbt_optimise_march} ${qbt_cflags:-}"
		CXXFLAGS="${qbt_optimization_flags} ${qbt_security_flags} ${qbt_warning_flags} -std=c++${qbt_standard} ${qbt_optimise_march} ${qbt_cxxflags:-}"
		CPPFLAGS="${qbt_preprocessor_flags} ${qbt_warning_flags} ${qbt_cppflags:-}"
		LDFLAGS="${qbt_ldflags:-}"

		# Export compilation flags for build tools
		export CFLAGS CXXFLAGS CPPFLAGS LDFLAGS
	}

	if [[ ${app_name} =~ ^(glibc)$ ]]; then
		_custom_flags_reset
	else
		_custom_flags_set
	fi

	if [[ ${qbt_build_tool} == "qmake" && ${app_name} =~ ^(boost)$ ]]; then
		if [[ ${qbt_cross_name} == "default" ]]; then
			printf '%s\n' "using gcc : : g++ : <cflags>\"${CFLAGS}\" <cxxflags>\"${CXXFLAGS}\" <linkflags>\"${LDFLAGS}\" ;" > "${HOME}/user-config.jam"
			printf '%s\n' "using python : ${python_short_version} : /usr/bin/python${python_short_version} : /usr/include/python${python_short_version} : /usr/lib/python${python_short_version} ;" >> "${HOME}/user-config.jam"
		else
			printf '%s\n' "using gcc : ${qbt_cross_boost#gcc-} : ${qbt_cross_host}-g++ : <cflags>\"${CFLAGS}\" <cxxflags>\"${CXXFLAGS}\" <linkflags>\"${LDFLAGS}\" ;" > "${HOME}/user-config.jam"
			printf '%s\n' "using python : ${python_short_version} : /usr/bin/python${python_short_version} : /usr/include/python${python_short_version} : /usr/lib/python${python_short_version} ;" >> "${HOME}/user-config.jam"
		fi
	fi
}
#######################################################################################################################################################
# This function installs a completed static build of qbittorrent-nox to the /usr/local/bin for root or ${HOME}/bin for non root
#######################################################################################################################################################
_install_qbittorrent() {
	local src_bin="${qbt_install_dir}/completed/qbittorrent-nox"
	if [[ -f ${src_bin} ]]; then
		local method local_path install_dir target_bin run_cmd custom_dir
		local -a mkdir_command install_command chmod_command

		case "$2" in
			root)
				method="${2}"
				install_dir="/usr/local/bin"
				mkdir_command=("${command_privilege[@]}" "mkdir" "-p" "--" "${install_dir}")
				install_command=("${command_privilege[@]}" "cp" "-f" "--" "${src_bin}" "${install_dir}")
				chmod_command=("${command_privilege[@]}" "chmod" "+x" "--" "${install_dir}/qbittorrent-nox")
				;;
			custom)
				method="${2}"
				if [[ -z ${3} ]]; then
					printf '\n%b\n\n' " ${unicode_red_circle} Provide a path as the third argument${color_end}"
					exit 1
				fi
				custom_dir="${3}"
				[[ ${custom_dir} =~ ^~(/|$) ]] && custom_dir="${custom_dir/#\~/${LOCAL_USER_HOME}}"
				while [[ ${custom_dir} != "/" && ${custom_dir} == */ ]]; do
					custom_dir="${custom_dir%/}"
				done
				if ! _validate_path "${custom_dir}" "dir"; then
					printf '\n%b%s%b\n\n' " ${unicode_red_circle} Invalid install directory path: ${color_cyan_light}" "${custom_dir}" "${color_end}"
					exit 1
				fi
				install_dir="${custom_dir}"

				local resolved_custom_dir resolved_user_home=""
				resolved_custom_dir="$(_resolve_path "${custom_dir}")"
				[[ -n ${LOCAL_USER_HOME} ]] && resolved_user_home="$(_resolve_path "${LOCAL_USER_HOME}")"

				# Only use elevated privileges for absolute system-wide custom paths outside user home. Relative paths stay owned by the local user.
				if [[ ${custom_dir} =~ ^/ ]] && { [[ -z ${resolved_user_home} || ${resolved_user_home} == "/" ]] || [[ ${resolved_custom_dir} != "${resolved_user_home}" && ${resolved_custom_dir} != "${resolved_user_home}/"* ]]; }; then
					mkdir_command=("${command_privilege[@]}" "mkdir" "-p" "--" "${custom_dir}")
					install_command=("${command_privilege[@]}" "cp" "-f" "--" "${src_bin}" "${custom_dir}")
					chmod_command=("${command_privilege[@]}" "chmod" "+x" "--" "${custom_dir}/qbittorrent-nox")
				else
					mkdir_command=("mkdir" "-p" "--" "${custom_dir}")
					install_command=("cp" "-f" "--" "${src_bin}" "${custom_dir}")
					chmod_command=("chmod" "+x" "--" "${custom_dir}/qbittorrent-nox")
				fi
				;;
			*)
				method="local"
				install_dir="${LOCAL_USER_HOME}/bin"
				mkdir_command=("mkdir" "-p" "--" "${LOCAL_USER_HOME}/bin")
				install_command=("cp" "-f" "--" "${src_bin}" "${LOCAL_USER_HOME}/bin")
				chmod_command=("chmod" "+x" "--" "${LOCAL_USER_HOME}/bin/qbittorrent-nox")
				;;
		esac

		# Normalize (remove trailing slash) and refuse a symlinked target: cp -f would write through it, as root when privileged
		install_dir="${install_dir%/}"
		target_bin="${install_dir}/qbittorrent-nox"
		if [[ -L ${target_bin} || (-e ${target_bin} && ! -f ${target_bin}) ]]; then
			printf '\n%b%s%b\n\n' " ${unicode_red_circle} Refusing to overwrite unsafe install target: ${color_cyan_light}" "${target_bin}" "${color_end}" >&2
			exit 1
		fi

		"${mkdir_command[@]}" || exit 1
		"${install_command[@]}" || exit 1
		"${chmod_command[@]}" || exit 1

		printf '\n%b\n' " ${unicode_blue_light_circle} qbittorrent-nox has been installed!${color_end}"

		printf '\n%b\n' " ${unicode_yellow_light_circle} Installed using method: ${color_cyan}${method}${color_end}"
		printf '\n%b\n' " ${unicode_yellow_light_circle} Installed using command: ${color_cyan}${install_command[*]}${color_end}"

		printf '\n%b\n' " Run it using this command:"

		# Determine the local user's PATH for checking (prefer preserved paths if available)
		local_path="${qbt_local_paths:-${PATH}}"

		# If install_dir is in PATH, we can run by name; otherwise, show the full path
		if [[ ":${local_path}:" == *":${install_dir}:"* ]]; then
			run_cmd="qbittorrent-nox"
		else
			run_cmd="${target_bin}"
		fi

		printf '\n%b\n\n' " ${color_green}${run_cmd}${color_end}"
		exit
	else
		printf '\n%b\n\n' " ${unicode_red_circle} qbittorrent-nox has not been built to the defined install directory:"
		printf '\n%b\n' "${color_green}${qbt_install_dir_short}/completed${color_end}"
		printf '\n%b\n\n' "Please build it using the script first then install"
		exit 1
	fi
}
#######################################################################################################################################################
# URL test for normal use and proxy use - make sure we can reach github.com before processing the URL functions
#######################################################################################################################################################
_test_url() {
	test_url_status="$(_curl -o /dev/null --head --write-out '%{http_code}' "https://github.com")"
	if [[ ${test_url_status} -eq "200" ]]; then
		printf '\n%b\n' " ${unicode_green_circle} Test URL = ${color_green}passed${color_end}"
	else
		printf '\n%b\n\n' " ${unicode_red_circle} ${color_yellow}Test URL failed:${color_end} ${color_yellow_light}There could be an issue with your proxy settings or network connection${color_end}"
		exit 1
	fi
}
#######################################################################################################################################################
# The _qbt_host_deps function will pull in a statically (musl) prebuilt dependency package to allow cross building qt6 without needing qemu.
# It will install a qt6 host platform prebuilt version for native tooling used during the cmake cross build of qt6.
# This mostly solves the issue of using containers in Github workflows where you cannot modify the host image before the container is deployed.
#
# Since the package is synced to the workflow file releases it can also be used to speed up building as it fulfills dependency requirements.
# qbt_host_deps_build: build against these deps to speed up the cross building process. Otherwise
# qbt_host_deps: all modules required for qtbase/qttools so you only need to build boost/libtorrent/qbittorrent
#######################################################################################################################################################
_qbt_host_deps() {
	if [[ ${qbt_host_deps} == "yes" && ${qbt_cross_name} != "default" ]]; then
		local host_arch qbt_host_deps_name qbt_host_deps_url
		if [[ ${os_arch} =~ ^(amd64|x86_64)$ ]]; then
			host_arch="x86_64"
		elif [[ ${os_arch} =~ ^(arm64|aarch64)$ ]]; then
			host_arch="aarch64"
		else
			printf '\n%b\n' " ${unicode_red_circle} Unsupported host architecture for prebuilt dependencies."
			printf '%b\n\n' " ${unicode_red_circle} Only x86_64 or aarch64 hosts supported for cross-building"
			exit 1
		fi

		if [[ ${qbt_skip_icu} == "yes" ]]; then
			qbt_host_deps_name="${host_arch}-host-deps"
		else
			qbt_host_deps_name="${host_arch}-icu-host-deps"
		fi
		qbt_host_deps_url="https://github.com/${qbt_host_deps_repo}/releases/latest/download/${qbt_host_deps_name}.tar.xz"

		source_default["${qbt_host_deps_name}"]="file"
		source_archive_url["${qbt_host_deps_name}"]="${qbt_host_deps_url}"
		qbt_workflow_archive_url["${qbt_host_deps_name}"]="${qbt_host_deps_url}"
		qbt_workflow_override["${qbt_host_deps_name}"]="no"
		local sub_dir=""
		_download "${qbt_host_deps_name}"
		cd "${qbt_working_dir}" || exit 1
		dirs -c
	fi
}
#######################################################################################################################################################
# This function sets the build and installation directory. If the argument -b is used to set a build directory that directory is set and used.
# If nothing is specified or the switch is not used it defaults to the hard-coded path relative to the current working directory - qbt-build
#######################################################################################################################################################
_set_build_directory() {
	LOCAL_USER_HOME="${LOCAL_USER_HOME:-${HOME}}" # Preserve the local user's home dir before containing HOME to the build dir.
	qbt_local_paths="${qbt_local_paths:-${PATH}}"

	if [[ -n ${qbt_build_dir} ]]; then
		if [[ ${qbt_build_dir} =~ ^/ ]]; then
			qbt_install_dir="${qbt_build_dir}"
			qbt_install_dir_short="$(_short_path "${qbt_install_dir}" "${LOCAL_USER_HOME}")"
		else
			qbt_install_dir="${qbt_working_dir}/${qbt_build_dir}"
			qbt_install_dir_short="${qbt_working_dir_short}/${qbt_build_dir}"
		fi
	fi

	# Set lib and include directory paths based on install path.
	include_dir="${qbt_install_dir}/include"
	lib_dir="${qbt_install_dir}/lib"

	# Define some build specific variables
	HOME="${qbt_install_dir}"
	PATH="${qbt_install_dir}/bin${qbt_local_paths:+:${qbt_local_paths}}"
	PKG_CONFIG_PATH="${lib_dir}/pkgconfig"

	# Explicitly export variables needed by child processes
	export HOME PATH PKG_CONFIG_PATH
}
#######################################################################################################################################################
# This function is where we set your URL and github tag info that we use with other functions.
#######################################################################################################################################################
_set_module_urls() {
	# Update check url for the _script_version function
	script_url="https://raw.githubusercontent.com/userdocs/qbittorrent-nox-static/master/qbt-nox-static.bash"
	[[ ${script_basename} == "qbittorrent-nox-static.sh" ]] && script_url="${script_url%/*}/qbittorrent-nox-static.sh"

	# Only fetch dependency-version.json when workflow files are actually being used
	if [[ ${qbt_workflow_files} == "yes" ]]; then
		local qbt_workflow_json_url="https://github.com/userdocs/qbt-workflow-files/releases/latest/download/dependency-version.json"
		local qbt_workflow_json_content
		qbt_workflow_json_content="$(_curl "${qbt_workflow_json_url}")"

		if [[ -n ${qbt_workflow_json_content} ]]; then
			local key value
			if command -v jq > /dev/null 2>&1; then
				if printf '%s' "${qbt_workflow_json_content}" | jq -e 'type == "object"' > /dev/null 2>&1; then
					while IFS='=' read -r key value; do
						[[ -n ${key} ]] && qbt_workflow_versions["${key}"]="${value}"
					done < <(printf '%s' "${qbt_workflow_json_content}" | jq -r 'to_entries | .[] | "\(.key)=\(.value)"' 2> /dev/null)
				fi
			else
				while IFS=':' read -r key value; do
					key="${key//[[:space:]\"]/}"
					value="${value//[[:space:]\",]/}"
					[[ -n ${key} && -n ${value} ]] && qbt_workflow_versions["${key}"]="${value}"
				done < <(printf '%s' "${qbt_workflow_json_content}" | sed -rn 's|.*"([^"]+)"[[:space:]]*:[[:space:]]*"([^"]+)".*|\1:\2|p')
			fi
		fi

		# Manual mappings for complex keys or script-internal naming
		local zlib_key="${qbt_zlib_type/-/_}"
		local qt_key="qt${qbt_qt_version%%.*}"
		local lt_key="libtorrent_${qbt_libtorrent_version//./_}"

		qbt_workflow_versions["zlib"]="${qbt_workflow_versions[${zlib_key}]}"
		qbt_workflow_versions["qtbase"]="${qbt_workflow_versions[${qt_key}]}"
		qbt_workflow_versions["qttools"]="${qbt_workflow_versions[${qt_key}]}"
		qbt_workflow_versions["libtorrent"]="${qbt_workflow_versions[${lt_key}]}"
	fi

	#######################################################################################################################################################
	# Configure the github_url associative array for all the applications this script uses and we call them as ${github_url[app_name]}
	#######################################################################################################################################################
	if [[ ${os_id} =~ ^(debian|ubuntu)$ ]]; then
		github_url[glibc]="https://sourceware.org/git/glibc.git"
	fi

	if [[ ${qbt_zlib_type} == "zlib" ]]; then
		github_url[zlib]="https://github.com/madler/zlib.git"
	elif [[ ${qbt_zlib_type} == "zlib-ng" ]]; then
		github_url[zlib]="https://github.com/zlib-ng/zlib-ng.git"
	fi

	github_url[iconv]="https://https.git.savannah.gnu.org/git/libiconv.git"
	github_url[icu]="https://github.com/unicode-org/icu.git"
	github_url[double_conversion]="https://github.com/google/double-conversion.git"
	github_url[openssl]="https://github.com/openssl/openssl.git"
	github_url[boost]="https://github.com/boostorg/boost.git"
	github_url[libtorrent]="https://github.com/arvidn/libtorrent.git"
	github_url[qtbase]="https://github.com/qt/qtbase.git"
	github_url[qttools]="https://github.com/qt/qttools.git"
	github_url[qbittorrent]="https://github.com/qbittorrent/qBittorrent.git"
	#######################################################################################################################################################
	# Configure the github_tag associative array for all the applications this script uses and we call them as ${github_tag[app_name]}
	# When workflow files are active and no override is set, pin the tag from qbt_workflow_versions instead of querying git.
	#######################################################################################################################################################
	# Initialize override flags to "no" — users can set any to "yes" to force upstream git discovery for that dep.
	if [[ ${os_id} =~ ^(debian|ubuntu)$ ]]; then qbt_workflow_override[glibc]="no"; fi
	qbt_workflow_override[zlib]="no"
	qbt_workflow_override[iconv]="no"
	qbt_workflow_override[icu]="no"
	qbt_workflow_override[double_conversion]="no"
	qbt_workflow_override[openssl]="no"
	qbt_workflow_override[boost]="no"
	qbt_workflow_override[libtorrent]="no"
	qbt_workflow_override[qtbase]="no"
	qbt_workflow_override[qttools]="no"
	qbt_workflow_override[qbittorrent]="no"

	_wf_use() { [[ ${qbt_workflow_files} == "yes" && ${qbt_workflow_override[${1}]} == "no" && -n ${qbt_workflow_versions[${1}]} ]]; }

	if [[ ${os_id} =~ ^(debian|ubuntu)$ ]]; then
		_wf_use glibc && github_tag[glibc]="glibc-${qbt_workflow_versions[glibc]}" || github_tag[glibc]="$(_git_git ls-remote -q -t --refs "${github_url[glibc]}" | awk '/glibc-/{sub("refs/tags/", "");sub("(.*)(cvs|fedora)(.*)", ""); if($2 ~ /^glibc-[0-9]+\.[0-9]+$/) print $2 }' | awk '!/^$/' | sort -rV | head -n1)"
	fi

	if [[ ${qbt_zlib_type} == "zlib" ]]; then
		_wf_use zlib && github_tag[zlib]="v${qbt_workflow_versions[zlib]}" || github_tag[zlib]="$(_git_git ls-remote -q -t --refs "${github_url[zlib]}" | awk '{sub("refs/tags/", ""); if (tolower($2) ~ /-(rc|alpha|beta)/) next; sub("-[^0-9].*", "", $2); print $2}' | awk '!/^$/ && !/rc/ && /^v[0-9]+([.][0-9]+)+$/' | sort -rV | head -n1)"
	elif [[ ${qbt_zlib_type} == "zlib-ng" ]]; then
		_wf_use zlib && github_tag[zlib]="${qbt_workflow_versions[zlib]}" || github_tag[zlib]="develop"
	fi

	_wf_use iconv && github_tag[iconv]="v${qbt_workflow_versions[iconv]}" || github_tag[iconv]="$(_git_git ls-remote -q -t --refs "${github_url[iconv]}" | awk '{sub("refs/tags/", "");sub("(.*)(-[^0-9].*)(.*)", ""); print $2 }' | awk '!/^$/' | sort -rV | head -n 1)"
	_wf_use icu && github_tag[icu]="release-${qbt_workflow_versions[icu]}" || github_tag[icu]="$(_git_git ls-remote -q -t --refs "${github_url[icu]}" | awk '/\/release-/{sub("refs/tags/", ""); if (tolower($2) ~ /-(rc|alpha|beta)/) next; sub("-[^0-9].*", "", $2); print $2}' | awk '!/^$/ && !/rc/ && /^release-[0-9]+[-.]?[0-9]+[-.]?[0-9]*$/' | sort -rV | head -n 1)"
	_wf_use double_conversion && github_tag[double_conversion]="v${qbt_workflow_versions[double_conversion]}" || github_tag[double_conversion]="$(_git_git ls-remote -q -t --refs "${github_url[double_conversion]}" | awk '/v/{sub("refs/tags/", "");sub("(.*)(rc|alpha|beta)(.*)", ""); print $2 }' | awk '!/^$/' | sort -rV | head -n 1)"
	_wf_use openssl && github_tag[openssl]="openssl-${qbt_workflow_versions[openssl]}" || github_tag[openssl]="$(_git_git ls-remote -q -t --refs "${github_url[openssl]}" | awk '/openssl/{sub("refs/tags/", "");sub("(.*)(rc|alpha|beta)(.*)", ""); print $2 }' | awk '!/^$/' | sort -rV | head -n1)"
	_wf_use boost && github_tag[boost]="boost-${qbt_workflow_versions[boost]}" || github_tag[boost]="$(_git_git ls-remote -q -t --refs "${github_url[boost]}" | awk '{sub("refs/tags/", "");sub("(.*)(rc|alpha|beta|-bgl)(.*)", ""); print $2 }' | awk '!/^$/' | sort -rV | head -n 1)"
	_wf_use libtorrent && github_tag[libtorrent]="v${qbt_workflow_versions[libtorrent]}" || github_tag[libtorrent]="$(_git_git ls-remote -q -t --refs "${github_url[libtorrent]}" | awk -v prefix="refs/tags/v${qbt_libtorrent_version}" 'index($2, prefix) == 1 { c = substr($2, length(prefix) + 1, 1); if (c == "." || c == "-" || c == "") { sub("refs/tags/", "", $2); sub("(.*)(-[^0-9].*)(.*)", "", $2); if ($2 != "") print $2 } }' | sort -rV | head -n 1)"
	[[ -z ${github_tag[libtorrent]} ]] && github_tag[libtorrent]="$(_git_git ls-remote -q -t --refs "${github_url[libtorrent]}" | awk -v prefix="refs/tags/v${qbt_libtorrent_version}" 'index($2, prefix) == 1 { c = substr($2, length(prefix) + 1, 1); if (c == "." || c == "-" || c == "") { sub("refs/tags/", "", $2); if ($2 != "") print $2 } }' | sort -rV | head -n 1)"
	_wf_use qtbase && github_tag[qtbase]="v${qbt_workflow_versions[qtbase]}" || github_tag[qtbase]="$(_git_git ls-remote -q -t --refs "${github_url[qtbase]}" | awk -v prefix="refs/tags/v${qbt_qt_version}" 'index($2, prefix) == 1 && !/-alpha|-beta|-rc/ { c = substr($2, length(prefix) + 1, 1); if (c == "." || c == "-" || c == "") { sub("refs/tags/", "", $2); print $2 } }' | sort -rV | head -n 1)"
	_wf_use qttools && github_tag[qttools]="v${qbt_workflow_versions[qttools]}" || github_tag[qttools]="$(_git_git ls-remote -q -t --refs "${github_url[qttools]}" | awk -v prefix="refs/tags/v${qbt_qt_version}" 'index($2, prefix) == 1 && !/-alpha|-beta|-rc/ { c = substr($2, length(prefix) + 1, 1); if (c == "." || c == "-" || c == "") { sub("refs/tags/", "", $2); print $2 } }' | sort -rV | head -n 1)"
	_wf_use qbittorrent && github_tag[qbittorrent]="release-${qbt_workflow_versions[qbittorrent]}" || github_tag[qbittorrent]="$(_git_git ls-remote -q -t --refs "${github_url[qbittorrent]}" | awk '{sub("refs/tags/", "");sub("(.*)(-[^0-9].*|rc|alpha|beta)(.*)", ""); print $2 }' | awk '!/^$/' | sort -rV | head -n 1)"

	#######################################################################################################################################################
	# Configure the app_version associative array for all the applications this script uses and we call them as ${app_version[app_name]}
	#######################################################################################################################################################
	if [[ ${os_id} =~ ^(debian|ubuntu)$ ]]; then
		app_version[glibc]="${github_tag[glibc]#glibc-}"
	fi

	if [[ ${qbt_zlib_type} == "zlib" ]]; then
		app_version[zlib]="${github_tag[zlib]#v}"
	elif [[ ${qbt_zlib_type} == "zlib-ng" ]]; then
		app_version[zlib]="$(_curl "https://raw.githubusercontent.com/zlib-ng/zlib-ng/${github_tag[zlib]}/zlib.h.in" | sed -rn 's|#define ZLIB_VERSION "(.*)"|\1|p')"
		app_version[zlib]="${app_version[zlib]//.zlib-ng/}"
		[[ -z ${app_version[zlib]} ]] && app_version[zlib]="${github_tag[zlib]#v}"
	fi

	app_version[iconv]="${github_tag[iconv]#v}"
	app_version[icu]="${github_tag[icu]#release-}"
	app_version[double_conversion]="${github_tag[double_conversion]#v}"
	app_version[openssl]="${github_tag[openssl]#openssl-}"
	app_version[boost]="${github_tag[boost]#boost-}"
	app_version[libtorrent]="${github_tag[libtorrent]#v}"
	app_version[qtbase]="${github_tag[qtbase]#v}"
	app_version[qtbase]="${app_version[qtbase]//-lts-lgpl/}"
	app_version[qttools]="${github_tag[qttools]#v}"
	app_version[qttools]="${app_version[qttools]//-lts-lgpl/}"
	app_version[qbittorrent]="${github_tag[qbittorrent]#release-}"
	#######################################################################################################################################################
	# Configure the source_archive_url associative array for all the applications this script uses and we call them as ${source_archive_url[app_name]}
	#######################################################################################################################################################
	if [[ ${os_id} =~ ^(debian|ubuntu)$ ]]; then
		source_archive_url[glibc]="https://ftpmirror.gnu.org/gnu/libc/${github_tag[glibc]}.tar.xz"
	fi

	if [[ ${qbt_zlib_type} == "zlib" ]]; then
		source_archive_url[zlib]="https://github.com/madler/zlib/releases/download/v${app_version[zlib]}/zlib-${app_version[zlib]}.tar.gz"
	elif [[ ${qbt_zlib_type} == "zlib-ng" ]]; then
		if [[ ${github_tag[zlib]} == "develop" ]]; then
			source_archive_url[zlib]="https://github.com/zlib-ng/zlib-ng/archive/refs/heads/develop.tar.gz"
		else
			source_archive_url[zlib]="https://github.com/zlib-ng/zlib-ng/archive/refs/tags/${github_tag[zlib]}.tar.gz"
		fi
	fi

	source_archive_url[iconv]="https://ftpmirror.gnu.org/gnu/libiconv/libiconv-${app_version[iconv]}.tar.gz"
	source_archive_url[icu]="https://github.com/unicode-org/icu/releases/download/${github_tag[icu]}/icu4c-${app_version[icu]/-/_}-sources.tgz"
	source_archive_url[double_conversion]="https://github.com/google/double-conversion/archive/refs/tags/${github_tag[double_conversion]}.tar.gz"
	source_archive_url[openssl]="https://github.com/openssl/openssl/releases/download/${github_tag[openssl]}/${github_tag[openssl]}.tar.gz"
	_boost_url # function to test and set the boost url and more
	source_archive_url[libtorrent]="https://github.com/arvidn/libtorrent/releases/download/${github_tag[libtorrent]}/libtorrent-rasterbar-${app_version[libtorrent]}.tar.gz"

	read -ra qt_version_short_array <<< "${app_version[qtbase]//\./ }"
	qt_version_short="${qt_version_short_array[0]}.${qt_version_short_array[1]}"

	if [[ ${qbt_qt_version} =~ ^6 ]]; then
		source_archive_url[qtbase]="https://download.qt.io/official_releases/qt/${qt_version_short}/${app_version[qtbase]}/submodules/qtbase-everywhere-src-${app_version[qtbase]}.tar.xz"
		source_archive_url[qttools]="https://download.qt.io/official_releases/qt/${qt_version_short}/${app_version[qttools]}/submodules/qttools-everywhere-src-${app_version[qttools]}.tar.xz"
	else
		source_archive_url[qtbase]="https://download.qt.io/archive/qt/${qt_version_short}/${app_version[qtbase]}/submodules/qtbase-everywhere-opensource-src-${app_version[qtbase]}.tar.xz"
		source_archive_url[qttools]="https://download.qt.io/archive/qt/${qt_version_short}/${app_version[qttools]}/submodules/qttools-everywhere-opensource-src-${app_version[qttools]}.tar.xz"
	fi

	source_archive_url[qbittorrent]="https://github.com/qbittorrent/qBittorrent/archive/refs/tags/${github_tag[qbittorrent]}.tar.gz"
	#######################################################################################################################################################
	# Configure the qbt_workflow_archive_url associative array for all the applications this script uses and we call them as ${qbt_workflow_archive_url[app_name]}
	#######################################################################################################################################################
	if [[ ${os_id} =~ ^(debian|ubuntu)$ ]]; then
		qbt_workflow_archive_url[glibc]="https://github.com/userdocs/qbt-workflow-files/releases/latest/download/glibc.${app_version[glibc]}.tar.xz"
	fi

	if [[ ${qbt_zlib_type} == "zlib" ]]; then
		qbt_workflow_archive_url[zlib]="https://github.com/userdocs/qbt-workflow-files/releases/latest/download/zlib.tar.xz"
	elif [[ ${qbt_zlib_type} == "zlib-ng" ]]; then
		qbt_workflow_archive_url[zlib]="https://github.com/userdocs/qbt-workflow-files/releases/latest/download/zlib-ng.tar.xz"
	fi

	qbt_workflow_archive_url[iconv]="https://github.com/userdocs/qbt-workflow-files/releases/latest/download/iconv.tar.xz"
	qbt_workflow_archive_url[icu]="https://github.com/userdocs/qbt-workflow-files/releases/latest/download/icu.tar.xz"
	qbt_workflow_archive_url[double_conversion]="https://github.com/userdocs/qbt-workflow-files/releases/latest/download/double_conversion.tar.xz"
	qbt_workflow_archive_url[openssl]="https://github.com/userdocs/qbt-workflow-files/releases/latest/download/openssl.tar.xz"
	qbt_workflow_archive_url[boost]="https://github.com/userdocs/qbt-workflow-files/releases/latest/download/boost.tar.xz"
	qbt_workflow_archive_url[libtorrent]="https://github.com/userdocs/qbt-workflow-files/releases/latest/download/libtorrent.${app_version[libtorrent]}.tar.xz"
	qbt_workflow_archive_url[qtbase]="https://github.com/userdocs/qbt-workflow-files/releases/latest/download/qt${qbt_qt_version:0:1}base.tar.xz"
	qbt_workflow_archive_url[qttools]="https://github.com/userdocs/qbt-workflow-files/releases/latest/download/qt${qbt_qt_version:0:1}tools.tar.xz"
	qbt_workflow_archive_url[qbittorrent]="https://github.com/userdocs/qbt-workflow-files/releases/latest/download/qbittorrent.tar.xz"
	#######################################################################################################################################################
	# Configure the default source type we use for the download function
	#######################################################################################################################################################
	if [[ ${os_id} =~ ^(debian|ubuntu)$ ]]; then
		source_default[glibc]="file"
	fi
	source_default[zlib]="file"
	source_default[iconv]="file"
	source_default[icu]="file"
	source_default[double_conversion]="file"
	source_default[openssl]="file"
	source_default[boost]="file"
	source_default[libtorrent]="file"
	source_default[qtbase]="file"
	source_default[qttools]="file"
	source_default[qbittorrent]="file"
	# A pinned Qt6 minor (qbt_qt_version=6.2) is often no longer in official_releases, so use its git tag, as -qtt does
	if [[ ${qbt_qt_version} =~ ^6\. && ${qbt_workflow_files} != "yes" ]]; then
		source_default[qtbase]="folder"
		source_default[qttools]="folder"
	fi
	#######################################################################################################################################################
	#
	#######################################################################################################################################################
	return
}
#######################################################################################################################################################
# A function to take the associative array qbt_modules_install and sort it, after being processed, into  a sorted indexed array
#######################################################################################################################################################
_sort_modules() {
	local qbt_mo
	qbt_modules_install_processed=()
	for qbt_mo in "${qbt_modules_order[@]}"; do
		if [[ -v qbt_modules_install["${qbt_mo}"] ]]; then
			qbt_modules_install_processed+=("${qbt_mo}")
		fi
	done
}
#######################################################################################################################################################
# This function verifies the module names from the array qbt_modules_install in the default values function.
#######################################################################################################################################################
_installation_modules() {
	local qbt_md passed_params mod found selected modules_skip

	# Delete modules - using the qbt_modules_delete array to unset them from the qbt_modules_install array
	for qbt_md in "${!qbt_modules_delete[@]}"; do
		if [[ ${qbt_modules_delete["${qbt_md}"]} == "true" ]]; then
			unset "qbt_modules_install[${qbt_md}]"
		fi
	done

	# For any modules params passed, test that they exist in the qbt_modules_install array or set qbt_modules_test to fail
	for passed_params in "${@}"; do
		found=false
		for mod in "${!qbt_modules_install[@]}"; do
			if [[ ${mod} == "${passed_params}" ]]; then
				found=true
				break
			fi
		done
		[[ ${found} == false ]] && qbt_modules_test="fail"
	done

	if [[ ${qbt_modules_test} != 'fail' && ${#} -ne '0' ]]; then
		unset "qbt_modules_install[all]" # Remove all the modules from the qbt_modules_install array before we process it
		_sort_modules                    # Call the sort function to sort the associative array qbt_modules_install into a sorted indexed array so the installation order is correct
		local has_all=false
		for selected in "${@}"; do
			[[ ${selected} == "all" ]] && has_all=true && break
		done
		if [[ ${has_all} == false ]]; then
			read -ra qbt_modules_selected_compare <<< "${qbt_modules_install_processed[@]}"
			for selected in "${@}"; do
				qbt_activated_modules["${selected}"]="yes"
			done
			qbt_modules_install_processed=("${@}")
		fi

		for modules_skip in "${qbt_modules_install_processed[@]}"; do
			skip_modules["${modules_skip}"]="no"
		done

		# Create the directories we need.
		mkdir -p -- "${qbt_install_dir}/logs"
		mkdir -p -- "${PKG_CONFIG_PATH}"
		mkdir -p -- "${qbt_install_dir}/completed"

		# Set some python variables we need.
		python_major="$(python"${qbt_python_version}" -c "import sys; print(sys.version_info[0])")"
		python_minor="$(python"${qbt_python_version}" -c "import sys; print(sys.version_info[1])")"
		python_short_version="${python_major}.${python_minor}"

		# printf the build directory.
		printf '\n%b\n' " ${unicode_yellow_circle}${text_bold} Install Prefix${color_end} : ${color_cyan_light}${qbt_install_dir_short}${color_end}"

		# Some basic help
		printf '\n%b\n' " ${unicode_yellow_circle}${text_bold} Script help${color_end} : ${color_cyan_light}${qbt_working_dir_short}/${script_basename}${color_end} ${color_blue_light}-h${color_end}"
	else
		_sort_modules
	fi
}
#######################################################################################################################################################
# This function will test to see if a Jamfile patch file exists via the variable patches_github_url for the tag used.
#######################################################################################################################################################
_apply_patches() {
	# Start to define the default master branch we will use by transforming the qbt_libtorrent_version variable to underscores. The result is dynamic and can be: RC_1_0, RC_1_1, RC_1_2, RC_2_0, RC_2_1 and so on.
	local default_jamfile="RC_${qbt_libtorrent_version//./_}"

	if [[ ${1:-${app_name}} == "bootstrap" ]]; then
		local module_patch patch_dir_count=0
		for module_patch in "${qbt_modules_order[@]}"; do
			[[ ${module_patch} == "all" || ${module_patch} == "install" || ! -v qbt_modules_install["${module_patch}"] || ${qbt_modules_delete["${module_patch}"]} == "true" ]] && continue
			if [[ -n ${app_version["${module_patch}"]} ]]; then
				mkdir -p -- "${qbt_install_dir}/patches/${module_patch}/${app_version["${module_patch}"]}/source"
				((patch_dir_count++))
			fi
		done

		printf '\n%b\n' " ${unicode_yellow_circle} Patch directories created for ${patch_dir_count} modules${color_end}"
	else
		[[ -n ${1} ]] && app_name="${1}"
		local patch_app_name="${app_name/_host_deps/}"
		local patch_dir="${qbt_install_dir}/patches/${patch_app_name}/${app_version[${patch_app_name}]}"
		local patch_file="${patch_dir}/patch"

		# Patches repo branches will be resolved per-repo later to support multiple URLs

		# Helper function to check patch directory status
		_check_patch_files() {
			local dir="${1}" mode="${2:-has_valid}" file
			[[ ! -d ${dir} || -L ${dir} ]] && { [[ ${mode} == "is_empty" ]] && return 0 || return 1; }

			# Check for any valid regular non-symlink patch files
			for file in "${dir}/patch" "${dir}/url" "${dir}/Jamfile" "${dir}"/*.{patch,diff}; do
				if [[ ! -L ${file} && -f ${file} && -r ${file} && -s ${file} ]]; then
					[[ ${mode} == "has_valid" ]] && return 0 || return 1
				fi
			done

			# No valid files found
			[[ ${mode} == "is_empty" ]] && return 0 || return 1
		}

		# Wrapper functions for clarity
		_has_valid_patch_files() { _check_patch_files "${1}" "has_valid"; }
		_is_patch_dir_empty() { _check_patch_files "${1}" "is_empty"; }

		_ensure_trailing_newline() {
			local file_path="${1}"
			if [[ -s ${file_path} ]] && ! { tail -c 1 -- "${file_path}" | LC_ALL=C read -r _; }; then
				printf '\n' >> "${file_path}"
			fi
		}

		# Process local patches - never overwrites/updates files, only user does this
		_process_local_patches() {
			local has_content=false
			local temp_patch
			if [[ -L ${patch_file} || (-e ${patch_file} && ! -f ${patch_file}) ]]; then
				printf '\n%b%s%b\n\n' " ${unicode_red_circle} Refusing to write merged patch to unsafe path: " "${patch_file}" "${color_end}" >&2
				return 1
			fi
			temp_patch="$(mktemp "${patch_file}.tmp.XXXXXX")" || return 1

			# Step 1: Check if main patch file exists (highest priority for base)
			if [[ ! -L "${patch_dir}/patch" && -f "${patch_dir}/patch" && -r "${patch_dir}/patch" && -s "${patch_dir}/patch" ]]; then
				cat -- "${patch_dir}/patch" > "${temp_patch}"
				_ensure_trailing_newline "${temp_patch}"
				has_content=true
			fi

			# Step 2: If URL file exists, process each URL line by line to download and merge to patch (only if not already present)
			if [[ ! -L "${patch_dir}/url" && -f "${patch_dir}/url" && -r "${patch_dir}/url" && -s "${patch_dir}/url" ]]; then
				local patch_url tmp_patch
				tmp_patch="$(mktemp "${patch_dir}/.url_download.XXXXXX")" || {
					rm -f -- "${temp_patch}"
					return 1
				}
				while IFS= read -r patch_url || [[ -n ${patch_url} ]]; do
					patch_url="${patch_url%$'\r'}"
					patch_url="${patch_url#"${patch_url%%[![:space:]]*}"}"
					patch_url="${patch_url%"${patch_url##*[![:space:]]}"}"
					# Skip empty lines or comments
					[[ -z ${patch_url} || ${patch_url} == \#* ]] && continue

					if [[ ! ${patch_url} =~ ^https?:// ]]; then
						printf '%b%s\n' " ${unicode_red_circle} Skipping unsafe patch URL: " "${patch_url}"
						continue
					fi

					# Check if this URL was already merged by looking for the exact comment marker line
					if grep -Fxq -- "# Merged from URL: ${patch_url}" "${temp_patch}" 2> /dev/null || grep -Fxq -- "# Downloaded from URL: ${patch_url}" "${temp_patch}" 2> /dev/null; then
						# URL already processed, skip download
						continue
					else
						# Download and merge URL content
						: > "${tmp_patch}"
						if _curl -o "${tmp_patch}" -- "${patch_url}" && [[ -s ${tmp_patch} ]]; then
							if [[ ${has_content} == true ]] && cmp -s -- "${tmp_patch}" "${temp_patch}"; then
								printf '\n# Merged from URL: %s\n' "${patch_url}" >> "${temp_patch}"
								continue
							fi
							[[ ${has_content} == true ]] && printf '\n# Merged from URL: %s\n' "${patch_url}" >> "${temp_patch}" || printf '# Downloaded from URL: %s\n' "${patch_url}" > "${temp_patch}"
							cat -- "${tmp_patch}" >> "${temp_patch}"
							_ensure_trailing_newline "${temp_patch}"
							has_content=true
						else
							printf '%b%s\n' " ${unicode_yellow_circle} Failed to download from URL: " "${patch_url}"
						fi
					fi
				done < "${patch_dir}/url"
				rm -f -- "${tmp_patch}"
			fi

			# Step 3: Merge any *.patch or *.diff files last
			local additional_patches=() patch_src
			for patch_src in "${patch_dir}"/*; do
				[[ ${patch_src} == *.@(patch|diff) && ! -L ${patch_src} && -f ${patch_src} && -r ${patch_src} && -s ${patch_src} && ${patch_src} != "${patch_file}" ]] && additional_patches+=("${patch_src}")
			done

			for patch_src in "${additional_patches[@]}"; do
				local patch_filename="${patch_src##*/}"

				# Check if this patch file was already merged by looking for the exact comment marker line
				if grep -Fxq -- "# Merged from: ${patch_filename}" "${temp_patch}" 2> /dev/null || grep -Fxq -- "# From: ${patch_filename}" "${temp_patch}" 2> /dev/null; then
					# Patch already processed, skip merge
					continue
				else
					# Merge the patch file
					if [[ ${has_content} == true ]]; then
						printf '\n# Merged from: %s\n' "${patch_filename}" >> "${temp_patch}"
					else
						printf '# From: %s\n' "${patch_filename}" > "${temp_patch}"
						has_content=true
					fi
					cat -- "${patch_src}" >> "${temp_patch}"
					_ensure_trailing_newline "${temp_patch}"
				fi
			done

			# Final validation and atomic move
			if [[ ${has_content} == true && -s ${temp_patch} ]]; then
				mv -f -- "${temp_patch}" "${patch_file}" || {
					rm -f -- "${temp_patch}"
					return 1
				}
			else
				rm -f -- "${temp_patch}"
			fi
			return 0
		}

		# Download remote patches function
		_download_remote() {
			# Clean entire patch directory to ensure fresh remote patches
			if [[ -d ${patch_dir} || -L ${patch_dir} ]]; then
				rm -rf -- "${patch_dir:?}"
			fi
			mkdir -p -- "${patch_dir}"

			local downloaded_any=false

			# Helper function to recursively download directory contents
			_download_directory_contents() {
				local dir_api_url="${1}"
				local local_path="${2}"
				local temp_json http_code
				temp_json="$(mktemp "${patch_dir}/.listing.XXXXXX")" || return 1

				http_code="$(_curl -w '%{http_code}' -o "${temp_json}" -- "${dir_api_url}" 2> /dev/null)"
				if [[ ${http_code} == "404" ]]; then
					rm -f -- "${temp_json}"
					return 0
				elif [[ ${http_code} == "200" && -s ${temp_json} ]]; then
					local names=() types=() urls=()
					if command -v jq > /dev/null 2>&1; then
						if ! jq -e 'type == "array"' "${temp_json}" > /dev/null 2>&1; then
							rm -f -- "${temp_json}"
							return 1
						fi
						mapfile -t names < <(jq -r '.[] | .name // ""' "${temp_json}")
						mapfile -t types < <(jq -r '.[] | .type // ""' "${temp_json}")
						mapfile -t urls < <(jq -r '.[] | .download_url // ""' "${temp_json}")
					else
						# Parse JSON using grep - fallback when jq is unavailable
						local name_matches type_matches url_matches
						name_matches=$(grep -o '"name"[[:space:]]*:[[:space:]]*"[^"]*"' "${temp_json}" 2> /dev/null)
						type_matches=$(grep -o '"type"[[:space:]]*:[[:space:]]*"[^"]*"' "${temp_json}" 2> /dev/null)
						url_matches=$(grep -oE '"download_url"[[:space:]]*:[[:space:]]*("[^"]*"|null)' "${temp_json}" 2> /dev/null)

						mapfile -t names < <(printf '%s\n' "${name_matches}" | sed 's/.*"name"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/')
						mapfile -t types < <(printf '%s\n' "${type_matches}" | sed 's/.*"type"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/')
						mapfile -t urls < <(printf '%s\n' "${url_matches}" | sed -E 's/.*"download_url"[[:space:]]*:[[:space:]]*("([^"]*)"|null).*/\2/')
					fi

					# Validate array lengths match before processing
					if [[ ${#names[@]} -ne ${#types[@]} ]] || [[ ${#names[@]} -ne ${#urls[@]} ]]; then
						printf '%b\n' " ${unicode_yellow_circle} Array length mismatch in JSON parsing, skipping"
						rm -f -- "${temp_json}"
						return 1
					fi

					# Process each entry
					local i
					for i in "${!names[@]}"; do
						local name="${names[i]}" type="${types[i]}" url="${urls[i]}"
						[[ -n ${name} ]] || continue

						# Reject traversal or control characters in remote entry names
						if [[ ${name} == *"/"* || ${name} == "." || ${name} == ".." || ${name} =~ [[:cntrl:]] ]]; then
							printf '%b%s\n' " ${unicode_red_circle} Skipping unsafe remote filename: " "${name}"
							continue
						fi

						if [[ ${type} == "file" && ${url} =~ ^https?:// ]]; then
							mkdir -p -- "${local_path}"
							local target_file="${local_path}/${name}"
							if [[ ${local_path} == "${patch_dir}" && -s ${target_file} ]]; then
								if [[ ${name} == "url" ]]; then
									if _curl -o "${target_file}.tmp" -- "${url}" 2> /dev/null && [[ -s "${target_file}.tmp" ]]; then
										_ensure_trailing_newline "${target_file}"
										cat -- "${target_file}.tmp" >> "${target_file}"
										downloaded=true
									fi
									rm -f -- "${target_file}.tmp"
									continue
								elif [[ ${name} == "patch" ]]; then
									target_file="${local_path}/${patch_repo//\//_}_patch.patch"
								elif [[ ${name} == *.patch || ${name} == *.diff ]]; then
									target_file="${local_path}/${patch_repo//\//_}_${name}"
								fi
							fi
							if _curl -o "${target_file}.tmp" -- "${url}" 2> /dev/null && [[ -s "${target_file}.tmp" ]]; then
								mv -f -- "${target_file}.tmp" "${target_file}"
								downloaded=true
							else
								rm -f -- "${target_file}.tmp"
							fi
						elif [[ ${type} == "dir" ]]; then
							# Recursively process directory
							local subdir_api_url="${dir_api_url}/${name}"
							local subdir_local_path="${local_path}/${name}"
							_download_directory_contents "${subdir_api_url}" "${subdir_local_path}"
						fi
					done
					rm -f -- "${temp_json}"
					return 0
				else
					rm -f -- "${temp_json}"
					return 1
				fi
			}

			local patch_repo
			local -a patch_repos=()
			read -ra patch_repos <<< "${qbt_patches_url}"
			for patch_repo in "${patch_repos[@]}"; do
				if ! _validate_github_repo "${patch_repo}"; then
					printf '%b%s\n' " ${unicode_red_circle} Skipping invalid patch repo format: " "${patch_repo}"
					continue
				fi
				local repo_branch
				repo_branch="$(_git_git ls-remote -q --symref -- "https://github.com/${patch_repo}" HEAD | awk '/^ref:/{sub("refs/heads/", "", $2); print $2}')"

				# Validate branch name for security (allow alphanumeric, dash, underscore, dot)
				if [[ ! ${repo_branch} =~ ^[a-zA-Z0-9._-]+$ ]]; then
					printf '%b%s\n' " ${unicode_red_circle} Invalid branch name detected for ${patch_repo}: " "${repo_branch}"
					continue
				fi

				local remote_base="https://raw.githubusercontent.com/${patch_repo}/${repo_branch}/patches/${patch_app_name}/${app_version[${patch_app_name}]}"
				local api_url="https://api.github.com/repos/${patch_repo}/contents/patches/${patch_app_name}/${app_version[${patch_app_name}]}"
				local downloaded=false

				# Try GitHub API first, fallback to common filenames
				if ! _download_directory_contents "${api_url}" "${patch_dir}"; then
					# Fallback: try common files and source directory
					local file target_file
					for file in "patch" "url" "Jamfile" "01.patch" "02.patch" "01.diff" "02.diff"; do
						target_file="${patch_dir}/${file}"
						if [[ -s ${target_file} ]]; then
							if [[ ${file} == "url" ]]; then
								if _curl --create-dirs -o "${target_file}.tmp" -- "${remote_base}/${file}" 2> /dev/null && [[ -s "${target_file}.tmp" ]]; then
									_ensure_trailing_newline "${target_file}"
									cat -- "${target_file}.tmp" >> "${target_file}"
									downloaded=true
								fi
								rm -f -- "${target_file}.tmp"
								continue
							elif [[ ${file} == "Jamfile" ]]; then
								continue
							elif [[ ${file} == "patch" ]]; then
								target_file="${patch_dir}/${patch_repo//\//_}_patch.patch"
							elif [[ ${file} == *.patch || ${file} == *.diff ]]; then
								target_file="${patch_dir}/${patch_repo//\//_}_${file}"
							fi
						fi
						if _curl --create-dirs -o "${target_file}.tmp" -- "${remote_base}/${file}" 2> /dev/null && [[ -s "${target_file}.tmp" ]]; then
							mv -f -- "${target_file}.tmp" "${target_file}"
							downloaded=true
						else
							rm -f -- "${target_file}.tmp"
						fi
					done

					# Try to download source directory contents
					local source_api_url="${api_url}/source"
					_download_directory_contents "${source_api_url}" "${patch_dir}/source"
				fi
				[[ ${downloaded} == true ]] && downloaded_any=true
			done

			# Remove any 0-byte files that may have been created during downloads
			find "${patch_dir}" -type f -size 0 -delete 2> /dev/null

			# Return success if any files were downloaded
			[[ ${downloaded_any} == true ]]
		}

		# Apply patches with smart fallback: source > local patches > remote patches
		_apply_patch() {
			local method
			if [[ -d "${qbt_dl_folder_path}/.git" ]]; then
				method="git"
			else
				method="patch"
			fi
			printf '\n%b\n\n' " ${unicode_green_circle} Applying: ${color_cyan_light}${1##*/}${color_end} using ${color_yellow_light}${method}${color_end}"
			if [[ ${method} == "git" ]] && _git_git -C "${qbt_dl_folder_path}" apply --check -- "${1}" &> /dev/null; then
				if _git_git -C "${qbt_dl_folder_path}" apply -- "${1}"; then
					printf '\n%b\n\n' " ${unicode_green_circle} Patch applied successfully using git"
				else
					printf '\n%b\n\n' " ${unicode_red_circle} Failed to apply patch using git"
					return 1
				fi
			else
				_pushd "${qbt_dl_folder_path}"
				# No --dry-run pre-check: it tests every hunk against the unpatched tree, so it rejects a series that changes the same lines twice
				if patch -p1 --batch --forward --no-backup-if-mismatch -r - < "${1}"; then
					printf '\n%b\n\n' " ${unicode_green_circle} Patch applied successfully using patch"
				else
					printf '\n%b\n\n' " ${unicode_red_circle} Failed to apply patch using patch"
					_popd
					return 1
				fi
				_popd
			fi
		}

		# Method 1: Source directory method (highest priority)
		if [[ -d "${patch_dir}/source" && ! -L "${patch_dir}/source" && -n "$(ls -A "${patch_dir}/source" 2> /dev/null)" ]]; then
			printf '%b\n' " ${unicode_green_circle} Using source directory method"
			cp -Rf -- "${patch_dir}/source/". "${qbt_dl_folder_path}/" || return 1

		# Method 2: Local patches method
		elif _has_valid_patch_files "${patch_dir}"; then
			printf '%b\n' " ${unicode_green_circle} Using local patches method"

			_process_local_patches || return 1
			if [[ -f ${patch_file} && -s ${patch_file} ]]; then
				_apply_patch "${patch_file}" || return 1
			fi

		# Method 3: Remote patches method (when local is empty/0-byte/non-existent)
		elif _is_patch_dir_empty "${patch_dir}"; then
			printf '%b\n' " ${unicode_green_circle} Using remote patches method"

			if _download_remote; then
				# Re-evaluate what was downloaded and use appropriate method
				if [[ -d "${patch_dir}/source" && ! -L "${patch_dir}/source" && -n "$(ls -A "${patch_dir}/source" 2> /dev/null)" ]]; then
					cp -Rf -- "${patch_dir}/source/". "${qbt_dl_folder_path}/" || return 1
				elif _has_valid_patch_files "${patch_dir}"; then
					_process_local_patches || return 1
					if [[ -f ${patch_file} && -s ${patch_file} ]]; then
						_apply_patch "${patch_file}" || return 1
					fi
				fi
			fi
		fi

		# Handle libtorrent Jamfile
		if [[ ${patch_app_name} == "libtorrent" ]]; then
			local jamfile_dest="${qbt_dl_folder_path}/Jamfile"
			if [[ ${qbt_libtorrent_master_jamfile} == "yes" ]]; then
				if ! _curl -o "${jamfile_dest}.tmp" -- "https://raw.githubusercontent.com/arvidn/libtorrent/${default_jamfile}/Jamfile" || [[ ! -s "${jamfile_dest}.tmp" ]]; then
					rm -f -- "${jamfile_dest}.tmp"
					_error_tag "${patch_app_name}" "Failed to download master Jamfile for ${default_jamfile}"
				fi
				mv -f -- "${jamfile_dest}.tmp" "${jamfile_dest}"
			elif [[ ! -L "${patch_dir}/Jamfile" && -f "${patch_dir}/Jamfile" ]]; then
				cp -f -- "${patch_dir}/Jamfile" "${jamfile_dest}" || return 1
			elif [[ -n ${qbt_patches_url} ]]; then
				local patch_repo
				local -a jamfile_patch_repos=()
				read -ra jamfile_patch_repos <<< "${qbt_patches_url}"
				for patch_repo in "${jamfile_patch_repos[@]}"; do
					_validate_github_repo "${patch_repo}" || continue
					local repo_branch
					repo_branch="$(_git_git ls-remote -q --symref -- "https://github.com/${patch_repo}" HEAD | awk '/^ref:/{sub("refs/heads/", "", $2); print $2}')"
					if [[ ${repo_branch} =~ ^[a-zA-Z0-9._-]+$ ]]; then
						local remote_jamfile="https://raw.githubusercontent.com/${patch_repo}/${repo_branch}/patches/${patch_app_name}/${app_version[${patch_app_name}]}/Jamfile"
						if _curl -o "${jamfile_dest}.tmp" -- "${remote_jamfile}" 2> /dev/null; then
							if [[ -s "${jamfile_dest}.tmp" ]]; then
								mv -f -- "${jamfile_dest}.tmp" "${jamfile_dest}"
								break
							else
								rm -f -- "${jamfile_dest}.tmp"
							fi
						else
							rm -f -- "${jamfile_dest}.tmp"
						fi
					fi
				done
			fi
		fi

	fi
	return 0
}
#######################################################################################################################################################
# A unified download function to handle the processing of various options and directions the script can take.
#######################################################################################################################################################
_download() {
	mkdir -p -- "${qbt_install_dir}"
	_pushd "${qbt_install_dir}"
	[[ -n ${1} ]] && app_name="${1}"

	if [[ ${app_name} =~ (_host_deps)$ ]]; then
		qbt_restore_host_deps="yes"
		app_name="${app_name/_host_deps/}"
	else
		qbt_restore_host_deps="no"
	fi

	# The location we download source archives and folders to
	qbt_dl_dir="${qbt_install_dir}"
	qbt_dl_file_path="${qbt_dl_dir}/${app_name}.tar.xz"
	qbt_dl_folder_path="${qbt_dl_dir}/${app_name}"

	if [[ ${qbt_workflow_files} == "no" ]] || [[ ${qbt_workflow_override[${app_name}]} == "yes" ]]; then
		qbt_dl_source_url="${source_archive_url[${app_name}]}"
		source_type="source"
	fi

	if [[ ${qbt_workflow_files} == "yes" && ${qbt_workflow_override[${app_name}]} == "no" ]]; then
		qbt_dl_source_url="${qbt_workflow_archive_url[${app_name}]}"
		source_type="workflow"
	fi

	[[ -n ${qbt_cache_dir} ]] && _cache_dirs
	[[ ${source_default[${app_name}]} == "file" ]] && _download_file
	[[ ${source_default[${app_name}]} == "folder" ]] && _download_folder

	return 0
}
#######################################################################################################################################################
#
#######################################################################################################################################################
_cache_dirs() {
	# If the path is not starting with / then make it a full path by prepending the qbt_working_dir path
	if [[ ! ${qbt_cache_dir} =~ ^/ ]]; then
		qbt_cache_dir="${qbt_working_dir}/${qbt_cache_dir}"
	fi

	qbt_dl_dir="${qbt_cache_dir}"
	qbt_dl_file_path="${qbt_dl_dir}/${app_name}.tar.xz"
	qbt_dl_folder_path="${qbt_dl_dir}/${app_name}"

	if [[ ${qbt_workflow_files} == "yes" && ${qbt_workflow_override[${app_name}]} == "no" ]]; then
		source_default["${app_name}"]="file"
	elif [[ ! ${app_name} =~ -host-deps$ ]] && [[ ${qbt_cache_dir_options} == "bs" || -d ${qbt_dl_folder_path} ]]; then
		source_default["${app_name}"]="folder"
	fi

	return
}

_cache_dirs_qbt_env_copy() {
	if [[ -n ${qbt_cache_dir} && ! -L "${script_parent_path}/.qbt_env" && -f "${script_parent_path}/.qbt_env" && -r "${script_parent_path}/.qbt_env" ]]; then
		if [[ -L "${qbt_cache_dir}/.qbt_env" || (-e "${qbt_cache_dir}/.qbt_env" && ! -f "${qbt_cache_dir}/.qbt_env") ]]; then
			printf '\n%b\n' " ${unicode_red_circle} Refusing to overwrite unsafe cached .qbt_env path"
			return 1
		fi
		local should_copy=false

		# Copy on initial cache creation, or in bootstrap mode when contents differ
		if [[ ! -f "${qbt_cache_dir}/.qbt_env" ]]; then
			should_copy=true
		elif [[ ${qbt_cache_dir_options} == "bs" ]]; then
			if ! diff -q -- "${script_parent_path}/.qbt_env" "${qbt_cache_dir}/.qbt_env" &> /dev/null; then
				should_copy=true
			fi
		fi

		if [[ ${should_copy} == true ]]; then
			# Ensure cache directory exists
			mkdir -p -- "${qbt_cache_dir}"
			# Atomic copy using mktemp to avoid predictable temp file races
			local temp_file
			if temp_file="$(mktemp "${qbt_cache_dir}/.qbt_env.tmp.XXXXXX")" && cp -f -- "${script_parent_path}/.qbt_env" "${temp_file}" && mv -f -- "${temp_file}" "${qbt_cache_dir}/.qbt_env"; then
				[[ ${qbt_cache_dir_options} == "bs" ]] && printf '\n'
				printf '\n%b\n' " ${unicode_green_circle} Copied ${color_cyan_light}.qbt_env${color_end} to cache directory"
				[[ ${qbt_cache_dir_options} != "bs" ]] && printf '\n'
			else
				# Clean up temp file on failure
				[[ -n ${temp_file:-} && -e ${temp_file} ]] && rm -f -- "${temp_file}"
				printf '\n%b\n' " ${unicode_red_circle} Failed to copy .qbt_env to cache directory"
			fi
		fi
	fi
}

_cache_dirs_qbt_env() {
	_cache_dirs_qbt_env_copy

	if [[ -n ${qbt_cache_dir} && ! -L "${qbt_cache_dir}/.qbt_env" && -f "${qbt_cache_dir}/.qbt_env" && ! -L "${script_parent_path}/.qbt_env" && -f "${script_parent_path}/.qbt_env" ]]; then
		if ! diff -q -- "${script_parent_path}/.qbt_env" "${qbt_cache_dir}/.qbt_env" &> /dev/null; then
			# Get SHA256 checksums
			local current_sha256="unavailable" cached_sha256="unavailable"
			if command -v sha256sum &> /dev/null; then
				read -r current_sha256 _ < <(sha256sum -- "${script_parent_path}/.qbt_env" 2> /dev/null) || current_sha256="unavailable"
				read -r cached_sha256 _ < <(sha256sum -- "${qbt_cache_dir}/.qbt_env" 2> /dev/null) || cached_sha256="unavailable"
			fi

			printf '%b\n\n' " ${unicode_yellow_circle} ${color_yellow}Warning:${color_end} Your ${color_cyan_light}.qbt_env${color_end} files are different"
			printf '%b\n' "   ${unicode_blue_light_circle} Current:  ${color_cyan_light}${script_parent_path}/.qbt_env${color_end}"
			printf '%b\n\n' "     ${text_dim}SHA256:   ${current_sha256}${color_end}"
			printf '%b\n' "   ${unicode_blue_light_circle} Cached:   ${color_cyan_light}${qbt_cache_dir}/.qbt_env${color_end} ${text_dim}(represents cached dependency versions)${color_end}"
			printf '%b\n\n' "     ${text_dim}SHA256:   ${cached_sha256}${color_end}"
			printf '%b\n\n' "   ${unicode_yellow_light_circle} The cached version tracks dependency versions for cached source files"
			printf '%b\n' "     When the main .qbt_env changes, cached files may need updating to match new versions"
			printf '\n%b\n' "   ${unicode_blue_light_circle} Run with ${color_blue_light}-cd ${qbt_cache_dir} bs <modules|all>${color_end} to update the cache with current dependency versions"
			printf '\n%b\n\n' "   ${unicode_blue_light_circle} Use ${color_blue_light}diff \"${script_parent_path}/.qbt_env\" \"${qbt_cache_dir}/.qbt_env\"${color_end} to see differences"
			return 1
		fi
	fi
}
#######################################################################################################################################################
# This function is for downloading git releases based on their tag.
#######################################################################################################################################################
_download_folder() {
	# Check if patches exist for this module and force cleanup
	local patch_dir="${qbt_install_dir}/patches/${app_name}/${app_version[${app_name}]}"
	local patch_file="${patch_dir}/patch"
	local needs_clean_clone=false
	local patch_candidate

	# Force clean clone if patches are detected
	for patch_candidate in "${patch_file}" "${patch_dir}/url" "${patch_dir}/Jamfile" "${patch_dir}"/*.{patch,diff}; do
		if [[ ! -L ${patch_candidate} && -f ${patch_candidate} && -s ${patch_candidate} ]]; then
			needs_clean_clone=true
			break
		fi
	done
	if [[ ${needs_clean_clone} == false && -d "${patch_dir}/source" && ! -L "${patch_dir}/source" && -n "$(ls -A "${patch_dir}/source" 2> /dev/null)" ]]; then
		needs_clean_clone=true
	fi
	if [[ ${needs_clean_clone} == true && -z ${qbt_cache_dir} && -d ${qbt_dl_folder_path} ]]; then
		printf '\n%b\n' " ${unicode_yellow_circle} Forcing clean clone due to patches"
	fi

	# Remove the source files in the build directory if present before we download or copy them again
	[[ -d "${qbt_install_dir}/${app_name}" ]] && rm -rf -- "${qbt_install_dir}/${app_name:?}"
	[[ -d "${qbt_install_dir}/include/${app_name}" ]] && rm -rf -- "${qbt_install_dir}/include/${app_name:?}"

	# Remove build folder if patches detected (preserve cache dir when qbt_cache_dir is active)
	[[ ${needs_clean_clone} == true && -z ${qbt_cache_dir} && -d ${qbt_dl_folder_path} ]] && rm -rf -- "${qbt_dl_folder_path:?}"

	# if there IS NOT an app_name cache directory present in the path provided and we are bootstrapping then use this
	if [[ ${qbt_cache_dir_options} == "bs" && ! -d ${qbt_dl_folder_path} ]]; then
		printf '\n%b\n\n' " ${unicode_blue_light_circle} Caching ${color_magenta_light}${app_name}${color_end} with tag ${color_yellow_light}${github_tag[${app_name}]}${color_end} to ${color_cyan_light}${qbt_dl_folder_path}${color_end} from ${color_yellow_light}${github_url[${app_name}]}${color_end}"
	fi

	# if cache dir is on and the app_name folder does not exist then get folder via cloning default source
	if [[ ${qbt_cache_dir_options} != "bs" && ! -d ${qbt_dl_folder_path} ]]; then
		printf '\n%b\n\n' " ${unicode_blue_light_circle} Downloading ${color_magenta_light}${app_name}${color_end} with tag ${color_yellow_light}${github_tag[${app_name}]}${color_end} to ${color_cyan_light}${qbt_dl_folder_path}${color_end} from ${color_yellow_light}${github_url[${app_name}]}${color_end}"
	fi

	if [[ ! -d ${qbt_dl_folder_path} ]]; then
		local nproc_count
		# Validate nproc output
		if nproc_count=$(nproc 2> /dev/null) && [[ ${nproc_count} =~ ^[0-9]+$ ]] && ((nproc_count > 0)); then
			if [[ ${app_name} =~ qttools ]]; then
				_git -c advice.detachedHead=false clone --no-tags --single-branch --branch "${github_tag[${app_name}]}" -j"${nproc_count}" --depth 1 -- "${github_url[${app_name}]}" "${qbt_dl_folder_path}"
				_pushd "${qbt_dl_folder_path}"
				if ! _git_git submodule update --force --recursive --init --remote --depth=1 --single-branch; then
					_error_tag "${app_name}" "Git submodule update failed"
				fi
				_popd
			else
				_git -c advice.detachedHead=false clone --no-tags --single-branch --branch "${github_tag[${app_name}]}" --shallow-submodules --recurse-submodules -j"${nproc_count}" --depth 1 -- "${github_url[${app_name}]}" "${qbt_dl_folder_path}"
			fi
		else
			# Fallback to single-threaded clone if nproc fails
			printf '\n%b\n' " ${unicode_yellow_circle} Warning: Could not determine CPU count, using single-threaded clone"
			if [[ ${app_name} =~ qttools ]]; then
				_git -c advice.detachedHead=false clone --no-tags --single-branch --branch "${github_tag[${app_name}]}" --depth 1 -- "${github_url[${app_name}]}" "${qbt_dl_folder_path}"
				_pushd "${qbt_dl_folder_path}"
				if ! _git_git submodule update --force --recursive --init --remote --depth=1 --single-branch; then
					_error_tag "${app_name}" "Git submodule update failed"
				fi
				_popd
			else
				_git -c advice.detachedHead=false clone --no-tags --single-branch --branch "${github_tag[${app_name}]}" --shallow-submodules --recurse-submodules --depth 1 -- "${github_url[${app_name}]}" "${qbt_dl_folder_path}"
			fi
		fi
	# if there IS an app_name cache directory present in the path provided and we are bootstrapping then use this
	elif [[ ${qbt_cache_dir_options} == "bs" && -d ${qbt_dl_folder_path} ]]; then
		printf '\n%b\n\n' " ${unicode_green_circle} ${color_blue_light}${app_name}${color_end} - Updating directory ${color_cyan_light}${qbt_dl_folder_path}${color_end}"
		_pushd "${qbt_dl_folder_path}"

		if _git_git ls-remote -qh --refs --exit-code -- "${github_url[${app_name}]}" "refs/heads/${github_tag[${app_name}]}" &> /dev/null; then
			_cmd _git_git fetch --force --no-tags --depth=1 --no-recurse-submodules -- "${github_url[${app_name}]}" "refs/heads/${github_tag[${app_name}]}"
			_cmd _git_git -c advice.detachedHead=false checkout -f -B "${github_tag[${app_name}]}" FETCH_HEAD
		elif _git_git ls-remote -qt --refs --exit-code -- "${github_url[${app_name}]}" "refs/tags/${github_tag[${app_name}]}" &> /dev/null; then
			_cmd _git_git fetch --force --no-tags --depth=1 --no-recurse-submodules -- "${github_url[${app_name}]}" "refs/tags/${github_tag[${app_name}]}:refs/tags/${github_tag[${app_name}]}"
			_cmd _git_git -c advice.detachedHead=false checkout -f "refs/tags/${github_tag[${app_name}]}"
		else
			_popd
			_error_tag "${app_name}" "Failed to find remote branch or tag ${github_tag[${app_name}]}"
		fi
		if [[ ${app_name} =~ qttools ]]; then
			_cmd _git_git submodule update --force --recursive --init --remote --depth=1 --single-branch
		else
			_cmd _git_git submodule update --force --recursive --init --depth=1
		fi
		_popd
	fi

	if [[ ${qbt_cache_dir_options} != "bs" && -n ${qbt_cache_dir} && -d ${qbt_dl_folder_path} ]]; then
		printf '\n%b\n\n' " ${unicode_blue_light_circle} Copying ${color_magenta_light}${app_name}${color_end} from cache ${color_cyan_light}${qbt_cache_dir}/${app_name}${color_end} with tag ${color_yellow_light}${github_tag[${app_name}]}${color_end} to ${color_cyan_light}${qbt_install_dir}/${app_name}${color_end}"
		_cmd cp -rf -- "${qbt_dl_folder_path}" "${qbt_install_dir}/"
	fi

	if [[ ${qbt_cache_dir_options} != "bs" ]]; then
		qbt_dl_folder_path="${qbt_install_dir}/${app_name}"
		mkdir -p -- "${qbt_dl_folder_path}${sub_dir}"
		_pushd "${qbt_dl_folder_path}${sub_dir}"
	fi

	_cache_dirs_qbt_env

	printf '%s' "${github_url[${app_name}]}" |& _tee "${qbt_install_dir}/logs/${app_name}_github_url.log" > /dev/null

	if [[ ${qbt_with_qemu} == "no" && ${qbt_restore_host_deps} == "yes" ]]; then
		app_name="${app_name}_host_deps"
	fi

	return
}
_validate_github_repo() {
	local repo="${1}" owner name
	[[ ${repo} =~ ^[a-zA-Z0-9._-]+/[a-zA-Z0-9._-]+$ ]] || return 1
	owner="${repo%%/*}"
	name="${repo#*/}"
	[[ ${owner} != "." && ${owner} != ".." && ${name} != "." && ${name} != ".." ]]
}
#######################################################################################################################################################
# Helper function to validate file paths and directory names for security
#######################################################################################################################################################
_validate_path() {
	local path="${1}"
	local path_type="${2:-file}" # file, dir, or name

	# Check for empty path
	if [[ -z ${path} ]]; then
		return 1
	fi

	# Check for path traversal segments without rejecting valid filenames like foo..bar
	if [[ ${path} == ".." || ${path} == "../"* || ${path} == *"/../"* || ${path} == *"/.." ]]; then
		return 1
	fi

	# Check for absolute paths when expecting relative names
	if [[ ${path_type} == "name" && ${path} == /* ]]; then
		return 1
	fi

	# Check for suspicious characters
	if [[ ${path} =~ [[:cntrl:]] ]]; then
		return 1
	fi

	# For directory/file names, ensure they contain only safe characters
	if [[ ${path_type} == "name" ]]; then
		if [[ ! ${path} =~ ^[a-zA-Z0-9._-]+$ ]]; then
			return 1
		fi
	fi

	return 0
}
#######################################################################################################################################################
# Helper function to canonicalise paths even when nested trailing components do not exist yet (BusyBox-compatible)
#######################################################################################################################################################
_resolve_path() {
	local target="${1}" suffix="" parent
	[[ -z ${target} ]] && return 1
	[[ ${target} != /* ]] && target="${PWD}/${target}"
	while [[ ${target} != "/" && ${target} == */ ]]; do
		target="${target%/}"
	done
	while [[ ! -e ${target} && ! -L ${target} && ${target} != "/" ]]; do
		suffix="/${target##*/}${suffix}"
		parent="${target%/*}"
		target="${parent:-/}"
	done
	target="$(readlink -f -- "${target}" 2> /dev/null || printf '%s' "${target}")"
	if [[ ${target} == "/" ]]; then
		printf '/%s' "${suffix#/}"
	else
		printf '%s%s' "${target}" "${suffix}"
	fi
}
#######################################################################################################################################################
# Helper function to safely extract archive directory name
#######################################################################################################################################################
_get_archive_dir_name() {
	local archive_path="${1}"
	local dir_name

	# Safely extract top-level directory name. The pipeline status is not checked: awk exits after the first entry so tar can be killed by
	# SIGPIPE (a failure under pipefail) and an empty result already covers corrupt or empty archives.
	dir_name="$(tar tf "${archive_path}" 2> /dev/null | awk '{sub(/^\.\//, ""); sub(/\/.*/, ""); if ($0 != "" && $0 != ".") { print; exit }}')"
	[[ -n ${dir_name} ]] || return 1

	# Validate the extracted directory name
	if _validate_path "${dir_name}" "name"; then
		printf '%s' "${dir_name}"
		return 0
	else
		return 1
	fi
}
#######################################################################################################################################################
# This function is for downloading source code archives
#######################################################################################################################################################
_download_file() {
	# Check if patches exist for this module and force cleanup
	local patch_dir="${qbt_install_dir}/patches/${app_name}/${app_version[${app_name}]}"
	local patch_file="${patch_dir}/patch"
	local needs_clean_extract=false
	local patch_candidate

	# Force clean extraction if patches are detected
	for patch_candidate in "${patch_file}" "${patch_dir}/url" "${patch_dir}/Jamfile" "${patch_dir}"/*.{patch,diff}; do
		if [[ ! -L ${patch_candidate} && -f ${patch_candidate} && -s ${patch_candidate} ]]; then
			needs_clean_extract=true
			break
		fi
	done
	if [[ ${needs_clean_extract} == false && -d "${patch_dir}/source" && ! -L "${patch_dir}/source" && -n "$(ls -A "${patch_dir}/source" 2> /dev/null)" ]]; then
		needs_clean_extract=true
	fi

	if [[ -f ${qbt_dl_file_path} ]] || [[ ${needs_clean_extract} == true ]]; then
		# Safely get archive directory name and clean any existing extraction
		local archive_dir_name
		if [[ -f ${qbt_dl_file_path} ]]; then
			if archive_dir_name=$(_get_archive_dir_name "${qbt_dl_file_path}"); then
				rm -rf -- "${qbt_install_dir:?}/${archive_dir_name}" "${qbt_install_dir}/${app_name}.tar.xz"
			elif [[ ${qbt_cache_dir_options} == "bs" ]]; then
				rm -f -- "${qbt_dl_file_path}"
			else
				_error_tag "${app_name}" "Failed to safely extract archive directory name from ${qbt_dl_file_path}"
			fi
		elif [[ ${needs_clean_extract} == true ]]; then
			# Clean up without archive validation when forcing clean extract
			printf '\n%b\n' " ${unicode_yellow_circle} Forcing clean extraction due to patches"
		fi

		# Validate app_name before using in file operations
		if _validate_path "${app_name}" "name"; then
			[[ -d "${qbt_install_dir}/${app_name}" ]] && rm -rf -- "${qbt_install_dir}/${app_name:?}"
			[[ -d "${qbt_install_dir}/include/${app_name}" ]] && rm -rf -- "${qbt_install_dir}/include/${app_name:?}"
		else
			_error_tag "${app_name}" "Invalid app_name for file operations: ${app_name}"
		fi
	fi

	if [[ ${qbt_cache_dir_options} != "bs" && ! -f ${qbt_dl_file_path} ]]; then
		printf '\n%b\n\n' " ${unicode_blue_light_circle} Downloading ${color_magenta_light}${app_name}${color_end} using ${color_yellow_light}${source_type}${color_end} files to ${color_cyan_light}${qbt_dl_file_path}${color_end} - ${color_yellow_light}${qbt_dl_source_url}${color_end}"
	elif [[ -n ${qbt_cache_dir} && ${qbt_cache_dir_options} == "bs" && ! -f ${qbt_dl_file_path} ]]; then
		printf '\n%b\n\n' " ${unicode_blue_light_circle} Caching ${color_magenta_light}${app_name}${color_end} ${color_yellow_light}${source_type}${color_end} files to ${color_cyan_light}${qbt_cache_dir}/${app_name}.tar.xz${color_end} - ${color_yellow_light}${qbt_dl_source_url}${color_end}"
	elif [[ -n ${qbt_cache_dir} && ${qbt_cache_dir_options} == "bs" && -f ${qbt_dl_file_path} ]]; then
		printf '\n%b\n' " ${unicode_blue_light_circle} Updating ${color_magenta_light}${app_name}${color_end} cached ${color_yellow_light}${source_type}${color_end} files from - ${color_cyan_light}${qbt_cache_dir}/${app_name}.tar.xz${color_end}"
	elif [[ -n ${qbt_cache_dir} && ${qbt_cache_dir_options} != "bs" && -f ${qbt_dl_file_path} ]]; then
		printf '\n%b\n\n' " ${unicode_blue_light_circle} Extracting ${color_magenta_light}${app_name}${color_end} cached ${color_yellow_light}${source_type}${color_end} files from - ${color_cyan_light}${qbt_cache_dir}/${app_name}.tar.xz${color_end}"
	fi

	# download the remote source file using curl (stage via .tmp to preserve prior cache and leave zero partial files on failure)
	if [[ -L ${qbt_dl_file_path} || (-e ${qbt_dl_file_path} && ! -f ${qbt_dl_file_path}) ]]; then
		_error_tag "${app_name}" "Refusing to use unsafe archive path: ${qbt_dl_file_path}"
	fi
	if [[ ${qbt_cache_dir_options} == "bs" || ! -f ${qbt_dl_file_path} ]]; then
		rm -f -- "${qbt_dl_file_path}.tmp" # unlink any leftover or planted symlink so curl -o cannot write through it
		if ! _curl --create-dirs -o "${qbt_dl_file_path}.tmp" -- "${qbt_dl_source_url}" || [[ ! -s "${qbt_dl_file_path}.tmp" ]]; then
			rm -f -- "${qbt_dl_file_path}.tmp"
			_error_tag "${app_name}" "Failed to download ${qbt_dl_source_url}"
		fi
		mv -f -- "${qbt_dl_file_path}.tmp" "${qbt_dl_file_path}" || _error_tag "${app_name}" "Failed to move downloaded archive into place: ${qbt_dl_file_path}"
	fi

	# Set the extracted dir name to a var to easily use or remove it
	local first_dir

	if ! first_dir=$(_get_archive_dir_name "${qbt_dl_file_path}"); then
		_error_tag "${app_name}" "Archive appears empty or corrupt: ${qbt_dl_file_path}"
	fi

	qbt_dl_folder_path="${qbt_install_dir}/${first_dir}"

	printf '%s\n' "${qbt_dl_source_url}" |& _tee "${qbt_install_dir}/logs/${app_name}_${source_type}_archive_url.log" > /dev/null

	if [[ ${qbt_cache_dir_options} != "bs" ]]; then
		_cmd tar -xf "${qbt_dl_file_path}" -C "${qbt_install_dir}"
		# we don't need to cd into the boost if we download it via source archives

		mkdir -p -- "${qbt_dl_folder_path}${sub_dir}"
		_pushd "${qbt_dl_folder_path}${sub_dir}"
	fi

	_cache_dirs_qbt_env

	if [[ ${qbt_with_qemu} == "no" && ${qbt_restore_host_deps} == "yes" ]]; then
		app_name="${app_name}_host_deps"
	fi

	return
}
#######################################################################################################################################################
# static lib link fix: check for *.so and *.a versions of a lib in the $lib_dir and change the *.so link to point to the static lib e.g. libdl.a
#######################################################################################################################################################
_fix_static_links() {
	local log_name="${app_name}" path file log_lines=""
	for path in "${lib_dir}"/*.a; do
		[[ -f ${path} && ! -L ${path} ]] || continue
		file="${path##*/}"
		ln -fsn -- "${file}" "${lib_dir}/${file%.a}.so"
		log_lines+="${lib_dir}/${file%.a}.so changed to point to ${file}"$'\n'
	done
	[[ -n ${log_lines} ]] && printf '%s' "${log_lines}" |& _tee -a "${qbt_install_dir}/logs/${log_name}-fix-static-links.log" > /dev/null
	return 0
}

_fix_multiarch_static_links() {
	local cross_host="${1}"
	if [[ -d "${qbt_install_dir}/${cross_host}" ]]; then
		local log_name="${cross_host}" multiarch_lib_dir="${qbt_install_dir}/${cross_host}/lib" path file log_lines=""
		for path in "${multiarch_lib_dir}"/*.a; do
			[[ -f ${path} && ! -L ${path} ]] || continue
			file="${path##*/}"
			ln -fsn -- "${file}" "${multiarch_lib_dir}/${file%.a}.so"
			log_lines+="${multiarch_lib_dir}/${file%.a}.so changed to point to ${file}"$'\n'
		done
		[[ -n ${log_lines} ]] && printf '%s' "${log_lines}" |& _tee -a "${qbt_install_dir}/logs/${log_name}-fix-static-links.log" > /dev/null
		return 0
	fi
}
#######################################################################################################################################################
# This function is for removing files and folders we no longer need
#######################################################################################################################################################
_delete_function() {
	if [[ ${qbt_skip_delete} != "yes" ]]; then
		printf '\n%b\n' " ${unicode_green_circle}${color_red_light} Deleting ${app_name} uncached installation files and folders${color_end}"

		local base_app_name="${app_name/_host_deps/}"

		# Safely handle archive deletion
		if [[ -f ${qbt_dl_file_path} ]]; then
			local archive_dir_name
			if archive_dir_name=$(_get_archive_dir_name "${qbt_dl_file_path}"); then
				rm -rf -- "${qbt_install_dir:?}/${archive_dir_name}" "${qbt_install_dir}/${app_name}.tar.xz" "${qbt_install_dir}/${base_app_name}.tar.xz"
			else
				printf '\n%b\n' " ${unicode_red_circle} Warning: Could not safely determine archive directory name for deletion"
			fi
		fi

		# Validate app_name before deletion operations
		if _validate_path "${app_name}" "name"; then
			[[ -d "${qbt_install_dir}/${app_name}" ]] && rm -rf -- "${qbt_install_dir}/${app_name:?}"
			[[ ${base_app_name} != "${app_name}" && -d "${qbt_install_dir}/${base_app_name}" ]] && rm -rf -- "${qbt_install_dir}/${base_app_name:?}"
		else
			printf '\n%b%s\n' " ${unicode_red_circle} Warning: Invalid app_name for deletion: " "${app_name}"
		fi
		cd "${qbt_working_dir}" || exit 1
	else
		printf '\n%b\n' " ${unicode_yellow_circle}${color_red_light} Skipping ${app_name} deletion${color_end}"
	fi
}
#######################################################################################################################################################
# This function handles the Multi Arch dynamics of the script.
#######################################################################################################################################################
_multi_arch() {
	if [[ ${multi_arch_options[${qbt_cross_name}]} == "${qbt_cross_name}" && ${qbt_cross_name} != "default" ]]; then
		if [[ ${os_id} =~ ^(alpine|debian|ubuntu)$ ]]; then
			if [[ ${1} != "bootstrap" ]]; then
				printf '\n%b\n' " ${unicode_green_circle}${text_bold} Using multiarch:${color_end} ${color_yellow_light}arch:${color_end} ${color_blue_light}${qbt_cross_name}${color_end} ${color_yellow_light}host:${color_end} ${color_blue_light}${os_arch} ${os_id}${color_end} ${color_yellow_light}target:${color_end} ${color_blue_light}${qbt_cross_name} ${qbt_cross_target}${color_end}"
			fi
			case "${qbt_cross_name}" in
				armel)
					case "${qbt_cross_target}" in
						alpine)
							qbt_cross_host="arm-linux-musleabi"
							;;&
						debian | ubuntu)
							qbt_cross_host="arm-linux-gnueabi"
							;;&
						*)
							bitness="32"
							cross_arch="armel"
							qbt_cross_boost="gcc-arm"
							qbt_cross_openssl="linux-armv4"
							qbt_cross_qtbase="linux-arm-gnueabi-g++"
							;;
					esac
					;;
				armhf)
					case "${qbt_cross_target}" in
						alpine)
							cross_arch="armhf"
							qbt_cross_host="arm-linux-musleabihf"
							;;&
						debian | ubuntu)
							cross_arch="armhf"
							qbt_cross_host="arm-linux-gnueabihf"
							;;&
						*)
							bitness="32"
							qbt_cross_boost="gcc-arm"
							qbt_cross_openssl="linux-armv4"
							qbt_cross_qtbase="linux-arm-gnueabi-g++"
							;;
					esac
					;;
				armv7)
					case "${qbt_cross_target}" in
						alpine)
							cross_arch="armv7"
							qbt_cross_host="armv7l-linux-musleabihf"
							;;&
						debian | ubuntu)
							cross_arch="armhf"
							qbt_cross_host="arm-linux-gnueabihf"
							;;&
						*)
							bitness="32"
							qbt_cross_boost="gcc-arm"
							qbt_cross_openssl="linux-armv4"
							qbt_cross_qtbase="linux-arm-gnueabi-g++"
							;;
					esac
					;;
				aarch64)
					case "${qbt_cross_target}" in
						alpine)
							cross_arch="aarch64"
							qbt_cross_host="aarch64-linux-musl"
							;;&
						debian | ubuntu)
							cross_arch="arm64"
							qbt_cross_host="aarch64-linux-gnu"
							;;&
						*)
							bitness="64"
							qbt_cross_boost="gcc-arm"
							qbt_cross_openssl="linux-aarch64"
							qbt_cross_qtbase="linux-aarch64-gnu-g++"
							;;
					esac
					;;
				x86_64)
					case "${qbt_cross_target}" in
						alpine)
							cross_arch="x86_64"
							qbt_cross_host="x86_64-linux-musl"
							;;&
						debian | ubuntu)
							cross_arch="amd64"
							qbt_cross_host="x86_64-linux-gnu"
							;;&
						*)
							bitness="64"
							qbt_cross_boost=""
							qbt_cross_openssl="linux-x86_64"
							qbt_cross_qtbase="linux-g++-64"
							;;
					esac
					;;
				x86)
					case "${qbt_cross_target}" in
						alpine)
							cross_arch="x86"
							qbt_cross_host="i686-linux-musl"
							;;&
						debian | ubuntu)
							cross_arch="i386"
							qbt_cross_host="i686-linux-gnu"
							;;&
						*)
							bitness="32"
							qbt_cross_boost=""
							qbt_cross_openssl="linux-x86"
							qbt_cross_qtbase="linux-g++-32"
							;;
					esac
					;;
				s390x)
					case "${qbt_cross_target}" in
						alpine)
							qbt_cross_host="s390x-linux-musl"
							;;&
						debian | ubuntu)
							qbt_cross_host="s390x-linux-gnu"
							;;&
						*)
							cross_arch="s390x"
							bitness="64"
							qbt_cross_boost="gcc-s390x"
							qbt_cross_openssl="linux64-s390x"
							qbt_cross_qtbase="linux-g++-64"
							;;
					esac
					;;
				powerpc)
					case "${qbt_cross_target}" in
						alpine)
							qbt_cross_host="powerpc-linux-musl"
							;;&
						debian | ubuntu)
							qbt_cross_host="powerpc-linux-gnu"
							;;&
						*)
							bitness="32"
							cross_arch="powerpc"
							qbt_cross_boost="gcc-ppc"
							qbt_cross_openssl="linux-ppc"
							qbt_cross_qtbase="linux-g++-32"
							;;
					esac
					;;
				ppc64el)
					case "${qbt_cross_target}" in
						alpine)
							qbt_cross_host="powerpc64le-linux-musl"
							;;&
						debian | ubuntu)
							qbt_cross_host="powerpc64le-linux-gnu"
							;;&
						*)
							bitness="64"
							cross_arch="ppc64el"
							qbt_cross_boost="gcc-ppc64el"
							qbt_cross_openssl="linux-ppc64le"
							qbt_cross_qtbase="linux-g++-64"
							;;
					esac
					;;
				mips)
					case "${qbt_cross_target}" in
						alpine)
							qbt_cross_host="mips-linux-musl"
							;;&
						debian | ubuntu)
							qbt_cross_host="mips-linux-gnu"
							;;&
						*)
							bitness="32"
							cross_arch="mips"
							qbt_cross_boost="gcc-mips"
							qbt_cross_openssl="linux-mips32"
							qbt_cross_qtbase="linux-g++-32"
							;;
					esac
					;;
				mipsel)
					case "${qbt_cross_target}" in
						alpine)
							qbt_cross_host="mipsel-linux-musl"
							;;&
						debian | ubuntu)
							qbt_cross_host="mipsel-linux-gnu"
							;;&
						*)
							bitness="32"
							cross_arch="mipsel"
							qbt_cross_boost="gcc-mipsel"
							qbt_cross_openssl="linux-mips32"
							qbt_cross_qtbase="linux-g++-32"
							;;
					esac
					;;
				mips64)
					case "${qbt_cross_target}" in
						alpine)
							qbt_cross_host="mips64-linux-musl"
							;;&
						debian | ubuntu)
							qbt_cross_host="mips64-linux-gnuabi64"
							;;&
						*)
							bitness="64"
							cross_arch="mips64"
							qbt_cross_boost="gcc-mips64"
							qbt_cross_openssl="linux64-mips64"
							qbt_cross_qtbase="linux-g++-64"
							;;
					esac
					;;
				mips64el)
					case "${qbt_cross_target}" in
						alpine)
							qbt_cross_host="mips64el-linux-musl"
							;;&
						debian | ubuntu)
							qbt_cross_host="mips64el-linux-gnuabi64"
							;;&
						*)
							bitness="64"
							cross_arch="mips64el"
							qbt_cross_boost="gcc-mips64el"
							qbt_cross_openssl="linux64-mips64"
							qbt_cross_qtbase="linux-g++-64"
							;;
					esac
					;;
				riscv64)
					case "${qbt_cross_target}" in
						alpine)
							qbt_cross_host="riscv64-linux-musl"
							;;&
						debian | ubuntu)
							qbt_cross_host="riscv64-linux-gnu"
							;;&
						*)
							bitness="64"
							cross_arch="riscv64"
							qbt_cross_boost="gcc-riscv64"
							qbt_cross_openssl="linux64-riscv64"
							qbt_cross_qtbase="linux-g++-64"
							;;
					esac
					;;
				loongarch64)
					case "${qbt_cross_target}" in
						alpine)
							if [[ ${qbt_qt_version%%.*} == '6' ]]; then
								cross_arch="loongarch64"
								qbt_cross_host="loongarch64-linux-musl"
							else
								printf '\n%b\n\n' " ${unicode_red_circle} The arch ${color_yellow_light}${qbt_cross_name}${color_end} can only be cross built on an Alpine Host with qt6"
								exit 1
							fi
							;;&
						debian | ubuntu)
							printf '\n%b\n\n' " ${unicode_red_circle} The arch ${color_yellow_light}${qbt_cross_name}${color_end} can only be cross built on an Alpine Host with qt6"
							exit 1
							;;
						*)
							bitness="64"
							qbt_cross_boost="gcc-loongarch64"
							qbt_cross_openssl="linux64-loongarch64"
							qbt_cross_qtbase="linux-g++-64"
							;;
					esac
					;;
				*) ;;
			esac

			[[ ${1} == 'info_bootstrap' ]] && return

			mkdir -p -- "${qbt_install_dir}/logs"

			if [[ ${qbt_cross_target} =~ ^(alpine)$ ]]; then
				if [[ ${os_arch} == "aarch64" ]]; then
					qbt_mcm_toolchain_prefix="aarch64"
				elif [[ ${os_arch} == "x86_64" ]]; then
					qbt_mcm_toolchain_prefix="x86_64"
				else
					printf '\n%b\n' " ${unicode_red_circle} We can only crossbuild from a x86_64 or aarch64 host"
					exit 1
				fi

				if [[ ${QBT_MCM_DOCKER} != "YES" ]]; then
					local tc_archive="${qbt_cache_dir:-${qbt_install_dir}}/${qbt_cross_host}.tar.gz"
					if [[ -L ${tc_archive} || (-e ${tc_archive} && ! -f ${tc_archive}) ]]; then
						_error_tag "toolchain" "Refusing to use unsafe toolchain archive path: ${tc_archive}"
					fi
					local toolchain_url
					if [[ -z ${qbt_mcm_tag} ]]; then
						toolchain_url="https://github.com/${qbt_mcm_url}/releases/latest/download/${qbt_mcm_toolchain_prefix}-${qbt_cross_host}.tar.xz"
					else
						toolchain_url="https://github.com/${qbt_mcm_url}/releases/download/${qbt_mcm_tag}/${qbt_mcm_toolchain_prefix}-${qbt_cross_host}.tar.xz"
					fi
					# The archive name holds only the target, so a .url file beside it records the source: a changed qbt_mcm_url or qbt_mcm_tag downloads again.
					# An archive with no .url file (placed by hand, or from an older script) is kept as it is.
					local tc_source=""
					[[ ! -L "${tc_archive}.url" && -f "${tc_archive}.url" ]] && tc_source="$(< "${tc_archive}.url")"
					if [[ ${1} == "bootstrap" || ${qbt_cache_dir_options} == "bs" || ! -f ${tc_archive} || (-n ${tc_source} && ${tc_source} != "${toolchain_url}") ]]; then
						printf '\n%b\n' " ${unicode_blue_light_circle} Downloading ${color_magenta_light}${qbt_cross_host}.tar.gz${color_end} cross toolchain - ${color_cyan_light}${toolchain_url}${color_end}"
						rm -f -- "${tc_archive}.tmp" # unlink any leftover or planted symlink so curl -o cannot write through it
						if ! _curl --create-dirs -o "${tc_archive}.tmp" -- "${toolchain_url}" || [[ ! -s "${tc_archive}.tmp" ]]; then
							rm -f -- "${tc_archive}.tmp"
							_error_tag "toolchain" "Failed to download ${toolchain_url}"
						fi
						mv -f -- "${tc_archive}.tmp" "${tc_archive}" || _error_tag "toolchain" "Failed to move downloaded toolchain into place: ${tc_archive}"
						rm -f -- "${tc_archive}.url" # unlink first so a planted symlink is never written through
						printf '%s\n' "${toolchain_url}" > "${tc_archive}.url"
						tc_source="${toolchain_url}"
					fi

					skip_toolchain_extract="no"
					if [[ ${1} != "bootstrap" && ${qbt_cache_dir_options} != "bs" && ! -L "${qbt_install_dir}/.active-toolchain-info" && -f "${qbt_install_dir}/.active-toolchain-info" ]]; then
						if [[ $(< "${qbt_install_dir}/.active-toolchain-info") == "${qbt_cross_host}.tar.gz${tc_source:+ ${tc_source}}" ]]; then
							if "${qbt_mcm_dir}/bin/${qbt_cross_host}-gcc" -v &> /dev/null; then
								skip_toolchain_extract="yes"
							fi
						fi
					fi

					if [[ ${skip_toolchain_extract} == "yes" ]]; then
						printf '\n%b\n' " ${unicode_blue_light_circle} Extracted ${color_magenta_light}${qbt_cross_host}.tar.gz${color_end} cross toolchain - ${color_cyan_light}${qbt_cache_dir:-${qbt_install_dir}}/${qbt_cross_host}.tar.gz${color_end}"
					else
						printf '\n%b\n' " ${unicode_blue_light_circle} Extracting ${color_magenta_light}${qbt_cross_host}.tar.gz${color_end} cross toolchain - ${color_cyan_light}${qbt_cache_dir:-${qbt_install_dir}}/${qbt_cross_host}.tar.gz${color_end}"
						_cmd tar -xf "${qbt_cache_dir:-${qbt_install_dir}}/${qbt_cross_host}.tar.gz" --strip-components=1 -C "${qbt_install_dir}"
						[[ -L "${qbt_install_dir}/.active-toolchain-info" ]] && rm -f -- "${qbt_install_dir}/.active-toolchain-info"
						printf '%s\n' "${qbt_cross_host}.tar.gz${tc_source:+ ${tc_source}}" > "${qbt_install_dir}/.active-toolchain-info"
					fi

					_pushd "${qbt_install_dir}/bin"
					local f
					for f in "${qbt_cross_host}"-*; do
						[[ -e ${f} ]] || continue
						ln -fsn -- "${f}" "${f#"${qbt_cross_host}-"}"
					done
					_popd

					_fix_multiarch_static_links "${qbt_cross_host}"
				fi

			fi

			if [[ ${qbt_host_deps} == "yes" ]] || [[ ${qbt_with_qemu} == "no" ]]; then
				qbt_use_host_deps="yes"
			fi

			multi_glibc=("--host=${qbt_cross_host}") # ${multi_glibc[@]}
			multi_iconv=("--host=${qbt_cross_host}") # ${multi_iconv[@]}

			if [[ ${qbt_use_host_deps} == "yes" ]]; then
				multi_icu=("--host=${qbt_cross_host}" "-with-cross-build=${qbt_host_deps_path}")
			fi

			multi_openssl=("./Configure" "${qbt_cross_openssl}") # ${multi_openssl[@]}
			multi_qtbase=("-xplatform" "${qbt_cross_qtbase}")    # ${multi_qtbase[@]}

			if [[ ${qbt_build_tool} == 'cmake' ]]; then
				local ar_tool="${qbt_cross_tool_dir}/${qbt_cross_host}-ar"
				local nm_tool="${qbt_cross_tool_dir}/${qbt_cross_host}-nm"
				local ranlib_tool="${qbt_cross_tool_dir}/${qbt_cross_host}-ranlib"

				if [[ ${qbt_use_lto} == "yes" ]]; then
					ar_tool="${qbt_cross_tool_dir}/${qbt_cross_host}-gcc-ar"
					nm_tool="${qbt_cross_tool_dir}/${qbt_cross_host}-gcc-nm"
					ranlib_tool="${qbt_cross_tool_dir}/${qbt_cross_host}-gcc-ranlib"
				fi

				local cmake_c_compiler="-D CMAKE_C_COMPILER=${qbt_cross_tool_dir}/${qbt_cross_host}-gcc"
				local cmake_cxx_compiler="-D CMAKE_CXX_COMPILER=${qbt_cross_tool_dir}/${qbt_cross_host}-g++"
				local cmake_ar="-D CMAKE_AR=${ar_tool}"
				local cmake_nm="-D CMAKE_NM=${nm_tool}"
				local cmake_ranlib="-D CMAKE_RANLIB=${ranlib_tool}"

				local cmake_toolchain=("${cmake_c_compiler}" "${cmake_cxx_compiler}" "${cmake_ar}" "${cmake_nm}" "${cmake_ranlib}")

				multi_zlib=("${cmake_toolchain[@]}")              # ${multi_zlib[@]}
				multi_libtorrent=("${cmake_toolchain[@]}")        # ${multi_libtorrent[@]}
				multi_double_conversion=("${cmake_toolchain[@]}") # ${multi_double_conversion[@]}
				multi_qtbase=("${cmake_toolchain[@]}")            # ${multi_qtbase[@]}
				multi_qttools=("${cmake_toolchain[@]}")           # ${multi_qttools[@]}
				multi_qbittorrent=("${cmake_toolchain[@]}")       # ${multi_qbittorrent[@]}

				if [[ ${qbt_use_host_deps} == "yes" ]]; then
					local qt_host_path="-D QT_HOST_PATH=${qbt_host_deps_path}"
					multi_qtbase+=("${qt_host_path}")      # ${multi_qtbase[@]}
					multi_qttools+=("${qt_host_path}")     # ${multi_qttools[@]}
					multi_qbittorrent+=("${qt_host_path}") # ${multi_qbittorrent[@]}
				fi
			else
				multi_libtorrent=("toolset=${qbt_cross_boost:-gcc}") # ${multi_libtorrent[@]}
				multi_qbittorrent=("--host=${qbt_cross_host}")       # ${multi_qbittorrent[@]}
			fi
			return
		else
			printf '\n%b\n\n' " ${unicode_red_circle} Multiarch only works with Alpine, Debian, or Ubuntu${color_end}"
			exit 1
		fi
	else
		if [[ -n ${qbt_cross_name} && ${qbt_cross_name} == "default" ]]; then
			multi_openssl=("./config") # ${multi_openssl[@]}
			return
		else
			printf '\n%b\n\n' " ${unicode_red_circle} ${qbt_cross_name} is not a valid cross name option from this list:${color_end}"

			local qcn
			while IFS= read -r qcn; do
				printf '   %s\n' "${qcn}"
			done < <(printf '%s\n' "${!multi_arch_options[@]}" | sort)

			printf '\n'
			exit 1
		fi
	fi
}
#######################################################################################################################################################
# Github Actions release info
#######################################################################################################################################################
_release_info() {
	_error_tag

	local remote_revision_version qbt_revision_version="" source_text
	printf '\n%b\n' " ${unicode_green_circle} ${color_yellow_light}Release bootstrapped${color_end}"

	release_info_dir="${qbt_install_dir}/release_info"

	mkdir -p -- "${release_info_dir}"

	cat > "${release_info_dir}/tag.md" <<- TAG_INFO
		${github_tag[qbittorrent]}_${github_tag[libtorrent]}
	TAG_INFO

	cat > "${release_info_dir}/title.md" <<- TITLE_INFO
		qbittorrent ${app_version[qbittorrent]} libtorrent ${app_version[libtorrent]}
	TITLE_INFO

	if _validate_github_repo "${qbt_revision_url}" && _git_git ls-remote -t --refs --exit-code -- "https://github.com/${qbt_revision_url}.git" "refs/tags/${github_tag[qbittorrent]}_${github_tag[libtorrent]}" &> /dev/null; then
		if grep -Eq '"name"[[:space:]]*:[[:space:]]*"dependency-version\.json"' < <(_curl -- "https://api.github.com/repos/${qbt_revision_url}/releases/tags/${github_tag[qbittorrent]}_${github_tag[libtorrent]}"); then
			local max_retries=10 retry_count=0 revision_downloaded=true
			until _curl -- "https://github.com/${qbt_revision_url}/releases/download/${github_tag[qbittorrent]}_${github_tag[libtorrent]}/dependency-version.json" > "${release_info_dir}/remote-dependency-version.json"; do
				((retry_count++))
				if ((retry_count >= max_retries)); then
					printf '%b\n' " ${unicode_yellow_circle} Failed to download dependency-version.json after ${max_retries} attempts, skipping revision check"
					revision_downloaded=false
					break
				fi
				printf '%b\n' "Waiting for dependency-version.json URL. (attempt ${retry_count}/${max_retries})"
				sleep 2
			done

			if [[ ${revision_downloaded} == true && -s "${release_info_dir}/remote-dependency-version.json" ]]; then
				if command -v jq > /dev/null 2>&1; then
					if jq -e 'type == "object"' "${release_info_dir}/remote-dependency-version.json" > /dev/null 2>&1; then
						remote_revision_version="$(jq -r '.revision // empty' < "${release_info_dir}/remote-dependency-version.json" 2> /dev/null)"
					fi
				else
					remote_revision_version="$(sed -rn 's|.*"revision"[[:space:]]*:[[:space:]]*"([0-9]+)".*|\1|p' < "${release_info_dir}/remote-dependency-version.json" | head -n1)"
				fi
				if [[ ${remote_revision_version} =~ ^[0-9]+$ ]]; then
					qbt_revision_version="$((remote_revision_version + 1))"
				fi
			fi
			rm -f -- "${release_info_dir}/remote-dependency-version.json"
		fi
	fi

	# Dependency version info
	printf '{\n  "openssl": "%s",\n  "boost": "%s",\n  "libtorrent_%s": "%s",\n  "qt%s": "%s",\n  "qbittorrent": "%s",\n  "revision": "%s"\n}\n' \
		"${app_version[openssl]}" "${app_version[boost]}" "${qbt_libtorrent_version//\./_}" "${app_version[libtorrent]}" \
		"${qt_version_short_array[0]}" "${app_version[qtbase]}" "${app_version[qbittorrent]}" "${qbt_revision_version:-0}" \
		> "${release_info_dir}/qt${qt_version_short_array[0]}-dependency-version.json"

	[[ ${qbt_workflow_files} == "no" ]] && source_text="source files - direct"
	[[ ${qbt_workflow_files} == "yes" ]] && source_text="source files - workflows: [qbt-workflow-files](https://github.com/userdocs/qbt-workflow-files/releases/latest)"

	cat > "${release_info_dir}/qt${qt_version_short_array[0]}-${qbt_cross_name}-release.md" <<- RELEASE_INFO
		## Build info

		|           Components           |           Version           |
		| :----------------------------: | :-------------------------: |
		|          Qbittorrent           | ${app_version[qbittorrent]} |
		| Qt${qt_version_short_array[0]} |   ${app_version[qtbase]}    |
		|           Libtorrent           | ${app_version[libtorrent]}  |
		|             Boost              |    ${app_version[boost]}    |
		|            OpenSSL             |   ${app_version[openssl]}   |
		|        ${qbt_zlib_type}        |    ${app_version[zlib]}     |
		|            revision            | ${qbt_revision_version:-0}  |

		## Docker containers

		This project does not provide containers for these binaries. It provides a binary that projects can use to do that.

		An example project that provides a complete solution: https://hotio.dev/containers/qbittorrent/

		- [libtorrent versions](https://github.com/userdocs/qbittorrent-nox-static?tab=readme-ov-file#libtorrent-versions) \`v1.2\`, \`v2.0\` and \`v2.1\` builds in a single container
		- Tracks [build revisions](https://github.com/userdocs/qbittorrent-nox-static?tab=readme-ov-file#revisions) for critical patches and dependency updates.
		- wireguard vpn configuration - https://hotio.dev/containers/qbittorrent/#wireguard

		## Architecture and build info

		> [!NOTE]
		> ${source_text}
		>
		> These builds were created on Alpine linux using [custom prebuilt musl toolchains](https://github.com/userdocs/qbt-musl-cross-make/releases/latest) for:

	RELEASE_INFO

	{
		printf '\n%s\n' "|  Crossarch  | Alpine Cross build files | Arch config |                                                             Tuning                                                              |"
		printf '%s\n' "| :---------: | :----------------------: | :---------: | :-----------------------------------------------------------------------------------------------------------------------------: |"
		[[ ${multi_arch_options[${qbt_cross_name}]} == armel ]] && printf '%s\n' "|    armel    |    arm-linux-musleabi    |   armv5te   |                       --with-arch=armv5te --with-tune=arm926ej-s --with-float=soft --with-abi=aapcs-linux                       |"
		[[ ${multi_arch_options[${qbt_cross_name}]} == armhf ]] && printf '%s\n' "|    armhf    |   arm-linux-musleabihf   |   armv6zk   |              --with-arch=armv6kz --with-tune=arm1176jzf-s --with-fpu=vfpv2 --with-float=hard --with-abi=aapcs-linux             |"
		[[ ${multi_arch_options[${qbt_cross_name}]} == armv7 ]] && printf '%s\n' "|    armv7    | armv7l-linux-musleabihf  |   armv7-a   | --with-arch=armv7-a --with-tune=generic-armv7-a --with-fpu=vfpv3-d16 --with-float=hard --with-abi=aapcs-linux --with-mode=thumb |"
		[[ ${multi_arch_options[${qbt_cross_name}]} == aarch64 ]] && printf '%s\n' "|   aarch64   |    aarch64-linux-musl    |   armv8-a   |                                               --with-arch=armv8-a --with-abi=lp64                                               |"
		[[ ${multi_arch_options[${qbt_cross_name}]} == x86_64 ]] && printf '%s\n' "|   x86_64    |    x86_64-linux-musl     |    amd64    |                                                               N/A                                                               |"
		[[ ${multi_arch_options[${qbt_cross_name}]} == x86 ]] && printf '%s\n' "|     x86     |     i686-linux-musl      |    i686     |                                        --with-arch=pentium-m --with-fpmath=sse --with-tune=generic --enable-cld                 |"
		[[ ${multi_arch_options[${qbt_cross_name}]} == s390x ]] && printf '%s\n' "|    s390x    |     s390x-linux-musl     |    zEC12    |                  --with-arch=z196 --with-tune=zEC12 --with-zarch --with-long-double-128 --enable-decimal-float                  |"
		[[ ${multi_arch_options[${qbt_cross_name}]} == powerpc ]] && printf '%s\n' "|   powerpc   |    powerpc-linux-musl    |     ppc     |                                          --enable-secureplt --enable-decimal-float=no                                           |"
		[[ ${multi_arch_options[${qbt_cross_name}]} == ppc64el ]] && printf '%s\n' "| powerpc64le |  powerpc64le-linux-musl  |    ppc64    |                 --with-abi=elfv2 --enable-secureplt --enable-decimal-float=no --enable-targets=powerpcle-linux                  |"
		[[ ${multi_arch_options[${qbt_cross_name}]} == mips ]] && printf '%s\n' "|    mips     |     mips-linux-musl      |    mips32     |                               --with-arch=mips32 --with-mips-plt --with-float=soft --with-abi=32                                |"
		[[ ${multi_arch_options[${qbt_cross_name}]} == mipsel ]] && printf '%s\n' "|   mipsel    |    mipsel-linux-musl     |   mips32    |                               --with-arch=mips32 --with-mips-plt --with-float=soft --with-abi=32                                |"
		[[ ${multi_arch_options[${qbt_cross_name}]} == mips64 ]] && printf '%s\n' "|   mips64    |    mips64-linux-musl     |   mips64    |                      --with-arch=mips3 --with-tune=mips64 --with-mips-plt --with-float=soft --with-abi=64                       |"
		[[ ${multi_arch_options[${qbt_cross_name}]} == mips64el ]] && printf '%s\n' "|  mips64el   |   mips64el-linux-musl    |   mips64    |                      --with-arch=mips3 --with-tune=mips64 --with-mips-plt --with-float=soft --with-abi=64                       |"
		[[ ${multi_arch_options[${qbt_cross_name}]} == riscv64 ]] && printf '%s\n' "|   riscv64   |    riscv64-linux-musl    |   rv64gc    |                                 --with-arch=rv64gc --with-abi=lp64d --enable-autolink-libatomic                                 |"
		[[ ${multi_arch_options[${qbt_cross_name}]} == loongarch64 ]] && printf '%s\n' "|   loongarch64   |    loongarch64-linux-musl    |   la64v1.0    |                                --with-arch=la64v1.0 --with-abi=lp64d                                 |"
		printf '\n'
	} >> "${release_info_dir}/qt${qt_version_short_array[0]}-${qbt_cross_name}-release.md"
	return
}
_write_qbt_env_template() {
	local mode="${1:-full}" target="${script_parent_path}/.qbt_env" tmp_env key val
	if [[ -L ${target} || (-e ${target} && ! -f ${target}) ]]; then
		printf '\n%b%s%b\n\n' " ${unicode_red_circle} Refusing to overwrite unsafe .qbt_env path: ${color_cyan_light}" "${target}" "${color_end}" >&2
		exit 1
	fi
	tmp_env="$(mktemp "${script_parent_path}/.qbt_env.tmp.XXXXXX")" || exit 1
	local -a env_keys=(
		qbt_zlib_type qbt_skip_icu qbt_openssl_tag qbt_boost_tag
		qbt_libtorrent_version qbt_libtorrent_tag qbt_libtorrent_master_jamfile
		qbt_qt_version qbt_qt_tag qbt_qbittorrent_tag qbt_build_dir qbt_build_tool
		qbt_cross_name qbt_mcm_url qbt_patches_url qbt_workflow_files qbt_cache_dir
		qbt_optimise_strip qbt_build_debug qbt_standard qbt_static_ish qbt_optimise
		qbt_with_qemu qbt_host_deps qbt_host_deps_repo qbt_legacy_mode qbt_use_lto
		qbt_linker_mold qbt_advanced_view
	)
	for key in "${env_keys[@]}"; do
		val=""
		if [[ ${mode} != "empty" ]]; then
			case "${key}" in
				qbt_openssl_tag) val="${github_tag[openssl]}" ;;
				qbt_boost_tag) val="${github_tag[boost]}" ;;
				qbt_libtorrent_tag) val="${github_tag[libtorrent]}" ;;
				qbt_qt_tag) val="${github_tag[qtbase]}" ;;
				qbt_qbittorrent_tag) val="${github_tag[qbittorrent]}" ;;
				*) val="${!key}" ;;
			esac
			# Escape the characters that are special inside double quotes so sourcing .qbt_env round-trips the literal value
			val="${val//\\/\\\\}"
			val="${val//\"/\\\"}"
			val="${val//\$/\\\$}"
			val="${val//\`/\\\`}"
		fi
		printf '%s="%s"\n' "${key}" "${val}"
	done > "${tmp_env}"
	if ! mv -f -- "${tmp_env}" "${target}"; then
		rm -f -- "${tmp_env}"
		exit 1
	fi
	printf '\n%b\n\n' " ${unicode_green_light_circle} A template .qbt_env has been created${color_end}"
}
#######################################################################################################################################################
# This is first help section that for triggers that do not require any processing and only provide a static result when using help
#######################################################################################################################################################
if [[ ${BASH_SOURCE[0]} == "${0}" ]]; then
	while (("${#}")); do
		case ${1} in
			-b | --build-directory)
				if [[ -n ${2} && ${2} != -* ]]; then
					qbt_build_dir="${2}"
					shift 2
				else
					printf '\n%b\n\n' " ${unicode_red_circle} You must provide a directory path when using ${color_blue_light}-b${color_end}"
					exit 1
				fi
				;;
			-bs-c | --bootstrap-cmake)
				qbt_build_tool="cmake"
				qbt_build_tool_cli="cmake"
				params1+=("-bs-c")
				shift
				;;
			-c | --cmake)
				qbt_build_tool="cmake"
				qbt_build_tool_cli="cmake"
				shift
				;;
			-d | --debug)
				qbt_build_debug="yes"
				shift
				;;
			-cd | --cache-directory)
				if [[ -n ${2} && ${2} != -* ]]; then
					qbt_cache_dir="${2}"
					[[ ${qbt_cache_dir} =~ ^~(/|$) ]] && qbt_cache_dir="${qbt_cache_dir/#\~/${HOME}}"
					while [[ ${qbt_cache_dir} != "/" && ${qbt_cache_dir} == */ ]]; do
						qbt_cache_dir="${qbt_cache_dir%/}"
					done
					if [[ -n ${3} && ${3} =~ (^rm$|^bs$) ]]; then
						qbt_cache_dir_options="${3}"

						if [[ ${3} == "rm" ]]; then
							resolved_cache_dir="$(_resolve_path "${qbt_cache_dir}")"
							resolved_home="$(_resolve_path "${HOME}")"
							resolved_pwd="$(_resolve_path "${PWD}")"
							if [[ -z ${qbt_cache_dir} || ${qbt_cache_dir} =~ ^(/+|\.|\.\.)$ || ${resolved_cache_dir} =~ ^(/+|\.|\.\.)$ || ${resolved_cache_dir} == "${resolved_home}" || ${resolved_cache_dir} == "${resolved_pwd}" || ${resolved_cache_dir} == "${script_parent_path}" || ${resolved_home} == "${resolved_cache_dir}/"* || ${resolved_pwd} == "${resolved_cache_dir}/"* || ${script_parent_path} == "${resolved_cache_dir}/"* || (-e ${qbt_cache_dir} && ! -d ${qbt_cache_dir} && ! -L ${qbt_cache_dir}) ]] || ! _validate_path "${qbt_cache_dir}" "dir"; then
								printf '\n%b%s%b\n\n' " ${unicode_red_circle} Refusing to remove unsafe cache directory path: ${color_cyan_light}" "${qbt_cache_dir}" "${color_end}"
								exit 1
							fi
							if [[ -d ${qbt_cache_dir} || -L ${qbt_cache_dir} ]]; then
								[[ -d ${qbt_cache_dir} && ! -L ${qbt_cache_dir} ]] && chmod -R u+rwX -- "${qbt_cache_dir}" 2> /dev/null
								if ! rm -rf -- "${qbt_cache_dir}"; then
									printf '\n%b%s%b\n\n' " ${unicode_red_circle} Failed to remove cache directory: ${color_cyan_light}" "${qbt_cache_dir}" "${color_end}" >&2
									exit 1
								fi
							fi
							unset resolved_cache_dir resolved_home resolved_pwd
							printf '\n%b%s%b\n\n' " ${unicode_red_circle} Cache directory removed: ${color_cyan_light}" "${qbt_cache_dir}" "${color_end}"
							exit 0
						fi
						shift 3
					else
						shift 2
					fi
				else
					printf '\n%b\n\n' " ${unicode_red_circle} You must provide a directory path when using ${color_blue_light}-cd${color_end}"
					exit 1
				fi
				;;
			-i | --icu)
				qbt_skip_icu="no"
				qbt_modules_delete["icu"]="false"
				shift
				;;
			-ma | --multi-arch)
				if [[ -n ${2} && ${multi_arch_options[${2}]} == "${2}" ]]; then
					qbt_cross_name="${2}"
					shift 2
				else
					printf '\n%b\n\n' " ${unicode_red_circle} You must provide a valid arch option when using${color_end} ${color_blue_light}-ma${color_end}"
					unset "multi_arch_options[default]"
					for arches in "${multi_arch_options[@]}"; do
						printf '%b\n' " ${unicode_blue_light_circle} ${arches}${color_end}"
					done
					printf '\n%b\n\n' " ${unicode_green_circle} Example usage:${color_blue_light} -ma aarch64${color_end}"
					exit 1
				fi
				;;
			-p | --proxy)
				if [[ -n ${2} && ${2} != -* ]]; then
					qbt_git_proxy=("-c" "http.proxy=${2}" "-c" "http.https://github.com.proxy=${2}")
					qbt_curl_proxy=("--proxy-insecure" "-x" "${2}")
					shift 2
				else
					printf '\n%b\n\n' " ${unicode_red_circle} You must provide a proxy URL when using ${color_blue_light}-p${color_end}"
					exit 1
				fi
				;;
			-o | --optimise)
				if [[ -z ${qbt_cross_name} ]] || [[ ${qbt_cross_name} == "default" ]]; then
					qbt_optimise="yes"
					shift 1
				else
					printf '\n%b\n\n' " ${unicode_red_light_circle} You cannot use the ${color_blue_light}-o${color_end} flag with cross compilation"
					exit 1
				fi
				;;
			-q | --qmake)
				qbt_build_tool="qmake"
				qbt_build_tool_cli="qmake"
				shift
				;;
			-s | --strip)
				qbt_optimise_strip="yes"
				shift
				;;
			-bs-e | --bootstrap-env)
				_write_qbt_env_template "empty"
				exit 0
				;;
			-si | --static-ish)
				if [[ -z ${qbt_cross_name} ]] || [[ ${qbt_cross_name} == "default" ]]; then
					qbt_static_ish="yes"
					shift
				else
					printf '\n%b\n\n' " ${unicode_red_light_circle} You cannot use the ${color_blue_light}-si${color_end} flag with cross compilation"
					exit 1
				fi
				;;
			-sdu | --script-debug-urls)
				script_debug_urls="yes"
				shift
				;;
			-wf | --workflow)
				qbt_workflow_files="yes"
				shift
				;;
			--) # end argument parsing
				shift
				params1+=("--" "${@}")
				break
				;;
			*) # preserve positional arguments
				params1+=("${1}")
				shift
				;;
		esac
	done
	# Set positional arguments in their proper place.
	set -- "${params1[@]}"
	#######################################################################################################################################################
	# Functions part 1: Use some of our functions
	#######################################################################################################################################################
	_set_default_values "${@}" # see functions
	if [[ ${1} == "install" ]]; then
		local_install_help=false
		for install_arg in "${@}"; do
			[[ ${install_arg} == -* ]] && local_install_help=true && break
		done
		if [[ ${local_install_help} == false ]]; then
			unset local_install_help install_arg
			_set_build_directory
			command_privilege=()
			if [[ "$(id -un 2> /dev/null)" != 'root' ]] && sudo -n true &> /dev/null; then
				command_privilege=("sudo" "-E")
			fi
			_install_qbittorrent "${@}"
		fi
		unset local_install_help install_arg
	fi
	_check_dependencies "${@}" && set -- "${filtered_check_dependency_args[@]}" # see functions
	_test_url
	_set_build_directory    # see functions
	_set_module_urls "${@}" # see functions
	_script_version         # see functions
	#######################################################################################################################################################
	# Environment variables - settings positional parameters of flags
	#######################################################################################################################################################
	[[ -n ${qbt_patches_url} && ${qbt_patches_url} != "userdocs/qbittorrent-nox-static" ]] && set -- -pr "${qbt_patches_url}" "${@}"
	[[ -n ${qbt_openssl_tag} ]] && set -- -ot "${qbt_openssl_tag}" "${@}"
	[[ -n ${qbt_boost_tag} ]] && set -- -bt "${qbt_boost_tag}" "${@}"
	[[ -n ${qbt_libtorrent_tag} ]] && set -- -lt "${qbt_libtorrent_tag}" "${@}"
	[[ -n ${qbt_qt_tag} ]] && set -- -qtt "${qbt_qt_tag}" "${@}"
	[[ -n ${qbt_qbittorrent_tag} ]] && set -- -qt "${qbt_qbittorrent_tag}" "${@}"
	#######################################################################################################################################################
	# This section controls our flags that we can pass to the script to modify some variables and behavior.
	#######################################################################################################################################################
	qbt_bs_env_full=false
	qbt_bs_patches=false
	qbt_bs_release=false
	qbt_bs_multi_arch=false
	qbt_bs_all=false
	while (("${#}")); do
		case "${1}" in
			-bs-c | --bootstrap-cmake)
				shift
				;;
			-bs-ef | --bootstrap-env-full)
				qbt_bs_env_full=true
				shift
				;;
			-bs-p | --bootstrap-patches)
				qbt_bs_patches=true
				shift
				;;
			-bs-r | --bootstrap-release)
				qbt_bs_release=true
				shift
				;;
			-bs-ma | --bootstrap-multi-arch)
				if [[ ${multi_arch_options[${qbt_cross_name}]} == "${qbt_cross_name}" && ${qbt_cross_name} != "default" ]]; then
					qbt_bs_multi_arch=true
					shift
				else
					printf '\n%b\n\n' " ${unicode_red_circle} You must provide a valid arch option when using${color_end} ${color_blue_light}-ma${color_end}"
					unset "multi_arch_options[default]"
					for arches in "${multi_arch_options[@]}"; do
						printf '%b\n' " ${unicode_blue_light_circle} ${arches}${color_end}"
					done
					unset arches
					printf '\n%b\n\n' " ${unicode_green_circle} Example usage:${color_blue_light} -ma aarch64 -bs-ma${color_end}"
					exit 1
				fi
				;;
			-bs-a | --bootstrap-all)
				qbt_bs_all=true
				shift
				;;
			-ot | --openssl-tag)
				if [[ -n ${2} && ${2} != -* ]]; then
					qbt_default_openssl_github_tag="${github_tag[openssl]}"
					if [[ ${2} == "lts" ]]; then
						github_tag[openssl]="$(_git_git ls-remote -q -t --refs "${github_url[openssl]}" | awk -v prefix="refs/tags/openssl-${qbt_openssl_lts}" 'index($2, prefix) == 1 { c = substr($2, length(prefix) + 1, 1); if (c == "." || c == "-" || c == "") { sub("refs/tags/", "", $2); sub("(.*)(rc|alpha|beta)(.*)", "", $2); if ($2 != "") print $2 } }' | sort -rV | head -n1)"
						[[ -z ${github_tag[openssl]} ]] && github_tag[openssl]="error_tag"
					else
						github_tag[openssl]="$(_git "${github_url[openssl]}" -t "${2}")"
					fi
					app_version[openssl]="${github_tag[openssl]#openssl-}"
					source_archive_url[openssl]="https://github.com/openssl/openssl/releases/download/${github_tag[openssl]}/${github_tag[openssl]}.tar.gz"
					if [[ ${github_tag[openssl]} != "error_tag" ]] && _curl -sfLI "${source_archive_url[openssl]}" &> /dev/null; then
						source_default[openssl]="file"
					else
						source_default[openssl]="folder"
					fi

					# if qbt_default_openssl_github_tag is the same as the define tag, don't override.
					if [[ ${qbt_default_openssl_github_tag} != "${github_tag[openssl]}" ]]; then
						qbt_workflow_override[openssl]="yes"
					fi
					unset qbt_default_openssl_github_tag

					_test_git_output "${github_tag[openssl]}" "openssl" "${2}"
					shift 2
				else
					printf '\n%b\n\n' " ${unicode_red_circle} ${color_yellow_light}You must provide a tag for this switch:${color_end} ${color_blue_light}${1} TAG ${color_end}"
					exit 1
				fi
				;;
			-bt | --boost-tag)
				if [[ -n ${2} && ${2} != -* ]]; then
					qbt_default_boost_github_tag="${github_tag[boost]}"
					github_tag[boost]="$(_git "${github_url[boost]}" -t "${2}")"
					app_version[boost]="${github_tag[boost]#boost-}"
					_boost_url

					# if qbt_default_boost_github_tag is the same as the define tag, don't override.
					if [[ ${qbt_default_boost_github_tag} != "${github_tag[boost]}" ]]; then
						qbt_workflow_override[boost]="yes"
					fi
					unset qbt_default_boost_github_tag

					_test_git_output "${github_tag[boost]}" "boost" "${2}"
					shift 2
				else
					printf '\n%b\n\n' " ${unicode_red_circle} ${color_yellow_light}You must provide a tag for this switch:${color_end} ${color_blue_light}${1} TAG ${color_end}"
					exit 1
				fi
				;;
			-n | --no-delete)
				qbt_skip_delete="yes"
				shift
				;;
			-m | --master)
				github_tag[libtorrent]="$(_git "${github_url[libtorrent]}" -t "RC_${qbt_libtorrent_version//./_}")"
				app_version[libtorrent]="${github_tag[libtorrent]}"
				qbt_workflow_override[libtorrent]="yes"
				source_default[libtorrent]="folder"
				source_archive_url[libtorrent]="https://github.com/arvidn/libtorrent/archive/refs/heads/${github_tag[libtorrent]}.tar.gz"
				_test_git_output "${github_tag[libtorrent]}" "libtorrent" "RC_${qbt_libtorrent_version//./_}"
				_libtorrent_v2_iconv_check
				github_tag[qbittorrent]="$(_git "${github_url[qbittorrent]}" -t "master")"
				app_version[qbittorrent]="${github_tag[qbittorrent]#release-}"
				qbt_workflow_override[qbittorrent]="yes"
				source_default[qbittorrent]="folder"
				source_archive_url[qbittorrent]="https://github.com/qbittorrent/qBittorrent/archive/refs/heads/${github_tag[qbittorrent]}.tar.gz"
				_test_git_output "${github_tag[qbittorrent]}" "qbittorrent" "master"
				shift
				;;
			-lm | --libtorrent-master)
				github_tag[libtorrent]="$(_git "${github_url[libtorrent]}" -t "RC_${qbt_libtorrent_version//./_}")"
				app_version[libtorrent]="${github_tag[libtorrent]}"
				source_default[libtorrent]="folder"
				qbt_workflow_override[libtorrent]="yes"
				source_archive_url[libtorrent]="https://github.com/arvidn/libtorrent/archive/refs/heads/${github_tag[libtorrent]}.tar.gz"
				_test_git_output "${github_tag[libtorrent]}" "libtorrent" "RC_${qbt_libtorrent_version//./_}"
				_libtorrent_v2_iconv_check
				shift
				;;
			-lt | --libtorrent-tag)
				if [[ -n ${2} && ${2} != -* ]]; then
					qbt_default_libtorrent_github_tag="${github_tag[libtorrent]}"
					github_tag[libtorrent]="$(_git "${github_url[libtorrent]}" -t "$2")"
					if [[ ${github_tag[libtorrent]} =~ ^RC_ ]]; then
						app_version[libtorrent]="${github_tag[libtorrent]/RC_/}"
						app_version[libtorrent]="${app_version[libtorrent]//_/\.}"
					elif [[ ${github_tag[libtorrent]} =~ ^libtorrent- ]]; then
						app_version[libtorrent]="${github_tag[libtorrent]#libtorrent-}"
						app_version[libtorrent]="${app_version[libtorrent]//_/\.}"
					elif [[ ${github_tag[libtorrent]} =~ ^libtorrent_ ]]; then
						app_version[libtorrent]="${github_tag[libtorrent]#libtorrent_}"
						app_version[libtorrent]="${app_version[libtorrent]//_/\.}"
					elif [[ ${github_tag[libtorrent]} =~ ^v[0-9] ]]; then
						app_version[libtorrent]="${github_tag[libtorrent]#v}"
					else
						app_version[libtorrent]="${github_tag[libtorrent]}"
					fi
					source_archive_url[libtorrent]="https://github.com/arvidn/libtorrent/releases/download/${github_tag[libtorrent]}/libtorrent-rasterbar-${app_version[libtorrent]}.tar.gz"
					if [[ ${github_tag[libtorrent]} != "error_tag" ]] && _curl -sfLI "${source_archive_url[libtorrent]}" &> /dev/null; then
						source_default[libtorrent]="file"
					else
						source_default[libtorrent]="folder"
					fi

					# if qbt_default_libtorrent_github_tag is the same as the define tag, don't override.
					if [[ ${qbt_default_libtorrent_github_tag} != "${github_tag[libtorrent]}" ]]; then
						qbt_workflow_override[libtorrent]="yes"
					fi
					unset qbt_default_libtorrent_github_tag

					if [[ ${github_tag[libtorrent]} != "error_tag" ]]; then
						read -ra lt_version_short_array <<< "${app_version[libtorrent]//\./ }"
						if [[ ${lt_version_short_array[0]} =~ ^[0-9]+$ ]]; then
							if [[ -n ${lt_version_short_array[1]} ]]; then
								qbt_libtorrent_version="${lt_version_short_array[0]}.${lt_version_short_array[1]}"
							else
								qbt_libtorrent_version="${lt_version_short_array[0]}"
							fi
						fi
						[[ ${github_tag[libtorrent]} =~ ^RC_ ]] && app_version[libtorrent]="RC_${app_version[libtorrent]//\./_}" # set back to RC_... so that release info has proper version context
					fi

					_test_git_output "${github_tag[libtorrent]}" "libtorrent" "$2"

					_libtorrent_v2_iconv_check

					shift 2
				else
					printf '\n%b\n\n' " ${unicode_red_circle} ${color_yellow_light}You must provide a tag for this switch:${color_end} ${color_blue_light}${1} TAG ${color_end}"
					exit 1
				fi
				;;
			-pr | --patch-repo)
				if [[ -n ${2} && ${2} != -* ]]; then
					read -ra patch_repo_checks <<< "${2}"
					for patch_repo_check in "${patch_repo_checks[@]}"; do
						if ! _validate_github_repo "${patch_repo_check}" || ! _curl -sfLI -- "https://github.com/${patch_repo_check}" &> /dev/null; then
							printf '\n%b\n' " ${unicode_red_circle} ${color_yellow_light}This repo does not exist:${color_end}"
							printf '\n%b%s%b\n' "   ${color_cyan_light}https://github.com/" "${patch_repo_check}" "${color_end}"
							printf '\n%b\n\n' " ${unicode_yellow_circle} ${color_yellow_light}Please provide a valid username and repo.${color_end}"
							exit 1
						fi
					done
					unset patch_repo_check patch_repo_checks
					qbt_patches_url="${2}"
					shift 2
				else
					printf '\n%b\n\n' " ${unicode_red_circle} ${color_yellow_light}You must provide a tag for this switch:${color_end} ${color_blue_light}${1} username/repo ${color_end}"
					exit 1
				fi
				;;
			-qm | --qbittorrent-master)
				github_tag[qbittorrent]="$(_git "${github_url[qbittorrent]}" -t "master")"
				app_version[qbittorrent]="${github_tag[qbittorrent]#release-}"
				source_default[qbittorrent]="folder"
				qbt_workflow_override[qbittorrent]="yes"
				source_archive_url[qbittorrent]="https://github.com/qbittorrent/qBittorrent/archive/refs/heads/${github_tag[qbittorrent]}.tar.gz"
				_test_git_output "${github_tag[qbittorrent]}" "qbittorrent" "master"
				shift
				;;
			-qt | --qbittorrent-tag)
				if [[ -n ${2} && ${2} != -* ]]; then
					qbt_default_qbittorrent_github_tag="${github_tag[qbittorrent]}"
					github_tag[qbittorrent]="$(_git "${github_url[qbittorrent]}" -t "$2")"
					app_version[qbittorrent]="${github_tag[qbittorrent]#release-}"
					if [[ ${github_tag[qbittorrent]} =~ ^release- ]]; then
						source_archive_url[qbittorrent]="https://github.com/qbittorrent/qBittorrent/archive/refs/tags/${github_tag[qbittorrent]}.tar.gz"
					else
						source_archive_url[qbittorrent]="https://github.com/qbittorrent/qBittorrent/archive/refs/heads/${github_tag[qbittorrent]}.tar.gz"
					fi
					if [[ ${github_tag[qbittorrent]} != "error_tag" ]] && _curl -sfLI "${source_archive_url[qbittorrent]}" &> /dev/null; then
						source_default[qbittorrent]="file"
					else
						source_default[qbittorrent]="folder"
					fi

					# if qbt_default_qbittorrent_github_tag is the same as the define tag, don't override.
					if [[ ${qbt_default_qbittorrent_github_tag} != "${github_tag[qbittorrent]}" ]]; then
						qbt_workflow_override[qbittorrent]="yes"
					fi
					unset qbt_default_qbittorrent_github_tag

					_test_git_output "${github_tag[qbittorrent]}" "qbittorrent" "$2"
					shift 2
				else
					printf '\n%b\n\n' " ${unicode_red_circle} ${color_yellow_light}You must provide a tag for this switch:${color_end} ${color_blue_light}${1} TAG ${color_end}"
					exit 1
				fi
				;;
			-qtt | --qt-tag)
				if [[ -n ${2} && ${2} != -* ]]; then
					qbt_default_qtbase_github_tag="${github_tag[qtbase]}"
					github_tag[qtbase]="$(_git "${github_url[qtbase]}" -t "${2}")"
					github_tag[qttools]="$(_git "${github_url[qttools]}" -t "${2}")"
					app_version[qtbase]="${github_tag[qtbase]#v}"
					app_version[qtbase]="${app_version[qtbase]//-lts-lgpl/}"
					app_version[qttools]="${github_tag[qttools]#v}"
					app_version[qttools]="${app_version[qttools]//-lts-lgpl/}"

					# if qbt_default_qtbase_github_tag is the same as the define tag, don't override.
					if [[ ${qbt_default_qtbase_github_tag} != "${github_tag[qtbase]}" ]]; then
						source_default[qtbase]="folder"
						source_default[qttools]="folder"
						qbt_workflow_override[qtbase]="yes"
						qbt_workflow_override[qttools]="yes"
					fi
					unset qbt_default_qtbase_github_tag

					if [[ ${github_tag[qtbase]} != "error_tag" && ${github_tag[qttools]} != "error_tag" ]]; then
						if [[ ${app_version[qtbase]} =~ ^[0-9]+(\.[0-9]+)? ]]; then
							qbt_qt_version="${app_version[qtbase]%%.*}"
							read -ra qt_version_short_array <<< "${app_version[qtbase]//\./ }"
							qt_version_short="${qt_version_short_array[0]}.${qt_version_short_array[1]:-0}"
						fi
						if [[ ${qbt_qt_version} =~ ^6 ]]; then
							source_archive_url[qtbase]="https://download.qt.io/official_releases/qt/${qt_version_short}/${app_version[qtbase]}/submodules/qtbase-everywhere-src-${app_version[qtbase]}.tar.xz"
							source_archive_url[qttools]="https://download.qt.io/official_releases/qt/${qt_version_short}/${app_version[qttools]}/submodules/qttools-everywhere-src-${app_version[qttools]}.tar.xz"
						else
							source_archive_url[qtbase]="https://download.qt.io/archive/qt/${qt_version_short}/${app_version[qtbase]}/submodules/qtbase-everywhere-opensource-src-${app_version[qtbase]}.tar.xz"
							source_archive_url[qttools]="https://download.qt.io/archive/qt/${qt_version_short}/${app_version[qttools]}/submodules/qttools-everywhere-opensource-src-${app_version[qttools]}.tar.xz"
						fi
					fi
					_test_git_output "${github_tag[qtbase]}" "qtbase" "${2}"
					_test_git_output "${github_tag[qttools]}" "qttools" "${2}"

					if [[ ${github_tag[qtbase]} != "error_tag" ]] && [[ (${qbt_build_tool} == "cmake" && ${app_version[qtbase]} =~ ^5) || (${qbt_build_tool} == "qmake" && ${app_version[qtbase]} =~ ^6) ]]; then
						printf '\n%b\n' " ${unicode_red_circle} Please use a correct qt and build tool combination"
						printf '\n%b\n' " ${unicode_green_circle} qt5 + qmake ${unicode_green_circle} qt6 + cmake ${unicode_red_circle} qt5 + cmake ${unicode_red_circle} qt6 + qmake"
						_print_env
						exit 1
					fi
					shift 2
				else
					printf '\n%b\n\n' " ${unicode_red_circle} ${color_yellow_light}You must provide a tag for this switch:${color_end} ${color_blue_light}${1} TAG ${color_end}"
					exit 1
				fi
				;;
			-h | --help)
				printf '\n%b\n\n' " ${text_bold}${text_underlined}Here are a list of available options${color_end}"
				printf '%b\n' " ${color_green}Use:${color_end} ${color_blue_light}-b${color_end}     ${text_dim}or${color_end} ${color_blue_light}--build-directory${color_end}       ${color_yellow}Help:${color_end} ${color_blue_light}-h-b${color_end}     ${text_dim}or${color_end} ${color_blue_light}--help-build-directory${color_end}"
				printf '%b\n' " ${color_green}Use:${color_end} ${color_blue_light}-bt${color_end}    ${text_dim}or${color_end} ${color_blue_light}--boost-tag${color_end}             ${color_yellow}Help:${color_end} ${color_blue_light}-h-bt${color_end}    ${text_dim}or${color_end} ${color_blue_light}--help-boost-tag${color_end}"
				printf '%b\n' " ${color_green}Use:${color_end} ${color_blue_light}-c${color_end}     ${text_dim}or${color_end} ${color_blue_light}--cmake${color_end}                 ${color_yellow}Help:${color_end} ${color_blue_light}-h-c${color_end}     ${text_dim}or${color_end} ${color_blue_light}--help-cmake${color_end}"
				printf '%b\n' " ${color_green}Use:${color_end} ${color_blue_light}-cd${color_end}    ${text_dim}or${color_end} ${color_blue_light}--cache-directory${color_end}       ${color_yellow}Help:${color_end} ${color_blue_light}-h-cd${color_end}    ${text_dim}or${color_end} ${color_blue_light}--help-cache-directory${color_end}"
				printf '%b\n' " ${color_green}Use:${color_end} ${color_blue_light}-d${color_end}     ${text_dim}or${color_end} ${color_blue_light}--debug${color_end}                 ${color_yellow}Help:${color_end} ${color_blue_light}-h-d${color_end}     ${text_dim}or${color_end} ${color_blue_light}--help-debug${color_end}"
				printf '%b\n' " ${color_green}Use:${color_end} ${color_blue_light}-bs-e${color_end}  ${text_dim}or${color_end} ${color_blue_light}--bootstrap-env${color_end}         ${color_yellow}Help:${color_end} ${color_blue_light}-h-bs-e${color_end}  ${text_dim}or${color_end} ${color_blue_light}--help-bootstrap-env${color_end}"
				printf '%b\n' " ${color_green}Use:${color_end} ${color_blue_light}-bs-ef${color_end} ${text_dim}or${color_end} ${color_blue_light}--bootstrap-env-full${color_end}    ${color_yellow}Help:${color_end} ${color_blue_light}-h-bs-ef${color_end} ${text_dim}or${color_end} ${color_blue_light}--help-bootstrap-env-full${color_end}"
				printf '%b\n' " ${color_green}Use:${color_end} ${color_blue_light}-bs-p${color_end}  ${text_dim}or${color_end} ${color_blue_light}--bootstrap-patches${color_end}     ${color_yellow}Help:${color_end} ${color_blue_light}-h-bs-p${color_end}  ${text_dim}or${color_end} ${color_blue_light}--help-bootstrap-patches${color_end}"
				printf '%b\n' " ${color_green}Use:${color_end} ${color_blue_light}-bs-c${color_end}  ${text_dim}or${color_end} ${color_blue_light}--bootstrap-cmake${color_end}       ${color_yellow}Help:${color_end} ${color_blue_light}-h-bs-c${color_end}  ${text_dim}or${color_end} ${color_blue_light}--help-bootstrap-cmake${color_end}"
				printf '%b\n' " ${color_green}Use:${color_end} ${color_blue_light}-bs-r${color_end}  ${text_dim}or${color_end} ${color_blue_light}--bootstrap-release${color_end}     ${color_yellow}Help:${color_end} ${color_blue_light}-h-bs-r${color_end}  ${text_dim}or${color_end} ${color_blue_light}--help-bootstrap-release${color_end}"
				printf '%b\n' " ${color_green}Use:${color_end} ${color_blue_light}-bs-ma${color_end} ${text_dim}or${color_end} ${color_blue_light}--bootstrap-multi-arch${color_end}  ${color_yellow}Help:${color_end} ${color_blue_light}-h-bs-ma${color_end} ${text_dim}or${color_end} ${color_blue_light}--help-bootstrap-multi-arch${color_end}"
				printf '%b\n' " ${color_green}Use:${color_end} ${color_blue_light}-bs-a${color_end}  ${text_dim}or${color_end} ${color_blue_light}--bootstrap-all${color_end}         ${color_yellow}Help:${color_end} ${color_blue_light}-h-bs-a${color_end}  ${text_dim}or${color_end} ${color_blue_light}--help-bootstrap-all${color_end}"
				printf '%b\n' " ${color_green}Use:${color_end} ${color_blue_light}-i${color_end}     ${text_dim}or${color_end} ${color_blue_light}--icu${color_end}                   ${color_yellow}Help:${color_end} ${color_blue_light}-h-i${color_end}     ${text_dim}or${color_end} ${color_blue_light}--help-icu${color_end}"
				printf '%b\n' " ${color_green}Use:${color_end} ${color_blue_light}-lm${color_end}    ${text_dim}or${color_end} ${color_blue_light}--libtorrent-master${color_end}     ${color_yellow}Help:${color_end} ${color_blue_light}-h-lm${color_end}    ${text_dim}or${color_end} ${color_blue_light}--help-libtorrent-master${color_end}"
				printf '%b\n' " ${color_green}Use:${color_end} ${color_blue_light}-lt${color_end}    ${text_dim}or${color_end} ${color_blue_light}--libtorrent-tag${color_end}        ${color_yellow}Help:${color_end} ${color_blue_light}-h-lt${color_end}    ${text_dim}or${color_end} ${color_blue_light}--help-libtorrent-tag${color_end}"
				printf '%b\n' " ${color_green}Use:${color_end} ${color_blue_light}-m${color_end}     ${text_dim}or${color_end} ${color_blue_light}--master${color_end}                ${color_yellow}Help:${color_end} ${color_blue_light}-h-m${color_end}     ${text_dim}or${color_end} ${color_blue_light}--help-master${color_end}"
				printf '%b\n' " ${color_green}Use:${color_end} ${color_blue_light}-ma${color_end}    ${text_dim}or${color_end} ${color_blue_light}--multi-arch${color_end}            ${color_yellow}Help:${color_end} ${color_blue_light}-h-ma${color_end}    ${text_dim}or${color_end} ${color_blue_light}--help-multiarch${color_end}"
				printf '%b\n' " ${color_green}Use:${color_end} ${color_blue_light}-n${color_end}     ${text_dim}or${color_end} ${color_blue_light}--no-delete${color_end}             ${color_yellow}Help:${color_end} ${color_blue_light}-h-n${color_end}     ${text_dim}or${color_end} ${color_blue_light}--help-no-delete${color_end}"
				printf '%b\n' " ${color_green}Use:${color_end} ${color_blue_light}-ot${color_end}    ${text_dim}or${color_end} ${color_blue_light}--openssl-tag${color_end}           ${color_yellow}Help:${color_end} ${color_blue_light}-h-ot${color_end}    ${text_dim}or${color_end} ${color_blue_light}--help-openssl-tag${color_end}"
				printf '%b\n' " ${color_green}Use:${color_end} ${color_blue_light}-o${color_end}     ${text_dim}or${color_end} ${color_blue_light}--optimise${color_end}              ${color_yellow}Help:${color_end} ${color_blue_light}-h-o${color_end}     ${text_dim}or${color_end} ${color_blue_light}--help-optimise${color_end}"
				printf '%b\n' " ${color_green}Use:${color_end} ${color_blue_light}-p${color_end}     ${text_dim}or${color_end} ${color_blue_light}--proxy${color_end}                 ${color_yellow}Help:${color_end} ${color_blue_light}-h-p${color_end}     ${text_dim}or${color_end} ${color_blue_light}--help-proxy${color_end}"
				printf '%b\n' " ${color_green}Use:${color_end} ${color_blue_light}-pr${color_end}    ${text_dim}or${color_end} ${color_blue_light}--patch-repo${color_end}            ${color_yellow}Help:${color_end} ${color_blue_light}-h-pr${color_end}    ${text_dim}or${color_end} ${color_blue_light}--help-patch-repo${color_end}"
				printf '%b\n' " ${color_green}Use:${color_end} ${color_blue_light}-q${color_end}     ${text_dim}or${color_end} ${color_blue_light}--qmake${color_end}                 ${color_yellow}Help:${color_end} ${color_blue_light}-h-q${color_end}     ${text_dim}or${color_end} ${color_blue_light}--help-qmake${color_end}"
				printf '%b\n' " ${color_green}Use:${color_end} ${color_blue_light}-qm${color_end}    ${text_dim}or${color_end} ${color_blue_light}--qbittorrent-master${color_end}    ${color_yellow}Help:${color_end} ${color_blue_light}-h-qm${color_end}    ${text_dim}or${color_end} ${color_blue_light}--help-qbittorrent-master${color_end}"
				printf '%b\n' " ${color_green}Use:${color_end} ${color_blue_light}-qt${color_end}    ${text_dim}or${color_end} ${color_blue_light}--qbittorrent-tag${color_end}       ${color_yellow}Help:${color_end} ${color_blue_light}-h-qt${color_end}    ${text_dim}or${color_end} ${color_blue_light}--help-qbittorrent-tag${color_end}"
				printf '%b\n' " ${color_green}Use:${color_end} ${color_blue_light}-qtt${color_end}   ${text_dim}or${color_end} ${color_blue_light}--qt-tag${color_end}                ${color_yellow}Help:${color_end} ${color_blue_light}-h-qtt${color_end}   ${text_dim}or${color_end} ${color_blue_light}--help-qt-tag${color_end}"
				printf '%b\n' " ${color_green}Use:${color_end} ${color_blue_light}-sdu${color_end}   ${text_dim}or${color_end} ${color_blue_light}--script-debug-urls${color_end}     ${color_yellow}Help:${color_end} ${color_blue_light}-h-sdu${color_end}   ${text_dim}or${color_end} ${color_blue_light}--help-script-debug-urls${color_end}"
				printf '%b\n' " ${color_green}Use:${color_end} ${color_blue_light}-si${color_end}    ${text_dim}or${color_end} ${color_blue_light}--static-ish${color_end}            ${color_yellow}Help:${color_end} ${color_blue_light}-h-si${color_end}    ${text_dim}or${color_end} ${color_blue_light}--help-static-ish${color_end}"
				printf '%b\n' " ${color_green}Use:${color_end} ${color_blue_light}-s${color_end}     ${text_dim}or${color_end} ${color_blue_light}--strip${color_end}                 ${color_yellow}Help:${color_end} ${color_blue_light}-h-s${color_end}     ${text_dim}or${color_end} ${color_blue_light}--help-strip${color_end}"
				printf '%b\n' " ${color_green}Use:${color_end} ${color_blue_light}-wf${color_end}    ${text_dim}or${color_end} ${color_blue_light}--workflow${color_end}              ${color_yellow}Help:${color_end} ${color_blue_light}-h-wf${color_end}    ${text_dim}or${color_end} ${color_blue_light}--help-workflow${color_end}"
				printf '\n%b\n' " ${text_bold}${text_underlined}Module specific help - flags are used with the modules listed here.${color_end}"
				printf '\n%b\n' " ${color_green}Use:${color_end} ${color_magenta_light}all${color_end} ${text_dim}or${color_end} ${color_magenta_light}module-name${color_end}          ${color_green}Usage:${color_end} ${color_cyan_light}${qbt_working_dir_short}/${script_basename}${color_end} ${color_magenta_light}all${color_end} ${color_blue_light}-i${color_end}"
				printf '\n%b\n' " ${text_dim}${color_magenta_light}all${color_end} ${text_dim}----------------${color_end} ${text_dim}${color_yellow_light}optional${color_end} ${text_dim}Recommended method to install all modules${color_end}"
				printf '%b\n' " ${text_dim}${color_magenta_light}install${color_end} ${text_dim}------------${color_end} ${text_dim}${color_yellow_light}optional${color_end} ${text_dim}Install the ${text_dim}${color_cyan_light}${qbt_install_dir_short}/completed/qbittorrent-nox${color_end} ${text_dim}binary${color_end}"
				[[ ${os_id} =~ ^(debian|ubuntu)$ ]] && printf '%b\n' " ${text_dim}${color_magenta_light}glibc${color_end} ${text_dim}--------------${color_end} ${text_dim}${color_red_light}required${color_end} ${text_dim}Build libc locally to statically link nss${color_end}"
				printf '%b\n' " ${text_dim}${color_magenta_light}zlib${color_end} ${text_dim}---------------${color_end} ${text_dim}${color_red_light}required${color_end} ${text_dim}Build zlib locally${color_end}"
				printf '%b\n' " ${text_dim}${color_magenta_light}iconv${color_end} ${text_dim}--------------${color_end} ${text_dim}${color_red_light}required${color_end} ${text_dim}Build iconv locally (libtorrent v1.2 only)${color_end}"
				printf '%b\n' " ${text_dim}${color_magenta_light}icu${color_end} ${text_dim}----------------${color_end} ${text_dim}${color_yellow_light}optional${color_end} ${text_dim}Build ICU locally${color_end}"
				printf '%b\n' " ${text_dim}${color_magenta_light}openssl${color_end} ${text_dim}------------${color_end} ${text_dim}${color_red_light}required${color_end} ${text_dim}Build openssl locally${color_end}"
				printf '%b\n' " ${text_dim}${color_magenta_light}boost${color_end} ${text_dim}--------------${color_end} ${text_dim}${color_red_light}required${color_end} ${text_dim}Download, extract and build the boost library files${color_end}"
				printf '%b\n' " ${text_dim}${color_magenta_light}libtorrent${color_end} ${text_dim}---------${color_end} ${text_dim}${color_red_light}required${color_end} ${text_dim}Build libtorrent locally${color_end}"
				# printf '%b\n' " ${text_dim}${color_magenta_light}double_conversion${color_end} ${text_dim}--${color_end} ${text_dim}${color_red_light}required${color_end} ${text_dim}A cmake + Qt6 build component on modern OS only.${color_end}"
				printf '%b\n' " ${text_dim}${color_magenta_light}qtbase${color_end} ${text_dim}-------------${color_end} ${text_dim}${color_red_light}required${color_end} ${text_dim}Build qtbase locally${color_end}"
				printf '%b\n' " ${text_dim}${color_magenta_light}qttools${color_end} ${text_dim}------------${color_end} ${text_dim}${color_red_light}required${color_end} ${text_dim}Build qttools locally${color_end}"
				printf '%b\n' " ${text_dim}${color_magenta_light}qbittorrent${color_end} ${text_dim}--------${color_end} ${text_dim}${color_red_light}required${color_end} ${text_dim}Build qbittorrent locally${color_end}"

				printf '\n%b\n\n' " ${text_bold}${text_underlined}env help - supported exportable environment variables${color_end}"

				printf '%b\n' " ${text_dim}${color_magenta_light}export qbt_zlib_type=\"\"${color_end} ${text_dim}-----------------${color_end} ${text_dim}${color_red_light}options${color_end} ${text_dim}zlib | zlib-ng${color_end}"
				printf '%b\n' " ${text_dim}${color_magenta_light}export qbt_skip_icu=\"\"${color_end} ${text_dim}----------------- ${color_end} ${text_dim}${color_red_light}options${color_end} ${text_dim}yes | no${color_end}"
				printf '%b\n' " ${text_dim}${color_magenta_light}export qbt_openssl_tag=\"\"${color_end} ${text_dim}---------------${color_end} ${text_dim}${color_red_light}options${color_end} ${text_dim}Takes a valid git tag or branch${color_end}"
				printf '%b\n' " ${text_dim}${color_magenta_light}export qbt_boost_tag=\"\"${color_end} ${text_dim}-----------------${color_end} ${text_dim}${color_red_light}options${color_end} ${text_dim}Takes a valid git tag or branch${color_end}"
				printf '%b\n' " ${text_dim}${color_magenta_light}export qbt_libtorrent_version=\"\"${color_end} ${text_dim}--------${color_end} ${text_dim}${color_red_light}options${color_end} ${text_dim}1.2 | 2.0 | 2.1${color_end}"
				printf '%b\n' " ${text_dim}${color_magenta_light}export qbt_libtorrent_tag=\"\"${color_end} ${text_dim}------------${color_end} ${text_dim}${color_red_light}options${color_end} ${text_dim}Takes a valid git tag or branch${color_end}"
				printf '%b\n' " ${text_dim}${color_magenta_light}export qbt_libtorrent_master_jamfile=\"\"${color_end} ${text_dim}-${color_end} ${text_dim}${color_red_light}options${color_end} ${text_dim}yes | no${color_end}"
				printf '%b\n' " ${text_dim}${color_magenta_light}export qbt_qt_version=\"\"${color_end} ${text_dim}----------------${color_end} ${text_dim}${color_red_light}options${color_end} ${text_dim}5 | 5.15 | 6 | 6.2 | 6.3 and so on${color_end}"
				printf '%b\n' " ${text_dim}${color_magenta_light}export qbt_qt_tag=\"\"${color_end} ${text_dim}--------------------${color_end} ${text_dim}${color_red_light}options${color_end} ${text_dim}Takes a valid git tag or branch${color_end}"
				printf '%b\n' " ${text_dim}${color_magenta_light}export qbt_qbittorrent_tag=\"\"${color_end} ${text_dim}-----------${color_end} ${text_dim}${color_red_light}options${color_end} ${text_dim}Takes a valid git tag or branch${color_end}"
				printf '%b\n' " ${text_dim}${color_magenta_light}export qbt_build_dir=\"\"${color_end} ${text_dim}-----------------${color_end} ${text_dim}${color_red_light}options${color_end} ${text_dim}path - a valid path${color_end}"
				printf '%b\n' " ${text_dim}${color_magenta_light}export qbt_build_tool=\"\"${color_end} ${text_dim}----------------${color_end} ${text_dim}${color_red_light}options${color_end} ${text_dim}cmake | qmake${color_end}"
				printf '%b\n' " ${text_dim}${color_magenta_light}export qbt_cross_name=\"\"${color_end} ${text_dim}----------------${color_end} ${text_dim}${color_red_light}options${color_end} ${text_dim}x86 | x86_64 | aarch64 | armv7 | armhf | riscv64 (see docs for more)${color_end}"
				printf '%b\n' " ${text_dim}${color_magenta_light}export qbt_mcm_url=\"\"${color_end} ${text_dim}-------------------${color_end} ${text_dim}${color_red_light}options${color_end} ${text_dim}userdocs/qbt-musl-cross-make${color_end}"
				printf '%b\n' " ${text_dim}${color_magenta_light}export qbt_patches_url=\"\"${color_end} ${text_dim}---------------${color_end} ${text_dim}${color_red_light}options${color_end} ${text_dim}userdocs/qbittorrent-nox-static${color_end}"
				printf '%b\n' " ${text_dim}${color_magenta_light}export qbt_workflow_files=\"\"${color_end} ${text_dim}------------${color_end} ${text_dim}${color_red_light}options${color_end} ${text_dim}yes | no${color_end}"
				printf '%b\n' " ${text_dim}${color_magenta_light}export qbt_cache_dir=\"\"${color_end} ${text_dim}-----------------${color_end} ${text_dim}${color_red_light}options${color_end} ${text_dim}path | empty - provide a path to a cache directory${color_end}"
				printf '%b\n' " ${text_dim}${color_magenta_light}export qbt_optimise_strip=\"\"${color_end} ${text_dim}------------${color_end} ${text_dim}${color_red_light}options${color_end} ${text_dim}yes | no${color_end}"
				printf '%b\n' " ${text_dim}${color_magenta_light}export qbt_build_debug=\"\"${color_end} ${text_dim}---------------${color_end} ${text_dim}${color_red_light}options${color_end} ${text_dim}yes | no${color_end}"
				printf '%b\n' " ${text_dim}${color_magenta_light}export qbt_standard=\"\"${color_end} ${text_dim}------------------${color_end} ${text_dim}${color_red_light}options${color_end} ${text_dim}14 | 17 | 20 | 23 - c++ standard (auto-resolved by app versions)${color_end}"
				printf '%b\n' " ${text_dim}${color_magenta_light}export qbt_static_ish=\"\"${color_end} ${text_dim}----------------${color_end} ${text_dim}${color_red_light}options${color_end} ${text_dim}yes | no${color_end}"
				printf '%b\n' " ${text_dim}${color_magenta_light}export qbt_optimise=\"\"${color_end} ${text_dim}------------------${color_end} ${text_dim}${color_red_light}options${color_end} ${text_dim}yes | no${color_end}"
				printf '%b\n' " ${text_dim}${color_magenta_light}export qbt_with_qemu=\"\"${color_end} ${text_dim}-----------------${color_end} ${text_dim}${color_red_light}options${color_end} ${text_dim}yes | no${color_end}"
				printf '%b\n' " ${text_dim}${color_magenta_light}export qbt_host_deps=\"\"${color_end} ${text_dim}-----------------${color_end} ${text_dim}${color_red_light}options${color_end} ${text_dim}yes | no${color_end}"
				printf '%b\n' " ${text_dim}${color_magenta_light}export qbt_host_deps_repo=\"\"${color_end} ${text_dim}------------${color_end} ${text_dim}${color_red_light}options${color_end} ${text_dim}userdocs/qbt-host-deps${color_end}"
				printf '%b\n' " ${text_dim}${color_magenta_light}export qbt_legacy_mode=\"\"${color_end} ${text_dim}---------------${color_end} ${text_dim}${color_red_light}options${color_end} ${text_dim}yes | no${color_end}"
				printf '%b\n' " ${text_dim}${color_magenta_light}export qbt_use_lto=\"\"${color_end} ${text_dim}-------------------${color_end} ${text_dim}${color_red_light}options${color_end} ${text_dim}yes | no${color_end}"
				printf '%b\n' " ${text_dim}${color_magenta_light}export qbt_linker_mold=\"\"${color_end} ${text_dim}---------------${color_end} ${text_dim}${color_red_light}options${color_end} ${text_dim}yes | no${color_end}"
				printf '%b\n' " ${text_dim}${color_magenta_light}export qbt_advanced_view=\"\"${color_end} ${text_dim}-------------${color_end} ${text_dim}${color_red_light}options${color_end} ${text_dim}yes | no${color_end}"

				_print_env
				exit
				;;
			-h-b | --help-build-directory)
				printf '\n%b\n' " ${unicode_cyan_light_circle} ${text_bold}${text_underlined}Here is the help description for this flag:${color_end}"
				printf '\n%b\n' " Default build location: ${color_cyan}${qbt_install_dir_short}${color_end}"
				printf '\n%b\n' " ${color_blue_light}-b${color_end} or ${color_blue_light}--build-directory${color_end} to set the location of the build directory."
				printf '\n%b\n' " ${color_yellow}Paths are relative to the current working directory. I recommend that you use a full path.${color_end}"
				printf '\n%b\n' " ${text_dim}${unicode_blue_light_circle} Usage example:${color_end} ${text_dim}${color_green}${qbt_working_dir_short}/${script_basename}${color_end} ${text_dim}${color_magenta_light}all${color_end} ${text_dim}- Will install all modules and build libtorrent to the default build location${color_end}"
				printf '\n%b\n' " ${text_dim}${unicode_blue_light_circle} Usage example:${color_end} ${text_dim}${color_green}${qbt_working_dir_short}/${script_basename}${color_end} ${text_dim}${color_magenta_light}module${color_end} ${text_dim}- Will install a single module to the default build location${color_end}"
				printf '\n%b\n\n' " ${text_dim}${unicode_blue_light_circle} Usage example:${color_end} ${text_dim}${color_green}${qbt_working_dir_short}/${script_basename}${color_end} ${text_dim}${color_magenta_light}module${color_end} ${color_blue_light}-b${color_end} ${text_dim}${color_cyan_light}\"\$HOME/build\"${color_end} ${text_dim}- will specify a custom build directory and install a specific module to that custom location${color_end}"
				exit
				;;
			-h-bs-e | --help-bootstrap-env)
				printf '\n%b\n' " ${unicode_cyan_light_circle} ${text_bold}${text_underlined}Here is the help description for this flag:${color_end}"
				printf '\n%b\n' " Create the template env file ${color_cyan}.qbt_env${color_end}"
				printf '\n%b\n' " Notes:"
				printf '\n%b\n' " ${unicode_yellow_circle} If you use ${color_blue_light}-bs-e${color_end} it will create a default env file with empty vars and exit"
				printf '\n%b\n\n' " ${unicode_yellow_circle} Order of priority: script flags > env file > env vars"
				exit
				;;
			-h-bs-ef | --help-bootstrap-env-full)
				printf '\n%b\n' " ${unicode_cyan_light_circle} ${text_bold}${text_underlined}Here is the help description for this flag:${color_end}"
				printf '\n%b\n' " Create a populated template env file using provided flags or env vars ${color_cyan}.qbt_env${color_end}"
				printf '\n%b\n' " Notes:"
				printf '\n%b\n' " ${unicode_yellow_circle} If you use ${color_blue_light}-bs-ef${color_end} it will create a default env file with populated vars and exit"
				printf '\n%b\n\n' " ${unicode_yellow_circle} Order of priority: script flags > env file > env vars"
				exit
				;;
			-h-bs-p | --help-bootstrap-patches)
				printf '\n%b\n' " ${unicode_cyan_light_circle} ${text_bold}${text_underlined}Here is the help description for this flag:${color_end}"
				printf '\n%b\n' " Creates dirs in this structure: ${color_cyan}${qbt_install_dir_short}/patches/app_name/tag/patch${color_end}"
				printf '\n%b\n' " Add your patches there, for example."
				printf '\n%b\n' " ${color_cyan}${qbt_install_dir_short}/patches/libtorrent/${app_version[libtorrent]}/patch${color_end}"
				printf '\n%b\n\n' " ${color_cyan}${qbt_install_dir_short}/patches/qbittorrent/${app_version[qbittorrent]}/patch${color_end}"
				exit
				;;
			-h-bs-r | --help-bootstrap-release)
				printf '\n%b\n' " ${unicode_cyan_light_circle} ${text_bold}${text_underlined}Here is the help description for this flag:${color_end}"
				printf '\n%b\n' "${color_red_light} GitHub action specific. You probably don't need it${color_end}"
				printf '\n%b\n' " This switch creates some GitHub release template files in this directory"
				printf '\n%b\n' " ${qbt_install_dir_short}/release_info"
				printf '\n%b\n\n' "${color_green_light} Usage:${color_end} ${color_cyan_light}${qbt_working_dir_short}/${script_basename}${color_end} ${color_blue_light}-bs-r${color_end}"
				exit
				;;
			-h-bs-c | --help-bootstrap-cmake)
				printf '\n%b\n' " ${unicode_cyan_light_circle} ${text_bold}${text_underlined}Here is the help description for this flag:${color_end}"
				printf '\n%b\n' " Use cmake as the build tool during bootstrapping"
				printf '\n%b\n' " ${text_dim}This flag is provided with no arguments.${color_end}"
				printf '\n%b\n\n' " ${color_blue_light}-bs-c${color_end}"
				exit
				;;
			-h-bs-ma | --help-bootstrap-multi-arch)
				printf '\n%b\n' " ${unicode_cyan_light_circle} ${text_bold}${text_underlined}Here is the help description for this flag:${color_end}"
				printf '\n%b\n' " ${unicode_red_circle}${color_red_light} GitHub action and Alpine specific. You probably don't need it${color_end}"
				printf '\n%b\n' " This switch bootstraps the musl cross build files needed for any provided and supported architecture"
				printf '\n'
				while IFS= read -r arches; do
					[[ ${arches} != "default" ]] && printf '%b\n' " ${unicode_yellow_circle} ${arches}"
				done < <(printf '%s\n' "${!multi_arch_options[@]}" | sort)
				unset arches
				printf '\n%b\n' "${color_green_light} Usage:${color_end} ${color_cyan_light}${qbt_working_dir_short}/${script_basename}${color_end} ${color_blue_light}-ma ${qbt_cross_name/#default/aarch64} -bs-ma${color_end}"
				printf '\n%b\n\n' " ${unicode_yellow_circle} You can also set it as a variable to trigger cross building: ${color_blue_light}export qbt_cross_name=${qbt_cross_name/#default/aarch64}${color_end}"
				exit
				;;
			-h-bs-a | --help-bootstrap-all)
				printf '\n%b\n' " ${unicode_cyan_light_circle} ${text_bold}${text_underlined}Here is the help description for this flag:${color_end}"
				printf '\n%b\n' " ${unicode_red_circle}${color_red_light} GitHub action specific and Alpine only. You probably don't need it${color_end}"
				printf '\n%b\n' " Performs all bootstrapping options"
				printf '\n%b\n' "${color_green_light} Usage:${color_end} ${color_cyan_light}${qbt_working_dir_short}/${script_basename}${color_end} ${color_blue_light}-bs-a${color_end}"
				printf '\n%b\n' " ${unicode_yellow_circle} ${color_yellow_light}Patches${color_end}"
				printf '%b\n' " ${unicode_yellow_circle} ${color_yellow_light}Release info${color_end}"
				printf '%b\n' " ${unicode_yellow_circle} ${color_yellow_light}Multi arch${color_end} if the ${color_blue_light}-ma${color_end} flag is passed"
				printf '\n%b\n' " Equivalent of doing: ${color_cyan_light}${qbt_working_dir_short}/${script_basename}${color_end} ${color_blue_light}-bs-p -bs-r${color_end}"
				printf '\n%b\n\n' " And with ${color_blue_light}-c${color_end} and ${color_blue_light}-ma${color_end} : ${color_cyan_light}${qbt_working_dir_short}/${script_basename}${color_end} ${color_blue_light}-bs-p -bs-c -bs-ma -bs-r${color_end}"
				exit
				;;
			-h-bt | --help-boost-tag)
				printf '\n%b\n' " ${unicode_cyan_light_circle} ${text_bold}${text_underlined}Here is the help description for this flag:${color_end}"
				printf '\n%b\n' " This will let you set a specific version of boost to use with older build combos"
				printf '\n%b\n' " ${unicode_blue_light_circle} Usage example: ${color_blue_light}-bt boost-1.81.0${color_end}"
				printf '\n%b\n\n' " ${unicode_blue_light_circle} Usage example: ${color_blue_light}-bt boost-1.82.0.beta1${color_end}"
				exit
				;;
			-h-c | --help-cmake)
				printf '\n%b\n' " ${unicode_cyan_light_circle} ${text_bold}${text_underlined}Here is the help description for this flag:${color_end}"
				printf '\n%b\n' " This flag can change the build process in a few ways."
				printf '\n%b\n' " ${unicode_yellow_circle} Use cmake to build libtorrent."
				printf '%b\n' " ${unicode_yellow_circle} Use cmake to build qbittorrent."
				printf '\n%b\n\n' " ${unicode_yellow_circle} This is the default setting for the script."
				exit
				;;
			-h-cd | --help-cache-directory)
				printf '\n%b\n' " ${unicode_cyan_light_circle} ${text_bold}${text_underlined}Here is the help description for this flag:${color_end}"
				printf '\n%b\n' " This will let you set a path of a directory that contains cached GitHub repos of modules"
				printf '\n%b\n' " ${unicode_yellow_circle} Cached apps folder names must match the module name. Case and spelling"
				printf '\n%b\n' " For example: ${color_cyan_light}~/cache_dir/qbittorrent${color_end}"
				printf '\n%b\n' " Additional flags supported: ${color_cyan_light}rm${color_end} - remove the cache directory and exit"
				printf '\n%b\n' " Additional flags supported: ${color_cyan_light}bs${color_end} - download cache for all activated modules then exit"
				printf '\n%b\n' " ${unicode_blue_light_circle} Usage example: ${color_blue_light}-cd ~/cache_dir${color_end}"
				printf '\n%b\n' " ${unicode_blue_light_circle} Usage example: ${color_blue_light}-cd ~/cache_dir rm${color_end}"
				printf '\n%b\n\n' " ${unicode_blue_light_circle} Usage example: ${color_blue_light}-cd ~/cache_dir bs all${color_end}"
				exit
				;;
			-h-d | --help-debug)
				printf '\n%b\n' " ${unicode_cyan_light_circle} ${text_bold}${text_underlined}Here is the help description for this flag:${color_end}"
				printf '\n%b\n\n' " Enable debug symbols for libtorrent and qBittorrent when building - required for gdb backtrace"
				exit
				;;
			-h-n | --help-no-delete)
				printf '\n%b\n' " ${unicode_cyan_light_circle} ${text_bold}${text_underlined}Here is the help description for this flag:${color_end}"
				printf '\n%b\n' " Skip all delete functions for selected modules to leave source code directories behind."
				printf '\n%b\n' " ${text_dim}This flag is provided with no arguments.${color_end}"
				printf '\n%b\n\n' " ${color_blue_light}-n${color_end}"
				exit
				;;
			-h-i | --help-icu)
				printf '\n%b\n' " ${unicode_cyan_light_circle} ${text_bold}${text_underlined}Here is the help description for this flag:${color_end}"
				printf '\n%b\n' " Use ICU libraries when building qBittorrent. Final binary size will be around ~50Mb"
				printf '\n%b\n' " ${text_dim}This flag is provided with no arguments.${color_end}"
				printf '\n%b\n\n' " ${color_blue_light}-i${color_end}"
				exit
				;;
			-h-m | --help-master)
				printf '\n%b\n' " ${unicode_cyan_light_circle} ${text_bold}${text_underlined}Here is the help description for this flag:${color_end}"
				printf '\n%b\n' " Always use the master branch for ${color_green}libtorrent RC_${qbt_libtorrent_version//./_}${color_end}"
				printf '\n%b\n' " Always use the master branch for ${color_green}qBittorrent${color_end}"
				printf '\n%b\n' " ${text_dim}This flag is provided with no arguments.${color_end}"
				printf '\n%b\n\n' " ${color_blue_light}-m${color_end}"
				exit
				;;
			-h-ma | --help-multiarch | --help-multi-arch)
				printf '\n%b\n' " ${unicode_cyan_light_circle} ${text_bold}${text_underlined}Here is the help description for this flag:${color_end}"
				printf '\n%b\n' " ${unicode_red_circle}${color_red_light} GitHub action and Alpine specific. You probably don't need it${color_end}"
				printf '\n%b\n' " This switch will make the script use the cross build configuration for these supported architectures"
				printf '\n'
				while IFS= read -r arches; do
					[[ ${arches} != "default" ]] && printf '%b\n' " ${unicode_yellow_circle} ${arches}"
				done < <(printf '%s\n' "${!multi_arch_options[@]}" | sort)
				unset arches
				printf '\n%b\n' "${color_green_light} Usage:${color_end} ${color_cyan_light}${qbt_working_dir_short}/${script_basename}${color_end} ${color_blue_light}-ma ${qbt_cross_name/#default/aarch64}${color_end}"
				printf '\n%b\n\n' " ${unicode_yellow_circle} You can also set it as a variable to trigger cross building: ${color_blue_light}export qbt_cross_name=${qbt_cross_name/#default/aarch64}${color_end}"
				exit
				;;
			-h-lm | --help-libtorrent-master)
				printf '\n%b\n' " ${unicode_cyan_light_circle} ${text_bold}${text_underlined}Here is the help description for this flag:${color_end}"
				printf '\n%b\n' " Always use the master branch for ${color_green}libtorrent-${qbt_libtorrent_version}${color_end}"
				printf '\n%b\n' " The master that will be used is: ${color_green}RC_${qbt_libtorrent_version//./_}${color_end}"
				printf '\n%b\n' " ${text_dim}This flag is provided with no arguments.${color_end}"
				printf '\n%b\n\n' " ${color_blue_light}-lm${color_end}"
				exit
				;;
			-h-lt | --help-libtorrent-tag)
				if [[ ! ${github_tag[libtorrent]} =~ (error_tag|error_22) ]]; then
					printf '\n%b\n' " ${unicode_cyan_light_circle} ${text_bold}${text_underlined}Here is the help description for this flag:${color_end}"
					printf '\n%b\n' " Use a provided libtorrent tag when cloning from github."
					printf '\n%b\n' " ${color_yellow}You can use this flag with this help command to see the value if called before the help option.${color_end}"
					printf '\n%b\n' " ${color_green}${qbt_working_dir_short}/${script_basename}${color_end}${color_blue_light} -lt ${color_cyan_light}${github_tag[libtorrent]}${color_end} ${color_blue_light}-h-lt${color_end}"
					printf '\n%b\n' " ${text_dim}This flag must be provided with arguments.${color_end}"
					printf '\n%b\n' " ${color_blue_light}-lt${color_end} ${color_cyan_light}${github_tag[libtorrent]}${color_end}"
				fi
				printf '\n'
				exit
				;;
			-h-o | --help-optimise)
				printf '\n%b\n' " ${unicode_cyan_light_circle} ${text_bold}${text_underlined}Here is the help description for this flag:${color_end}"
				printf '\n%b\n' " ${unicode_yellow_circle} ${color_yellow_light}Warning:${color_end} using this flag will mean your static build is limited to a CPU that matches the host spec"
				printf '\n%b\n' " ${unicode_blue_light_circle} Usage example: ${color_blue_light}-o${color_end}"
				printf '\n%b\n' " Notes:"
				printf '\n%b\n\n' "    ${color_cyan_light}-march=native${color_end} is always passed if this flag is used unless crosscompiling"
				exit
				;;
			-h-ot | --help-openssl-tag)
				if [[ ! ${github_tag[openssl]} =~ (error_tag|error_22) ]]; then
					printf '\n%b\n' " ${unicode_cyan_light_circle} ${text_bold}${text_underlined}Here is the help description for this flag:${color_end}"
					printf '\n%b\n' " Use a provided openssl tag when cloning from github."
					printf '\n%b\n' " ${color_yellow}You can use this flag with this help command to see the value if called before the help option.${color_end}"
					printf '\n%b\n' " ${color_green}${qbt_working_dir_short}/${script_basename}${color_end}${color_blue_light} -ot ${color_cyan_light}${github_tag[openssl]}${color_end} ${color_blue_light}-h-ot${color_end}"
					printf '\n%b\n' " ${text_dim}This flag must be provided with arguments.${color_end}"
					printf '\n%b\n' " ${color_blue_light}-ot${color_end} ${color_cyan_light}${github_tag[openssl]}${color_end}"
				fi
				printf '\n'
				exit
				;;
			-h-p | --help-proxy)
				printf '\n%b\n' " ${unicode_cyan_light_circle} ${text_bold}${text_underlined}Here is the help description for this flag:${color_end}"
				printf '\n%b\n' " Specify a proxy URL and PORT to use with curl and git"
				printf '\n%b\n' " ${unicode_blue_light_circle} Usage examples:"
				printf '\n%b\n' " ${color_blue_light}-p${color_end} ${color_cyan_light}https://username:password@proxy.com:8443${color_end}"
				printf '\n%b\n' " ${color_blue_light}-p${color_end} ${color_cyan_light}https://proxy.com:12345${color_end}"
				printf '\n%b\n' " ${unicode_yellow_circle} Call this before the help option to see outcome dynamically:"
				printf '\n%b\n\n' " ${color_blue_light}-p${color_end} ${color_cyan_light}https://proxy.com:12345${color_end} ${color_blue_light}-h-p${color_end}"
				[[ -n ${qbt_curl_proxy[*]} ]] && printf '%b\n' " proxy command: ${color_cyan_light}${qbt_curl_proxy[*]}${text_newline}${color_end}"
				exit 0
				;;
			-h-pr | --help-patch-repo)
				printf '\n%b\n' " ${unicode_cyan_light_circle} ${text_bold}${text_underlined}Here is the help description for this flag:${color_end}"
				printf '\n%b\n' " Specify a username and repo to use patches hosted on GitHub"
				printf '\n%b\n' " ${unicode_yellow_circle} ${color_yellow_light}There is a specific GitHub directory format you need to use with this flag${color_end}"
				printf '\n%b\n' " ${color_cyan_light}patches/libtorrent/${app_version[libtorrent]}/patch${color_end}"
				printf '%b\n' " ${color_cyan_light}patches/libtorrent/${app_version[libtorrent]}/Jamfile${color_end} ${color_red_light}(defaults to branch master)${color_end}"
				printf '\n%b\n' " ${color_cyan_light}patches/qbittorrent/${app_version[qbittorrent]}/patch${color_end}"
				printf '\n%b\n' " ${unicode_yellow_circle} ${color_yellow_light}If an installation tag matches a hosted tag patch file, it will be automatically used.${color_end}"
				printf '\n%b\n' " The tag name will always be an abbreviated version of the default or specified tag."
				printf '\n%b\n\n' " ${unicode_blue_light_circle} ${color_green}Usage example:${color_end} ${color_blue_light}-pr username/repo${color_end}"
				exit
				;;
			-h-q | --help-qmake)
				printf '\n%b\n' " ${unicode_cyan_light_circle} ${text_bold}${text_underlined}Here is the help description for this flag:${color_end}"
				printf '\n%b\n' " This flag can change the build process in a few ways."
				printf '\n%b\n' " ${unicode_yellow_circle} Use configure scripts to build apps"
				printf '%b\n' " ${unicode_yellow_circle} Use qmake to build qtbase, qttools and qbittorrent."
				printf '\n%b\n\n' " ${unicode_yellow_circle} You can use this flag to build older build combinations that don't use cmake"
				exit
				;;
			-h-qm | --help-qbittorrent-master)
				printf '\n%b\n' " ${unicode_cyan_light_circle} ${text_bold}${text_underlined}Here is the help description for this flag:${color_end}"
				printf '\n%b\n' " Always use the master branch for ${color_green}qBittorrent${color_end}"
				printf '\n%b\n' " The master that will be used is: ${color_green}master${color_end}"
				printf '\n%b\n' " ${text_dim}This flag is provided with no arguments.${color_end}"
				printf '\n%b\n\n' " ${color_blue_light}-qm${color_end}"
				exit
				;;
			-h-qt | --help-qbittorrent-tag)
				if [[ ! ${github_tag[qbittorrent]} =~ (error_tag|error_22) ]]; then
					printf '\n%b\n' " ${unicode_cyan_light_circle} ${text_bold}${text_underlined}Here is the help description for this flag:${color_end}"
					printf '\n%b\n' " Use a provided qBittorrent tag when cloning from github."
					printf '\n%b\n' " ${color_yellow}You can use this flag with this help command to see the value if called before the help option.${color_end}"
					printf '\n%b\n' " ${color_green}${qbt_working_dir_short}/${script_basename}${color_end}${color_blue_light} -qt ${color_cyan_light}${github_tag[qbittorrent]}${color_end} ${color_blue_light}-h-qt${color_end}"
					printf '\n%b\n' " ${text_dim}This flag must be provided with arguments.${color_end}"
					printf '\n%b\n' " ${color_blue_light}-qt${color_end} ${color_cyan_light}${github_tag[qbittorrent]}${color_end}"
				fi
				printf '\n'
				exit
				;;
			-h-qtt | --help-qt-tag)
				if [[ ! ${github_tag[qtbase]} =~ (error_tag|error_22) ]]; then
					printf '\n%b\n' " ${unicode_cyan_light_circle} ${text_bold}${text_underlined}Here is the help description for this flag:${color_end}"
					printf '\n%b\n' " Use a provided Qt tag when cloning from github."
					printf '\n%b\n' " ${color_yellow}You can use this flag with this help command to see the value if called before the help option.${color_end}"
					printf '\n%b\n' " ${color_green}${qbt_working_dir_short}/${script_basename}${color_end}${color_blue_light} -qtt ${color_cyan_light}${github_tag[qtbase]}${color_end} ${color_blue_light}-h-qtt${color_end}"
					printf '\n%b\n' " ${text_dim}This flag must be provided with arguments.${color_end}"
					printf '\n%b\n' " ${color_blue_light}-qtt${color_end} ${color_cyan_light}${github_tag[qtbase]}${color_end}"
				fi
				printf '\n'
				exit
				;;
			-h-s | --help-strip)
				printf '\n%b\n' " ${unicode_cyan_light_circle} ${text_bold}${text_underlined}Here is the help description for this flag:${color_end}"
				printf '\n%b\n' " Strip the qbittorrent-nox binary of unneeded symbols to decrease file size"
				printf '\n%b\n' " ${unicode_yellow_circle} Static musl builds don't work with qBittorrent's built-in stacktrace."
				printf '\n%b\n' " If you need to debug a build with gdb you must build a debug build using the flag ${color_blue_light}-d${color_end}"
				printf '\n%b\n' " ${text_dim}This flag is provided with no arguments.${color_end}"
				printf '\n%b\n\n' " ${color_blue_light}-s${color_end}"
				exit
				;;
			-h-si | --help-static-ish | --help-staticish)
				printf '\n%b\n' " ${unicode_cyan_light_circle} ${text_bold}${text_underlined}Here is the help description for this flag:${color_end}"
				printf '\n%b\n' " Do not statically link libc (glibc/muslc) when building qbittorrent-nox"
				printf '\n%b\n' " ${text_dim}This flag is provided with no arguments.${color_end}"
				printf '\n%b\n\n' " ${color_blue_light}-si${color_end}"
				exit
				;;
			-h-sdu | --help-script-debug-urls)
				printf '\n%b\n' " ${unicode_cyan_light_circle} ${text_bold}${text_underlined}Here is the help description for this flag:${color_end}"
				printf '\n%b\n' " ${unicode_blue_light_circle} This will print out all the ${color_yellow_light}_set_module_urls${color_end} array info to check"
				printf '\n%b\n\n' " ${unicode_blue_light_circle} Usage example: ${color_blue_light}-sdu${color_end}"
				exit
				;;
			-h-wf | --help-workflow)
				printf '\n%b\n' " ${unicode_cyan_light_circle} ${text_bold}${text_underlined}Here is the help description for this flag:${color_end}"
				printf '\n%b\n' " ${unicode_yellow_circle} Use archives from ${color_cyan_light}https://github.com/userdocs/qbt-workflow-files/releases/latest${color_end}"
				printf '\n%b\n' " ${unicode_yellow_circle} ${color_yellow_light}Warning:${color_end} If you set a custom version for supported modules it will override and disable workflows as a source for that module"
				printf '\n%b\n\n' " ${unicode_blue_light_circle} Usage example: ${color_blue_light}-wf${color_end}"
				exit
				;;
			--) # end argument parsing
				shift
				params2+=("${@}")
				break
				;;
			-*) # unsupported flags
				printf '\n%b%s%b\n\n' " ${unicode_red_circle} Error: Unsupported flag ${color_red_light}" "${1}" "${color_end} - use ${color_green_light}-h${color_end} or ${color_green_light}--help${color_end} to see the valid options" >&2
				exit 1
				;;
			*) # preserve positional arguments
				params2+=("${1}")
				shift
				;;
		esac
	done
	set -- "${params2[@]}" # Set positional arguments in their proper place.
	#######################################################################################################################################################
	# Functions part 2: Use some of our functions
	#######################################################################################################################################################
	[[ ${1} == "install" ]] && _install_qbittorrent "${@}" # see functions
	#######################################################################################################################################################
	# Lets dip out now if we find that any github tags failed validation or the urls are invalid
	#######################################################################################################################################################
	_error_tag
	if [[ ${qbt_bs_all} == true ]]; then
		_installation_modules
		_apply_patches bootstrap
		_release_info
		_multi_arch bootstrap
		_qbt_host_deps
	else
		[[ ${qbt_bs_patches} == true ]] && _apply_patches bootstrap
		[[ ${qbt_bs_release} == true ]] && _release_info
		[[ ${qbt_bs_multi_arch} == true ]] && _multi_arch bootstrap
	fi
	#######################################################################################################################################################
	# Functions part 3: Any functions that require that params in the above options while loop to have been shifted must come after this line
	#######################################################################################################################################################
	_set_cxx_standard
	if [[ ${qbt_bs_env_full} == true ]]; then
		_write_qbt_env_template "full"
		exit 0
	fi
	unset qbt_bs_env_full qbt_bs_patches qbt_bs_release qbt_bs_multi_arch qbt_bs_all
	_debug "${@}"                # requires shifted params from options block 2
	_installation_modules "${@}" # requires shifted params from options block 2
	#######################################################################################################################################################
	# If any modules fail the qbt_modules_test then exit now.
	#######################################################################################################################################################
	if [[ ${qbt_modules_test} == 'fail' || ${#} -eq '0' ]]; then
		if [[ ${qbt_modules_test} == 'fail' ]]; then
			printf '\n%b\n' " ${text_blink}${unicode_red_circle}${color_end}${text_bold} One or more of the provided modules are not supported${color_end}"
		fi

		printf '\n%b\n' " ${unicode_yellow_circle}${text_bold} Below is a list of supported modules:${color_end}"
		printf '\n%b\n' " ${unicode_magenta_circle}${color_magenta_light} ${qbt_modules_install_processed[*]}${color_end}"
		_print_env

		if [[ ${qbt_modules_test} == 'fail' ]]; then
			exit 1
		fi

		exit 0
	fi
	#######################################################################################################################################################
	# Functions part 4: no function past this point will be executed unless a valid module was passed
	#######################################################################################################################################################
	_multi_arch
	_qbt_host_deps
fi
#######################################################################################################################################################
# shellcheck disable=SC2317,SC2329
_glibc_bootstrap() {
	sub_dir="/BUILD"
}
# shellcheck disable=SC2317,SC2329
_glibc() {
	"${qbt_dl_folder_path}/configure" "${multi_glibc[@]}" --prefix="${qbt_install_dir}" --enable-cet --enable-static-nss --disable-nscd --srcdir="${qbt_dl_folder_path}" |& _tee "${qbt_install_dir}/logs/${app_name}.log"
	_post_command configure "${PIPESTATUS[@]}"
	make -j"$(nproc)" |& _tee -a "${qbt_install_dir}/logs/${app_name}.log"
	_post_command build "${PIPESTATUS[@]}"
	make install |& _tee -a "${qbt_install_dir}/logs/${app_name}.log"
	_post_command install "${PIPESTATUS[@]}"
	make localedata/install-locales SUPPORTED-LOCALES='C.UTF-8/UTF-8' |& _tee -a "${qbt_install_dir}/logs/${app_name}.log"
	_post_command install "${PIPESTATUS[@]}"
}
#######################################################################################################################################################
# shellcheck disable=SC2317,SC2329
_zlib() {
	if [[ ${qbt_zlib_type} == "zlib" ]]; then
		./configure --prefix="${qbt_install_dir}" --static |& _tee "${qbt_install_dir}/logs/${app_name}.log"
		_post_command configure "${PIPESTATUS[@]}"
		make -j"$(nproc)" |& _tee -a "${qbt_install_dir}/logs/${app_name}.log"
		_post_command build "${PIPESTATUS[@]}"
		make install |& _tee -a "${qbt_install_dir}/logs/${app_name}.log"
		_post_command install "${PIPESTATUS[@]}"
	fi

	if [[ ${qbt_zlib_type} == "zlib-ng" ]]; then
		if [[ ${qbt_build_tool} == "cmake" ]]; then
			mkdir -p -- "${qbt_install_dir}/graphs/${app_name}/${app_version["${app_name}"]}"
			cmake -Wno-dev -Wno-deprecated --graphviz="${qbt_install_dir}/graphs/${app_name}/${app_version["${app_name}"]}/dep-graph.dot" -G Ninja -B build \
				"${multi_zlib[@]}" \
				-D CMAKE_BUILD_TYPE="${qbt_cmake_build_type}" \
				-D CMAKE_VERBOSE_MAKEFILE="${qbt_cmake_debug}" \
				-D CMAKE_CXX_STANDARD="${qbt_standard}" \
				-D CMAKE_PREFIX_PATH="${qbt_install_dir}" \
				-D BUILD_SHARED_LIBS=OFF \
				-D ZLIB_COMPAT=ON \
				-D WITH_GTEST=OFF \
				-D CMAKE_INSTALL_PREFIX="${qbt_install_dir}" |& _tee -a "${qbt_install_dir}/logs/${app_name}.log"
			_post_command configure "${PIPESTATUS[@]}"
			cmake --build build |& _tee -a "${qbt_install_dir}/logs/${app_name}.log"
			_post_command build "${PIPESTATUS[@]}"
			cmake --install build |& _tee -a "${qbt_install_dir}/logs/${app_name}.log"
			_post_command install "${PIPESTATUS[@]}"
			_cmd dot -Tpng -o "${qbt_install_dir}/completed/${app_name}-graph.png" "${qbt_install_dir}/graphs/${app_name}/${app_version["${app_name}"]}/dep-graph.dot"
		else
			./configure --prefix="${qbt_install_dir}" --static --zlib-compat |& _tee "${qbt_install_dir}/logs/${app_name}.log"
			_post_command configure "${PIPESTATUS[@]}"
			make -j"$(nproc)" |& _tee -a "${qbt_install_dir}/logs/${app_name}.log"
			_post_command build "${PIPESTATUS[@]}"
			make install |& _tee -a "${qbt_install_dir}/logs/${app_name}.log"
			_post_command install "${PIPESTATUS[@]}"
		fi
	fi
}
#######################################################################################################################################################
# shellcheck disable=SC2317,SC2329
_iconv() {
	if [[ -f ./gitsub.sh ]] && { [[ ! -f ./configure ]] || [[ -n ${qbt_cache_dir} && -d "${qbt_cache_dir}/${app_name}" ]]; }; then
		_cmd ./gitsub.sh pull --depth 1
	fi

	if [[ ! -f ./configure ]]; then
		_cmd ./autogen.sh
	fi

	./configure "${multi_iconv[@]}" --prefix="${qbt_install_dir}" --disable-shared --enable-static |& _tee "${qbt_install_dir}/logs/${app_name}.log"
	_post_command configure "${PIPESTATUS[@]}"
	make -j"$(nproc)" |& _tee -a "${qbt_install_dir}/logs/${app_name}.log"
	_post_command build "${PIPESTATUS[@]}"
	make install |& _tee -a "${qbt_install_dir}/logs/${app_name}.log"
	_post_command install "${PIPESTATUS[@]}"
}
#######################################################################################################################################################
# shellcheck disable=SC2317,SC2329
_set_icu_sub_dir() {
	local base_app_name="${app_name/_host_deps/}"
	if [[ -n ${qbt_cache_dir} && -d "${qbt_cache_dir}/${base_app_name}" && ${qbt_workflow_files} == "no" ]]; then
		sub_dir="/icu4c/source"
	else
		sub_dir="/source"
	fi
}
#######################################################################################################################################################
# shellcheck disable=SC2317,SC2329
_icu_host_deps_bootstrap() {
	_set_icu_sub_dir
}
#######################################################################################################################################################
# shellcheck disable=SC2317,SC2329
_icu_host_deps() {
	mkdir -p -- "${qbt_host_deps_path}"
	_pushd "${qbt_host_deps_path}"
	"${qbt_install_dir}/${app_name/_host_deps/}${sub_dir}/runConfigureICU" Linux --disable-shared --enable-static --disable-samples --disable-tests --with-data-packaging=static |& _tee "${qbt_install_dir}/logs/${app_name}.log"
	_post_command configure "${PIPESTATUS[@]}"
	make -j"$(nproc)" |& _tee -a "${qbt_install_dir}/logs/${app_name}.log"
	_post_command build "${PIPESTATUS[@]}"
	_popd
}
#######################################################################################################################################################
# shellcheck disable=SC2317,SC2329
_icu_bootstrap() {
	_set_icu_sub_dir
}
#######################################################################################################################################################
# shellcheck disable=SC2317,SC2329
_icu() {
	./configure "${multi_icu[@]}" --prefix="${qbt_install_dir}" --disable-shared --enable-static --disable-samples --disable-tests --with-data-packaging=static |& _tee "${qbt_install_dir}/logs/${app_name}.log"
	_post_command configure "${PIPESTATUS[@]}"
	make -j"$(nproc)" |& _tee -a "${qbt_install_dir}/logs/${app_name}.log"
	_post_command build "${PIPESTATUS[@]}"
	make install |& _tee -a "${qbt_install_dir}/logs/${app_name}.log"
	_post_command install "${PIPESTATUS[@]}"
}
#######################################################################################################################################################
# shellcheck disable=SC2317,SC2329
_openssl() {
	local -a openssl_config=("threads" "no-shared" "no-dso" "no-docs" "no-async" "no-comp" "no-idea" "no-mdc2" "no-rc5" "no-ec2m" "no-ssl3" "no-seed" "no-weak-ssl-ciphers")
	"${multi_openssl[@]}" --prefix="${qbt_install_dir}" --libdir="${lib_dir##*/}" --openssldir="/etc/ssl" "${qbt_openssl_build_type}" "${openssl_config[@]}" |& _tee "${qbt_install_dir}/logs/${app_name}.log"
	_post_command configure "${PIPESTATUS[@]}"
	make -j"$(nproc)" |& _tee -a "${qbt_install_dir}/logs/${app_name}.log"
	_post_command build "${PIPESTATUS[@]}"
	make install_sw |& _tee -a "${qbt_install_dir}/logs/${app_name}.log"
	_post_command install "${PIPESTATUS[@]}"
}
#######################################################################################################################################################
# shellcheck disable=SC2317,SC2329
_boost_bootstrap() {
	# If using source files and the source fails, default to git, if we are not using workflows sources.
	if [[ ${boost_url_status} =~ (403|404) && ${qbt_workflow_files} == "no" ]]; then
		printf '\n%b\n' " ${unicode_yellow_circle} Boost source archive returned ${boost_url_status}, falling back to git clone"
		source_default["${app_name}"]="folder"
	fi
}
#######################################################################################################################################################
# shellcheck disable=SC2317,SC2329
_boost() {
	if [[ ${source_default["${app_name}"]} == "file" ]]; then
		_popd
		if [[ ${qbt_dl_folder_path} != "${qbt_install_dir}/boost" ]]; then
			[[ -d "${qbt_install_dir}/boost" ]] && rm -rf -- "${qbt_install_dir}/boost"
			mv -f -- "${qbt_dl_folder_path}/" "${qbt_install_dir}/boost"
		fi
		_pushd "${qbt_install_dir}/boost"
	fi

	if [[ ${qbt_build_tool} != 'cmake' || ${source_default["${app_name}"]} == "folder" ]]; then
		if [[ ! -x "${qbt_install_dir}/boost/b2" ]]; then
			# no valid way to make bootstrap.sh build b2 statically so we do this otherwise it links dynamically against gcc.
			local boost_build_sh="${qbt_install_dir}/boost/tools/build/src/engine/build.sh"
			if [[ -f ${boost_build_sh} ]]; then
				sed -i "s|-o b2|-static --static -o b2|" "${boost_build_sh}"
			else
				printf '\n%b\n\n' " ${unicode_red_circle} ${color_red_light}Error:${color_end} Boost build.sh not found at expected path: ${boost_build_sh}"
				exit 1
			fi
			local -a b2_env=()
			if [[ ${qbt_with_qemu} == "no" && -n ${qbt_cross_host} && -x /usr/bin/gcc && -x /usr/bin/g++ ]]; then
				b2_env=("env" "CHOST=" "CC=/usr/bin/gcc" "CXX=/usr/bin/g++" "AR=/usr/bin/ar" "NM=/usr/bin/nm" "RANLIB=/usr/bin/ranlib" "CFLAGS=" "CXXFLAGS=" "LDFLAGS=")
			fi
			"${b2_env[@]}" "${qbt_install_dir}/boost/bootstrap.sh" |& _tee "${qbt_install_dir}/logs/${app_name}.log"
			_post_command configure "${PIPESTATUS[@]}"
		fi
		ln -fsn -- "${qbt_install_dir}/boost/boost" "${qbt_install_dir}/boost/include"
	else
		printf '\n%b\n' " ${unicode_yellow_circle} Skipping b2 as we are using cmake with Qt6"
	fi

	if [[ ${source_default["${app_name}"]} == "folder" ]]; then
		"${qbt_install_dir}/boost/b2" headers |& _tee -a "${qbt_install_dir}/logs/${app_name}.log"
		_post_command build "${PIPESTATUS[@]}"
	fi
}
#######################################################################################################################################################
# shellcheck disable=SC2317,SC2329
_libtorrent() {
	export BOOST_ROOT="${qbt_install_dir}/boost"
	export BOOST_INCLUDEDIR="${qbt_install_dir}/boost"
	export BOOST_BUILD_PATH="${qbt_install_dir}/boost"

	# Check the actual version of the cloned libtorrent so that we can determine RC_1_1, RC_1_2, RC_2_0 or RC_2_1 organically when a custom pr branch was used.
	local libtorrent_version_hpp
	libtorrent_version_hpp="$(sed -rn 's|.*LIBTORRENT_VERSION "([^"]+)".*|\1|p; s|.*version_str = "([^"]+)".*|\1|p' include/libtorrent/version.hpp | head -n1)"

	if [[ ${qbt_build_tool} == 'cmake' ]]; then
		mkdir -p -- "${qbt_install_dir}/graphs/${app_name}/${app_version["${app_name}"]}"
		local -a iconv_cmake_flag=()
		[[ -f "${lib_dir}/libiconv.a" ]] && iconv_cmake_flag=("-D" "Iconv_LIBRARY=${lib_dir}/libiconv.a")

		cmake -Wno-dev -Wno-deprecated --graphviz="${qbt_install_dir}/graphs/${app_name}/${app_version["${app_name}"]}/dep-graph.dot" -G Ninja -B build \
			"${multi_libtorrent[@]}" \
			-D CMAKE_VERBOSE_MAKEFILE="${qbt_cmake_debug}" \
			-D CMAKE_BUILD_TYPE="${qbt_cmake_build_type}" \
			-D CMAKE_CXX_STANDARD="${qbt_standard}" \
			-D CMAKE_PREFIX_PATH="${qbt_install_dir};${qbt_install_dir}/boost" \
			-D Boost_NO_BOOST_CMAKE=TRUE \
			-D BUILD_SHARED_LIBS=OFF \
			-D deprecated-functions=OFF \
			"${iconv_cmake_flag[@]}" \
			-D CMAKE_INSTALL_PREFIX="${qbt_install_dir}" |& _tee -a "${qbt_install_dir}/logs/${app_name}.log"
		_post_command configure "${PIPESTATUS[@]}"
		cmake --build build |& _tee -a "${qbt_install_dir}/logs/${app_name}.log"
		_post_command build "${PIPESTATUS[@]}"
		cmake --install build |& _tee -a "${qbt_install_dir}/logs/${app_name}.log"
		_post_command install "${PIPESTATUS[@]}"
		_cmd dot -Tpng -o "${qbt_install_dir}/completed/${app_name}-graph.png" "${qbt_install_dir}/graphs/${app_name}/${app_version["${app_name}"]}/dep-graph.dot"
	else
		local arm_libatomic="" libtorrent_library_filename libtorrent_libs lt_cmake_flags libtorrent_strings_version
		local -a lt_version_options lt_debug_flag=()
		[[ ${qbt_cross_name} =~ ^(armel|armhf|armv7|powerpc|mips|mipsel)$ ]] && arm_libatomic="-l:libatomic.a"
		[[ -n ${qbt_libtorrent_debug} ]] && lt_debug_flag=("${qbt_libtorrent_debug}")

		if [[ ${libtorrent_version_hpp} =~ ^1\.1\. ]]; then
			libtorrent_library_filename="libtorrent.a"
		else
			libtorrent_library_filename="libtorrent-rasterbar.a"
		fi

		# The .pc lists no libboost_system.a (header-only, and not built since Boost 1.89) and carries TORRENT_NO_DEPRECATE to match deprecated-functions=off
		if [[ ${libtorrent_version_hpp} =~ ^2\. ]]; then
			lt_version_options=()
			libtorrent_libs="-l:${libtorrent_library_filename} -l:libtry_signal.a ${arm_libatomic}"
			lt_cmake_flags="-DTORRENT_USE_LIBCRYPTO -DTORRENT_USE_OPENSSL -DTORRENT_USE_I2P=1 -DBOOST_ALL_NO_LIB -DBOOST_ASIO_ENABLE_CANCELIO -DBOOST_ASIO_HAS_STD_CHRONO -DBOOST_MULTI_INDEX_DISABLE_SERIALIZATION -DBOOST_SYSTEM_NO_DEPRECATED -DBOOST_SYSTEM_STATIC_LINK=1 -DTORRENT_SSL_PEERS -DBOOST_ASIO_NO_DEPRECATED -DTORRENT_NO_DEPRECATE"
		else
			lt_version_options=("iconv=on")
			libtorrent_libs="-l:${libtorrent_library_filename} ${arm_libatomic} -l:libiconv.a"
			lt_cmake_flags="-DTORRENT_USE_LIBCRYPTO -DTORRENT_USE_OPENSSL -DTORRENT_USE_I2P=1 -DBOOST_ALL_NO_LIB -DBOOST_ASIO_ENABLE_CANCELIO -DBOOST_ASIO_HAS_STD_CHRONO -DBOOST_MULTI_INDEX_DISABLE_SERIALIZATION -DBOOST_SYSTEM_NO_DEPRECATED -DBOOST_SYSTEM_STATIC_LINK=1 -DTORRENT_USE_ICONV=1 -DTORRENT_NO_DEPRECATE"
		fi

		"${qbt_install_dir}/boost/b2" -j"$(nproc)" \
			"${multi_libtorrent[@]}" \
			"${lt_version_options[@]}" \
			address-model="${bitness:-$(getconf LONG_BIT)}" \
			"${lt_debug_flag[@]}" \
			optimization=speed \
			cxxstd="${qbt_standard}" \
			dht=on \
			encryption=on \
			crypto=openssl \
			i2p=on \
			extensions=on \
			deprecated-functions=off \
			variant=release \
			threading=multi \
			link=static \
			boost-link=static \
			install --prefix="${qbt_install_dir}" |& _tee "${qbt_install_dir}/logs/${app_name}.log"
		_post_command build "${PIPESTATUS[@]}"
		libtorrent_strings_version="$(strings -d -- "${lib_dir}/${libtorrent_library_filename}" 2> /dev/null | grep -Eom1 "^libtorrent/[0-9]\.(.*)")" # ${libtorrent_strings_version#*/}
		[[ -z ${libtorrent_strings_version} && -n ${libtorrent_version_hpp} ]] && libtorrent_strings_version="libtorrent/${libtorrent_version_hpp}"
		cat > "${PKG_CONFIG_PATH}/libtorrent-rasterbar.pc" <<- LIBTORRENT_PKG_CONFIG
			prefix=${qbt_install_dir}
			libdir=\${prefix}/lib
			includedir=\${prefix}/include

			Name: libtorrent-rasterbar
			Description: The libtorrent-rasterbar libraries
			Version: ${libtorrent_strings_version#*/}

			Requires:
			Libs: -L\${libdir} ${libtorrent_libs}
			Cflags: -I\${includedir} -I${BOOST_ROOT} ${lt_cmake_flags}
		LIBTORRENT_PKG_CONFIG
	fi
}
#######################################################################################################################################################
# shellcheck disable=SC2317,SC2329
_double_conversion() {
	if [[ ${qbt_build_tool} == 'cmake' && ${qbt_qt_version} =~ ^6 ]]; then
		mkdir -p -- "${qbt_install_dir}/graphs/${app_name}/${app_version["${app_name}"]}"
		cmake -Wno-dev -Wno-deprecated --graphviz="${qbt_install_dir}/graphs/${app_name}/${app_version["${app_name}"]}/dep-graph.dot" -G Ninja -B build \
			"${multi_double_conversion[@]}" \
			-D CMAKE_BUILD_TYPE="${qbt_cmake_build_type}" \
			-D CMAKE_VERBOSE_MAKEFILE="${qbt_cmake_debug}" \
			-D CMAKE_PREFIX_PATH="${qbt_install_dir}" \
			-D CMAKE_INSTALL_LIBDIR=lib \
			-D BUILD_SHARED_LIBS=OFF \
			-D CMAKE_INSTALL_PREFIX="${qbt_install_dir}" |& _tee -a "${qbt_install_dir}/logs/${app_name}.log"
		_post_command configure "${PIPESTATUS[@]}"
		cmake --build build |& _tee -a "${qbt_install_dir}/logs/${app_name}.log"
		_post_command build "${PIPESTATUS[@]}"
		cmake --install build |& _tee -a "${qbt_install_dir}/logs/${app_name}.log"
		_post_command install "${PIPESTATUS[@]}"
		_cmd dot -Tpng -o "${qbt_install_dir}/completed/${app_name}-graph.png" "${qbt_install_dir}/graphs/${app_name}/${app_version["${app_name}"]}/dep-graph.dot"
	fi
}
#######################################################################################################################################################
# shellcheck disable=SC2317,SC2329
_qtbase_host_deps() {
	if [[ ${qbt_build_tool} == 'cmake' && ${qbt_qt_version} =~ ^6 ]]; then
		cmake -Wno-dev -Wno-deprecated -G Ninja -B build \
			-D CMAKE_VERBOSE_MAKEFILE="${qbt_cmake_debug}" \
			-D CMAKE_BUILD_TYPE="${qbt_cmake_build_type}" \
			-D QT_FEATURE_optimize_full=on -D QT_FEATURE_static=on -D QT_FEATURE_shared=off \
			-D QT_FEATURE_gui=off -D QT_FEATURE_openssl_linked=off -D QT_FEATURE_dbus=off -D QT_FEATURE_icu=off \
			-D QT_FEATURE_system_pcre2=off -D QT_FEATURE_system_zlib=off -D QT_FEATURE_widgets=off \
			-D QT_FEATURE_system_doubleconversion=off \
			-D FEATURE_androiddeployqt=OFF -D FEATURE_animation=OFF \
			-D QT_FEATURE_testlib=off -D QT_BUILD_EXAMPLES=off -D QT_BUILD_TESTS=off \
			-D QT_BUILD_EXAMPLES_BY_DEFAULT=OFF -D QT_BUILD_TESTS_BY_DEFAULT=OFF \
			-D CMAKE_CXX_STANDARD="${qbt_standard}" \
			-D BUILD_SHARED_LIBS=OFF \
			-D CMAKE_SKIP_RPATH=on -D CMAKE_SKIP_INSTALL_RPATH=on \
			-D CMAKE_INSTALL_PREFIX="${qbt_host_deps_path}" |& _tee -a "${qbt_install_dir}/logs/${app_name}.log"
		_post_command configure "${PIPESTATUS[@]}"
		cmake --build build |& _tee -a "${qbt_install_dir}/logs/${app_name}.log"
		_post_command build "${PIPESTATUS[@]}"
		cmake --install build |& _tee -a "${qbt_install_dir}/logs/${app_name}.log"
		_post_command install "${PIPESTATUS[@]}"
	fi
}
#######################################################################################################################################################
# shellcheck disable=SC2317,SC2329
_qtbase() {
	if [[ -n ${qbt_cross_qtbase} && ${qbt_cross_name} != "default" && ${qbt_build_tool} != "cmake" ]]; then
		cat > "mkspecs/${qbt_cross_qtbase}/qmake.conf" <<- QT_MKSPECS
			MAKEFILE_GENERATOR      = UNIX
			CONFIG                 += incremental
			QMAKE_INCREMENTAL_STYLE = sublib

			include(../common/linux.conf)
		QT_MKSPECS

		if [[ ${qbt_cross_name} =~ ^(x86|x86_64)$ ]]; then
			cat >> "mkspecs/${qbt_cross_qtbase}/qmake.conf" <<- QT_MKSPECS

				QMAKE_CFLAGS            = -m${bitness:-$(getconf LONG_BIT)}
				QMAKE_LFLAGS            = -m${bitness:-$(getconf LONG_BIT)}

			QT_MKSPECS
		fi

		cat >> "mkspecs/${qbt_cross_qtbase}/qmake.conf" <<- QT_MKSPECS
			include(../common/gcc-base-unix.conf)
			include(../common/g++-unix.conf)

			# modifications to g++.conf
			QMAKE_CC                = ${qbt_cross_host}-gcc
			QMAKE_CXX               = ${qbt_cross_host}-g++
			QMAKE_LINK              = ${qbt_cross_host}-g++
			QMAKE_LINK_SHLIB        = ${qbt_cross_host}-g++

			# modifications to linux.conf
			QMAKE_AR                = ${AR} cqs
			QMAKE_OBJCOPY           = ${qbt_cross_tool_dir}/${qbt_cross_host}-objcopy
			QMAKE_NM                = ${NM} -P
			QMAKE_STRIP             = ${qbt_cross_tool_dir}/${qbt_cross_host}-strip

			QMAKE_CFLAGS           += ${CFLAGS}
			QMAKE_CXXFLAGS         += ${CXXFLAGS} -w -fpermissive
			QMAKE_LFLAGS           += ${LDFLAGS}

			load(qt_config)
		QT_MKSPECS
	fi

	# force qmake to build and link statically against the cross compiler, unless -si asked for a dynamically linked libc.
	if [[ ${qbt_build_tool} != "cmake" && ${qbt_static_ish} != "yes" && -f "mkspecs/linux-g++/qmake.conf" ]]; then
		sed -i '/load(qt_config)/i QMAKE_LFLAGS = -static --static' "mkspecs/linux-g++/qmake.conf"
	fi
	local arm_libatomic=""
	[[ ${qbt_cross_name} =~ ^(armel|armhf|armv7|powerpc|mips|mipsel)$ ]] && arm_libatomic="-l:libatomic.a"

	if [[ ${qbt_build_tool} == 'cmake' && ${qbt_qt_version} =~ ^6 ]]; then
		mkdir -p -- "${qbt_install_dir}/graphs/${app_name}/${app_version["${app_name}"]}"
		cmake -Wno-dev -Wno-deprecated --graphviz="${qbt_install_dir}/graphs/${app_name}/${app_version["${app_name}"]}/dep-graph.dot" -G Ninja -B build \
			"${multi_qtbase[@]}" \
			-D CMAKE_VERBOSE_MAKEFILE="${qbt_cmake_debug}" \
			-D CMAKE_BUILD_TYPE="${qbt_cmake_build_type}" \
			-D QT_FEATURE_optimize_full=on -D QT_FEATURE_static=on -D QT_FEATURE_shared=off \
			-D QT_FEATURE_gui=off -D QT_FEATURE_openssl_linked=on -D QT_FEATURE_dbus=off \
			-D QT_FEATURE_system_zlib=on -D QT_FEATURE_system_pcre2=off -D QT_FEATURE_widgets=off \
			-D FEATURE_androiddeployqt=OFF -D FEATURE_animation=OFF \
			-D QT_FEATURE_testlib=off -D QT_BUILD_EXAMPLES=off -D QT_BUILD_TESTS=off \
			-D QT_BUILD_EXAMPLES_BY_DEFAULT=OFF -D QT_BUILD_TESTS_BY_DEFAULT=OFF \
			-D CMAKE_CXX_STANDARD="${qbt_standard}" \
			-D CMAKE_PREFIX_PATH="${qbt_install_dir}" \
			-D BUILD_SHARED_LIBS=OFF \
			-D CMAKE_SKIP_RPATH=on -D CMAKE_SKIP_INSTALL_RPATH=on \
			-D CMAKE_INSTALL_PREFIX="${qbt_install_dir}" |& _tee -a "${qbt_install_dir}/logs/${app_name}.log"
		_post_command configure "${PIPESTATUS[@]}"
		cmake --build build |& _tee -a "${qbt_install_dir}/logs/${app_name}.log"
		_post_command build "${PIPESTATUS[@]}"
		cmake --install build |& _tee -a "${qbt_install_dir}/logs/${app_name}.log"
		_post_command install "${PIPESTATUS[@]}"
		_cmd dot -Tpng -o "${qbt_install_dir}/completed/${app_name}-graph.png" "${qbt_install_dir}/graphs/${app_name}/${app_version["${app_name}"]}/dep-graph.dot"
	elif [[ ${qbt_qt_version} =~ ^5 ]]; then
		local -a icu
		if [[ ${qbt_skip_icu} == "no" ]]; then
			icu=("-icu" "-no-iconv" "QMAKE_CXXFLAGS+=-w -fpermissive")
		else
			icu=("-no-icu" "-iconv" "QMAKE_CXXFLAGS+=-w -fpermissive")
		fi
		# Fix 5.15.4 to build on gcc 11
		sed '/^#  include <utility>/a #  include <limits>' -i "src/corelib/global/qglobal.h"
		# Don't strip by default by disabling these options. We will set it as off by default and use it with a switch
		printf '%b\n' "CONFIG                 += ${qbt_strip_qmake}" >> "mkspecs/common/linux.conf"

		./configure "${multi_qtbase[@]}" -prefix "${qbt_install_dir}" \
			QMAKE_CFLAGS="${CFLAGS}" QMAKE_CXXFLAGS="${CXXFLAGS}" QMAKE_LFLAGS="${LDFLAGS}" \
			-I "${include_dir}" -L "${lib_dir}" \
			QMAKE_LIBS_OPENSSL="-lssl -lcrypto ${arm_libatomic}" \
			"${icu[@]}" -opensource -confirm-license -release \
			-openssl-linked -static -c++std "c++${qbt_standard}" -qt-pcre \
			-no-feature-glib -no-feature-opengl -no-feature-dbus -no-feature-gui -no-feature-widgets -no-feature-testlib -no-compile-examples \
			-skip tests -nomake tests -skip examples -nomake examples |& _tee "${qbt_install_dir}/logs/${app_name}.log"
		_post_command configure "${PIPESTATUS[@]}"
		make -j"$(nproc)" |& _tee -a "${qbt_install_dir}/logs/${app_name}.log"
		_post_command build "${PIPESTATUS[@]}"
		make install |& _tee -a "${qbt_install_dir}/logs/${app_name}.log"
		_post_command install "${PIPESTATUS[@]}"
	else
		printf '\n%b\n' " ${unicode_red_circle} Please use a correct qt and build tool combination"
		printf '\n%b\n\n' " ${unicode_green_circle} qt5 + qmake ${unicode_green_circle} qt6 + cmake ${unicode_red_circle} qt5 + cmake ${unicode_red_circle} qt6 + qmake"
		exit 1
	fi
}
#######################################################################################################################################################
# shellcheck disable=SC2317,SC2329
_qttools_host_deps() {
	if [[ ${qbt_build_tool} == 'cmake' && ${qbt_qt_version} =~ ^6 ]]; then
		cmake -Wno-dev -Wno-deprecated -G Ninja -B build \
			-D CMAKE_VERBOSE_MAKEFILE="${qbt_cmake_debug}" \
			-D CMAKE_BUILD_TYPE="${qbt_cmake_build_type}" \
			-D CMAKE_PREFIX_PATH="${qbt_host_deps_path}" \
			-D BUILD_SHARED_LIBS=OFF \
			-D CMAKE_SKIP_RPATH=on -D CMAKE_SKIP_INSTALL_RPATH=on \
			-D CMAKE_INSTALL_PREFIX="${qbt_host_deps_path}" |& _tee -a "${qbt_install_dir}/logs/${app_name}.log"
		_post_command configure "${PIPESTATUS[@]}"
		cmake --build build |& _tee -a "${qbt_install_dir}/logs/${app_name}.log"
		_post_command build "${PIPESTATUS[@]}"
		cmake --install build |& _tee -a "${qbt_install_dir}/logs/${app_name}.log"
		_post_command install "${PIPESTATUS[@]}"
	fi
}
#######################################################################################################################################################
# shellcheck disable=SC2317,SC2329
_qttools() {
	if [[ ${qbt_build_tool} == 'cmake' && ${qbt_qt_version} =~ ^6 ]]; then
		mkdir -p -- "${qbt_install_dir}/graphs/${app_name}/${app_version["${app_name}"]}"
		cmake -Wno-dev -Wno-deprecated --graphviz="${qbt_install_dir}/graphs/${app_name}/${app_version["${app_name}"]}/dep-graph.dot" -G Ninja -B build \
			"${multi_qttools[@]}" \
			-D CMAKE_VERBOSE_MAKEFILE="${qbt_cmake_debug}" \
			-D CMAKE_BUILD_TYPE="${qbt_cmake_build_type}" \
			-D CMAKE_PREFIX_PATH="${qbt_install_dir}" \
			-D BUILD_SHARED_LIBS=OFF \
			-D CMAKE_SKIP_RPATH=on -D CMAKE_SKIP_INSTALL_RPATH=on \
			-D CMAKE_INSTALL_PREFIX="${qbt_install_dir}" |& _tee -a "${qbt_install_dir}/logs/${app_name}.log"
		_post_command configure "${PIPESTATUS[@]}"
		cmake --build build |& _tee -a "${qbt_install_dir}/logs/${app_name}.log"
		_post_command build "${PIPESTATUS[@]}"
		cmake --install build |& _tee -a "${qbt_install_dir}/logs/${app_name}.log"
		_post_command install "${PIPESTATUS[@]}"
		_cmd dot -Tpng -o "${qbt_install_dir}/completed/${app_name}-graph.png" "${qbt_install_dir}/graphs/${app_name}/${app_version["${app_name}"]}/dep-graph.dot"
	elif [[ ${qbt_qt_version} =~ ^5 ]]; then
		"${qbt_install_dir}/bin/qmake" -set prefix "${qbt_install_dir}" |& _tee "${qbt_install_dir}/logs/${app_name}.log"
		_post_command configure "${PIPESTATUS[@]}"
		"${qbt_install_dir}/bin/qmake" QMAKE_CFLAGS="-static -w" QMAKE_CXXFLAGS="-std=c++${qbt_standard} -static -w -fpermissive" QMAKE_LFLAGS="${qbt_crt_dir:+${qbt_crt_dir} }-static" |& _tee -a "${qbt_install_dir}/logs/${app_name}.log"
		_post_command configure "${PIPESTATUS[@]}"
		make -j"$(nproc)" |& _tee -a "${qbt_install_dir}/logs/${app_name}.log"
		_post_command build "${PIPESTATUS[@]}"
		make install |& _tee -a "${qbt_install_dir}/logs/${app_name}.log"
		_post_command install "${PIPESTATUS[@]}"
	else
		printf '\n%b\n' " ${unicode_red_circle} Please use a correct qt and build tool combination"
		printf '\n%b\n\n' " ${unicode_green_circle} qt5 + qmake ${unicode_green_circle} qt6 + cmake ${unicode_red_circle} qt5 + cmake ${unicode_red_circle} qt6 + qmake"
		exit 1
	fi
}
#######################################################################################################################################################
# shellcheck disable=SC2317,SC2329
_qbittorrent() {
	local stacktrace="${stacktrace:-ON}"
	[[ ${os_id} =~ ^(alpine)$ ]] && stacktrace="OFF"

	if [[ ${qbt_build_tool} == 'cmake' ]]; then
		mkdir -p -- "${qbt_install_dir}/graphs/${app_name}/${app_version["${app_name}"]}"
		local -a iconv_cmake_flag=()
		[[ -f "${lib_dir}/libiconv.a" ]] && iconv_cmake_flag=("-D" "Iconv_LIBRARY=${lib_dir}/libiconv.a")
		cmake -Wno-dev -Wno-deprecated --graphviz="${qbt_install_dir}/graphs/${app_name}/${app_version["${app_name}"]}/dep-graph.dot" -G Ninja -B build \
			"${multi_qbittorrent[@]}" \
			-D CMAKE_VERBOSE_MAKEFILE="${qbt_cmake_debug}" \
			-D CMAKE_BUILD_TYPE="${qbt_cmake_build_type}" \
			-D QT6="${qbt_use_qt6}" \
			-D STACKTRACE="${stacktrace}" \
			-D CMAKE_PREFIX_PATH="${qbt_install_dir};${qbt_install_dir}/boost" \
			-D Boost_NO_BOOST_CMAKE=TRUE \
			"${iconv_cmake_flag[@]}" \
			-D GUI=OFF \
			-D CMAKE_INSTALL_PREFIX="${qbt_install_dir}" |& _tee -a "${qbt_install_dir}/logs/${app_name}.log"
		_post_command configure "${PIPESTATUS[@]}"

		cmake --build build |& _tee -a "${qbt_install_dir}/logs/${app_name}.log"
		_post_command build "${PIPESTATUS[@]}"
		cmake --install build |& _tee -a "${qbt_install_dir}/logs/${app_name}.log"
		_post_command install "${PIPESTATUS[@]}"
		_cmd dot -Tpng -o "${qbt_install_dir}/completed/${app_name}-graph.png" "${qbt_install_dir}/graphs/${app_name}/${app_version["${app_name}"]}/dep-graph.dot"
	else
		local -a qbt_debug_flag=()
		[[ -n ${qbt_qbittorrent_debug} ]] && qbt_debug_flag=("${qbt_qbittorrent_debug}")
		./bootstrap.sh |& _tee "${qbt_install_dir}/logs/${app_name}.log"
		_post_command configure "${PIPESTATUS[@]}"
		./configure \
			QT_QMAKE="${qbt_install_dir}/bin" \
			--prefix="${qbt_install_dir}" \
			"${multi_qbittorrent[@]}" \
			"${qbt_debug_flag[@]}" \
			--disable-gui \
			--with-boost="${qbt_install_dir}/boost" --with-boost-libdir="${lib_dir}" |& _tee -a "${qbt_install_dir}/logs/${app_name}.log"
		_post_command configure "${PIPESTATUS[@]}"
		make -j"$(nproc)" |& _tee -a "${qbt_install_dir}/logs/${app_name}.log"
		_post_command build "${PIPESTATUS[@]}"
		make install |& _tee -a "${qbt_install_dir}/logs/${app_name}.log"
		_post_command install "${PIPESTATUS[@]}"
	fi

	if [[ -f "${qbt_install_dir}/bin/qbittorrent-nox" ]]; then
		cp -f -- "${qbt_install_dir}/bin/qbittorrent-nox" "${qbt_install_dir}/completed/qbittorrent-nox"
	else
		_error_tag "${app_name}" "qbittorrent-nox binary not found after install"
	fi
}
#######################################################################################################################################################
# A module installer loop. This will loop through the activated modules and install them via their corresponding functions
#######################################################################################################################################################
if [[ ${BASH_SOURCE[0]} == "${0}" ]]; then
	skipped_false=0
	missing_boost_dep=false
	for app_name in "${qbt_modules_install_processed[@]}"; do
		if [[ ${qbt_cache_dir_options} != "bs" ]] && [[ ! -d "${qbt_install_dir}/boost" && ${app_name} =~ (libtorrent|qbittorrent) ]]; then
			printf '\n%b\n\n' " ${unicode_red_circle}${color_red_light} Warning${color_end} This module depends on the boost module. Use them together: ${color_magenta_light}boost ${app_name}${color_end}"
			missing_boost_dep=true
		else
			if [[ ${skip_modules["${app_name}"]} == "no" ]]; then
				############################################################
				((skipped_false++))
				############################################################
				unset sub_dir
				if command -v "_${app_name}_bootstrap" &> /dev/null; then
					"_${app_name}_bootstrap"
				fi
				############################################################
				_custom_flags
				############################################################
				_download
				############################################################
				[[ ${qbt_cache_dir_options} == "bs" && ${skipped_false} -eq ${#qbt_modules_install_processed[@]} ]] && printf '\n'
				[[ ${qbt_cache_dir_options} == "bs" ]] && continue
				############################################################
				_apply_patches || exit 1
				############################################################
				"_${app_name}"
				############################################################
				_fix_static_links
				[[ ${app_name} != "boost" ]] && _delete_function
			fi

			if [[ ${#qbt_modules_selected_compare[@]} -gt '0' ]]; then
				printf '\n'
				printf '%b' " ${unicode_magenta_light_circle} ${color_cyan_light}Activated modules:${color_end}"
				for activated_modules in "${!qbt_modules_selected_compare[@]}"; do
					if [[ ${qbt_activated_modules[${qbt_modules_selected_compare[${activated_modules}]}]} == "yes" ]]; then
						printf '%b' " ${color_magenta_light}${qbt_modules_selected_compare[${activated_modules}]}${color_end}"
					else
						printf '%b' " ${text_dim}${qbt_modules_selected_compare[${activated_modules}]}${color_end}"
					fi
				done
				printf '\n'
			fi

			[[ ${skipped_false} -eq ${#qbt_modules_install_processed[@]} ]] && printf '\n'
		fi
		cd "${qbt_working_dir}" || exit 1
		dirs -c
	done
	if [[ ${missing_boost_dep} == true ]]; then
		exit 1
	fi
	#######################################################################################################################################################
	# We are all done so now exit
	#######################################################################################################################################################
	exit 0
fi
