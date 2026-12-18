#!/bin/zsh --no-rcs

####################################################################################################
#
# Microsoft Defender Uninstall
#
####################################################################################################
#
# Description
#
#   Silently runs the Microsoft Defender uninstaller, captures its full output to the log file,
#   and reports tamper protection, daemon, and system extension status to Jamf Pro. Prompts for
#   a restart if the uninstaller fails. Script never exits non-zero.
#
####################################################################################################
#
# HISTORY
#
#   Version 1.0.0, 12.17.2026, Mike Fredette (@beatlemike)
#
####################################################################################################

####################################################################################################
#
# Global Variables
#
####################################################################################################

# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #
# Defender
# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #

uninstaller="/Library/Application Support/Microsoft/Defender/uninstall/uninstall"
mdatp_bin="/usr/local/bin/mdatp"

# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #
# User
# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #

# Get the logged in user and their home folder
logged_in_user=$(/usr/bin/stat -f %Su /dev/console)
user_home=$(/usr/bin/dscl . -read "/Users/$logged_in_user" NFSHomeDirectory | /usr/bin/awk '{print $2}')

# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #
# Logging
# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #

# Use the user's Logs folder if someone's logged in, otherwise the system Logs folder
if [[ -z "$logged_in_user" || "$logged_in_user" == "root" || "$logged_in_user" == "loginwindow" ]]; then
	log_dir="/Library/Logs/ORG"
else
	log_dir="$user_home/Library/Logs/ORG"
fi
log_name="Microsoft Defender Uninstall $(/bin/date "+%Y-%m-%d %H.%M.%S").log"
logfile="$log_dir/$log_name"

####################################################################################################
#
# Functions
#
####################################################################################################

# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #
# Logging
# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #

# Logs a timestamped message to terminal
logMe() {
	local msg="$1"
	local notimestamp="$2"

	if [[ -z "$msg" || -n "$notimestamp" ]]; then
		echo "$msg"
		[[ -n "$logfile" ]] && echo "$msg" >> "$logfile"
		return
	fi

	local ts
	ts=$(date "+%b %e %T")

	echo "$ts $msg"
	[[ -n "$logfile" ]] && echo "$ts $msg" >> "$logfile"
}

# Logs a success message
logSuccess() {
	logMe "✅ $1"
}

# Logs a warning message
logWarn() {
	logMe "⚠️ $1"
}

# Logs an error message
logError() {
	logMe "❌ $1"
}

# Logs the closing banner and exits with the given code
exitScript() {
	logMe ""
	logMe "================================================================" "banner"
	if [[ "$1" -eq 0 ]]; then
		logMe " ✅ Microsoft Defender Uninstall Complete" "banner"
	else
		logMe " ❌ Microsoft Defender Uninstall Failed ($1)" "banner"
	fi
	logMe "================================================================" "banner"

	exit "$1"
}

# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #
# Defender Status
# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #

# Returns the tamper protection mode, ignoring any "outdated" noise from mdatp
checkTamper() {
	local state

	if [[ -x "$mdatp_bin" ]]; then
		state=$("$mdatp_bin" health --field tamper_protection 2>/dev/null | /usr/bin/grep -Eo 'enabled|disabled|block|audit' | /usr/bin/tail -n 1)
		echo "${state:-unknown}"
	else
		echo "not_installed"
	fi
}

# Returns wdavdaemon PIDs, or "not running"
daemonStatus() {
	local pids
	pids=$(/usr/bin/pgrep -f "wdavdaemon" | /usr/bin/tr '\n' ' ')
	echo "${pids:-not running}"
}

# Returns "present" if a Defender system extension is still listed
extensionStatus() {
	if /usr/bin/systemextensionsctl list 2>/dev/null | /usr/bin/grep -q "com.microsoft.wdav"; then
		echo "present"
	else
		echo "not detected"
	fi
}

# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #
# Restart
# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #

# Asks the logged in user to restart now or later, returns the button they clicked
promptRestart() {
	/usr/bin/su "$logged_in_user" -c "/usr/bin/osascript -e 'display dialog \"Microsoft Defender removal did not fully complete. A restart is recommended to finish cleanup.\" buttons {\"Later\",\"Restart Now\"} default button \"Restart Now\"'" 2>/dev/null
}

####################################################################################################
#
# Do The Thing
#
####################################################################################################

/bin/mkdir -p "$log_dir"
[[ "$log_dir" == "$user_home"* ]] && /usr/sbin/chown -R "$logged_in_user" "$log_dir"
logMe ""

# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #
# Begin Log
# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #

logMe "================================================================" "banner"
logMe " Microsoft Defender Uninstall" "banner"
logMe "================================================================" "banner"
logMe ""

logSuccess "Logged in user: $logged_in_user"
logSuccess "User home: $user_home"
logMe "OS: $(/usr/bin/sw_vers -productVersion) ($(/usr/bin/sw_vers -buildVersion)) | Arch: $(/usr/bin/uname -m)"
logMe ""

# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #
# Uninstall
# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #

logMe "----------------------------------------------------------------" "banner"
logMe " Uninstall" "banner"
logMe "----------------------------------------------------------------" "banner"
logMe ""

# Grab tamper protection before we poke anything
tamper_before=$(checkTamper)
logMe "Tamper (before): $tamper_before"

# Run the uninstaller if it's there, raw output goes to the log file only
if [[ -x "$uninstaller" ]]; then
	logMe "Executing Microsoft Defender Uninstall"

	echo "----- Uninstaller Output -----" >> "$logfile"
	"$uninstaller" >> "$logfile" 2>&1
	uninstall_exit=$?
	echo "----- End Uninstaller Output (exit $uninstall_exit) -----" >> "$logfile"

	# Turn the exit code into something readable
	if [[ "$uninstall_exit" -eq 0 ]]; then
		uninstall_status="Success"
		logSuccess "Uninstall Process: $uninstall_status"
	else
		uninstall_status="Fail"
		logError "Uninstall Process: $uninstall_status"
	fi
else
	uninstall_status="Not Applicable"
	logWarn "Uninstaller not found. Skipping."
fi

# Grab tamper protection again to see what changed
tamper_after=$(checkTamper)
logMe "Tamper (after): $tamper_after"
logMe ""

# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #
# Leftovers
# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #

logMe "----------------------------------------------------------------" "banner"
logMe " Leftovers" "banner"
logMe "----------------------------------------------------------------" "banner"
logMe ""

# Check if the daemon is still hanging around
daemon_state=$(daemonStatus)
logMe "wdavdaemon: $daemon_state"

# Check if the system extension is still hanging around
ext_state=$(extensionStatus)
logMe "System extensions: $ext_state"
logMe ""

# Sum it all up
if [[ "$daemon_state" == "not running" && "$ext_state" == "not detected" ]]; then
	logSuccess "Summary: Likely Fully Removed"
elif [[ "$tamper_after" == "block" ]]; then
	logError "Summary: Tamper Protection Blocking Removal"
else
	logWarn "Summary: Partial Removal or Residual Components Present"
fi

# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #
# Restart
# # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # # #

# Only bug anyone about a restart if the uninstaller failed
if [[ "$uninstall_status" == "Fail" ]]; then
	logMe ""
	logWarn "Restart recommended due to uninstall failure"

	if [[ -z "$logged_in_user" || "$logged_in_user" == "root" || "$logged_in_user" == "loginwindow" ]]; then
		# Nobody home, just restart
		logMe "No logged-in user detected. Restarting in 1 minute."
		/sbin/shutdown -r +1 >/dev/null 2>&1
	else
		# Ask nicely first
		logMe "Prompting logged-in user ($logged_in_user) for restart"

		if [[ "$(promptRestart)" == *"Restart Now"* ]]; then
			logMe "User chose to restart now. Restarting in 1 minute."
			/sbin/shutdown -r +1 >/dev/null 2>&1
		else
			logMe "User chose to restart later"
		fi
	fi
fi

logMe ""
logMe "Full uninstall transcript: $logfile"

####################################################################################################
#
# Exit
#
####################################################################################################

exitScript 0
