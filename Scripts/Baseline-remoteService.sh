#!/bin/zsh
# shellcheck shell=bash
modified="10/13/2026"
TEST_MODE="NO"
for arg in "$@"; do
    case "$arg" in
        --test|-t) TEST_MODE="YES" ;;
    esac
done
start=$(date +%s)
## Variables
expectedSupportTeamID="22Q6WQC57V"
logfile="/Library/Logs/Baseline-remoteService.log"
ARD="/System/Library/CoreServices/RemoteManagement/ARDAgent.app/Contents/Resources/kickstart"
architecture="$(uname -m)"
supportARM_DO_URL="https://simplehelp.pasco.k12.fl.us/customer/Remote%20Support-macos-offline.dmg?language=en&hostname=https%3A%2F%2Fsimplehelp.pasco.k12.fl.us"
supportARM_School_URL="https://simplehelp-school.pasco.k12.fl.us/customer/Remote%20Support-macos-offline.dmg?language=en&hostname=https%3A%2F%2Fsimplehelp-school.pasco.k12.fl.us"
supportIntel_DO_URL="https://simplehelp.pasco.k12.fl.us/customer/Remote%20Support-macos-intel-offline.dmg?language=en&hostname=https%3A%2F%2Fsimplehelp.pasco.k12.fl.us"
supportIntel_School_URL="https://simplehelp-school.pasco.k12.fl.us/customer/Remote%20Support-macos-intel-offline.dmg?language=en&hostname=https%3A%2F%2Fsimplehelp-school.pasco.k12.fl.us"
simplehelpMountPoint=""
## Functions
run_cmd() {
    if [[ "$TEST_MODE" == "YES" ]]; then
        printf "%s %s: [TEST MODE] Would run:" "$(date)" "$(hostname)"
        printf " %q" "$@"
        printf "\n"
        return 0
    fi

    "$@"
}
validateARD() {
    local privs
    privs="$(dscl . -read /Users/techadmin dsAttrTypeNative:naprivs 2>/dev/null | awk '{print $NF}')"
    if [[ -n "${privs}" ]]; then
        echo "$(date) $(hostname): ARD privileges validated"
        return 0
    fi
    echo "$(date) $(hostname): ARD privileges missing for techadmin"
    return 1
}
configureARD() {
    if [[ "$TEST_MODE" == "YES" ]]; then
        echo "$(date) $(hostname): [TEST MODE] ARD configuration skipped"
    else
        echo "$(date) $(hostname): Configuring ARD"
    fi
    run_cmd "${ARD}" -configure -activate
    run_cmd "${ARD}" -configure -access -on
    run_cmd "${ARD}" -configure -access -on -users techadmin,admin,ardcontroller -privs -all
    run_cmd "${ARD}" -restart -agent
}
get_server() {
    local ip second_octet
    ip=$(
        ipconfig getifaddr en0 2>/dev/null ||
        ipconfig getifaddr en1 2>/dev/null ||
        echo ""
    )
    [[ -z "${ip}" ]] && {
        echo "UNKNOWN"
        return
    }
    second_octet=$(awk -F. '{print $2}' <<< "${ip}")
    case "${second_octet}" in
        1) echo "DO" ;;
        *) echo "School" ;;
    esac
}
cleanup_simplehelp() {
    local mountPoint="$1"
    local dmgPath="$2"
    [[ -n "${mountPoint}" ]] && diskutil unmount "${mountPoint}" >/dev/null 2>&1 || true
    [[ -f "${dmgPath}" ]] && rm -f "${dmgPath}" || true
}
simplehelp_download() {
    local appName="$1"
    local doURL="$2"
    local schoolURL="$3"
    local dmgPath="$4"
    local server downloadURL
    server=$(get_server)
    case "${server}" in
        DO)
            downloadURL="${doURL}"
            echo "$(date) $(hostname): Downloading ${appName} installer for DO"
            ;;
        School)
            downloadURL="${schoolURL}"
            echo "$(date) $(hostname): Downloading ${appName} installer for schools"
            ;;
        *)
            downloadURL="${schoolURL}"
            echo "$(date) $(hostname): Network location unknown, defaulting to School installer"
            ;;
    esac
    [[ -z "${dmgPath}" ]] && {
        echo "$(date) $(hostname): ERROR: dmgPath is empty"
        return 1
    }
    [[ -z "${downloadURL}" ]] && {
        echo "$(date) $(hostname): ERROR: downloadURL is empty"
        return 1
    }
    if [[ "$TEST_MODE" == "YES" ]]; then
        echo "$(date) $(hostname): [TEST MODE] Simulating ${appName} download"
        sleep 1
        return 0
    fi
    if ! curl --fail --location --retry 3 --output "${dmgPath}" "${downloadURL}"; then
        echo "$(date) $(hostname): ${appName} download failed"
        return 1
    fi
    simplehelpMountPoint=$(
    diskutil image attach --mountOptions nobrowse "${dmgPath}" |
    awk '/\/Volumes\//{print substr($0,index($0,"/Volumes/")); exit}'
    )
    if [[ -z "${simplehelpMountPoint}" ]]; then
        echo "$(date) $(hostname): Failed to determine mount point"
        return 1
    fi
    echo "$(date) $(hostname): Mounted ${appName} at ${simplehelpMountPoint}"
    return 0
}
simplehelp_install() {
    local appName="$1"
    local mountPoint="$2"
    local sourceApp="$3"
    local destinationApp="$4"
    echo "$(date) $(hostname): Installing ${appName}"
    if [[ "$TEST_MODE" == "YES" ]]; then
        echo "$(date) $(hostname): [TEST MODE] Simulating ${appName} installation"
        sleep 1
        return 0
    fi
    if [[ ! -d "${mountPoint}/${sourceApp}" ]]; then
        echo "$(date) $(hostname): ${sourceApp} not found"
        return 1
    fi
    if [[ -d "${destinationApp}" ]]; then
        rm -rf "${destinationApp}"
    fi
    if ! ditto -rsrc "${mountPoint}/${sourceApp}" "${destinationApp}"; then
        echo "$(date) $(hostname): ${appName} installation failed"
        return 1
    fi
    run_cmd chown -R root:wheel "${destinationApp}"
    run_cmd chmod -R 755 "${destinationApp}"
    return 0
}
simplehelp_validate() {
    local appName="$1"
    local appPath="$2"
    local expectedTeamID="$3"
    local installedVersion
    local installedTeamID
    if [[ "$TEST_MODE" == "YES" ]]; then
        echo "$(date) $(hostname): [TEST MODE] Simulating ${appName} validation"
        sleep 1
        return 0
    fi
    if [[ ! -d "${appPath}" ]]; then
        echo "$(date) $(hostname): ${appName} not found"
        return 1
    fi
    installedVersion=$(/usr/bin/defaults read "${appPath}/Contents/Info" CFBundleVersion 2>/dev/null)
    installedTeamID=$(
        /usr/bin/codesign -dv "${appPath}" 2>&1 |
        /usr/bin/awk -F= '/^TeamIdentifier=/{print $2}'
    )
    echo "$(date) $(hostname): ${appName} Installed Version: ${installedVersion}"
    echo "$(date) $(hostname): ${appName} Installed Team ID: ${installedTeamID}"
    echo "$(date) $(hostname): ${appName} Expected Team ID: ${expectedTeamID}"
    if [[ "${installedTeamID}" != "${expectedTeamID}" ]]; then
        echo "$(date) $(hostname): Team ID validation failed"
        return 1
    fi
    echo "$(date) $(hostname): ${appName} validation successful"
    return 0
}
simplehelp_deploy() {
    local appName="$1"
    local appPath="$2"
    local sourceApp="$3"
    local expectedTeamID="$4"
    local armDOURL="$5"
    local armSchoolURL="$6"
    local intelDOURL="$7"
    local intelSchoolURL="$8"
    local dmgPath="$9"
    local installedVersion=""
    local availableVersion=""
    local installedTeamID=""
    local doURL
    local schoolURL
    if [[ "$TEST_MODE" == "YES" ]]; then
        echo "$(date) $(hostname): [TEST MODE] Running ${appName} deployment"
    fi
    if [[ "${architecture}" == "arm64" ]]; then
        doURL="${armDOURL}"
        schoolURL="${armSchoolURL}"
    else
        doURL="${intelDOURL}"
        schoolURL="${intelSchoolURL}"
    fi
    simplehelp_download \
        "${appName}" \
        "${doURL}" \
        "${schoolURL}" \
        "${dmgPath}" || return 1
    availableVersion=$(
        /usr/bin/defaults read \
        "${simplehelpMountPoint}/${sourceApp}/Contents/Info" \
        CFBundleVersion 2>/dev/null
    )
    [[ -z "${availableVersion}" ]] && {
        echo "$(date) $(hostname): Failed to determine available version from DMG"
        cleanup_simplehelp "${simplehelpMountPoint}" "${dmgPath}"
        return 1
    }
    if [[ -d "${appPath}" ]]; then
        installedVersion=$(
            /usr/bin/defaults read \
            "${appPath}/Contents/Info" \
            CFBundleVersion 2>/dev/null
        )
        installedTeamID=$(
            /usr/bin/codesign -dv "${appPath}" 2>&1 |
            /usr/bin/awk -F= '/^TeamIdentifier=/{print $2}'
        )
    fi
    echo "$(date) $(hostname): Installed Version: ${installedVersion:-Not Installed}"
    echo "$(date) $(hostname): Available Version: ${availableVersion}"
    if [[ "${installedVersion}" == "${availableVersion}" ]] &&
       [[ "${installedTeamID}" == "${expectedTeamID}" ]]; then
        echo "$(date) $(hostname): ${appName} already current and validated"
        cleanup_simplehelp "${simplehelpMountPoint}" "${dmgPath}"
        return 0
    fi
    if [[ -n "${installedVersion}" ]]; then
        echo "$(date) $(hostname): Updating ${appName} from ${installedVersion} to ${availableVersion}"
    else
        echo "$(date) $(hostname): Installing ${appName} version ${availableVersion}"
    fi
    simplehelp_install \
        "${appName}" \
        "${simplehelpMountPoint}" \
        "${sourceApp}" \
        "${appPath}" || {
            cleanup_simplehelp "${simplehelpMountPoint}" "${dmgPath}"
            return 1
        }
    simplehelp_validate \
        "${appName}" \
        "${appPath}" \
        "${expectedTeamID}" || {
            cleanup_simplehelp "${simplehelpMountPoint}" "${dmgPath}"
            return 1
        }
    cleanup_simplehelp "${simplehelpMountPoint}" "${dmgPath}"
    echo "$(date) $(hostname): ${appName} configured successfully"
    return 0
}
## Script
{
    echo "$(date) $(hostname): Version ${modified}"
    [[ "$TEST_MODE" == "YES" ]] && \
        echo "$(date) $(hostname): TEST MODE ENABLED - No system changes will be made."
    if ! validateARD; then
    echo "$(date) $(hostname): Attempting ARD remediation"
    configureARD
    sleep 5
		if validateARD; then
        	echo "$(date) $(hostname): ARD remediation successful"
    	else
        	echo "$(date) $(hostname): WARNING: ARD remediation failed"
    	fi
	fi
    simplehelp_deploy \
    "Remote Support" \
    "/Applications/Remote Support.app" \
    "Remote Support.app" \
    "${expectedSupportTeamID}" \
    "${supportARM_DO_URL}" \
    "${supportARM_School_URL}" \
    "${supportIntel_DO_URL}" \
    "${supportIntel_School_URL}" \
    "/private/tmp/SimpleHelpSupport.dmg"
    end=$(date +%s)
    runtime=$((end-start))
    echo "$(date) $(hostname): Remote Service configuration completed in ${runtime} seconds"
    echo "------------------"
} | tee -a "${logfile}"
