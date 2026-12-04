#
# hax/bootstrap.ps1
#

# Set environment for Homebrew
$env:HOMEBREW_CASK_OPTS = "--appdir=$HOME/Applications"
$env:HOMEBREW_LOGS = "$HOME/.logs/brew.sh"
$env:HOMEBREW_BOOTSNAP = 1
$env:HOMEBREW_COLOR = 1
$env:HOMEBREW_NO_ANALYTICS = 1

# Set Up Homebrew: Defaults to $HOME/opt/brew, but uses /home/linuxbrew/.linuxbrew on Linux
$brew_location = "/opt/homebrew"

if ($IsLinux) {
  $brew_location = "/home/linuxbrew/.linuxbrew"
}

"$brew_location/bin/brew shellenv" | Invoke-Expression | Invoke-Expression
# The double-Invoke is necessary because the dot throws off pwsh for some reason,
# so we have to take the path as a string, pass that to the first invoke to get it to run
# the command itself, then pass the *OUTPUT* from that command to the second Invoke.
# Convoluted, but it works.

# This is for mise, used at order.co:
(&mise activate pwsh) | Out-String | Invoke-Expression

