#!/bin/zsh
# shellcheck shell=bash
modified="10/09/2026"
start=$(date +%s)
## Variables
currentuser=$( echo "show State:/Users/ConsoleUser" | scutil | awk '/Name :/ && ! /loginwindow/ { print $3 }' )
defaultdock="/System/Library/CoreServices/Dock.app/Contents/Resources/default.plist"
dockfixup="/System/Library/CoreServices/Dock.app/Contents/Resources/com.apple.dockfixup.plist"
logfile=/Library/Logs/Baseline-userSettings.log;
UserTempEng="/Library/User Template/English.lproj"
UserTempPref="/Library/User Template/English.lproj/Library/Preferences"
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
# Set Outset preferences for excluded users
run_cmd /usr/local/outset/outset --add-ignored-user techadmin --add-ignored-user admin --add-ignored-user Guest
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
end=$(date +%s)
runtime=$((end-start))
echo "$(date) $(hostname): User settings section completed in ${runtime} seconds" || true
echo "------------------"
} | tee -a "${logfile}"