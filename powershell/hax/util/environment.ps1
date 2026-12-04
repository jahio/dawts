#!/usr/bin/env pwsh

#
# Miscellaneous environment variables
# NOTE: If order of operations is important to execution of other things in
# 'hax', set the variable in question elsewhere.
#
# EXECUTION ORDER IS NOT GUARANTEED.
#

# Eza (brew install eza) padding for icon display
$env:EZA_ICON_SPACING = 2

# For dotnet core
$env:DOTNET_CLI_TELEMETRY_OPTOUT = 1
$env:DOTNET_ROOT = "$(brew --prefix dotnet)/libexec"

# OPERATOR_EMAIL is for Order.co business - specifically database migrations to avoid need for STDIN.gets
$env:OPERATOR_EMAIL = "austin.hughey@order.co"

# For Jira CLI
$env:JIRA_API_TOKEN = (Get-Content -Path "$HOME/.jira-token" -Raw -ErrorAction SilentlyContinue).Trim()
