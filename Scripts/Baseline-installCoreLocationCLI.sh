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
logfile=/Library/Logs/Baseline-installCoreLocationCLI.log;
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
run_cmd /usr/local/Installomator/Installomator.sh valuesfromarguments name=corelocationcli type=zip downloadURL=https://raw.githubusercontent.com/RCramPasco/PascoUtilities/refs/heads/main/Packages/CoreLocationCLI.zip expectedTeamID=8Q693ZG5RN
end=$(date +%s)
runtime=$((end-start))
echo "$(date) $(hostname): CoreLocationCLI install completed in ${runtime} seconds" || true
echo "------------------"
} | tee -a "${logfile}"
