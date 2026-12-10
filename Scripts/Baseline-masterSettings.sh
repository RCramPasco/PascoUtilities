#!/bin/zsh
# shellcheck shell=bash
modified="12/10/2026"
TEST_MODE="NO"
for arg in "$@"; do
  case "$arg" in
    --test|-t) TEST_MODE="YES" ;;
  esac
done
logfile=/Library/Logs/Baseline-masterSettings.log;
devicestart=$(date +%s)
## Variables
Ethernet=$(/usr/sbin/networksetup -listnetworkserviceorder | /usr/bin/awk -F'\\) ' '/Ethernet/ { printf $2 }')
fips_sshd_config="Ciphers aes128-gcm@openssh.com
HostbasedAcceptedAlgorithms ecdsa-sha2-nistp256,ecdsa-sha2-nistp256-cert-v01@openssh.com
HostKeyAlgorithms ecdsa-sha2-nistp256,ecdsa-sha2-nistp256-cert-v01@openssh.com
KexAlgorithms ecdh-sha2-nistp256
MACs hmac-sha2-256
PubkeyAcceptedAlgorithms ecdsa-sha2-nistp256,ecdsa-sha2-nistp256-cert-v01@openssh.com
CASignatureAlgorithms ecdsa-sha2-nistp256"
fips_ssh_config="Host *
Ciphers aes128-gcm@openssh.com
HostbasedAcceptedAlgorithms ecdsa-sha2-nistp256,ecdsa-sha2-nistp256-cert-v01@openssh.com
HostKeyAlgorithms ecdsa-sha2-nistp256,ecdsa-sha2-nistp256-cert-v01@openssh.com
KexAlgorithms ecdh-sha2-nistp256
MACs hmac-sha2-256
PubkeyAcceptedAlgorithms ecdsa-sha2-nistp256,ecdsa-sha2-nistp256-cert-v01@openssh.com
CASignatureAlgorithms ecdsa-sha2-nistp256"
modelName=$(/usr/sbin/system_profiler SPHardwareDataType | awk -F': ' '/Model Name/{print $NF}')
sshbanner="-----------------------
  Conditions of Use
  WARNING: Your access to the system must be authorised.
            Unauthorised access may be prosecuted.

  By accessing this system, you agree that:
  - Your actions may be monitored
  - You must abide by the Pasco County Schools Network Use Policy

  ----------------------"
wifiPort=$(networksetup -listallhardwareports | awk '/Hardware Port: Wi-Fi/,/Ethernet/' | awk 'NR==2' | cut -d " " -f 2)
WIFI=$(/usr/sbin/networksetup -listnetworkserviceorder | /usr/bin/awk -F'\\) ' '/Wi-Fi/ { printf $2 }')
uuid=$(/usr/sbin/system_profiler SPHardwareDataType | grep "Hardware UUID" | cut -c22-57)
## Functions
run_cmd() {
    if [ "$TEST_MODE" = "YES" ]; then
        printf "%s %s: [TEST MODE] Would run:" "$(date)" "$(hostname)"
        printf " %q" "$@"
        printf "\n"
    else
        "$@"
    fi
}
run_redirect() {
    if [ "$TEST_MODE" = "YES" ]; then
        echo "$(date) $(hostname): [TEST MODE] Would run: $1"
        return 0
    fi
    eval "$1"
}
## Script
{
echo "$(date) $(hostname): Version ${modified}"
[ "$TEST_MODE" = "YES" ] && echo "$(date) $(hostname): TEST MODE ENABLED - No system changes will be made."
# Deployment WiFi Setup, turn on wi-fi and connect to network
if [ -n "${wifiPort}" ]; then
    run_cmd /usr/sbin/networksetup -setairportpower "${wifiPort}" on
fi
# Disable IPv6
if [ -n "${WIFI}" ]; then
    run_cmd /usr/sbin/networksetup -setv6off "${WIFI}"
fi
if [[ "${modelName}" != *"MacBook Air"* ]] && [ -n "${Ethernet}" ]; then
    run_cmd /usr/sbin/networksetup -setv6off "${Ethernet}"
fi
# Disable non admin access to WiFi power
run_cmd /System/Library/PrivateFrameworks/Apple80211.framework/Versions/Current/Resources/airport prefs RequireAdminNetworkChange=No RequireAdminPowerToggle=Yes
echo "$(date) $(hostname): Network set up" || true
# Set local timezone to America/New_York
run_redirect "/usr/sbin/systemsetup -setusingnetworktime on > /dev/null 2>&1"
run_redirect "/usr/sbin/systemsetup -setnetworktimeserver 'time.apple.com' > /dev/null 2>&1"
run_redirect "/usr/sbin/systemsetup -settimezone 'America/New_York' > /dev/null 2>&1"
echo "$(date) $(hostname): Timezone settings configured" || true
# Enable Location services
run_cmd /usr/bin/defaults write /var/db/locationd/Library/Preferences/ByHost/com.apple.locationd LocationServicesEnabled -int 1
run_cmd /usr/bin/defaults write /var/db/locationd/Library/Preferences/ByHost/com.apple.locationd."${uuid}" LocationServicesEnabled -int 1
echo "$(date) $(hostname): Location Services configured and enabled" || true
# Set time zone automatically using the current location
run_cmd /usr/bin/defaults write /Library/Preferences/com.apple.timezone.auto Active -bool YES
run_cmd /usr/bin/defaults write /private/var/db/timed/Library/Preferences/com.apple.timed.plist TMAutomaticTimeOnlyEnabled -bool YES
run_cmd /usr/bin/defaults write /private/var/db/timed/Library/Preferences/com.apple.timed.plist TMAutomaticTimeZoneEnabled -bool YES
run_redirect "/usr/sbin/systemsetup -gettimezone > /dev/null 2>&1"
run_redirect "/usr/sbin/systemsetup -getnetworktimeserver > /dev/null 2>&1"
# Restart location services daemon (locationd)
run_cmd /usr/bin/killall locationd
echo "$(date) $(hostname): Time Zone set" || true
# Configure auto software updates
run_redirect "/usr/sbin/softwareupdate --schedule on > /dev/null 2>&1"
run_cmd /usr/bin/defaults write "/Library/Preferences/com.apple.SoftwareUpdate" ScheduleFrequency 7
run_cmd /usr/bin/defaults write "/Library/Preferences/com.apple.SoftwareUpdate.plist" AutomaticCheckEnabled -bool true
run_cmd /usr/bin/defaults write "/Library/Preferences/com.apple.SoftwareUpdate.plist" AutomaticDownload -bool true
run_cmd /usr/bin/defaults write "/Library/Preferences/com.apple.SoftwareUpdate.plist" ConfigDataInstall -bool true
run_cmd /usr/bin/defaults write "/Library/Preferences/com.apple.SoftwareUpdate.plist" CriticalUpdateInstall -bool true
run_cmd /usr/bin/defaults write "/Library/Preferences/com.apple.SoftwareUpdate.plist" AutomaticallyInstallMacOSUpdates -bool true
run_cmd /usr/bin/defaults write "/Library/Preferences/com.apple.commerce.plist" AutoUpdateRestartRequired -bool true
echo "$(date) $(hostname): Automatic Software Update configured" || true
# Lock down some system wide preference panels
authDBs=("system.preferences" "system.preferences.energysaver" "system.preferences.network" "system.preferences.printing" "system.preferences.sharing" "system.preferences.softwareupdate" "system.preferences.startupdisk" "system.preferences.timemachine")
for section in "${authDBs[@]}"; do
    /usr/bin/security -q authorizationdb read "${section}" > "/tmp/${section}.plist"
    key_value=$(/usr/libexec/PlistBuddy -c "Print :shared" "/tmp/$section.plist" 2>&1)
    if [[ "$key_value" == *"Does Not Exist"* ]]; then
        run_cmd /usr/libexec/PlistBuddy -c "Add :shared bool false" "/tmp/$section.plist"
    else
        run_cmd /usr/libexec/PlistBuddy -c "Set :shared false" "/tmp/$section.plist"
    fi
    run_redirect "/usr/bin/security -q authorizationdb write '${section}' < '/tmp/${section}.plist'"
done
echo "$(date) $(hostname): System Preferences/Settings panels locked down" || true
# Unlock Date & Time Preferences panel for use by any account
run_redirect "/usr/bin/security authorizationdb write system.preferences.datetime allow > /dev/null 2>&1"
echo "$(date) $(hostname): Date & Time privledges set for all users" || true
# Enable all users to run software update
run_redirect "/usr/bin/security authorizationdb write system.preferences.softwareupdate allow > /dev/null 2>&1"
run_redirect "/usr/bin/security authorizationdb write com.apple.SoftwareUpdate.scan allow > /dev/null 2>&1"
run_redirect "/usr/bin/security authorizationdb write system.install.apple-software allow > /dev/null 2>&1"
echo "$(date) $(hostname): Access to Software Update configured" || true
sleep 2.5
run_redirect "/usr/bin/security authorizationdb write system.preferences.printing allow > /dev/null 2>&1"
# Enable security auditing
run_redirect "/bin/launchctl enable system/com.apple.auditd > /dev/null 2>&1"
# Configure Audit Log files and folders to not contain ACLs
run_redirect "/bin/chmod -RN \"$(/usr/bin/awk -F: '/^dir/{print \$2}' /etc/security/audit_control)\" > /dev/null 2>&1"
run_redirect "/bin/chmod -N \"$(/usr/bin/grep '^dir' /etc/security/audit_control | /usr/bin/awk -F: '{print \$2}')\" > /dev/null 2>&1"
# Configure Audit Capacity Warning
run_redirect "/usr/bin/sed -i.bak 's/.*minfree.*/minfree:25/' /etc/security/audit_control; /usr/sbin/audit -s > /dev/null 2>&1"
# Configure System to Audit All Deletions of Object Attributes
run_redirect "/usr/bin/grep -qE '^flags.*-fd' /etc/security/audit_control || /usr/bin/sed -i.bak '/^flags/ s/\$/,-fd/' /etc/security/audit_control ; /usr/sbin/audit -s > /dev/null 2>&1"
# Configure System to Shut Down Upon Audit Failure
run_redirect "/usr/bin/sed -i.bak 's/^policy.*/policy: ahlt,argv/' /etc/security/audit_control; /usr/sbin/audit -s > /dev/null 2>&1"
# Configure Audit Log Files and Folders to be Owned by Root
run_redirect "/usr/sbin/chown -R root \"$(/usr/bin/grep '^dir' /etc/security/audit_control | /usr/bin/awk -F: '{print \$2}')\" > /dev/null 2>&1"
run_redirect "/usr/sbin/chown root \"$(/usr/bin/awk -F : '/^dir/{print \$2}' /etc/security/audit_control)\" > /dev/null 2>&1"
# Configure Audit Log Files and Folders Group to Wheel
run_redirect "/usr/bin/chgrp -R wheel \"$(/usr/bin/grep '^dir' /etc/security/audit_control | /usr/bin/awk -F: '{print \$2}')\" > /dev/null 2>&1"
run_redirect "/usr/bin/chgrp wheel \"$(/usr/bin/awk -F : '/^dir/{print \$2}' /etc/security/audit_control)\" > /dev/null 2>&1"
# Configure Audit Log Folders to Mode 700 or Less Permissive
run_cmd /usr/bin/find "$(/usr/bin/awk -F: '/^dir:/{print $2}' /etc/security/audit_control)" -type d -exec /bin/chmod 700 {} +
#Configure Audit Log Files to Mode 440 or Less Permissive
run_cmd /usr/bin/find "$(/usr/bin/awk -F: '/^dir:/{print $2}' /etc/security/audit_control)" -type f -exec /bin/chmod 440 {} +
# Configure System to Audit All Authorization and Authentication Events
run_redirect "/usr/bin/grep -qE '^flags.*[^-]aa' /etc/security/audit_control || /usr/bin/sed -i.bak '/^flags/ s/\$/,aa/' /etc/security/audit_control; /usr/sbin/audit -s > /dev/null 2>&1"
# Configure System to Audit All Failed Change of Object Attributes
run_redirect "/usr/bin/grep -qE '^flags.*-fm' /etc/security/audit_control || /usr/bin/sed -i.bak '/^flags/ s/\$/,-fm/' /etc/security/audit_control ; /usr/sbin/audit -s > /dev/null 2>&1"
# Configure System to Audit All Administrative Action Events
run_redirect "/usr/bin/grep -qE '^flags.*[^-]ad' /etc/security/audit_control || /usr/bin/sed -i.bak '/^flags/ s/\$/,ad/' /etc/security/audit_control ; /usr/sbin/audit -s > /dev/null 2>&1"
# Configure System to Audit All Failed Program Execution on the System
run_redirect "/usr/bin/grep -qE '^flags.*-ex' /etc/security/audit_control || /usr/bin/sed -i.bak '/^flags/ s/\$/,-ex/' /etc/security/audit_control ; /usr/sbin/audit -s > /dev/null 2>&1"
# Configure Audit Retention to a Minimum of Seven Days
run_redirect "/usr/bin/sed -i.bak 's/^expire-after.*/expire-after:7d/' /etc/security/audit_control ; /usr/sbin/audit -s > /dev/null 2>&1"
# Configure System to Audit All Failed Read and Write Actions on the System
run_redirect "/usr/bin/grep -qE '^flags.*-fr' /etc/security/audit_control || /usr/bin/sed -i.bak '/^flags/ s/\$/,-fr/' /etc/security/audit_control ; /usr/sbin/audit -s > /dev/null 2>&1"
run_redirect "/usr/bin/grep -qE '^flags.*-fw' /etc/security/audit_control || /usr/bin/sed -i.bak '/^flags/ s/\$/,-fw/' /etc/security/audit_control ; /usr/sbin/audit -s > /dev/null 2>&1"
# Configure Audit Failure Notification
run_redirect "/usr/bin/sed -i.bak 's/logger -p/logger -s -p/' /etc/security/audit_warn ; /usr/sbin/audit -s > /dev/null 2>&1"
# Configure System to Audit All Log In and Log Out Events
run_redirect "/usr/bin/grep -qE '^flags.*[^-]lo' /etc/security/audit_control || /usr/bin/sed -i.bak '/^flags/ s/\$/,lo/' /etc/security/audit_control; /usr/sbin/audit -s > /dev/null 2>&1"
echo "$(date) $(hostname): Audit items configured" || true
# Configure Apple System Log Files Owned by Root and Group to Wheel
/usr/bin/grep -h '^>' /etc/asl.conf /etc/asl/* 2>/dev/null |
/usr/bin/awk '{print $2}' |
while IFS= read -r logFile; do
    [ -f "$logFile" ] || continue
    ownership=$(/usr/bin/stat -f '%Su:%Sg' "$logFile" 2>/dev/null) || continue
    [ "$ownership" = "root:wheel" ] || run_cmd /usr/sbin/chown root:wheel "$logFile"
done
# Configure Apple System Log Files To Mode 640 or Less Permissive
/usr/bin/grep -h '^>' /etc/asl.conf /etc/asl/* 2>/dev/null |
/usr/bin/awk '{print $2}' |
while IFS= read -r logFile; do
    [ -f "$logFile" ] || continue
    mode=$(/usr/bin/stat -f '%Lp' "$logFile" 2>/dev/null) || continue
    (( (8#$mode & 8#137) != 0 )) && run_cmd /bin/chmod 640 "$logFile"
done
# Configure System Log Files Owned by Root and Group to Wheel
/usr/bin/awk '!/^[[:space:]]*(#|$)/ {print $1}' /etc/newsyslog.conf |
while IFS= read -r logFile; do
    [ -f "$logFile" ] || continue
    ownership=$(/usr/bin/stat -f '%Su:%Sg' "$logFile" 2>/dev/null) || continue
    [ "$ownership" = "root:wheel" ] || run_cmd /usr/sbin/chown root:wheel "$logFile"
done
# Configure System Log Files to Mode 640 or Less Permissive
/usr/bin/awk '!/^[[:space:]]*(#|$)/ {print $1}' /etc/newsyslog.conf |
while IFS= read -r logFile; do
    [ -f "$logFile" ] || continue
    mode=$(/usr/bin/stat -f '%Lp' "$logFile" 2>/dev/null) || continue
    (( (8#$mode & 8#137) != 0 )) && run_cmd /bin/chmod 640 "$logFile"
done
# Disable Root Login
run_cmd /usr/bin/dscl . -create /Users/root UserShell /usr/bin/false
# Create login banner text file
run_cmd /bin/mkdir -p /Library/Security
run_cmd /usr/bin/touch /Library/Security/PolicyBanner.rtf
# Enable remote login, SSH
run_redirect "/usr/sbin/systemsetup -setremotelogin on > /dev/null 2>&1"
echo "$(date) $(hostname): SSH set" || true
# Disable Remote Apple Events
run_redirect "/usr/sbin/systemsetup -setremoteappleevents off > /dev/null 2>&1"
run_redirect "/bin/launchctl disable system/com.apple.AEServer > /dev/null 2>&1"
echo "$(date) $(hostname): Remote Apple Events disabled" || true
# Configure SSH to Display Policy Banner
run_cmd /usr/bin/sed -i.bak 's/^[\#]*Banner.*/Banner \/etc\/banner/' /etc/ssh/sshd_config
run_redirect "/bin/echo '${sshbanner}' > /etc/banner"
# Limit SSHD to FIPS Compliant Connections
run_redirect "/bin/echo '${fips_sshd_config}' > /etc/ssh/sshd_config.d/fips_sshd_config"
# Limit SSH to FIPS Compliant Connections
run_redirect "/bin/echo '${fips_ssh_config}' > /etc/ssh/ssh_config.d/fips_ssh_config"
# Limit SSH to FIPS 140 Validated Ciphers
if /usr/bin/grep -q '^Ciphers' /etc/ssh/ssh_config; then
    run_cmd /usr/bin/sed -i.bak 's/^Ciphers.*/Ciphers aes256-ctr,aes192-ctr,aes128-ctr/' /etc/ssh/ssh_config
else
    run_redirect "/bin/echo 'Ciphers aes256-ctr,aes192-ctr,aes128-ctr' >> /etc/ssh/ssh_config"
fi
# Configure SSHD Client Alive Interval
if /usr/bin/grep -q '^ClientAliveInterval' /etc/ssh/sshd_config; then
    run_cmd /usr/bin/sed -i.bak 's/^ClientAliveInterval.*/ClientAliveInterval 900/' /etc/ssh/sshd_config
else
    run_redirect "/bin/echo 'ClientAliveInterval 900' >> /etc/ssh/sshd_config"
fi
# Configure SSHD Active Client Alive Maximum
if /usr/bin/grep -q '^ClientAliveCountMax' /etc/ssh/sshd_config; then
    run_cmd /usr/bin/sed -i.bak 's/^ClientAliveCountMax.*/ClientAliveCountMax 0/' /etc/ssh/sshd_config
else
    run_redirect "/bin/echo 'ClientAliveCountMax 0' >> /etc/ssh/sshd_config"
fi
# Configure SSH Server Alive Interval
if /usr/bin/grep -q '^ServerAliveInterval' /etc/ssh/ssh_config; then
    run_cmd /usr/bin/sed -i.bak 's/^ServerAliveInterval.*/ServerAliveInterval 900/' /etc/ssh/ssh_config
else
    run_redirect "/bin/echo 'ServerAliveInterval 900' >> /etc/ssh/ssh_config"
fi
echo "$(date) $(hostname): SSH & SSHD timeouts configured" || true
# Set SSH Active Server Alive Maximum to 0
if /usr/bin/grep -q '^ServerAliveCountMax' /etc/ssh/ssh_config; then
    run_cmd /usr/bin/sed -i.bak 's/^ServerAliveCountMax.*/ServerAliveCountMax 0/' /etc/ssh/ssh_config
else
    run_redirect "/bin/echo 'ServerAliveCountMax 0' >> /etc/ssh/ssh_config"
fi
# Configure Sudoers to Authenticate Users on a Per -tty Basis
if ! /usr/bin/grep -q '^Defaults tty_tickets' /etc/sudoers; then
    run_redirect "/bin/echo 'Defaults tty_tickets' >> /etc/sudoers"
fi
echo "$(date) $(hostname): Security settings configured" || true
# Disable Trivial File Tansfer Protocol Service
run_redirect "/bin/launchctl disable system/com.apple.tftpd > /dev/null 2>&1"
# Disable Network File System Service
run_redirect "/bin/launchctl disable system/com.apple.nfsd > /dev/null 2>&1"
# Disable the Built-in Web Server
run_redirect "/bin/launchctl disable system/org.apache.httpd > /dev/null 2>&1"
# Disable Unix-to-Unix Copy Protocol Service
run_redirect "/bin/launchctl disable system/com.apple.uucp > /dev/null 2>&1"
# Disable Server Message Block Sharing
run_redirect "/bin/launchctl disable system/com.apple.smbd > /dev/null 2>&1"
# Disable CD/DVD Sharing
run_redirect "/bin/launchctl disable system/com.apple.ODSAgent.plist > /dev/null 2>&1"
# Disable Apple Filing Protocol Sharing
run_redirect "/bin/launchctl disable system/com.apple.AppleFileServer > /dev/null 2>&1"
# Enable SSH Server for Remote Access Sessions
run_redirect "/bin/launchctl enable system/com.openssh.sshd > /dev/null 2>&1"
echo "$(date) $(hostname): Unnecessary services disabled and SSH enabled" || true
echo "$(date) $(hostname): Configuring Google Chrome" || true
# Test if we have the Google Chrome folder already, if not create it.
if [ ! -d "/Library/Google" ]; then
	run_cmd /bin/mkdir -p "/Library/Google"
fi
# Write JSON file with initial Google preferences using cat input redirection
(
cat << EOD
{
	"homepage": "https://mypascoconnect.pasco.k12.fl.us",
	"homepage_is_newtabpage": false,
	"autofill": {
		"enabled": false,
		"profile_use_dates_fixed": true
	},
	"bookmark_bar": {
		"show_on_all_tabs": true
	},
	"browser": {
		"check_default_browser": false,
		"default_browser_setting_enabled": false,
		"has_seen_welcome_page": true,
		"show_home_button": true,
		"show_update_promotion_info_bar": false
	},
	"credentials_enable_autosignin": false,
	"credentials_enable_service": false,
	"distribution": {
		"show_welcome_page": false,
		"import_bookmarks": false,
		"import_bookmarks_from_file": "",
		"import_history": false,
		"import_home_page": false,
		"import_search_engine": false,
		"suppress_first_run_bubble": true,
		"skip_first_run_ui": true,
		"make_chrome_default": true,
		"make_chrome_default_for_user": true,
		"suppress_first_run_default_browser_prompt": true
	},
	"local_discovery": {
		"notifications_enabled": false
	},
	"profile": {
		"password_manager_enabled": false,
		"incognito.mode_availability": 1,
		"browser_guest_enabled": false,
		"default_content_setting_values": {
			"plugins": 1,
			"popups": 1
		},
		"content_settings": {
			"exceptions": {
				"media_stream_camera": {
					"https://qrlogin.pasco.k12.fl.us:443,*": {
						"setting": 1
					}
				},
				"media_stream_mic": {
					"https://playhtml5.smartyants.com,*": {
						"setting": 1
					},
					"https://playflash.smartyants.com,*": {
						"setting": 1
					}
				}
			}
		}
	},
	"session": {
		"restore_on_startup": 4,
		"startup_urls": [
			"https://mypascoconnect.pasco.k12.fl.us"
		]
	},
	"protocol_handler": {
		"excluded_schemes": {
			"classlink": false
		}
	},
	"settings": {
		"force_safesearch": true,
		"cloud_print.submit_enabled": false
	},
	"first_run_tabs": [
		"https://mypascoconnect.pasco.k12.fl.us"
	]
}
EOD
) > "/tmp/Google Chrome Initial Preferences"
# Now that file has been created, set permissions on the file and copy it to the proper directory
if /usr/bin/plutil -lint "/tmp/Google Chrome Initial Preferences" >/dev/null 2>&1; then
	run_cmd /usr/sbin/chown root:admin "/tmp/Google Chrome Initial Preferences"
	run_cmd /bin/chmod 644 "/tmp/Google Chrome Initial Preferences"
	run_cmd /bin/cp -Rp "/tmp/Google Chrome Initial Preferences" "/Library/Google/Google Chrome Initial Preferences"
	echo "$(date) $(hostname): Google Chrome Initial Preferences created and moved into place" || true
else
	echo "$(date) $(hostname): Google Chrome Initial Preferences failed validation" || true
fi
# Clean up older Console User Warden scripts
echo "$(date) $(hostname): Cleaning older Console User Warden scripts" || true
run_cmd /bin/rm -rf /usr/local/ConsoleUserWarden
# Clean up older Network Status Warden scripts
echo "$(date) $(hostname): Cleaning older Network Status Warden scripts" || true
run_cmd /bin/rm -rf /usr/local/NetworkStatusWarden
deviceend=$(date +%s)
runtime=$((deviceend-devicestart))
echo "$(date) $(hostname): Device settings section completed in ${runtime} seconds" || true
echo "------------------"
} | tee -a "${logfile}"
userstart=$(date +%s)
## Variables
currentuser=$( echo "show State:/Users/ConsoleUser" | scutil | awk '/Name :/ && ! /loginwindow/ { print $3 }' )
defaultdock="/System/Library/CoreServices/Dock.app/Contents/Resources/default.plist"
dockfixup="/System/Library/CoreServices/Dock.app/Contents/Resources/com.apple.dockfixup.plist"
UserTempEng="/Library/User Template/English.lproj"
UserTempPref="${UserTempEng}/Library/Preferences"
## Functions
run_optional() {
    if [ "$TEST_MODE" = "YES" ]; then
        printf "%s %s: [TEST MODE] Would run:" "$(date)" "$(hostname)"
        printf " %q" "$@"
        printf "\n"
        return 0
    fi
    "$@" || true
}
## Script
{
echo "$(date) $(hostname): Version ${modified}" || true
if [ ! -x "/usr/local/bin/dockutil" ]; then
    echo "$(date) $(hostname): Dockutil not found. Exiting..." || true
    exit 1
fi
[ "$TEST_MODE" = "YES" ] && echo "$(date) $(hostname): TEST MODE ENABLED - No system changes will be made."
# Set system language
run_cmd /usr/sbin/languagesetup -langspec en > /dev/null 2>&1
echo "$(date) $(hostname): Language settings configured" || true
# Set login window to show username and password fields
run_cmd /usr/bin/defaults write /Library/Preferences/com.apple.loginwindow SHOWFULLNAME -bool true
# Set login window to show more information
run_cmd /usr/bin/defaults write /Library/Preferences/com.apple.loginwindow AdminHostInfo IPAddress
# Disable the save window state at logout
run_cmd /usr/bin/defaults write com.apple.loginwindow TALLogoutSavesState -bool false
run_cmd /usr/bin/defaults write com.apple.loginwindow LoginwindowLaunchesRelaunchApps -bool false
# Disable Fast User Switching
run_cmd /usr/bin/defaults write /Library/Preferences/.GlobalPreferences MultipleSessionEnabled -bool false
echo "$(date) $(hostname): Login Window configured" || true
# Allow all users to manage printers
if ! /usr/sbin/dseditgroup -o checkmember -m everyone _lpadmin > /dev/null 2>&1; then
    run_cmd /usr/sbin/dseditgroup -o edit -n /Local/Default -a everyone -t group _lpadmin
fi
# Expand the print window and set LPD as default IP printing protocol
run_cmd /usr/bin/defaults write /Library/Preferences/.GlobalPreferences PMPrintingExpandedStateForPrint2 -bool true
echo "$(date) $(hostname): Printer setup complete" || true
# Disable Printer Sharing
run_cmd /usr/sbin/cupsctl --no-share-printers
/usr/bin/lpstat -p | awk '{print $2}' | while read -r printer; do
    run_cmd /usr/sbin/lpadmin -p "$printer" -o printer-is-shared=false
done
echo "$(date) $(hostname): Print Sharing disabled" || true
# Always show scrollbars
run_cmd /usr/bin/defaults write NSGlobalDomain AppleShowScrollBars -string "Always"
echo "$(date) $(hostname): Scrollbar settings configured" || true
# Set User Dock
echo "$(date) $(hostname): Starting Dock setup for ${currentuser}" || true
if [ "${currentuser}" != "techadmin" ]; then
    echo "$(date) $(hostname): Running Dock configuration for non-standard deployment account ${currentuser}" || true
fi
run_cmd /usr/bin/su -l "${currentuser}" -c "/usr/local/bin/dockutil --remove all --no-restart /Users/${currentuser}"
/bin/sleep 1
echo "$(date) $(hostname): Removed all dock items" || true
if [ -d "/System/Applications/Apps.app" ]; then
    run_cmd /usr/bin/su -l "${currentuser}" -c "/usr/local/bin/dockutil --add '/System/Applications/Apps.app' --position 1 --no-restart /Users/${currentuser}" > /dev/null 2>&1
fi
if [ -d "/Applications/Manager.app" ]; then
    run_cmd /usr/bin/su -l "${currentuser}" -c "/usr/local/bin/dockutil --add '/Applications/Manager.app' --position 2 --no-restart /Users/${currentuser}" > /dev/null 2>&1
fi
if [ -d "/Applications/Google Chrome.app" ]; then
    run_cmd /usr/bin/su -l "${currentuser}" -c "/usr/local/bin/dockutil --add '/Applications/Google Chrome.app' --position 3 --no-restart /Users/${currentuser}" > /dev/null 2>&1
fi
if [ -d "/System/Applications/System Settings.app" ]; then
    run_cmd /usr/bin/su -l "${currentuser}" -c "/usr/local/bin/dockutil --add '/System/Applications/System Settings.app' --position 4 /Users/${currentuser}" > /dev/null 2>&1
fi
# Clean up potential left over autologin
run_optional /usr/bin/defaults delete /Library/Preferences/com.apple.loginwindow autoLoginUser > /dev/null 2>&1
# Configuring the Dock for the User Template
echo "$(date) $(hostname): Starting Dock configuration" || true
run_cmd /bin/cp "${defaultdock}" "${UserTempPref}"/com.apple.dock.plist
sleep 1
run_cmd /usr/bin/defaults write "${UserTempPref}"/com.apple.dock.plist persistent-apps -array
run_cmd /usr/bin/defaults write "${UserTempPref}"/com.apple.dock.plist AllowDockFixupOverride -bool true
run_cmd /bin/cp "${dockfixup}" "/Library/Preferences/com.apple.dockfixup.plist"
sleep 1
run_optional /usr/bin/defaults delete "/Library/Preferences/com.apple.dockfixup.plist" add-app > /dev/null 2>&1
run_optional /usr/bin/defaults delete "/Library/Preferences/com.apple.dockfixup.plist" add-doc > /dev/null 2>&1
# Customize User Template Dock settings
echo "$(date) $(hostname): Starting Dock setup for User Template" || true
run_cmd /usr/local/bin/dockutil --remove all --no-restart "${UserTempEng}" > /dev/null 2>&1
echo "$(date) $(hostname): Removed all dock items" || true
if [ -d "/System/Applications/Apps.app" ]; then
    run_cmd /usr/local/bin/dockutil --add '/System/Applications/Apps.app' --position 1 --no-restart "${UserTempEng}" > /dev/null 2>&1
fi
if [ -d "/Applications/Manager.app" ]; then
    run_cmd /usr/local/bin/dockutil --add '/Applications/Manager.app' --position 2 --no-restart "${UserTempEng}" > /dev/null 2>&1
fi
if [ -d "/Applications/Google Chrome.app" ]; then
    run_cmd /usr/local/bin/dockutil --add '/Applications/Google Chrome.app' --position 3 --no-restart "${UserTempEng}" > /dev/null 2>&1
fi
sleep 2.5
run_cmd /usr/sbin/chown root:wheel "${UserTempPref}"/com.apple.dock.plist
run_cmd /bin/chmod 644 "${UserTempPref}"/com.apple.dock.plist
echo "$(date) $(hostname): Dock config for User Template finished" || true
userend=$(date +%s)
runtime=$((userend-userstart))
echo "$(date) $(hostname): User settings section completed in ${runtime} seconds" || true
echo "------------------"
} | tee -a "${logfile}"
launchstart=$(date +%s)
## Variables
## Functions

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
launchend=$(date +%s)
runtime=$((launchend-launchstart))
echo "$(date) $(hostname): Launch item section completed in ${runtime} seconds" || true
echo "------------------"
} | tee -a "${logfile}"
scriptstart=$(date +%s)
## Variables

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
scriptend=$(date +%s)
runtime=$((scriptend-scriptstart))
echo "$(date) $(hostname): Scripts section completed in ${runtime} seconds" || true
echo "------------------"
} | tee -a "${logfile}"
