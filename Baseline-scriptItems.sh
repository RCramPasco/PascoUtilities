#!/bin/zsh
# shellcheck shell=bash
modified="10/07/2026"
TEST_MODE="NO"
for arg in "$@"; do
    case "$arg" in
        --test|-t) TEST_MODE="YES" ;;
    esac
done
start=$(date +%s)
## Variables
logfile="/Library/Logs/Baseline-scriptItems.log"
## Functions
create_script() {
    local scriptName="$1"
    local functionName="$2"
    if [ "$TEST_MODE" = "YES" ]; then
        echo "$(date) $(hostname): [TEST MODE] Would create ${scriptName}"
    else
        "$functionName"
    fi
}
run_cmd() {
    if [ "$TEST_MODE" = "YES" ]; then
        printf "%s %s: [TEST MODE] Would run:" "$(date)" "$(hostname)"
        printf " %q" "$@"
        printf "\n"
        return 0
    fi
    "$@"
}
# Script writing functions
#region Core Location Script
corelocationcli(){
/bin/cat > "/tmp/corelocation.sh" << 'EOF'
#!/bin/zsh
# shellcheck shell=bash
## Variables
modification="10/02/2026"
start=$(date +%s)
consoleUser=$(stat -f %Su /dev/console)
consoleUID=$(id -u "${consoleUser}" 2>/dev/null)
plistPath="/Users/Shared/.DSBPC/com.DSBPC.location.plist"
logfile="/Users/Shared/.DSBPC/Logs/mosyleLocationScript.log"
coreLocationCLI="/Applications/CoreLocationCLI.app/Contents/MacOS/CoreLocationCLI"
## Script
{
echo "$(date) $(hostname): Script Version: ${modification}"
if [ -z "${consoleUser}" ] || [ "${consoleUser}" = "root" ]; then
    echo "$(date) $(hostname): No active console user"
    exit 1
fi
## Ensure plist exists
[ -f "${plistPath}" ] || touch "${plistPath}"
## Initialize / Migrate Plist Keys
for key in \
    CoreLocationCLIAddress \
    CoreLocationCLICoordinates \
    CoreLocationCLIAccuracy \
    CoreLocationCLITime; do
    defaults read "${plistPath}" "${key}" >/dev/null 2>&1 || \
        defaults write "${plistPath}" "${key}" "Unknown"
done
chown root:wheel "${plistPath}" 2>/dev/null
chmod 644 "${plistPath}" 2>/dev/null
if [ -x "${coreLocationCLI}" ]; then
    json=$(
        launchctl asuser "${consoleUID}" \
            sudo -u "${consoleUser}" \
            "${coreLocationCLI}" --json 2>/dev/null
    )
    result=$?
    if [ "${result}" -eq 0 ]; then
        latitude=$(plutil -extract latitude raw -o - /dev/stdin <<< "${json}" 2>/dev/null)
        if [ -n "${latitude}" ]; then
            longitude=$(plutil -extract longitude raw -o - /dev/stdin <<< "${json}" 2>/dev/null)
            address=$(
                plutil -extract address raw -o - /dev/stdin <<< "${json}" 2>/dev/null | \
                tr '\n' ',' | \
                sed 's/, */, /g;s/, $//'
            )
            accuracy=$(plutil -extract h_accuracy raw -o - /dev/stdin <<< "${json}" 2>/dev/null)
            locationTime=$(plutil -extract time_local raw -o - /dev/stdin <<< "${json}" 2>/dev/null)
            locationTimeFormatted=$(
                date -j \
                    -f "%Y-%m-%d %H:%M:%S %z" \
                    "${locationTime}" \
                    "+%m/%d/%y-%H:%M:%S" 2>/dev/null
            )
            [ -n "${locationTimeFormatted}" ] && locationTime="${locationTimeFormatted}"
            defaults write "${plistPath}" CoreLocationCLIAddress "${address}"
            defaults write "${plistPath}" CoreLocationCLICoordinates "${latitude},${longitude}"
            defaults write "${plistPath}" CoreLocationCLIAccuracy "${accuracy}m"
            defaults write "${plistPath}" CoreLocationCLITime "${locationTime}"
            chown root:wheel "${plistPath}" 2>/dev/null
            chmod 644 "${plistPath}" 2>/dev/null
            echo "$(date) $(hostname): Address: ${address} | Coords: ${latitude},${longitude} | Accuracy: ${accuracy}m | Time: ${locationTime}"
        else
            echo "$(date) $(hostname): Unable to parse CoreLocationCLI JSON output"
        fi
    else
        echo "$(date) $(hostname): CoreLocationCLI failed with exit code ${result}"
    fi
else
    echo "$(date) $(hostname): CoreLocationCLI not found"
fi
end=$(date +%s)
runtime=$((end-start))
echo "$(date) $(hostname): Location script completed in ${runtime} seconds"
echo "----------------------------------------"
} | tee -a "${logfile}"
EOF
/usr/sbin/chown root:wheel "/tmp/corelocation.sh"
/bin/chmod 755 "/tmp/corelocation.sh"
/bin/mv "/tmp/corelocation.sh" "/Library/Scripts/DSBPC/corelocation.sh"
echo "$(date) $(hostname): Script for CoreLocationCLI created and moved into place" || true
}
#endregion
#region Login Script
login(){
/bin/cat > "/tmp/login.sh" << 'EOF'
#!/bin/sh
# Logging
logFile="${HOME}/Library/Logs/mosylePDUserLogin.log"
start=$(date +%s)
# Variables
modification="10/07/2026"
currentUser=$(stat -f %Su /dev/console)
dialog="/usr/local/bin/dialog"
receiptDir="/Users/Shared/.DSBPC"
##Functions
locationchk() {
    "${dialog}" \
        --title "Technology and Information Services" \
        --icon "computer" \
        --overlayicon "SF=exclamationmark.circle.fill,color=yellow,color2=orange" \
        --message "Location services do not appear to have run, please check" \
        --button1text "Fix" \
        --button1shellaction "open -b com.apple.systempreferences /System/Library/PreferencePanes/Security.prefPane" \
        --moveable \
        --ontop \
        --mini \
        --position center \
        --timer 600 \
        --hidetimerbar
}
studentuser() {
    "${dialog}" \
        --title "Technology and Information Services" \
        --icon "computer" \
        --overlayicon "SF=exclamationmark.circle.fill,color=yellow,color2=orange" \
        --message "Student user files will be deleted periodically" \
        --button1text "OK" \
        --mini \
        --position center \
        --timer 30 \
        --hidetimerbar
}
studentdelete() {
    for folder in \
        "/Users/student/Desktop" \
        "/Users/student/Documents" \
        "/Users/student/Downloads" \
        "/Users/student/Movies" \
        "/Users/student/Music" \
        "/Users/student/Pictures"
    do
        [ -d "${folder}" ] || continue
        find "${folder}" -mindepth 1 -maxdepth 1 -exec rm -rf {} +
    done
}
provisionchk() {
    [ -d "/Applications/Microsoft Excel.app" ] && excel="yes" || excel="no"
    [ -d "/Applications/Microsoft PowerPoint.app" ] && powerpoint="yes" || powerpoint="no"
    [ -d "/Applications/Microsoft Word.app" ] && word="yes" || word="no"
    [ -d "/Applications/Sophos/Sophos Endpoint.app" ] && sophos="yes" || sophos="no"
    [ -d "/Applications/Google Chrome.app" ] && google="yes" || google="no"
}
globalconfig() {
    # Google Chrome default browser
    defaultBrowser=$(
        plutil -p ~/Library/Preferences/com.apple.LaunchServices/com.apple.launchservices.secure.plist |
        grep 'https' -b3 |
        awk 'NR==3 {split($4,arr,"\""); print arr[2]}'
    )
    if [ "${defaultBrowser}" != "com.google.chrome" ]; then
        /opt/macadmins/bin/default-browser --identifier com.google.chrome
    fi
    # Enable function key behavior
    /usr/local/bin/fntoggle 1
    # Disable reopen apps at login
    /usr/bin/defaults write com.apple.loginwindow TALLogoutSavesState -bool false
    /usr/bin/defaults write com.apple.loginwindow LoginwindowLaunchesRelaunchApps -bool false
}
geolocation() {
    /usr/bin/open /Applications/CoreLocationCLI.app
    /bin/zsh /Library/Scripts/DSBPC/corelocation.sh
}
techconfig() {
    if [ "${currentUser}" = "TechAdmin" ] || [ "${currentUser}" = "techadmin" ]; then
        echo "$(date) $(hostname): TechAdmin login detected"
        if [ ! -f "${receiptDir}/com.DSBPC.techlog.plist" ]; then
            /usr/bin/defaults write \
                "${receiptDir}/com.DSBPC.techlog.plist" \
                FirstLogin \
                -string "Login on $(hostname) at $(date)"
        fi
        /usr/bin/open /Applications/CoreLocationCLI.app
        if [ ! -f "${receiptDir}/com.DSBPC.location.plist" ]; then
            echo "$(date) $(hostname): Location receipt missing"
            locationchk &
        fi
        provisionchk
        if [ "${excel}" = "no" ] || \
           [ "${powerpoint}" = "no" ] || \
           [ "${word}" = "no" ] || \
           [ "${google}" = "no" ] || \
           [ "${sophos}" = "no" ]; then
            echo "$(date) $(hostname): Deployment validation failed"
            /usr/bin/defaults write \
                "${receiptDir}/com.DSBPC.techlog.plist" \
                CheckOff \
                -string "Check Off on $(hostname) unsuccessful on $(date)"
        else
            echo "$(date) $(hostname): Deployment validation successful"
            /usr/bin/defaults write \
                "${receiptDir}/com.DSBPC.techlog.plist" \
                CheckOff \
                -string "Check Off on $(hostname) successful on $(date)"
        fi
        /bin/chmod 777 "${receiptDir}/com.DSBPC.techlog.plist" 2>/dev/null
    fi
}
##Script
{
echo "$(date) $(hostname): Version ${modification}"
echo "$(date) $(hostname): Starting user login"
# Ensure receipts directory exists
/bin/mkdir -p "${receiptDir}"
/bin/chmod 777 "${receiptDir}"
##Student Checks
case "${currentUser}" in
    [0-9][0-9][0-9][0-9][0-9][0-9]*)
        if [ "${currentUser}" -ge 100000 ]; then
            echo "$(date) $(hostname): Student login detected"
            studentuser &
        fi
        ;;
esac
if [ "${currentUser}" = "Student" ] || [ "${currentUser}" = "student" ]; then
    echo "$(date) $(hostname): Local Student login detected"
    studentuser &
    if [ -d "/Users/student" ]; then
        studentdelete
        if [ -d "/Users/student/Library/Application Support/Google/Chrome/Default" ]; then
            rm -rf "/Users/student/Library/Application Support/Google/Chrome/Default"/*
        fi
        echo "$(date) $(hostname): Student profile cleaned"
    fi
fi
# Global Configuration
echo "$(date) $(hostname): Applying global settings"
globalconfig &
# Location Collection
echo "$(date) $(hostname): Starting location collection"
geolocation &
# TechAdmin Checks
techconfig
end=$(date +%s)
runtime=$((end - start))
echo "$(date) $(hostname): User login script completed in ${runtime} seconds"
echo "----------------------------------------"
} | tee "${logFile}"
EOF
/usr/sbin/chown root:wheel "/tmp/login.sh"
/bin/chmod 755 "/tmp/login.sh"
/bin/mv "/tmp/login.sh" "/Library/Scripts/DSBPC/login.sh"
echo "$(date) $(hostname): Script for login created and moved into place" || true
}
#endregion
#region Logout Script
logOut(){
/bin/cat > "/tmp/logout.sh" << 'EOF'
#!/bin/sh
modification="10/07/2026"
logFile=~/Library/Logs/mosylePDUserLogout.log
userID="$(id -u)"
currentUser="$(echo "show State:/Users/ConsoleUser" | scutil | awk '/Name :/ && ! /loginwindow/ { print $3 }')"
idleTimeSecs="$(ioreg -c IOHIDSystem | awk '/HIDIdleTime/ {print int($NF/1000000000); exit}')"
{
echo "$(date) $(hostname): Version: ${modification}"
logoutUID=""
if [ "${userID}" = "201" ]; then
    logoutUID="$(id -u Guest)"
else
    case "${currentUser}" in
        [0-9][0-9][0-9][0-9][0-9][0-9]*)
            logoutUID="$(id -u "${currentUser}")"
            ;;
        Student|student)
            logoutUID="$(id -u "${currentUser}")"
            ;;
    esac
fi
case "${idleTimeSecs}" in
    ''|*[!0-9]*)
        idleTimeSecs=0
        ;;
esac
if [ -n "${logoutUID}" ] && [ "${idleTimeSecs}" -gt 1800 ]; then
    echo "$(date) $(hostname): Logging out UID ${logoutUID}"
    /bin/launchctl bootout "gui/${logoutUID}" || true
fi
} | tee "${logFile}"
EOF
/usr/sbin/chown root:wheel "/tmp/logout.sh"
/bin/chmod 755 "/tmp/logout.sh"
/bin/mv "/tmp/logout.sh" "/Library/Scripts/DSBPC/logout.sh"
echo "$(date) $(hostname): Script for logout created and moved into place" || true
}
#endregion
#region User History Script
userhistory(){
/bin/cat > "/tmp/userhistory.sh" << 'EOF'
#!/bin/sh
storage="/Users/Shared/.HistoryBU/Guest"
logDir="/Users/Shared/.HistoryBU/Logs"
logfile="${logDir}/guestHistoryBackup.log"
/bin/mkdir -p "${storage}"
/bin/mkdir -p "${logDir}"
guestHistory="/Users/Guest/Library/Application Support/Google/Chrome/Default/History"
backupHistory="${storage}/History"
logError() {
    echo "$(date): ERROR: $1" >> "${logfile}"
}
# Only collect while Guest is actively logged in
if [ "$(stat -f '%Su' /dev/console 2>/dev/null)" = "Guest" ]; then
    if [ -f "${guestHistory}" ]; then
        if ! cp -p "${guestHistory}" "${backupHistory}" 2>/dev/null; then
            logError "Failed to copy Guest Chrome History"
        fi
    else
        logError "Guest Chrome History database not found"
    fi
fi
# Purge backup after 90 days of inactivity
if ! find "${storage}" -type f -name "History" -mtime +90 -delete 2>/dev/null; then
    logError "History retention cleanup failed"
fi
EOF
/usr/sbin/chown root:wheel "/tmp/userhistory.sh"
/bin/chmod 755 "/tmp/userhistory.sh"
/bin/mv "/tmp/userhistory.sh" "/Library/Scripts/DSBPC/userhistory.sh"
echo "$(date) $(hostname): Script for user browser history collection created and moved into place" || true
}
#endregion
## Script
{
echo "$(date) $(hostname): Creating scripts, using script version ${modified}..." || true
# Test if we have the scripts storage folder already, if not create it.
if [ ! -d "/Library/Scripts/DSBPC" ]; then
	run_cmd /bin/mkdir -p "/Library/Scripts/DSBPC"
fi
run_cmd /usr/sbin/chown root:wheel "/Library/Scripts/DSBPC"
run_cmd /bin/chmod 755 "/Library/Scripts/DSBPC"
# Run functions to create scripts
for script in \
    "corelocation.sh:corelocationcli" \
    "login.sh:login" \
    "logout.sh:logOut" \
    "userhistory.sh:userhistory"
do
    create_script "${script%%:*}" "${script##*:}"
done
end=$(date +%s)
runtime=$((end-start))
echo "$(date) $(hostname): Scripts section completed in ${runtime} seconds" || true
echo "------------------"
} | tee -a "${logfile}"