#!/bin/zsh
# shellcheck shell=bash
modified="10/08/2026"
TEST_MODE="NO"
for arg in "$@"; do
  case "$arg" in
    --test|-t) TEST_MODE="YES" ;;
  esac
done
# Logging the script output to var log for easier viewing
logfile=/Library/Logs/Baseline-installSophos.log;
# Variables
customertoken="1a6e2847-637b-4400-8f05-f92988485a0d"
mgmtserver="mcs2-cloudstation-us-east-2.prod.hydra.sophos.com"
downloadTimeout=300
installTimeout=1800
downloadURL="https://api-cloudstation-us-east-2.prod.hydra.sophos.com/api/download/5a889d09ea70700d57e1d3ff6a2c718c/SophosInstall.zip"
# Script
{
echo "$(date) $(hostname): Version ${modified}"
start=$(date +%s)
[ "$TEST_MODE" = "YES" ] && echo "$(date) $(hostname): TEST MODE ENABLED - No system changes will be made."
# Existing install check
if [ -f /Library/Preferences/com.sophos.hbt.plist ]; then
  /usr/bin/defaults read /Library/Preferences/com.sophos.hbt.plist > /tmp/sophostemp.plist 2>/dev/null
  HEALTH_STATUS=$(/usr/libexec/PlistBuddy -c "print :HeartbeatHealth:HeartbeatHealth" /tmp/sophostemp.plist 2>/dev/null)
  if [ "${HEALTH_STATUS}" = "1" ]; then
    echo "$(date) $(hostname): Sophos already installed and healthy, exiting"
    end=$(date +%s)
    runtime=$((end-start))
    echo "$(date) $(hostname): Sophos install policy completed in ${runtime} seconds"
    echo "---------------------------"
    exit 0
  else
    echo "$(date) $(hostname): Sophos installation detected but unhealthy, reinstalling"
  fi
fi
echo "$(date) $(hostname): Command line switch install of Sophos starting"
if [ "$TEST_MODE" = "YES" ]; then
    echo "$(date) $(hostname): Sophos .zip file not present"
    echo "$(date) $(hostname): [TEST MODE] Would create /Users/Shared/Sophos_Install"
    if /usr/bin/curl -sfI "${downloadURL}" > /dev/null; then
      echo "$(date) $(hostname): [TEST MODE] Sophos download URL is reachable"
    else
      echo "$(date) $(hostname): [TEST MODE] Sophos download URL is NOT reachable"
      end=$(date +%s)
      runtime=$((end-start))
      echo "$(date) $(hostname): Sophos install policy failed in ${runtime} seconds"
      echo "---------------------------"
      exit 1
	fi
    echo "$(date) $(hostname): [TEST MODE] Would download SophosInstall.zip"
    echo "$(date) $(hostname): [TEST MODE] Would unzip SophosInstall.zip"
else
    echo "$(date) $(hostname): Sophos .zip file not present, attempting to install from Sophos"
    /bin/mkdir -p "/Users/Shared/Sophos_Install"
    if ! /usr/bin/curl --connect-timeout 30 --max-time "${downloadTimeout}" -sLo "/Users/Shared/Sophos_Install/SophosInstall.zip" "${downloadURL}"; then
      echo "$(date) $(hostname): Sophos download failed, exiting"
      end=$(date +%s)
      runtime=$((end-start))
      echo "$(date) $(hostname): Sophos install policy failed in ${runtime} seconds"
      echo "---------------------------"
      exit 1
    fi
    sleep 1
    search="/Users/Shared/Sophos_Install/SophosInstall.zip"
    if [ -f "${search}" ]; then
      echo "$(date) $(hostname): Sophos .zip file detected, unzipping"
      /usr/bin/unzip -q "/Users/Shared/Sophos_Install/SophosInstall.zip" -d "/Users/Shared/Sophos_Install"
    else
      echo "$(date) $(hostname): Sophos .zip file not present, exiting"
      end=$(date +%s)
      runtime=$((end-start))
      echo "$(date) $(hostname): Sophos install policy failed in ${runtime} seconds"
      echo "---------------------------"
      exit 1
    fi
fi
if [ "$TEST_MODE" = "YES" ]; then
  echo "$(date) $(hostname): [TEST MODE] Would chmod Sophos Installer binaries"
  echo "$(date) $(hostname): [TEST MODE] Would run Sophos Installer with token ${customertoken}"
  echo "$(date) $(hostname): [TEST MODE] Would connect to management server ${mgmtserver}"
  echo "$(date) $(hostname): [TEST MODE] Would remove /Users/Shared/Sophos_Install"
  end=$(date +%s)
  runtime=$((end-start))
  echo "$(date) $(hostname): Sophos install test completed in ${runtime} seconds"
  echo "---------------------------"
  exit 0
fi
/bin/chmod a+x "/Users/Shared/Sophos_Install/Sophos Installer.app/Contents/MacOS/Sophos Installer"
/bin/chmod a+x "/Users/Shared/Sophos_Install/Sophos Installer.app/Contents/MacOS/tools/com.sophos.bootstrap.helper"
echo "$(date) $(hostname): Starting Sophos installer"
timeoutFlag="/tmp/sophos_install_timeout"
rm -f "${timeoutFlag}"
"/Users/Shared/Sophos_Install/Sophos Installer.app/Contents/MacOS/Sophos Installer" --customertoken "${customertoken}" --mgmtserver "${mgmtserver}" --products all --quiet &
installerPID=$!
(
  sleep "${installTimeout}"
  if kill -0 "${installerPID}" 2>/dev/null; then
    echo "$(date) $(hostname): Sophos installer exceeded ${installTimeout} seconds, terminating"
    touch "${timeoutFlag}"
    kill -TERM "${installerPID}" 2>/dev/null
    sleep 10
    kill -KILL "${installerPID}" 2>/dev/null
  fi
) &
watchdogPID=$!
wait "${installerPID}"
installerRC=$?
kill "${watchdogPID}" 2>/dev/null
wait "${watchdogPID}" 2>/dev/null
if [ -f "${timeoutFlag}" ]; then
  rm -f "${timeoutFlag}"
  echo "$(date) $(hostname): Sophos installer timed out"
  end=$(date +%s)
  runtime=$((end-start))
  echo "$(date) $(hostname): Sophos install policy failed in ${runtime} seconds"
  echo "---------------------------"
  exit 1
fi
echo "$(date) $(hostname): Sophos installer exited with status ${installerRC}"
if [ "${installerRC}" -ne 0 ]; then
  echo "$(date) $(hostname): Sophos installer exited with an error"
  end=$(date +%s)
  runtime=$((end-start))
  echo "$(date) $(hostname): Sophos install policy failed in ${runtime} seconds"
  echo "---------------------------"
  exit 1
fi
/bin/sleep 5
echo "$(date) $(hostname): Cleaning up after install"
/bin/rm -rf "/Users/Shared/Sophos_Install"
# Check for correct install as the installer will not log failure state
echo "$(date) $(hostname): Checking Sophos health status"
if [ -f /Library/Preferences/com.sophos.hbt.plist ]; then
  /usr/bin/defaults read /Library/Preferences/com.sophos.hbt.plist > /tmp/sophostemp.plist
  HEALTH_STATUS=$(/usr/libexec/PlistBuddy -c "print :HeartbeatHealth:HeartbeatHealth" /tmp/sophostemp.plist 2>/dev/null)
  if [ "${HEALTH_STATUS}" = 1 ]; then
    echo "$(date) $(hostname): Sophos is installed and healthy"
    end=$(date +%s)
    runtime=$((end-start))
    echo "$(date) $(hostname): Sophos install policy completed in ${runtime} seconds"
    echo "---------------------------"
    exit 0
  else
    echo "$(date) $(hostname): Sophos is installed, but unhealthy"
    end=$(date +%s)
    runtime=$((end-start))
    echo "$(date) $(hostname): Sophos install policy completed in ${runtime} seconds"
    echo "---------------------------"
    exit 1
  fi
else
  echo "$(date) $(hostname): Sophos Not Installed"
  end=$(date +%s)
  runtime=$((end-start))
  echo "$(date) $(hostname): Sophos install policy failed in ${runtime} seconds"
  echo "---------------------------"
  exit 1
fi
} | tee -a "${logfile}"
