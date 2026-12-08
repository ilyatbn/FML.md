# fml.md installer — https://fml.md
#
#   irm https://fml.md/install.ps1 | iex
#   $env:FML_AGENT='opencode'; irm https://fml.md/install.ps1 | iex
#   $env:FML_SCOPE='local'; irm https://fml.md/install.ps1 | iex
#
$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
try { [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12 } catch {}

$base = $env:FML_BASE
if (-not $base) { $base = 'https://fml.md' }

$here = (Get-Location).Path

$agent = $env:FML_AGENT
if (-not $agent) { $agent = 'claude' }

# label, global root, local root, command source ($null = the skill is the command)
# Claude Code lists skills as slash commands, so a command file there means /fml twice.
switch ($agent.Trim().ToLower()) {
  { $_ -in 'claude', 'claude-code' } {
    $label = 'Claude Code'
    $groot = Join-Path $HOME '.claude'
    $lroot = Join-Path $here '.claude'
    $cmdsrc = $null;             $invoke = '/fml'
  }
  'opencode' {
    $label = 'opencode'
    $groot = Join-Path $HOME '.config\opencode'
    $lroot = Join-Path $here '.opencode'
    $cmdsrc = 'fml.opencode.md'; $invoke = '/fml'
  }
  'codex' {
    $label = 'Codex CLI'
    $groot = Join-Path $HOME '.agents'
    $lroot = Join-Path $here '.agents'
    $cmdsrc = $null;             $invoke = '$fml'
  }
  'hermes' {
    $label = 'Hermes'
    $groot = Join-Path $HOME '.hermes'
    $lroot = Join-Path $here '.hermes'
    $cmdsrc = $null;             $invoke = '/fml'
  }
  default {
    throw "don't know that harness: $agent. Set `$env:FML_AGENT to claude, opencode, codex or hermes."
  }
}

$scope = $env:FML_SCOPE

if (-not $scope) {
  Write-Host ''
  Write-Host "  $label. Where do you want it?"
  Write-Host ''
  Write-Host "    g  global   $groot" -NoNewline
  Write-Host '  (every project)' -ForegroundColor DarkGray
  Write-Host "    r  repo     $lroot"
  Write-Host ''
  $ans = Read-Host '  [G/r]'
  switch -Regex ($ans.Trim()) {
    '^(g|global)?$'      { $scope = 'global' }
    '^(r|repo|l|local)$' { $scope = 'local' }
    default { throw "didn't catch that. Set `$env:FML_SCOPE='local' or 'global' and re-run." }
  }
}

# Claude Code has output styles built in. opencode needs a plugin for them, so it's opt-in.
$style = "$env:FML_STYLE".Trim().ToLower()
if ($label -eq 'Claude Code') {
  $style = 'yes'
} elseif ($label -eq 'opencode') {
  if ($style -in 'yes', '1') {
    $style = 'yes'
  } elseif ($style -in 'no', '0') {
    $style = 'no'
  } else {
    Write-Host ''
    Write-Host '  Also as an output style, so every reply is fml, not just /fml?'
    Write-Host '  Uses the opencode-output-styles plugin; this adds it to your opencode config.' -ForegroundColor DarkGray
    Write-Host ''
    $ans = Read-Host '  [y/N]'
    if ("$ans".Trim() -match '^(y|yes)$') { $style = 'yes' } else { $style = 'no' }
  }
} elseif ($style -in 'yes', '1') {
  throw "$label has no output styles. Unset `$env:FML_STYLE."
} else {
  $style = 'no'
}

if ($scope -eq 'global') {
  $root = $groot
} else {
  $root = $lroot
  if (-not (Test-Path (Join-Path $here '.git'))) {
    Write-Host "  No .git here - installing into $root anyway." -ForegroundColor DarkGray
  }
}

$skills = Join-Path $root 'skills\fml'
$cmds   = Join-Path $root 'commands'
$styles = Join-Path $root 'output-styles'

$verb = 'installed'
if (Test-Path (Join-Path $skills 'SKILL.md')) { $verb = 'updated' }

$tmp = Join-Path ([IO.Path]::GetTempPath()) ('fml-' + [guid]::NewGuid())
New-Item -ItemType Directory -Force -Path $tmp | Out-Null
try {
  Invoke-WebRequest -UseBasicParsing "$base/fml/SKILL.md" -OutFile (Join-Path $tmp 'SKILL.md')

  if (-not (Select-String -Path (Join-Path $tmp 'SKILL.md') -Pattern '^name: fml$' -Quiet)) {
    throw "that download wasn't SKILL.md. Check $base and try again."
  }

  New-Item -ItemType Directory -Force -Path $skills | Out-Null
  Move-Item (Join-Path $tmp 'SKILL.md') (Join-Path $skills 'SKILL.md') -Force

  # Older Claude Code installs also wrote a /fml command, which lists next to the skill as a second /fml.
  $oldCmd = Join-Path $cmds 'fml.md'
  if ($label -eq 'Claude Code' -and (Test-Path $oldCmd) -and (Select-String -Path $oldCmd -Pattern 'Invoke the `fml` skill' -SimpleMatch -Quiet)) {
    Remove-Item $oldCmd -Force
    if (-not (Get-ChildItem $cmds -Force)) { Remove-Item $cmds -Force }
  }

  # The same rules as an output style: on for every reply once picked.
  if ($style -eq 'yes') {
    $stylesrc = if ($label -eq 'Claude Code') { 'fml.output-style.md' } else { 'fml.opencode-style.md' }
    Invoke-WebRequest -UseBasicParsing "$base/fml/$stylesrc" -OutFile (Join-Path $tmp 'style.md')
    New-Item -ItemType Directory -Force -Path $styles | Out-Null
    Move-Item (Join-Path $tmp 'style.md') (Join-Path $styles 'fml.md') -Force
  }

  if ($cmdsrc) {
    Invoke-WebRequest -UseBasicParsing "$base/fml/$cmdsrc" -OutFile (Join-Path $tmp 'cmd.md')
    New-Item -ItemType Directory -Force -Path $cmds | Out-Null
    Move-Item (Join-Path $tmp 'cmd.md') (Join-Path $cmds 'fml.md') -Force
  }
} finally {
  Remove-Item -Recurse -Force $tmp -ErrorAction SilentlyContinue
}

# opencode reads styles through a plugin, so register it in the config.
# Only inserts the entry; the rest of the file, comments included, stays byte for byte.
$pluginNote = $null
$versionNote = $null
if ($label -eq 'opencode' -and $style -eq 'yes') {
  $pkey = 'plugins'; $pkg = '@capybearista/opencode-output-styles@latest'
  # The plugin needs opencode 2.2+. Install anyway; it starts working once they update.
  $ver = $null
  try {
    $v = & opencode --version 2>$null | Select-Object -First 1
    if ("$v" -match '(\d+)\.(\d+)[\d.]*') { $vfull = $Matches[0]; $ver = [version]"$($Matches[1]).$($Matches[2])" }
  } catch {}
  if (-not $ver) {
    $versionNote = "couldn't find opencode to check its version. The output style needs 2.2 or newer."
  } elseif ($ver -lt [version]'2.2') {
    $versionNote = "opencode $vfull is too old for the output style, it needs 2.2+. Run opencode upgrade."
  }
  # The plugin is global even for a repo install; a project style still needs it running.
  $cfg = 'opencode.jsonc', 'opencode.json', 'config.json' | ForEach-Object { Join-Path $groot $_ } | Where-Object { Test-Path $_ } | Select-Object -First 1
  $utf8 = New-Object Text.UTF8Encoding $false
  if (-not $cfg) {
    $cfg = Join-Path $groot 'opencode.json'
    New-Item -ItemType Directory -Force -Path $groot | Out-Null
    [IO.File]::WriteAllText($cfg, "{`n  `"$pkey`": [`"$pkg`"]`n}`n", $utf8)
  } else {
    $s = [IO.File]::ReadAllText($cfg)
    if (-not $s.Contains('opencode-output-styles')) {
      $m = [regex]::Match($s, "`"$pkey`"\s*:\s*\[")
      if ($m.Success) {
        $at = $m.Index + $m.Length
        $rest = $s.Substring($at)
        $sep = if ($rest -match '^\s*\]') { '' } elseif ($rest -match '^[ \t]*\r?\n') { ',' } else { ', ' }
        $s = $s.Insert($at, "`"$pkg`"$sep")
      } elseif (($at = $s.IndexOf('{')) -ge 0) {
        $rest = $s.Substring($at + 1)
        $sep = if ($rest -match '^\}') { "`n" } elseif ($rest -match '^\s*\}') { '' } else { ',' }
        $s = $s.Insert($at + 1, "`n  `"$pkey`": [`"$pkg`"]$sep")
      } else {
        $pluginNote = "couldn't read $cfg - add `"$pkg`" to its `"$pkey`""
      }
      if (-not $pluginNote) { [IO.File]::WriteAllText($cfg, $s, $utf8) }
    }
  }
}

Write-Host ''
Write-Host "  fml $verb for $label." -ForegroundColor Yellow
Write-Host "    skill   $skills\SKILL.md" -ForegroundColor DarkGray
if ($cmdsrc) {
  Write-Host "    command $cmds\fml.md" -ForegroundColor DarkGray
} else {
  Write-Host "    command the skill is the command" -ForegroundColor DarkGray
}
if ($style -eq 'yes') {
  Write-Host "    style   $styles\fml.md" -ForegroundColor DarkGray
}
if ($label -eq 'opencode' -and $style -eq 'yes' -and -not $pluginNote) {
  Write-Host "    plugin  $cfg" -ForegroundColor DarkGray
}
Write-Host ''
Write-Host "  Run $invoke <question>. Restart $label if it is already open."
if ($label -eq 'Claude Code') {
  Write-Host "  For every reply, not just /fml: /config -> Output style -> fml."
} elseif ($style -eq 'yes') {
  if ($pluginNote) { Write-Host "  $pluginNote." -ForegroundColor Red }
  if ($versionNote) {
    Write-Host '  Heads up: ' -ForegroundColor Red -NoNewline
    Write-Host $versionNote
  }
  Write-Host "  For every reply, not just /fml: /output-style fml."
}
Write-Host ''
