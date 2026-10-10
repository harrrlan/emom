param([Parameter(Mandatory = $true)][string]$AdbPath)

# Run against a debug build in an English-language emulator, on the idle timer.
# Changes only EMOM test settings and adds one workout; preserves existing history.
$ErrorActionPreference = 'Stop'

function Invoke-TestAdb([string[]]$AdbArguments) {
    $result = & $AdbPath -e @AdbArguments
    if ($LASTEXITCODE -ne 0) { throw "ADB failed: $($AdbArguments -join ' ')" }
    return $result
}

function Read-TestUi {
    Invoke-TestAdb @('shell', 'uiautomator', 'dump', '/sdcard/emom-native-test.xml') | Out-Null
    [xml]$ui = (Invoke-TestAdb @('shell', 'cat', '/sdcard/emom-native-test.xml')) -join "`n"
    return $ui
}

function Tap-TestNode($Node) {
    $coordinates = [regex]::Matches($Node.bounds, '\d+')
    $x = [int](($coordinates[0].Value -as [int]) + ($coordinates[2].Value -as [int])) / 2
    $y = [int](($coordinates[1].Value -as [int]) + ($coordinates[3].Value -as [int])) / 2
    Invoke-TestAdb @('shell', 'input', 'tap', [string][int]$x, [string][int]$y) | Out-Null
}

function Set-TestField([int]$Index, [string]$Value) {
    $ui = Read-TestUi
    $nodes = $ui.SelectNodes('//node[@class="android.widget.EditText"]')
    if ($nodes.Count -le $Index) { throw "Field $Index is not visible" }
    $node = $nodes[$Index]
    Tap-TestNode $node
    Invoke-TestAdb @('shell', 'input', 'keyevent', 'KEYCODE_MOVE_END') | Out-Null
    for ($i = 0; $i -lt $node.text.Length; $i++) {
        Invoke-TestAdb @('shell', 'input', 'keyevent', 'KEYCODE_DEL') | Out-Null
    }
    Invoke-TestAdb @('shell', 'input', 'text', $Value) | Out-Null
    Invoke-TestAdb @('shell', 'input', 'keyevent', 'KEYCODE_ENTER') | Out-Null
}

function Read-TestHistory {
    [xml]$preferences = (Invoke-TestAdb @('shell', 'run-as', 'com.harlan.emom', 'cat',
        'shared_prefs/FlutterSharedPreferences.xml')) -join "`n"
    $node = $preferences.SelectSingleNode('/map/string[@name="flutter.workout_history"]')
    if ($null -eq $node) { return @() }
    $value = $node.InnerText
    return @($value.Substring($value.IndexOf('!') + 1) | ConvertFrom-Json)
}

$before = @(Read-TestHistory)
Set-TestField 0 '30'
Set-TestField 1 '2'
$ui = Read-TestUi
$start = $ui.SelectSingleNode('//node[@content-desc="START"]')
if ($null -eq $start) { throw 'Start button is not visible' }
Tap-TestNode $start
Start-Sleep -Seconds 11

# The first interval is running; alter it and the following intervals without pause.
Set-TestField 2 '6'
Set-TestField 0 '15'
$ui = Read-TestUi
$extend = $ui.SelectSingleNode('//node[@content-desc="+10 rounds"]')
if ($null -eq $extend) { throw 'Live extension button is not visible' }
Tap-TestNode $extend
Set-TestField 1 '3'
Invoke-TestAdb @('shell', 'input', 'keyevent', 'KEYCODE_SLEEP') | Out-Null
Write-Output 'Live edits applied. Device locked; waiting for native completion.'

$deadline = [DateTime]::UtcNow.AddSeconds(100)
do {
    Start-Sleep -Seconds 5
    $services = (Invoke-TestAdb @('shell', 'dumpsys', 'activity', 'services', 'com.harlan.emom')) -join "`n"
    if ($services -notmatch 'WorkoutAudioService') { break }
} while ([DateTime]::UtcNow -lt $deadline)
if ($services -match 'WorkoutAudioService') { throw 'Native workout did not finish while locked' }
# Flutter may be suspended while locked; synchronize its log once visible again.
Invoke-TestAdb @('shell', 'input', 'keyevent', 'KEYCODE_WAKEUP') | Out-Null
Invoke-TestAdb @('shell', 'wm', 'dismiss-keyguard') | Out-Null
$saveDeadline = [DateTime]::UtcNow.AddSeconds(20)
do {
    Start-Sleep -Seconds 1
    $after = @(Read-TestHistory)
    if ($after.Count -gt $before.Count) { break }
} while ([DateTime]::UtcNow -lt $saveDeadline)
if ($after.Count -le $before.Count) { throw 'Workout was not logged after unlock' }

$log = $after[0] | ConvertFrom-Json
if ($log.completedRounds -ne 3 -or $log.roundDetails.Count -ne 3) { throw 'Wrong round count' }
if (($log.roundDetails.durationSeconds -join ',') -ne '30,15,15') { throw 'Interval timing was rewritten' }
if ($log.roundDetails[0].movements[0].reps -ne 6 -or $log.roundDetails[2].movements[0].reps -ne 6) {
    throw 'Repetition update was not captured per round'
}
for ($i = 0; $i -lt $before.Count; $i++) {
    if ($before[$i] -cne $after[$i + 1]) { throw 'An existing history entry was changed' }
}
Write-Output "PASS: 3 rounds; intervals 30,15,15 seconds; 6 reps in pull-up rounds; all earlier JSON entries unchanged."
Invoke-TestAdb @('shell', 'input', 'keyevent', 'KEYCODE_WAKEUP') | Out-Null
Invoke-TestAdb @('shell', 'wm', 'dismiss-keyguard') | Out-Null
