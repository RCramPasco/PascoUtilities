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
# Logging the script output to var log for easier viewing
logfile=/Library/Logs/Baseline-deploymentApps.log;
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
echo "$(date) $(hostname): Version ${modified}" || true
TEMP_DIR=$(mktemp -d)
    trap 'rm -rf "$TEMP_DIR"' EXIT
    install_pkg() {
        local NAME="$1"
        local URL="$2"
        local EXPECTED_TEAM_ID="$3"
        local PKG="$TEMP_DIR/$NAME.pkg"
        local SIGNATURE
        local ACTUAL_TEAM_ID
        echo "Downloading $NAME..."
        if ! /usr/bin/curl -fLsS --retry 3 --connect-timeout 30 -o "$PKG" "$URL"; then
            echo "ERROR: Failed to download $NAME"
            return 1
        fi
        echo "Verifying $NAME package signature..."
        if ! SIGNATURE=$(/usr/sbin/pkgutil --check-signature "$PKG" 2>&1); then
            echo "ERROR: Invalid or missing package signature for $NAME"
            echo "$SIGNATURE"
            return 1
        fi
        ACTUAL_TEAM_ID=$(printf '%s\n' "$SIGNATURE" | /usr/bin/sed -n 's/.*(\([A-Z0-9]\{10\}\)).*/\1/p' | /usr/bin/head -n 1)
        if [[ "$ACTUAL_TEAM_ID" != "$EXPECTED_TEAM_ID" ]]; then
            echo "ERROR: Team ID mismatch for $NAME"
            echo "Expected: $EXPECTED_TEAM_ID"
            echo "Actual: ${ACTUAL_TEAM_ID:-Unknown}"
            return 1
        fi
        echo "Signature verified. Team ID: $ACTUAL_TEAM_ID"
        echo "Installing $NAME..."
        if ! run_cmd /usr/sbin/installer -pkg "$PKG" -target /; then
            echo "ERROR: Failed to install $NAME"
            return 1
        fi
        if [[ "$TEST_MODE" = "YES" ]]; then
            echo "[TEST MODE] $NAME installation skipped."
        else
            echo "$NAME installed successfully."
        fi
    }
    if [[ $EUID -ne 0 && "$TEST_MODE" != "YES" ]]; then
        echo "ERROR: Script must run as root."
        exit 1
    fi
    STATUS=0
    install_pkg "Installomator" "https://raw.githubusercontent.com/RCramPasco/PascoUtilities/refs/heads/main/Packages/Installomator-10.10.pkg" "JME5BW3F3R" || STATUS=1
    install_pkg "swiftDialog" "https://raw.githubusercontent.com/RCramPasco/PascoUtilities/refs/heads/main/Packages/dialog-3.1.1-5000.pkg" "PWA5E9TQ59" || STATUS=1
end=$(date +%s)
runtime=$((end-start))
echo "$(date) $(hostname): Deployment apps install completed in ${runtime} seconds" || true
echo "------------------"
exit "$STATUS"
} | tee -a "${logfile}"
