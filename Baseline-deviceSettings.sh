#!/bin/zsh
# shellcheck shell=bash
modified="10/09/2026"
TEST_MODE="NO"
for arg in "$@"; do
  case "$arg" in
    --test|-t) TEST_MODE="YES" ;;
  esac
done
start=$(date +%s)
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
logfile=/Library/Logs/Baseline-deviceSettings.log;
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
start=$(date +%s)
[ "$TEST_MODE" = "YES" ] && echo "$(date) $(hostname): TEST MODE ENABLED - No system changes will be made."
# Deployment WiFi Setup, turn on wi-fi and connect to network
if [ -n "${wifiPort}" ]; then
    run_cmd /usr/sbin/networksetup -setairportpower "${wifiPort}" on
    run_redirect "/usr/sbin/networksetup -addpreferredwirelessnetworkatindex '${wifiPort}' 'BLDG 3 Wireless' '300' 'WPA2' 'dsbpc1887' > /dev/null 2>&1"
    echo "$(date) $(hostname): WiFi for BLDG 3 Wireless set up" || true
    run_redirect "/usr/sbin/networksetup -addpreferredwirelessnetworkatindex '${wifiPort}' 'AAI_Wireless' '301' 'WPA2' 'dsbpc1887' > /dev/null 2>&1"
    echo "$(date) $(hostname): WiFi for AAI_Wireless set up" || true
    run_redirect "/usr/sbin/networksetup -addpreferredwirelessnetworkatindex '${wifiPort}' 'KRAI_Wireless' '302' 'WPA2' 'dsbpc1887' > /dev/null 2>&1"
    echo "$(date) $(hostname): WiFi for KRAI_Wireless set up" || true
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
run_redirect "/usr/sbin/systemsetup -setusingnetworktime on > /dev/null 2>&1"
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
    run_redirect "/usr/bin/security -q authorizationdb read '${section}' > '/tmp/${section}.plist'"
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
#Configure Audit Log Files to Mode 440 or Less Permissive
run_redirect "/bin/chmod -R 440 \"$(/usr/bin/grep '^dir' /etc/security/audit_control | /usr/bin/awk -F: '{print \$2}')\" > /dev/null 2>&1"
# Configure Audit Log Folders to Mode 700 or Less Permissive
run_redirect "/bin/chmod -R 700 \"$(/usr/bin/grep '^dir' /etc/security/audit_control | /usr/bin/awk -F: '{print \$2}')\" > /dev/null 2>&1"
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
/usr/bin/stat -f '%Su:%Sg:%N' \
"$(
    /usr/bin/grep -e '^>' /etc/asl.conf /etc/asl/* |
    /usr/bin/awk '{ print $2 }'
)" \
2>/dev/null |
/usr/bin/awk -F':' '!/^root:wheel:/{print $3}' |
while IFS= read -r logFile; do
    [ -z "$logFile" ] && continue
    run_cmd /usr/sbin/chown root:wheel "$logFile"
done
# Configure Apple System Log Files To Mode 640 or Less Permissive
/usr/bin/stat -f '%A:%N' \
"$(
    /usr/bin/grep -e '^>' /etc/asl.conf /etc/asl/* |
    /usr/bin/awk '{ print $2 }'
)" \
2>/dev/null |
/usr/bin/awk -F':' '!/640/{print $2}' |
while IFS= read -r logFile; do
    [ -z "$logFile" ] && continue
    run_cmd /bin/chmod 640 "$logFile"
done
# Configure System Log Files Owned by Root and Group to Wheel
/usr/bin/stat -f '%Su:%Sg:%N' \
"$(
    /usr/bin/grep -v '^#' /etc/newsyslog.conf |
    /usr/bin/awk '{ print $1 }'
)" \
2>/dev/null |
/usr/bin/awk -F':' '!/^root:wheel:/{print $3}' |
while IFS= read -r logFile; do
    [ -z "$logFile" ] && continue
    run_cmd /usr/sbin/chown root:wheel "$logFile"
done
# Configure System Log Files to Mode 640 or Less Permissive
/usr/bin/stat -f '%A:%N' \
"$(
    /usr/bin/grep -v '^#' /etc/newsyslog.conf |
    /usr/bin/awk '{ print $1 }'
)" \
2>/dev/null |
/usr/bin/awk '!/640/{print $1}' |
/usr/bin/awk -F':' '!/640/{print $2}' |
while IFS= read -r logFile; do
    [ -z "$logFile" ] && continue
    run_cmd /bin/chmod 640 "$logFile"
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
end=$(date +%s)
runtime=$((end-start))
echo "$(date) $(hostname): Device settings section completed in ${runtime} seconds" || true
echo "------------------"
} | tee -a "${logfile}"