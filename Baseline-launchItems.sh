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
logfile="/Library/Logs/Baseline-launchItems.log"
## Functions
run_cmd() {
    if [ "$TEST_MODE" = "YES" ]; then
        printf "%s %s: [TEST MODE] Would run:" "$(date)" "$(hostname)"
        printf " %q" "$@"
        printf "\n"
        return 0
    fi
    "$@"
}
## Script
{
echo "$(date) $(hostname): Version ${modified}"
[ "$TEST_MODE" = "YES" ] && echo "$(date) $(hostname): TEST MODE ENABLED - No system changes will be made."
run_cmd /bin/mkdir -p /Library/LaunchAgents
run_cmd /bin/mkdir -p /Library/LaunchDaemons
run_cmd /usr/sbin/chown root:wheel /Library/LaunchAgents
run_cmd /bin/chmod 755 /Library/LaunchAgents
run_cmd /usr/sbin/chown root:wheel /Library/LaunchDaemons
run_cmd /bin/chmod 755 /Library/LaunchDaemons
# Create LaunchAgents. Writes the XMLs contained below to new files.
#region Login LaunchAgent
(
cat << EOD
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>Label</key>
    <string>com.DSBPC.login</string>
    <key>ProgramArguments</key>
    <array>
        <string>/bin/sh</string>
        <string>/Library/Scripts/DSBPC/login.sh</string>
    </array>
    <key>RunAtLoad</key>
    <true/>
</dict>
</plist>
EOD
) > "/tmp/com.DSBPC.login.plist"
run_cmd /usr/sbin/chown root:wheel "/tmp/com.DSBPC.login.plist"
run_cmd /bin/chmod 644 "/tmp/com.DSBPC.login.plist"
/usr/bin/plutil -lint "/tmp/com.DSBPC.login.plist" > /dev/null 2>&1 || {
    echo "$(date) $(hostname): Validation failed for com.DSBPC.login.plist" || true
    exit 1
}
run_cmd /bin/mv "/tmp/com.DSBPC.login.plist" "/Library/LaunchAgents/com.DSBPC.login.plist"
echo "$(date) $(hostname): LaunchAgent for login created and moved into place" || true
#endregion
#region Logout LaunchAgent
(
cat << EOD
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>Label</key>
    <string>com.DSBPC.logout</string>
    <key>ProgramArguments</key>
    <array>
        <string>/bin/sh</string>
        <string>/Library/Scripts/DSBPC/logout.sh</string>
    </array>
    <key>RunAtLoad</key>
    <true/>
    <key>StartInterval</key>
    <integer>900</integer>
</dict>
</plist>
EOD
) > "/tmp/com.DSBPC.logout.plist"
run_cmd /usr/sbin/chown root:wheel "/tmp/com.DSBPC.logout.plist"
run_cmd /bin/chmod 644 "/tmp/com.DSBPC.logout.plist"
/usr/bin/plutil -lint "/tmp/com.DSBPC.logout.plist" > /dev/null 2>&1 || {
    echo "$(date) $(hostname): Validation failed for com.DSBPC.logout.plist" || true
    exit 1
}
run_cmd /bin/mv "/tmp/com.DSBPC.logout.plist" "/Library/LaunchAgents/com.DSBPC.logout.plist"
echo "$(date) $(hostname): LaunchAgent for logout created and moved into place" || true
#endregion
# Create LaunchDaemons. Writes the XMLs contained below to a new files.
#region Location LaunchDaemon
(
cat << EOD
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>Label</key>
    <string>com.DSBPC.location</string>
    <key>ProgramArguments</key>
    <array>
        <string>/bin/zsh</string>
        <string>/Library/Scripts/DSBPC/corelocation.sh</string>
    </array>
    <key>StartInterval</key>
    <integer>86400</integer>
    <key>StandardOutPath</key>
    <string>/Users/Shared/.DSBPC/Logs/com.DSBPC.location.stdout.log</string>
    <key>StandardErrorPath</key>
    <string>/Users/Shared/.DSBPC/Logs/com.DSBPC.location.stderr.log</string>
</dict>
</plist>
EOD
) > "/tmp/com.DSBPC.location.plist"
run_cmd /usr/sbin/chown root:wheel "/tmp/com.DSBPC.location.plist"
run_cmd /bin/chmod 644 "/tmp/com.DSBPC.location.plist"
/usr/bin/plutil -lint "/tmp/com.DSBPC.location.plist" > /dev/null 2>&1 || {
echo "$(date) $(hostname): Validation failed for com.DSBPC.location.plist" || true
exit 1
}
run_cmd /bin/mv "/tmp/com.DSBPC.location.plist" "/Library/LaunchDaemons/com.DSBPC.location.plist"
echo "$(date) $(hostname): LaunchDaemon for location created and moved into place" || true
#endregion
#region History LaunchDaemon
(
cat << EOD
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
	<key>Label</key>
	<string>com.DSBPC.history</string>
	<key>ProgramArguments</key>
	<array>
		<string>/bin/sh</string>
		<string>/Library/Scripts/DSBPC/userhistory.sh</string>
	</array>
	<key>RunAtLoad</key>
	<true/>
	<key>StartInterval</key>
	<integer>900</integer>
</dict>
</plist>
EOD
) > "/tmp/com.DSBPC.history.plist"
run_cmd /usr/sbin/chown root:wheel "/tmp/com.DSBPC.history.plist"
run_cmd /bin/chmod 644 "/tmp/com.DSBPC.history.plist"
/usr/bin/plutil -lint "/tmp/com.DSBPC.history.plist" > /dev/null 2>&1 || {
	echo "$(date) $(hostname): Validation failed for com.DSBPC.history.plist" || true
	exit 1
}
run_cmd /bin/mv "/tmp/com.DSBPC.history.plist" "/Library/LaunchDaemons/com.DSBPC.history.plist"
echo "$(date) $(hostname): LaunchDaemon for scheduled history collection created and moved into place" || true
#endregion
end=$(date +%s)
runtime=$((end-start))
echo "$(date) $(hostname): Launch item section completed in ${runtime} seconds" || true
echo "------------------"
} | tee -a "${logfile}"