# These are just some hax for quick and easy re-use of various commands
# Beats having to type a long list of options over and over again!

# Needs imported before aliases defined
Import-Module posh-git

# eza: ls replacement (brew install eza)
function ls {
  # First, check if eza is installed and in $PATH. If so, run it. Otherwise, we'll fall back to normal /bin/ls
  if (Get-Command eza -ErrorAction SilentlyContinue) {
    eza -lamgh --icons --git --group-directories-first --color-scale-mode gradient --time-style="long-iso" -I ".DS_Store" @Args
  }
  else {
    /bin/ls -Flac --color @Args
  }

  # If there's a .DS_Store file - something MacOS is notoroius for littering the filesystem with - destroy it
  # This comes at the end so that if there's some unexpected error, Write-Debug is at the BOTTOM of the output,
  # thus ensuring the user sees it.
  Remove-DSStore
}

# Fallback for the original ls
function real-ls { /bin/ls @Args }

# This is a function to clean up stale .DS_Store files in the $PWD if they exist.
function Remove-DSStore {
  $bad = ".DS_Store"
  $file = Join-Path -Path $PWD -ChildPath $bad

  if (Test-Path -LiteralPath $file -PathType Leaf) {
    # Save original debug preferences for later restoration, then set to "Continue" so
    # the user can see the error message.
    $originalDebugPrefs = $DebugPreference
    $DebugPreference = "Continue"

    try {
      Remove-Item -LiteralPath $file -Force -ErrorAction Stop
    }
    catch {
      Write-Debug "Failed to remove ${bad}: $_"
    }

    # Restore debug preference to what it was now that we've done try/catch
    $DebugPreference = $originalDebugPrefs
  }
}

# Aliases for git
function gst   { git status @Args }
function ga    { git add @Args    }
function gitp  { git push @Args   } ; Set-Alias -Name gp -Value gitp -Option AllScope -Force
function gd    { git diff @Args   }
function gitc  { git commit @Args } ; Set-Alias -Name gc -Value gitc -Option AllScope -Force

# Alias for 'bundle exec'
function be    { bundle exec @Args }

# Redefine 'which' as 'Get-Command'
function which { Get-Command -ShowCommandInfo @Args }

function real-which { /usr/bin/which @Args }

# Redefine less as moar
function less {
  if (Get-Command moor -ErrorAction SilentlyContinue) {
    moor @Args
  }
  else {
    /usr/bin/less -r @Args
  }
}

function real-less { /usr/bin/less @Args }

# df -> duf
function df {
  # Check for presence of 'duf' first, falling back to 'df' if not available
  if (Get-Command duf -ErrorAction SilentlyContinue) {
    duf -only local -hide-mp "/boot/*,/boot,/home" -output "mountpoint,size,used,avail,usage,type" @Args
  }
  else {
    /bin/df -HIY @Args
  }
}
function real-df { /bin/df -HIY @Args }

# For Claude code in terminal - using this needs an API key which is stored
# in 1Password. Getting that securely requires fetching it from the CLI, which
# will trigger a user interaction auth prompt. This is better than storing it
# plain text on disk, and beats setting it globally which can be inherited by
# any pwsh subprocess and then beamed up in the case of a vendor, dependency,
# other supply chain malware injection (for example).
function team_claude {
  $og_claude = Get-Command claude -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
  if ($null -ne $og_claude) {
    purge_claude_env
    if (Get-Command op -ErrorAction SilentlyContinue) {
      $env:ANTHROPIC_API_KEY="$(op item get "ANTHROPIC_API_KEY" --vault Employee --reveal --fields Claude_Cursor_API_Key)"
      & $og_claude.Source @Args
    }
  }
}

# There are TWO kinds of Order.co Claude accounts - "Team" and "Developer".
# Apparently there are different usage limits for each so using "Team" will hit
# the cap faster. Switching to "Developer" requires a totally different set of
# environment variables.
function claude {
  $og_claude = Get-Command claude -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
  if ($null -ne $og_claude) {
    purge_claude_env
    $env:CLAUDE_CONFIG_DIR="$HOME/.claude-developer"

    & $og_claude.Source @Args
  }
}

function purge_claude_env {
  # Unset CLAUDE_CONFIG_DIR, ANTHROPIC_API_KEY
  if (Test-Path Env:CLAUDE_CONFIG_DIR) { Remove-Item Env:CLAUDE_CONFIG_DIR }
  if (Test-Path Env:ANTHROPIC_API_KEY) { Remove-Item Env:ANTHROPIC_API_KEY }
}
