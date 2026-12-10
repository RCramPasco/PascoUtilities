#!/bin/zsh
# shellcheck shell=bash
modified="12/10/2026"
TEST_MODE="NO"
for arg in "$@"; do
    case "$arg" in
        --test|-t) TEST_MODE="YES" ;;
    esac
done
start=$(date +%s)
### Variables
## Hardcoded variables
logfile="/Library/Logs/Baseline-finalConfiguration.log"
dialog="/usr/local/bin/dialog"
dialogcommandfile="/var/tmp/finalconfiguration.log"
serialnumber=$(/usr/sbin/ioreg -c IOPlatformExpertDevice -d 2 | awk -F\" '/IOPlatformSerialNumber/{print $(NF-1)}')
currentuser=$(echo "show State:/Users/ConsoleUser" | scutil | awk '/Name :/ && ! /loginwindow/ { print $3 }')
uid=$(id -u "${currentuser}")
assignmentType=""
assignmentCode=""
assignedSite=""
siteCode=""
assignmentTypes=(
    "S-Student"
    "E-Staff"
    "B-CTE"
    "BE-CTE Staff"
)
sites=(
    "DO-DISTRICT OFFICE"
    "0901-ANCLOTE ELEMENTARY"
    "0113-ANCLOTE HIGH"
    "0153-ANGELINE ACADEMY"
    "0342-BAYONET POINT MIDDLE"
    "0125-BEXLEY ELEMENTARY SCHOOL"
    "0932-CALUSA ELEMENTARY"
    "0401-CENTENNIAL ELEMENTARY"
    "0074-CENTENNIAL MIDDLE"
    "0100-CHARLES S RUSHE MIDDLE"
    "0070-CHASCO ELEMENTARY"
    "0069-CHASCO MIDDLE"
    "0060-CHESTER W TAYLOR ELEMENTARY"
    "0201-CONNERTON ELEMENTARY"
    "0311-COTEE RIVER ELEMENTARY"
    "0103-CREWS LAKE MIDDLE"
    "0123-CYPRESS CREEK HIGH"
    "0133-CYPRESS CREEK MIDDLE"
    "0701-CYPRESS ELEMENTARY"
    "0421-DEER PARK ELEMENTARY"
    "0059-DENHAM OAKS ELEMENTARY"
    "0084-DOUBLE BRANCH ELEMENTARY"
    "0086-DR JOHN LONG MIDDLE"
    "7071-EAST PASCO EDUCATION ACADEMY"
    "0114-FIVAY HIGH"
    "0351-FOX HOLLOW ELEMENTARY"
    "0331-GULF HIGH"
    "0083-GULF HIGHLANDS ELEMENTARY"
    "0261-GULF MIDDLE"
    "0093-GULF TRACE ELEMENTARY"
    "0951-HUDSON ACADEMY"
    "0521-HUDSON HIGH"
    "0501-HUDSON PRIMARY ACADEMY"
    "0073-J W MITCHELL HIGH"
    "0065-JAMES M MARLOWE ELEMENTARY"
    "0142-KIRKLAND RANCH ACADEMY"
    "0154-KIRKLAND RANCH K8"
    "0321-LACOOCHEE ELEMENTARY"
    "0961-LAKE MYRTLE ELEMENTARY"
    "0801-LAND O'LAKES HIGH"
    "2081-LONGLEAF ELEMENTARY"
    "0991-MARCHMAN TECHNICAL COLLEGE"
    "0451-MARY GIELLA ELEMENTARY"
    "0211-MITTYE P LOCKE ACADEMY"
    "0941-MOON LAKE ELEMENTARY"
    "9421-NETWORK SERVICES"
    "0092-NEW RIVER ELEMENTARY"
    "0082-OAKSTEAD ELEMENTARY"
    "0117-ODESSA ELEMENTARY"
    "7004-PASCO ESCHOOL FLVS FRANCHISE"
    "0031-PASCO HIGH"
    "0071-PASCO K8"
    "0089-PAUL R SMITH K8"
    "0902-PINE VIEW ELEMENTARY"
    "0921-PINE VIEW MIDDLE"
    "0120-QUAIL HOLLOW ELEMENTARY"
    "0102-RAYMOND B STEWART MIDDLE"
    "0271-RICHEY ELEMENTARY"
    "0471-RIVER RIDGE HIGH"
    "0472-RIVER RIDGE MIDDLE"
    "0021-RODNEY B COX ELEMENTARY"
    "0251-SAN ANTONIO ELEMENTARY"
    "2061-SAND PINE ELEMENTARY"
    "0119-SANDERS MEMORIAL ELEMENTARY"
    "0341-SCHRADER ELEMENTARY"
    "2091-SEVEN OAKS ELEMENTARY"
    "0411-SEVEN SPRINGS ELEMENTARY"
    "0057-SEVEN SPRINGS MIDDLE"
    "0121-SHADY HILLS ELEMENTARY"
    "0155-SKYBROOKE K8"
    "1411-STARKEY K8"
    "0101-SUNLAKE HIGH"
    "0072-SUNRAY ELEMENTARY"
    "9420-TECHNOLOGY SERVICES"
    "0461-THOMAS E WEIGHTMAN MIDDLE"
    "0032-TRINITY ELEMENTARY"
    "0085-TRINITY OAKS ELEMENTARY"
    "0110-VETERANS ELEMENTARY"
    "0112-WATERGRASS ELEMENTARY"
    "0128-WENDELL KRINN TECHNICAL HIGH"
    "2071-WESLEY CHAPEL ELEMENTARY"
    "0063-WESLEY CHAPEL HIGH"
    "0242-WEST PASCO EDUCATION ACADEMY"
    "0091-WEST ZEPHYRHILLS ELEMENTARY"
    "0122-WIREGRASS ELEMENTARY"
    "0090-WIREGRASS RANCH HIGH"
    "0132-WOODLAND ELEMENTARY"
    "0131-ZEPHYRHILLS HIGH"
    "9031-TRANSPORTATION SERVICES"
    "9571-ASEP"
)
defaultSite="DO-DISTRICT OFFICE"
dialogDefaults=(
    --title "Technology and Information Services"
    --icon "computer"
    --overlayicon "https://www.pasco.k12.fl.us/library/is/PCSEmblemSmall.png"
    --infobox "## Device Details<br>{serialnumber}<br>macOS {osversion}<br><br>## Location"
    --width 900
    --height 700
    --quitkey "]"
    --commandfile "${dialogcommandfile}"
)
### Functions
## swiftDialog functions
showMainDialog() {
cat <<EOF > "${dialogcommandfile}"
EOF
"${dialog}" \
    "${dialogDefaults[@]}" \
    --title "Technology and Information Services" \
    --message "### Final Device Configuration
Select the worksite and assignment type for this device.

---
Student Assignments will receive:

• Location Services

Staff Assignments will receive:

• Location Services

• Self Service launch for follow-up policy installation

---
Review your selections carefully before continuing." \
    --button1disabled \
	--position topleft \
    --progress 6 \
	--liststyle compact \
    --commandfile "${dialogcommandfile}" &
sleep 2
dialogUpdate "progress: 1"
}
dialogUpdate() {
    echo "$1" >> "${dialogcommandfile}"
}
taskStart() {
    dialogUpdate \
    "listitem: title: ${1}, status: wait, statustext: In Progress..."
}
taskSuccess() {
    dialogUpdate \
    "listitem: title: ${1}, status: success, statustext: Complete..."
}
taskFail() {
    dialogUpdate \
    "listitem: title: ${1}, status: fail, statustext: Failed..."
}
configurationDialog() {
    local siteList
    local assignmentList
    siteList=$(IFS=, ; echo "${sites[*]}")
    assignmentList=$(IFS=, ;echo "${assignmentTypes[*]}")
    runAsUser "${dialog}" \
        --subtitle "Device Configuration" \
        --message "Select the assignment type and worksite for this device." \
        --button1text "Continue" \
		--icon "sf=gear.circle.fill,color=#333333" \
		--position topright \
        --width 650 \
        --height 350 \
		--ontop \
		--moveable \
        --selecttitle "Assignment" \
        --selectvalues "${assignmentList}" \
        --selectdefault "S-Student" \
        --selecttitle "Worksite" \
        --selectvalues "${siteList}" \
        --selectdefault "${defaultSite}"
}
collectConfiguration() {
	dialogUpdate "message: Collecting Configuration Information"
	sleep 2
	dialogUpdate "list: Configuration Information"
    taskStart "Configuration Information"
	local results
    results=$(configurationDialog)
    [[ -z "${results}" ]] && {
    taskFail "Configuration Information"
    return 1
	}
	dialogUpdate "listitem: title: Configuration Information, status: pending"
    assignmentType=$(
		echo "${results}" |
		awk -F ' : ' '/^"Assignment" :/ {print $NF}'
	)
	dialogUpdate "listitem: add, title: Assignment Selection, status: pending"
    assignedSite=$(
		echo "${results}" |
		awk -F ' : ' '/^"Worksite" :/ {print $NF}'
	)
	dialogUpdate "listitem: add, title: Site Selection, status: pending"
	assignmentType=${assignmentType//\"/}
	assignedSite=${assignedSite//\"/}
    assignmentCode="${assignmentType%%-*}"
	siteCode="${assignedSite%%-*}"
	sleep 1
	taskSuccess "Configuration Information"
	sleep 1
    dialogUpdate "listitem: title: Assignment Selection, status: success, statustext: ${assignmentType}"
	sleep 1
    dialogUpdate "listitem: title: Site Selection, status: success, statustext: ${assignedSite}"
	dialogUpdate "infobox: + ${assignedSite}"
}
approvalDialog() {
    local title="$1"
	local icon="$2"
    local message="$3"
    runAsUser "${dialog}" \
        --subtitle "${title}" \
		--icon "${icon}" \
		--position topright \
        --width 490 \
        --height 250 \
        --button1text "Continue" \
        --ontop \
        --moveable \
        --message "${message}"
}
## Workflow functions
approveLocationServices() {
    taskStart "Location Services"
	runAsUser open "x-apple.systempreferences:com.apple.preference.security?Privacy_LocationServices"
	sleep 1
    approvalDialog \
        "Location Services" \
		"sf=map.circle.fill" \
        "Enable Location Services for CoreLocationCLI and Manager, then click Continue." || {
            taskFail "Location Services"
            return 1
        }
    taskSuccess "Location Services"
    return 0
}
approveScreenRecording() {
    taskStart "Screen Recording"
	runAsUser open "x-apple.systempreferences:com.apple.preference.security?Privacy_ScreenCapture"
	sleep 1
    approvalDialog \
        "Screen Recording" \
		"sf=tv.circle.fill" \
        "Enable Screen Recording for Remote Support and Mosyle MDM Agent." || {
            taskFail "Screen Recording"
            return 1
        }
    taskSuccess "Screen Recording"
	if /usr/bin/pgrep -x "System Settings" >/dev/null; then
    	/usr/bin/killall "System Settings"
		/bin/sleep 2
	fi
    return 0
}
is_staff_assignment() {
    [[ "${assignmentCode}" == "E" || "${assignmentCode}" == "BE" ]]
}
buildWorkflowList() {
    dialogUpdate "listitem: add, title: Device Naming, status: pending"
    dialogUpdate "listitem: add, title: Location Services, status: pending"
    dialogUpdate "listitem: add, title: Screen Recording, status: pending"
    if is_staff_assignment; then
        dialogUpdate "listitem: add, title: Launching Self Service, status: pending"
    fi
    dialogUpdate "listitem: add, title: Final Configuration, status: pending"
}
configureDeviceName() {
    taskStart "Device Naming"
    local computerName="${siteCode}${assignmentCode}-${serialnumber}"
    run_cmd /usr/sbin/scutil --set ComputerName "${computerName}" || { taskFail "Device Naming"; return 1; }
    run_cmd /usr/sbin/scutil --set HostName "${computerName}" || { taskFail "Device Naming"; return 1; }
    run_cmd /usr/sbin/scutil --set LocalHostName "${computerName}" || { taskFail "Device Naming"; return 1; }
    taskSuccess "Device Naming"
}
runStudentWorkflow() {
    configureDeviceName || return 1
    approveLocationServices || return 1
    approveScreenRecording || return 1
}
launchSelfService() {
    taskStart "Launching Self Service"
    if [[ ! -d "/Applications/Manager.app" ]]; then
        echo "$(date) $(hostname): Manager.app not found"
        taskFail "Launching Self Service"
        return 1
    fi
    if ! runAsUser /usr/bin/open "/Applications/Manager.app"; then
        echo "$(date) $(hostname): Failed to launch Manager.app"
        taskFail "Launching Self Service"
        return 1
    fi
    taskSuccess "Launching Self Service"
    return 0
}
runStaffWorkflow() {
    configureDeviceName || return 1
    approveLocationServices || return 1
    approveScreenRecording || return 1
	sleep 2
	dialogUpdate "progress: 5"
    launchSelfService || return 1
}
runWorkflow() {
    if is_staff_assignment; then
        runStaffWorkflow
    else
        runStudentWorkflow
    fi
}
## Execution functions
run_cmd(){
    if [[ "${TEST_MODE}" == "YES" ]]; then
        printf "%s %s: [TEST MODE] Would run:" "$(date)" "$(hostname)"
        printf " %q" "$@"
        printf "\n"
        return 0
    fi
    "$@" >/dev/null 2>&1
}
## User context functions
wait_for_gui() {
    local dockstatus
    dockstatus=$(pgrep -x Dock)
    while [[ -z "${dockstatus}" ]]; do
        sleep 5
        dockstatus=$(pgrep -x Dock)
    done
}
runAsUser() {
    if [[ "${currentuser}" != "loginwindow" && -n "${currentuser}" ]]; then
        launchctl asuser "${uid}" sudo -u "${currentuser}" "$@"
    else
        echo "$(date) $(hostname): No logged in user available for runAsUser"
        return 1
    fi
}
## Network functions
get_default_site_from_network() {
    local segment="$1"
    case "${segment}" in
        1) echo "DO-DISTRICT OFFICE" ;;
        2) echo "0901-ANCLOTE ELEMENTARY" ;;
        3) echo "0932-CALUSA ELEMENTARY" ;;
        4) echo "0311-COTEE RIVER ELEMENTARY" ;;
        5) echo "0401-CENTENNIAL ELEMENTARY" ;;
        6) echo "0701-CYPRESS ELEMENTARY" ;;
        7) echo "0421-DEER PARK ELEMENTARY" ;;
        8) echo "0351-FOX HOLLOW ELEMENTARY" ;;
        9) echo "0911-GULFSIDE ELEMENTARY" ;;
        10) echo "0242-WEST PASCO EDUCATION ACADEMY" ;;
        11) echo "0321-LACOOCHEE ELEMENTARY" ;;
        12) echo "0961-LAKE MYRTLE ELEMENTARY" ;;
        13) echo "0451-MARY GIELLA ELEMENTARY" ;;
        14) echo "0211-MITTYE P LOCKE ACADEMY" ;;
        15) echo "0941-MOON LAKE ELEMENTARY" ;;
        16) echo "0501-HUDSON PRIMARY ACADEMY" ;;
        # 17) echo "0061-PASCO ELEMENTARY" ;;
        18) echo "0120-QUAIL HOLLOW ELEMENTARY" ;;
        19) echo "0271-RICHEY ELEMENTARY" ;;
        20) echo "0021-RODNEY B COX ELEMENTARY" ;;
        21) echo "0251-SAN ANTONIO ELEMENTARY" ;;
        22) echo "0119-SANDERS MEMORIAL ELEMENTARY" ;;
        23) echo "0341-SCHRADER ELEMENTARY" ;;
        24) echo "0411-SEVEN SPRINGS ELEMENTARY" ;;
        25) echo "0121-SHADY HILLS ELEMENTARY" ;;
        26) echo "0091-WEST ZEPHYRHILLS ELEMENTARY" ;;
        27) echo "0132-WOODLAND ELEMENTARY" ;;
        28) echo "0059-DENHAM OAKS ELEMENTARY" ;;
        29) echo "0060-CHESTER W TAYLOR ELEMENTARY" ;;
        30) echo "2061-SAND PINE ELEMENTARY" ;;
        31) echo "0065-JAMES M MARLOWE ELEMENTARY" ;;
        32) echo "0342-BAYONET POINT MIDDLE" ;;
        33) echo "0261-GULF MIDDLE" ;;
        34) echo "0951-HUDSON ACADEMY" ;;
        35) echo "0071-PASCO K8" ;;
        36) echo "0921-PINE VIEW MIDDLE" ;;
        37) echo "0102-RAYMOND B STEWART MIDDLE" ;;
        39) echo "0461-THOMAS E WEIGHTMAN MIDDLE" ;;
        40) echo "0057-SEVEN SPRINGS MIDDLE" ;;
        42) echo "0331-GULF HIGH" ;;
        43) echo "0521-HUDSON HIGH" ;;
        44) echo "0801-LAND O'LAKES HIGH" ;;
        45) echo "0031-PASCO HIGH" ;;
        46) echo "0128-WENDELL KRINN TECHNICAL HIGH" ;;
        47) echo "0471-RIVER RIDGE HIGH" ;;
        48) echo "0472-RIVER RIDGE MIDDLE" ;;
        49) echo "0131-ZEPHYRHILLS HIGH" ;;
        50) echo "0063-WESLEY CHAPEL HIGH" ;;
        52) echo "0073-J W MITCHELL HIGH" ;;
        53) echo "0991-MARCHMAN TECHNICAL COLLEGE" ;;
        54) echo "0155-SKYBROOKE K8" ;;
        55) echo "0154-KIRKLAND RANCH K8" ;;
        56) echo "7071-EAST PASCO EDUCATION ACADEMY" ;;
        57) echo "0201-CONNERTON ELEMENTARY" ;;
        58) echo "0117-ODESSA ELEMENTARY" ;;
        59) echo "0114-FIVAY HIGH" ;;
        # 60) echo "0070-CHASCO ELEMENTARY" ;;
        61) echo "0072-SUNRAY ELEMENTARY" ;;
        62) echo "0032-TRINITY ELEMENTARY" ;;
        63) echo "0074-CENTENNIAL MIDDLE" ;;
        64) echo "0069-CHASCO MIDDLE" ;;
        65) echo "2071-WESLEY CHAPEL ELEMENTARY" ;;
        66) echo "0902-PINE VIEW ELEMENTARY" ;;
        67) echo "2091-SEVEN OAKS ELEMENTARY" ;;
        68) echo "2081-LONGLEAF ELEMENTARY" ;;
        69) echo "0083-GULF HIGHLANDS ELEMENTARY" ;;
        70) echo "0082-OAKSTEAD ELEMENTARY" ;;
        71) echo "0085-TRINITY OAKS ELEMENTARY" ;;
        72) echo "0086-DR JOHN LONG MIDDLE" ;;
        73) echo "0089-PAUL R SMITH K8" ;;
        74) echo "0090-WIREGRASS RANCH HIGH" ;;
        75) echo "0100-CHARLES S RUSHE MIDDLE" ;;
        76) echo "0084-DOUBLE BRANCH ELEMENTARY" ;;
        77) echo "0093-GULF TRACE ELEMENTARY" ;;
        78) echo "0092-NEW RIVER ELEMENTARY" ;;
        79) echo "0101-SUNLAKE HIGH" ;;
        80) echo "0103-CREWS LAKE MIDDLE" ;;
        81) echo "0110-VETERANS ELEMENTARY" ;;
        82) echo "0113-ANCLOTE HIGH" ;;
        83) echo "0112-WATERGRASS ELEMENTARY" ;;
        84) echo "0122-WIREGRASS ELEMENTARY" ;;
        85) echo "0153-ANGELINE ACADEMY" ;;
        86) echo "0125-BEXLEY ELEMENTARY SCHOOL" ;;
        87) echo "0123-CYPRESS CREEK HIGH" ;;
        88) echo "0133-CYPRESS CREEK MIDDLE" ;;
        89) echo "1411-STARKEY K8" ;;
        90) echo "0142-KIRKLAND RANCH ACADEMY" ;;
        *) echo "DO-DISTRICT OFFICE" ;;
    esac
}
segment=$(
    (
        /usr/sbin/ipconfig getifaddr en0 2>/dev/null ||
        /usr/sbin/ipconfig getifaddr en1 2>/dev/null
    ) |
    awk -F. '{print $2}'
)
defaultSite=$(get_default_site_from_network "${segment}")
## Location functions
runLocationCollection(){
    echo "$(date) $(hostname): Running location collection" || true
    runAsUser /usr/bin/open "/Applications/CoreLocationCLI.app"
    sleep 5
    run_cmd /bin/sh "/Library/Scripts/DSBPC/corelocation.sh"
}
## Script
{
echo "$(date) $(hostname): Removing stale dialog command file"
/bin/rm -f "${dialogcommandfile}"
touch "${dialogcommandfile}"
echo "$(date) $(hostname): Version ${modified}"
wait_for_gui
showMainDialog
dialogUpdate "progress: 2"
dialogUpdate "activate:"
sleep 5
collectConfiguration || exit 1
dialogUpdate "progress: 3"
buildWorkflowList
dialogUpdate "activate:"
runLocationCollection || true
dialogUpdate "progress: 4"
runWorkflow || {
    taskFail "Final Configuration"
	dialogUpdate "overlayicon: sf=x.circle.fill,color=#660000,color2=#CC0000,bgcolor=none"
    exit 1
}
locationAddress=$(defaults read /Users/Shared/.DSBPC/com.DSBPC.location.plist CoreLocationCLIAddress)
dialogUpdate "infobox: + ${locationAddress}"
taskSuccess "Final Configuration"
dialogUpdate "overlayicon: sf=checkmark.circle.fill,color=#006600,color2=#339900,bgcolor=none"
sleep 2
dialogUpdate "progress: complete"
if is_staff_assignment; then
    dialogUpdate "message: Baseline configuration completed.<br>In Self Service, run SimpleHelpAccess-Install and Ricoh Print to complete staff setup."
else
    dialogUpdate "message: Configuration completed successfully."
fi
dialogUpdate "button1: enable"
end=$(date +%s)
runtime=$((end-start))
echo "$(date) $(hostname): Final configuration completed in ${runtime} seconds"
echo "------------------"
} | tee "${logfile}"
