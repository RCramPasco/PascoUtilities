#!/bin/zsh
# shellcheck shell=bash
modified="12/09/2026"
TEST_MODE="NO"
for arg in "$@"; do
    case "$arg" in
        --test|-t) TEST_MODE="YES" ;;
    esac
done
# Variables
currentuser=$( echo "show State:/Users/ConsoleUser" | scutil | awk '/Name :/ && ! /loginwindow/ { print $3 }' )
logfile=/Library/Logs/Baseline-initialSetup.log;
modelName=$(/usr/sbin/system_profiler SPHardwareDataType | awk -F': ' '/Model Name/{print $NF}')
serialnumber=$(/usr/sbin/ioreg -c IOPlatformExpertDevice -d 2 | awk -F\" '/IOPlatformSerialNumber/{print $(NF-1)}')
minimumSupportedVersion="26"
timestamp="$(date '+%m/%d/%Y %H:%M')"
bailoutFile="/Users/Shared/.DSBPC/.baseline_bailout"
imgUrl="https://www.pasco.k12.fl.us/library/is/PCSEmblem.png"
downloadDir="/Library/Application Support/DSBPC"
img="PCSEmblem.png"
# Functions
run_cmd () {
    if [ "$TEST_MODE" = "YES" ]; then
        echo "$(date) $(hostname): [TEST MODE] Would run: $*"
    else
        "$@"
    fi
}
write_file () {
    if [ "$TEST_MODE" = "YES" ]; then
        echo "$(date) $(hostname): [TEST MODE] Would write '$1' to '$2'"
    else
        echo "$1" > "$2"
    fi
}
wait_for_gui () {
    dockstatus=$(pgrep -x Dock)
    echo "$(date) $(hostname): Waiting for Desktop..."
    while [[ "$dockstatus" == "" ]]; do
        echo "$(date) $(hostname): Desktop is not loaded; waiting..."
        sleep 5
        dockstatus=$(pgrep -x Dock)
    done
    echo "$(date) $(hostname): $currentuser is logged in and at the desktop; continuing."
}
check_existing_bailout() {
    [ ! -f "${bailoutFile}" ] && return 0
    bailoutReason=$(cat "${bailoutFile}" 2>/dev/null)
    echo "$(date) $(hostname): Existing bailout file detected: ${bailoutReason}"
    if [ "${TEST_MODE}" = "YES" ]; then
        echo "$(date) $(hostname): [TEST MODE] Would prompt user to retry Baseline."
        rm -f "${bailoutFile}"
        return 0
    fi
    /usr/local/bin/dialog \
        --title "Previous Baseline Attempt Detected" \
        --message "A previous Baseline deployment stopped before completion.
Reason:
${bailoutReason}
Select Continue to clear the previous status and retry Baseline." \
        --button1text "Continue" \
        --button2text "Cancel"
    dialogResult=$?
    if [ "${dialogResult}" -eq 0 ]; then
        rm -f "${bailoutFile}"
        echo "$(date) $(hostname): User elected to retry Baseline."
        return 0
    fi
    echo "$(date) $(hostname): User declined Baseline retry."
    exit 0
}
check_os_compliance() {
    currentMajorVersion=$(sw_vers -productVersion | cut -d. -f1)
    echo "$(date) $(hostname): Current macOS major version: ${currentMajorVersion}"
    echo "$(date) $(hostname): Required macOS major version: ${minimumSupportedVersion}"
    if [ "${currentMajorVersion}" -ge "${minimumSupportedVersion}" ]; then
        echo "$(date) $(hostname): Device meets OS requirement."
        return 0
    fi
    echo "$(date) $(hostname): Device does not meet OS requirement."
    write_file "OS_VERSION_TOO_OLD" "${bailoutFile}"
    if [ "${TEST_MODE}" = "YES" ]; then
        echo "$(date) $(hostname): [TEST MODE] Would open Software Update."
        echo "$(date) $(hostname): [TEST MODE] Would display macOS upgrade dialog."
        return 1
    fi
    open "x-apple.systempreferences:com.apple.Software-Settings.extension?action=showUpdates"
    /usr/local/bin/dialog \
        --title "macOS Upgrade Required" \
        --message "This Mac is running macOS ${currentMajorVersion}.

Baseline requires macOS ${minimumSupportedVersion} or later.

Software Update has been opened. Upgrade the Mac and rerun Baseline.

If this Mac cannot be upgraded to macOS ${minimumSupportedVersion} or later because of hardware limitations, this Baseline process is not supported on this device." \
        --button1text "OK"
    exit 1
}
cachePCSBimg() {
	if [ ! -d "${downloadDir}" ]; then
		run_cmd /bin/mkdir -p "${downloadDir}"
	fi
	if [ ! -f "${downloadDir}/${img}" ]; then
		echo "$(date) $(hostname): Downloading ${img} to ${downloadDir}..."
		if ! /usr/bin/curl -sfLo "${downloadDir}/${img}" "${imgUrl}"; then
			echo "$(date) $(hostname): Failed to download ${img}. Exiting..." || true
			exit 1
		fi
	else
		echo "$(date) $(hostname): ${img} already exists in ${downloadDir}. Skipping download."
	fi
}
# Script
{
wait_for_gui
start=$(date +%s)
echo "$(date) $(hostname): Version ${modified}"
[ "$TEST_MODE" = "YES" ] && echo "$(date) $(hostname): TEST MODE ENABLED - No system changes will be made."
if [ ! -d "/Users/Shared/.DSBPC/Logs" ]; then
    run_cmd /bin/mkdir -p "/Users/Shared/.DSBPC/Logs"
fi
if [ ! -d "/Users/Shared/.HistoryBU/Logs" ]; then
    run_cmd /bin/mkdir -p "/Users/Shared/.HistoryBU/Logs"
fi
run_cmd /bin/chmod -R 777 "/Users/Shared/.DSBPC"
run_cmd /bin/chmod -R 777 "/Users/Shared/.HistoryBU"
check_existing_bailout
check_os_compliance
cachePCSBimg
echo "$(date) $(hostname): Creating deployment receipt for ${serialnumber}..." || true
if [ "$TEST_MODE" = "YES" ]; then
    echo "$(date) $(hostname): [TEST MODE] Would create /Users/Shared/.DSBPC/com.DSBPC.image.plist"
    echo "$(date) $(hostname): [TEST MODE] MosyleDeployDate=${modelName} Deployed on ${timestamp}"
else
    /usr/libexec/PlistBuddy -c "add MosyleDeployDate string ${modelName} Deployed on ${timestamp}" "/Users/Shared/.DSBPC/com.DSBPC.image.plist" || true
    /usr/bin/defaults write "/Users/Shared/.DSBPC/com.DSBPC.image.plist" MosyleDeployDate -string "${modelName} Deployed on ${timestamp}" || true
fi
end=$(date +%s)
runtime=$((end-start))
echo "$(date) $(hostname): Initial setup completed in ${runtime} seconds"
} | tee -a "${logfile}"
