# Pure synthesized signals: mono 8 kHz / 16-bit PCM, with short fades.
$audioDirectory = Join-Path $PSScriptRoot '..\assets\audio'
New-Item -ItemType Directory -Path $audioDirectory -Force | Out-Null

function Write-ToneWave($Name, $Seconds, $Notes) {
    $sampleRate = 8000
    $sampleCount = [int]($Seconds * $sampleRate)
    $stream = [IO.File]::Create((Join-Path $audioDirectory $Name))
    $writer = [IO.BinaryWriter]::new($stream)
    try {
        $writer.Write([Text.Encoding]::ASCII.GetBytes('RIFF'))
        $writer.Write([int](36 + $sampleCount * 2))
        $writer.Write([Text.Encoding]::ASCII.GetBytes('WAVEfmt '))
        $writer.Write([int]16)
        $writer.Write([int16]1)
        $writer.Write([int16]1)
        $writer.Write([int]$sampleRate)
        $writer.Write([int]($sampleRate * 2))
        $writer.Write([int16]2)
        $writer.Write([int16]16)
        $writer.Write([Text.Encoding]::ASCII.GetBytes('data'))
        $writer.Write([int]($sampleCount * 2))
        for ($i = 0; $i -lt $sampleCount; $i++) {
            $time = $i / $sampleRate
            $sample = 0.0
            foreach ($note in $Notes) {
                $localTime = $time - $note[0]
                if ($localTime -ge 0 -and $localTime -lt $note[1]) {
                    $fade = [Math]::Min(1.0, [Math]::Min($localTime, $note[1] - $localTime) / 0.008)
                    $amplitude = if ($note.Count -gt 3) { $note[3] } else { 0.50 }
                    # Bell-like attack, warm fundamental and a quiet upper harmonic.
                    $envelope = [Math]::Exp(-3.2 * $localTime / $note[1])
                    $fundamental = [Math]::Sin(2 * [Math]::PI * $note[2] * $localTime)
                    $harmonic = 0.18 * [Math]::Sin(2 * [Math]::PI * $note[2] * 2 * $localTime)
                    $sample += $amplitude * $fade * $envelope * ($fundamental + $harmonic)
                }
            }
            $sample = [Math]::Max(-0.95, [Math]::Min(0.95, $sample))
            $writer.Write([int16]($sample * 32767))
        }
    } finally { $writer.Dispose() }
}

Write-ToneWave 'pre_round.wav' 0.16 @(@(0, 0.13, 784, 0.56))
Write-ToneWave 'countdown.wav' 10 @(@(7, 0.13, 784, 0.56), @(8, 0.13, 784, 0.56), @(9, 0.13, 784, 0.56))
# A short rising launch riff, with a low accent instead of one long shrill beep.
Write-ToneWave 'round.wav' 0.75 @(@(0, 0.20, 196, 0.15), @(0, 0.17, 659, 0.50), @(0.18, 0.17, 880, 0.50), @(0.36, 0.36, 1318, 0.48))
Write-ToneWave 'finish.wav' 1.65 @(@(0, 0.22, 523, 0.50), @(0.24, 0.22, 659, 0.50), @(0.48, 0.22, 784, 0.50), @(0.74, 0.80, 1046, 0.34), @(0.74, 0.80, 659, 0.18), @(0.74, 0.80, 784, 0.18))
