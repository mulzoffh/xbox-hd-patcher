# Xbox HD Patcher (v4.1.1) by mulzoffh
# Adds or removes the HD / performance patches on original Xbox XBE files.
# Works on the original retail XBE or on an XBE saved by this patcher: the patches
# already in the file are detected and shown as ticked; untick to remove them.
# Each game is described by a file in the "games" folder next to this script.
# Extra window languages are files in the "lang" folder (English is built in).
# Requires Windows PowerShell 5.1 (built into Windows 10 and 11).

Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing
[System.Windows.Forms.Application]::EnableVisualStyles()

$ErrorActionPreference = 'Stop'

$root = $PSScriptRoot
if (-not $root) { $root = Split-Path -Parent $MyInvocation.MyCommand.Path }
$gamesDir = Join-Path $root 'games'
$langDir  = Join-Path $root 'lang'
$langFile = Join-Path $root 'language.txt'
$appTitle = 'Xbox HD Patcher v4.1.1 by mulzoffh'

# ---------------------------------------------------------------- languages

$STR_EN = @{
    file_label      = 'XBE:'
    browse          = 'Browse...'
    lang_label      = 'Language:'
    prompt          = 'Select a default.xbe: the original, or one saved by this patcher.'
    group           = 'Patches (ticked = in the saved file)'
    save_btn        = 'Save XBE...'
    supported       = 'Supported games (original retail XBE, or one saved by this patcher):'
    no_changes      = 'No changes yet.'
    changes         = 'Changes: '
    will_add        = '(will be added)'
    will_remove     = '(will be removed)'
    checking        = 'Checking...'
    old_title       = '{0}: older build'
    old_text        = "This file is {0}, an older build that this version cannot change.`r`n`r`nOpen the original default.xbe of {1} and patch it again."
    unknown_title   = 'Not recognised.'
    unknown_text    = 'This file (MD5 {0}) is not an original XBE of a supported game, and not one saved by this patcher.'
    original        = '{0}: original XBE'
    patched         = '{0}: patched ({1})'
    mismatch        = 'The result did not match the expected file, so nothing was saved.'
    got_md5         = 'Got MD5 '
    expected        = 'Expected '
    save_title      = 'Save the XBE'
    xbe_filter      = 'Xbox executable (*.xbe)|*.xbe'
    all_filter      = 'All files (*.*)|*.*'
    backup_note     = 'The previous file was backed up as {0}.'
    none_restored   = 'none (original XBE restored)'
    saved           = 'Saved {0}'
    patches_label   = 'Patches: '
    verified        = '(verified)'
    open_title      = 'Select a default.xbe'
    open_fail_title = 'Could not open the file.'
    open_fail       = 'Could not open the file:'
    save_fail       = 'Saving failed:'
    read_fail       = 'Could not read {0}:'
    no_games        = 'No game files were found in:'
}

$script:langs = [ordered]@{ en = @{ name = 'English'; s = $STR_EN } }
if (Test-Path -LiteralPath $langDir) {
    foreach ($file in (Get-ChildItem -LiteralPath $langDir -Filter '*.json' | Sort-Object Name)) {
        try {
            $j = Get-Content -LiteralPath $file.FullName -Raw -Encoding UTF8 | ConvertFrom-Json
            $s = @{}
            foreach ($p in $j.strings.PSObject.Properties) { $s[$p.Name] = [string]$p.Value }
            $script:langs[[string]$j.code] = @{ name = [string]$j.name; s = $s }
        } catch { }
    }
}

$script:lang = ''
try {
    if (Test-Path -LiteralPath $langFile) { $script:lang = ([string](Get-Content -LiteralPath $langFile -Raw)).Trim() }
} catch { }
if (-not $script:langs.Contains($script:lang)) {
    $ui = [System.Globalization.CultureInfo]::CurrentUICulture.TwoLetterISOLanguageName
    if ($script:langs.Contains($ui)) { $script:lang = $ui } else { $script:lang = 'en' }
}

# Text in the current language (English when a string is missing).
function T([string]$key) {
    $l = $script:langs[$script:lang]
    if ($null -ne $l -and $l.s.ContainsKey($key)) { return $l.s[$key] }
    return $STR_EN[$key]
}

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
            $script:games += (Get-Content -LiteralPath $file.FullName -Raw -Encoding UTF8 | ConvertFrom-Json)
        } catch {
            Show-Message (((T 'read_fail') -f $file.Name) + "`r`n" + $_.Exception.Message) 'warn'
        }
    }
}
if ($script:games.Count -eq 0) {
    Show-Message ((T 'no_games') + "`r`n" + $gamesDir) 'error'
    return
}

# Game texts in the current language (the game file's English text when there is no translation).
function Get-GameText($g) {
    if ($script:lang -ne 'en' -and $null -ne $g.text) { return $g.text.($script:lang) }
    return $null
}

function Get-OptLabel($g, [int]$i) {
    $opt = $g.options[$i]
    $t = Get-GameText $g
    if ($null -ne $t -and $null -ne $t.options.($opt.id) -and $t.options.($opt.id).label) { return [string]$t.options.($opt.id).label }
    return [string]$opt.label
}

function Get-OptInfo($g, [int]$i) {
    $opt = $g.options[$i]
    $t = Get-GameText $g
    if ($null -ne $t -and $null -ne $t.options.($opt.id) -and $t.options.($opt.id).info) { return [string]$t.options.($opt.id).info }
    return [string]$opt.info
}

function Get-MemoryLines($g) {
    $t = Get-GameText $g
    if ($null -ne $t -and $null -ne $t.memory) { return $t.memory }
    return $g.memory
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
$script:view   = @{ Kind = 'start' }

# ---------------------------------------------------------------- window

$form = New-Object System.Windows.Forms.Form
$form.Text = $appTitle
$form.ClientSize = New-Object System.Drawing.Size(660, 584)
$form.FormBorderStyle = [System.Windows.Forms.FormBorderStyle]::FixedSingle
$form.MaximizeBox = $false
$form.StartPosition = [System.Windows.Forms.FormStartPosition]::CenterScreen

$lblFile = New-Object System.Windows.Forms.Label
$lblFile.Location = New-Object System.Drawing.Point(12, 16)
$lblFile.AutoSize = $true
$form.Controls.Add($lblFile)

$txtFile = New-Object System.Windows.Forms.TextBox
$txtFile.Location = New-Object System.Drawing.Point(50, 12)
$txtFile.Size = New-Object System.Drawing.Size(298, 23)
$txtFile.ReadOnly = $true
$form.Controls.Add($txtFile)

$btnBrowse = New-Object System.Windows.Forms.Button
$btnBrowse.Location = New-Object System.Drawing.Point(354, 10)
$btnBrowse.Size = New-Object System.Drawing.Size(92, 26)
$form.Controls.Add($btnBrowse)

$lblLang = New-Object System.Windows.Forms.Label
$lblLang.Location = New-Object System.Drawing.Point(450, 12)
$lblLang.Size = New-Object System.Drawing.Size(66, 23)
$lblLang.TextAlign = [System.Drawing.ContentAlignment]::MiddleRight
$form.Controls.Add($lblLang)

$cmbLang = New-Object System.Windows.Forms.ComboBox
$cmbLang.DropDownStyle = [System.Windows.Forms.ComboBoxStyle]::DropDownList
$cmbLang.Location = New-Object System.Drawing.Point(520, 12)
$cmbLang.Size = New-Object System.Drawing.Size(128, 23)
$script:langCodes = @()
foreach ($code in $script:langs.Keys) {
    $script:langCodes += $code
    [void]$cmbLang.Items.Add($script:langs[$code].name)
}
$form.Controls.Add($cmbLang)

$lblGame = New-Object System.Windows.Forms.Label
$lblGame.Location = New-Object System.Drawing.Point(12, 46)
$lblGame.Size = New-Object System.Drawing.Size(636, 20)
$lblGame.Font = New-Object System.Drawing.Font('Segoe UI', 9, [System.Drawing.FontStyle]::Bold)
$form.Controls.Add($lblGame)

$grpOpts = New-Object System.Windows.Forms.GroupBox
$grpOpts.Location = New-Object System.Drawing.Point(12, 72)
$grpOpts.Size = New-Object System.Drawing.Size(636, 146)
$form.Controls.Add($grpOpts)

$txtInfo = New-Object System.Windows.Forms.TextBox
$txtInfo.Location = New-Object System.Drawing.Point(12, 228)
$txtInfo.Size = New-Object System.Drawing.Size(636, 300)
$txtInfo.Multiline = $true
$txtInfo.ReadOnly = $true
$txtInfo.ScrollBars = [System.Windows.Forms.ScrollBars]::Vertical
$txtInfo.Font = New-Object System.Drawing.Font('Consolas', 9)
$form.Controls.Add($txtInfo)

$btnApply = New-Object System.Windows.Forms.Button
$btnApply.Location = New-Object System.Drawing.Point(12, 540)
$btnApply.Size = New-Object System.Drawing.Size(160, 32)
$btnApply.Enabled = $false
$form.Controls.Add($btnApply)

$lblStatus = New-Object System.Windows.Forms.Label
$lblStatus.Location = New-Object System.Drawing.Point(184, 548)
$lblStatus.Size = New-Object System.Drawing.Size(464, 20)
$form.Controls.Add($lblStatus)

# ---------------------------------------------------------------- logic

function Get-SupportedText {
    $lines = @((T 'supported'), '')
    foreach ($g in $script:games) { $lines += ('  ' + $g.name) }
    return ($lines -join "`r`n")
}

function Update-Info {
    $st = $script:state
    if ($null -eq $st) { return }
    $g = $st.Game
    $lines = @($g.name, '')
    foreach ($m in (Get-MemoryLines $g)) { $lines += ('- ' + $m) }
    $lines += ''
    $changes = @()
    for ($i = 0; $i -lt $g.options.Count; $i++) {
        $lbl = Get-OptLabel $g $i
        $now = $script:boxes[$i].Checked
        $mark = '[ ]'
        if ($now) { $mark = '[x]' }
        $note = ''
        if ($now -and $st.Flags[$i] -eq 0) { $note = '   ' + (T 'will_add'); $changes += $lbl }
        if (-not $now -and $st.Flags[$i] -eq 1) { $note = '   ' + (T 'will_remove'); $changes += $lbl }
        $lines += ($mark + ' ' + $lbl + $note)
        $lines += ('    ' + (Get-OptInfo $g $i))
        $lines += ''
    }
    $txtInfo.Text = ($lines -join "`r`n")
    if ($changes.Count -eq 0) { $lblStatus.Text = (T 'no_changes') } else { $lblStatus.Text = ((T 'changes') + ($changes -join ', ')) }
}

# Redraw the game line, the checkbox labels and the text box for what is open, in the current language.
function Show-View {
    $v = $script:view
    switch ($v.Kind) {
        'start' {
            $lblGame.Text = (T 'prompt')
            $txtInfo.Text = Get-SupportedText
        }
        'old' {
            $lblGame.Text = ((T 'old_title') -f $v.Game.name)
            $txtInfo.Text = ((T 'old_text') -f $v.Build, $v.Game.name)
        }
        'unknown' {
            $lblGame.Text = (T 'unknown_title')
            $txtInfo.Text = (((T 'unknown_text') -f $v.Hash) + "`r`n`r`n" + (Get-SupportedText))
        }
        'game' {
            $st = $script:state
            $g = $st.Game
            $have = @()
            for ($i = 0; $i -lt $g.options.Count; $i++) {
                $script:boxes[$i].Text = (Get-OptLabel $g $i)
                if ($st.Flags[$i] -eq 1) { $have += (Get-OptLabel $g $i) }
            }
            if ($have.Count -eq 0) {
                $lblGame.Text = ((T 'original') -f $g.name)
            } else {
                $lblGame.Text = ((T 'patched') -f $g.name, ($have -join ', '))
            }
            Update-Info
        }
    }
}

function Set-Texts {
    $lblFile.Text = (T 'file_label')
    $btnBrowse.Text = (T 'browse')
    $lblLang.Text = (T 'lang_label')
    $grpOpts.Text = (T 'group')
    $btnApply.Text = (T 'save_btn')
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
    $lblGame.Text = (T 'checking')
    $form.Refresh()
    $bytes = [System.IO.File]::ReadAllBytes($path)
    $hash = Get-Md5Hex $bytes
    $st = Find-GameState $bytes $hash

    if ($null -eq $st) {
        foreach ($g in $script:games) {
            foreach ($p in $g.known_builds.PSObject.Properties) {
                if ($p.Name -eq $hash) {
                    $script:view = @{ Kind = 'old'; Game = $g; Build = [string]$p.Value }
                    Show-View
                    return
                }
            }
        }
        $script:view = @{ Kind = 'unknown'; Hash = $hash }
        Show-View
        return
    }

    $script:state = $st
    $g = $st.Game
    $isOriginal = $true
    for ($i = 0; $i -lt $g.options.Count; $i++) { if ($st.Flags[$i] -eq 1) { $isOriginal = $false } }

    $y = 24
    for ($i = 0; $i -lt $g.options.Count; $i++) {
        $opt = $g.options[$i]
        $cb = New-Object System.Windows.Forms.CheckBox
        if ($isOriginal) { $cb.Checked = [bool]$opt.default } else { $cb.Checked = ($st.Flags[$i] -eq 1) }
        $cb.AutoSize = $true
        $cb.Location = New-Object System.Drawing.Point(16, $y)
        $cb.Add_CheckedChanged({ Update-Info })
        $grpOpts.Controls.Add($cb)
        $script:boxes += $cb
        $y += 28
    }
    $btnApply.Enabled = $true
    $script:view = @{ Kind = 'game' }
    Show-View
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
        if ($script:boxes[$i].Checked) { $flags[$i] = 1; $key += '1'; $names += (Get-OptLabel $g $i) } else { $key += '0' }
    }

    $out = Build-Xbe $g $st.Base $flags
    $hash = Get-Md5Hex $out
    $expected = $g.combos.$key
    if ($hash -ne $expected) {
        Show-Message ((T 'mismatch') + "`r`n`r`n" + (T 'got_md5') + $hash + "`r`n" + (T 'expected') + $expected) 'error'
        return
    }

    $dlg = New-Object System.Windows.Forms.SaveFileDialog
    $dlg.Title = (T 'save_title')
    $dlg.Filter = (T 'xbe_filter')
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
            $note = "`r`n`r`n" + ((T 'backup_note') -f [System.IO.Path]::GetFileName($backup))
        }
    }
    [System.IO.File]::WriteAllBytes($dest, $out)

    $what = (T 'none_restored')
    if ($names.Count -gt 0) { $what = ($names -join ', ') }
    Show-Message (((T 'saved') -f $dest) + "`r`n`r`n" + (T 'patches_label') + $what + "`r`n" + 'MD5 ' + $hash + ' ' + (T 'verified') + $note) 'info'
    if ([System.IO.Path]::GetFullPath($dest) -eq [System.IO.Path]::GetFullPath($script:inPath)) {
        Open-Xbe $dest
    }
    $lblStatus.Text = ((T 'saved') -f [System.IO.Path]::GetFileName($dest))
}

# ---------------------------------------------------------------- events

$btnBrowse.Add_Click({
    $dlg = New-Object System.Windows.Forms.OpenFileDialog
    $dlg.Title = (T 'open_title')
    $dlg.Filter = ((T 'xbe_filter') + '|' + (T 'all_filter'))
    if ($dlg.ShowDialog($form) -ne [System.Windows.Forms.DialogResult]::OK) { return }
    try {
        Open-Xbe $dlg.FileName
    } catch {
        Clear-Game
        $script:view = @{ Kind = 'start' }
        Show-View
        $lblGame.Text = (T 'open_fail_title')
        Show-Message ((T 'open_fail') + "`r`n" + $_.Exception.Message) 'error'
    }
})

$btnApply.Add_Click({
    try {
        Save-Xbe
    } catch {
        Show-Message ((T 'save_fail') + "`r`n" + $_.Exception.Message) 'error'
    }
})

$cmbLang.Add_SelectedIndexChanged({
    $code = $script:langCodes[$cmbLang.SelectedIndex]
    if ($code -eq $script:lang) { return }
    $script:lang = $code
    try { [System.IO.File]::WriteAllText($langFile, $code) } catch { }
    Set-Texts
    Show-View
})

Set-Texts
$cmbLang.SelectedIndex = [array]::IndexOf($script:langCodes, $script:lang)
Show-View
[void]$form.ShowDialog()
