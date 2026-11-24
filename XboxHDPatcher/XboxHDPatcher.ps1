# Xbox HD Patcher (v2)
# Adds or removes the HD / performance patches on original Xbox XBE files.
# Works on the original retail XBE or on an XBE saved by this patcher: the patches
# already in the file are detected and shown as ticked; untick to remove them.
# Each game is described by a file in the "games" folder next to this script.
# Requires Windows PowerShell 5.1 (built into Windows 10 and 11).

Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing
[System.Windows.Forms.Application]::EnableVisualStyles()

$ErrorActionPreference = 'Stop'

$root = $PSScriptRoot
if (-not $root) { $root = Split-Path -Parent $MyInvocation.MyCommand.Path }
$gamesDir = Join-Path $root 'games'
$appTitle = 'Xbox HD Patcher'

# ---------------------------------------------------------------- helpers

function Get-Md5Hex([byte[]]$data) {
    $md5 = [System.Security.Cryptography.MD5]::Create()
    try { $hash = $md5.ComputeHash($data) } finally { $md5.Dispose() }
    $sb = New-Object System.Text.StringBuilder
    foreach ($b in $hash) { [void]$sb.Append($b.ToString('x2')) }
    return $sb.ToString()
}

function Convert-HexToBytes([string]$hex) {
    $count = [int]($hex.Length / 2)
    $bytes = New-Object byte[] $count
    for ($i = 0; $i -lt $count; $i++) {
        $bytes[$i] = [Convert]::ToByte($hex.Substring($i * 2, 2), 16)
    }
    return ,$bytes
}

function Show-Message([string]$text, [string]$kind) {
    $icon = [System.Windows.Forms.MessageBoxIcon]::Information
    if ($kind -eq 'error') { $icon = [System.Windows.Forms.MessageBoxIcon]::Error }
    if ($kind -eq 'warn')  { $icon = [System.Windows.Forms.MessageBoxIcon]::Warning }
    [void][System.Windows.Forms.MessageBox]::Show($text, $appTitle, [System.Windows.Forms.MessageBoxButtons]::OK, $icon)
}

# True when $buf at $offset holds exactly $pattern (bytes past the end of $buf count as 0).
function Test-BytesAt([byte[]]$buf, [int]$offset, [byte[]]$pattern) {
    for ($i = 0; $i -lt $pattern.Length; $i++) {
        $p = $offset + $i
        $v = 0
        if ($p -lt $buf.Length) { $v = $buf[$p] }
        if ($v -ne $pattern[$i]) { return $false }
    }
    return $true
}

# ---------------------------------------------------------------- game data

$script:games = @()
if (Test-Path -LiteralPath $gamesDir) {
    foreach ($file in (Get-ChildItem -LiteralPath $gamesDir -Filter '*.json' | Sort-Object Name)) {
        try {
            $script:games += (Get-Content -LiteralPath $file.FullName -Raw | ConvertFrom-Json)
        } catch {
            Show-Message ("Could not read " + $file.Name + ":`r`n" + $_.Exception.Message) 'warn'
        }
    }
}
if ($script:games.Count -eq 0) {
    Show-Message ("No game files were found in:`r`n" + $gamesDir) 'error'
    return
}

# Decode each game's patch bytes once, when the game is first needed.
$script:decoded = @{}
function Get-Groups($g) {
    if ($script:decoded.ContainsKey($g.id)) { return ,$script:decoded[$g.id] }
    $list = New-Object System.Collections.ArrayList
    foreach ($grp in $g.groups) {
        $needs = @()
        foreach ($n in $grp.needs) { $needs += [int]$n }
        $runs = New-Object System.Collections.ArrayList
        foreach ($r in $grp.runs) {
            [void]$runs.Add(@{ Offset = [int]$r[0]; Orig = (Convert-HexToBytes ([string]$r[1])); New = (Convert-HexToBytes ([string]$r[2])) })
        }
        [void]$list.Add(@{ Needs = $needs; Runs = $runs })
    }
    $script:decoded[$g.id] = $list
    return ,$list
}

# Work out which game a file belongs to and which patches it carries.
# Returns @{ Game; Flags (int[]); Base (original retail bytes) } or $null.
function Find-GameState([byte[]]$bytes, [string]$hash) {
    foreach ($g in $script:games) {
        $n = $g.options.Count
        if ($hash -eq $g.md5) {
            $flags = New-Object int[] $n
            return @{ Game = $g; Flags = $flags; Base = $bytes }
        }
    }
    foreach ($g in $script:games) {
        if ($bytes.Length -lt [int]$g.size) { continue }
        $groups = Get-Groups $g
        $n = $g.options.Count
        $flags = New-Object int[] $n
        $ok = $true
        for ($k = 0; $k -lt $n -and $ok; $k++) {
            $isNew = $true
            $isOrig = $true
            foreach ($grp in $groups) {
                if ($grp.Needs.Count -ne 1 -or $grp.Needs[0] -ne $k) { continue }
                foreach ($run in $grp.Runs) {
                    if ($isNew -and -not (Test-BytesAt $bytes $run.Offset $run.New)) { $isNew = $false }
                    if ($isOrig -and -not (Test-BytesAt $bytes $run.Offset $run.Orig)) { $isOrig = $false }
                    if (-not $isNew -and -not $isOrig) { break }
                }
                if (-not $isNew -and -not $isOrig) { break }
            }
            if ($isNew -and -not $isOrig) { $flags[$k] = 1 }
            elseif ($isOrig -and -not $isNew) { $flags[$k] = 0 }
            else { $ok = $false }
        }
        if (-not $ok) { continue }
        # Put every patched byte back to the original and check the result really is the retail file.
        $size = [int]$g.size
        $base = New-Object byte[] $size
        [System.Array]::Copy($bytes, $base, $size)
        foreach ($grp in $groups) {
            foreach ($run in $grp.Runs) {
                $len = $run.Orig.Length
                if ($run.Offset -ge $size) { continue }
                if ($run.Offset + $len -gt $size) { $len = $size - $run.Offset }
                [System.Array]::Copy($run.Orig, 0, $base, $run.Offset, $len)
            }
        }
        if ((Get-Md5Hex $base) -eq $g.md5) {
            return @{ Game = $g; Flags = $flags; Base = $base }
        }
    }
    return $null
}

function Build-Xbe($g, [byte[]]$base, [int[]]$flags) {
    $groups = Get-Groups $g
    $size = [int]$g.size
    for ($k = 0; $k -lt $flags.Length; $k++) {
        if ($flags[$k] -eq 1 -and [int]$g.sizes[$k] -gt $size) { $size = [int]$g.sizes[$k] }
    }
    $out = New-Object byte[] $size
    [System.Array]::Copy($base, $out, $base.Length)
    foreach ($grp in $groups) {
        $use = $false
        foreach ($k in $grp.Needs) { if ($flags[$k] -eq 1) { $use = $true } }
        if (-not $use) { continue }
        foreach ($run in $grp.Runs) {
            [System.Array]::Copy($run.New, 0, $out, $run.Offset, $run.New.Length)
        }
    }
    return ,$out
}

$script:state  = $null
$script:inPath = $null
$script:boxes  = @()

# ---------------------------------------------------------------- window

$form = New-Object System.Windows.Forms.Form
$form.Text = $appTitle
$form.ClientSize = New-Object System.Drawing.Size(660, 580)
$form.FormBorderStyle = [System.Windows.Forms.FormBorderStyle]::FixedSingle
$form.MaximizeBox = $false
$form.StartPosition = [System.Windows.Forms.FormStartPosition]::CenterScreen

$lblFile = New-Object System.Windows.Forms.Label
$lblFile.Text = 'XBE:'
$lblFile.Location = New-Object System.Drawing.Point(12, 16)
$lblFile.AutoSize = $true
$form.Controls.Add($lblFile)

$txtFile = New-Object System.Windows.Forms.TextBox
$txtFile.Location = New-Object System.Drawing.Point(50, 12)
$txtFile.Size = New-Object System.Drawing.Size(500, 23)
$txtFile.ReadOnly = $true
$form.Controls.Add($txtFile)

$btnBrowse = New-Object System.Windows.Forms.Button
$btnBrowse.Text = 'Browse...'
$btnBrowse.Location = New-Object System.Drawing.Point(560, 10)
$btnBrowse.Size = New-Object System.Drawing.Size(88, 26)
$form.Controls.Add($btnBrowse)

$lblGame = New-Object System.Windows.Forms.Label
$lblGame.Location = New-Object System.Drawing.Point(12, 46)
$lblGame.Size = New-Object System.Drawing.Size(636, 20)
$lblGame.Font = New-Object System.Drawing.Font('Segoe UI', 9, [System.Drawing.FontStyle]::Bold)
$lblGame.Text = 'Select a default.xbe: the original, or one saved by this patcher.'
$form.Controls.Add($lblGame)

$grpOpts = New-Object System.Windows.Forms.GroupBox
$grpOpts.Text = 'Patches (ticked = in the saved file)'
$grpOpts.Location = New-Object System.Drawing.Point(12, 72)
$grpOpts.Size = New-Object System.Drawing.Size(636, 130)
$form.Controls.Add($grpOpts)

$txtInfo = New-Object System.Windows.Forms.TextBox
$txtInfo.Location = New-Object System.Drawing.Point(12, 212)
$txtInfo.Size = New-Object System.Drawing.Size(636, 306)
$txtInfo.Multiline = $true
$txtInfo.ReadOnly = $true
$txtInfo.ScrollBars = [System.Windows.Forms.ScrollBars]::Vertical
$txtInfo.Font = New-Object System.Drawing.Font('Consolas', 9)
$form.Controls.Add($txtInfo)

$btnApply = New-Object System.Windows.Forms.Button
$btnApply.Text = 'Save XBE...'
$btnApply.Location = New-Object System.Drawing.Point(12, 532)
$btnApply.Size = New-Object System.Drawing.Size(160, 32)
$btnApply.Enabled = $false
$form.Controls.Add($btnApply)

$lblStatus = New-Object System.Windows.Forms.Label
$lblStatus.Location = New-Object System.Drawing.Point(184, 540)
$lblStatus.Size = New-Object System.Drawing.Size(464, 20)
$form.Controls.Add($lblStatus)

# ---------------------------------------------------------------- logic

function Show-SupportedGames {
    $lines = @('Supported games (original retail XBE, or one saved by this patcher):', '')
    foreach ($g in $script:games) { $lines += ('  ' + $g.name) }
    $txtInfo.Text = ($lines -join "`r`n")
}

function Update-Info {
    $st = $script:state
    if ($null -eq $st) { return }
    $g = $st.Game
    $lines = @($g.name, '')
    foreach ($m in $g.memory) { $lines += ('- ' + $m) }
    $lines += ''
    $changes = @()
    for ($i = 0; $i -lt $g.options.Count; $i++) {
        $opt = $g.options[$i]
        $now = $script:boxes[$i].Checked
        $mark = '[ ]'
        if ($now) { $mark = '[x]' }
        $note = ''
        if ($now -and $st.Flags[$i] -eq 0) { $note = '   (will be added)'; $changes += $opt.label }
        if (-not $now -and $st.Flags[$i] -eq 1) { $note = '   (will be removed)'; $changes += $opt.label }
        $lines += ($mark + ' ' + $opt.label + $note)
        $lines += ('    ' + $opt.info)
        $lines += ''
    }
    $txtInfo.Text = ($lines -join "`r`n")
    if ($changes.Count -eq 0) { $lblStatus.Text = 'No changes yet.' } else { $lblStatus.Text = ('Changes: ' + ($changes -join ', ')) }
}

function Clear-Game {
    $script:state = $null
    $script:boxes = @()
    $grpOpts.Controls.Clear()
    $btnApply.Enabled = $false
}

function Open-Xbe([string]$path) {
    Clear-Game
    $lblStatus.Text = ''
    $script:inPath = $path
    $txtFile.Text = $path
    $lblGame.Text = 'Checking...'
    $form.Refresh()
    $bytes = [System.IO.File]::ReadAllBytes($path)
    $hash = Get-Md5Hex $bytes
    $st = Find-GameState $bytes $hash

    if ($null -eq $st) {
        foreach ($g in $script:games) {
            foreach ($p in $g.known_builds.PSObject.Properties) {
                if ($p.Name -eq $hash) {
                    $lblGame.Text = ($g.name + ': older test build')
                    $txtInfo.Text = ('This file is ' + $p.Value + ', a test build made before this patcher.' + "`r`n`r`n" +
                        'Select the original default.xbe of ' + $g.name + ', or one saved by this patcher.')
                    return
                }
            }
        }
        $lblGame.Text = 'Not recognised.'
        Show-SupportedGames
        $txtInfo.Text = ('This file (MD5 ' + $hash + ') is not an original XBE of a supported game, and not one saved by this patcher.' + "`r`n`r`n" + $txtInfo.Text)
        return
    }

    $script:state = $st
    $g = $st.Game
    $have = @()
    for ($i = 0; $i -lt $g.options.Count; $i++) { if ($st.Flags[$i] -eq 1) { $have += $g.options[$i].label } }
    $isOriginal = ($have.Count -eq 0)
    if ($isOriginal) {
        $lblGame.Text = ($g.name + ': original XBE')
    } else {
        $lblGame.Text = ($g.name + ': patched (' + ($have -join ', ') + ')')
    }

    $y = 24
    for ($i = 0; $i -lt $g.options.Count; $i++) {
        $opt = $g.options[$i]
        $cb = New-Object System.Windows.Forms.CheckBox
        $cb.Text = $opt.label
        if ($isOriginal) { $cb.Checked = [bool]$opt.default } else { $cb.Checked = ($st.Flags[$i] -eq 1) }
        $cb.AutoSize = $true
        $cb.Location = New-Object System.Drawing.Point(16, $y)
        $cb.Add_CheckedChanged({ Update-Info })
        $grpOpts.Controls.Add($cb)
        $script:boxes += $cb
        $y += 28
    }
    $btnApply.Enabled = $true
    Update-Info
}

function Save-Xbe {
    $st = $script:state
    if ($null -eq $st) { return }
    $g = $st.Game
    $n = $g.options.Count
    $flags = New-Object int[] $n
    $key = ''
    $names = @()
    for ($i = 0; $i -lt $n; $i++) {
        if ($script:boxes[$i].Checked) { $flags[$i] = 1; $key += '1'; $names += $g.options[$i].label } else { $key += '0' }
    }

    $out = Build-Xbe $g $st.Base $flags
    $hash = Get-Md5Hex $out
    $expected = $g.combos.$key
    if ($hash -ne $expected) {
        Show-Message ('The result did not match the expected file, so nothing was saved.' + "`r`n`r`n" +
                      'Got MD5 ' + $hash + "`r`n" + 'Expected ' + $expected) 'error'
        return
    }

    $dlg = New-Object System.Windows.Forms.SaveFileDialog
    $dlg.Title = 'Save the XBE'
    $dlg.Filter = 'Xbox executable (*.xbe)|*.xbe'
    $dlg.FileName = 'default.xbe'
    $dlg.InitialDirectory = [System.IO.Path]::GetDirectoryName($script:inPath)
    $dlg.OverwritePrompt = $true
    if ($dlg.ShowDialog($form) -ne [System.Windows.Forms.DialogResult]::OK) { return }
    $dest = $dlg.FileName

    $note = ''
    if ([System.IO.Path]::GetFullPath($dest) -eq [System.IO.Path]::GetFullPath($script:inPath)) {
        $backup = $script:inPath + '.bak'
        if (-not (Test-Path -LiteralPath $backup)) {
            [System.IO.File]::Copy($script:inPath, $backup)
            $note = "`r`n`r`nThe previous file was backed up as " + [System.IO.Path]::GetFileName($backup) + '.'
        }
    }
    [System.IO.File]::WriteAllBytes($dest, $out)

    $what = 'none (original XBE restored)'
    if ($names.Count -gt 0) { $what = ($names -join ', ') }
    Show-Message ('Saved ' + $dest + "`r`n`r`n" + 'Patches: ' + $what + "`r`n" + 'MD5 ' + $hash + ' (verified)' + $note) 'info'
    if ([System.IO.Path]::GetFullPath($dest) -eq [System.IO.Path]::GetFullPath($script:inPath)) {
        Open-Xbe $dest
    }
    $lblStatus.Text = ('Saved ' + [System.IO.Path]::GetFileName($dest))
}

# ---------------------------------------------------------------- events

$btnBrowse.Add_Click({
    $dlg = New-Object System.Windows.Forms.OpenFileDialog
    $dlg.Title = 'Select a default.xbe'
    $dlg.Filter = 'Xbox executable (*.xbe)|*.xbe|All files (*.*)|*.*'
    if ($dlg.ShowDialog($form) -ne [System.Windows.Forms.DialogResult]::OK) { return }
    try {
        Open-Xbe $dlg.FileName
    } catch {
        Clear-Game
        $lblGame.Text = 'Could not open the file.'
        Show-Message ('Could not open the file:' + "`r`n" + $_.Exception.Message) 'error'
    }
})

$btnApply.Add_Click({
    try {
        Save-Xbe
    } catch {
        Show-Message ('Saving failed:' + "`r`n" + $_.Exception.Message) 'error'
    }
})

Show-SupportedGames
[void]$form.ShowDialog()
