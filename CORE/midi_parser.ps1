function global:Parse-StudioMidiFile {
    param([string]$FilePath)

    $palette = if ($global:CurrentTheme -and $global:CurrentTheme.TrackColors -and $global:CurrentTheme.TrackColors.Count -gt 0) {
        $global:CurrentTheme.TrackColors
    } else {
        @(
            [System.Drawing.Color]::FromArgb(220, 50, 65),
            [System.Drawing.Color]::FromArgb(37, 99, 235),
            [System.Drawing.Color]::FromArgb(22, 138, 72),
            [System.Drawing.Color]::FromArgb(217, 119, 6),
            [System.Drawing.Color]::FromArgb(124, 58, 237),
            [System.Drawing.Color]::FromArgb(13, 148, 136)
        )
    }

    $bytes = [System.IO.File]::ReadAllBytes($FilePath)
    $script:pIdx = 0
    $script:ParsedBarOffset = 0.0

    $readU32 = {
        $p = $script:pIdx
        $v = ([uint32]$bytes[$p] -shl 24) -bor ([uint32]$bytes[$p+1] -shl 16) -bor ([uint32]$bytes[$p+2] -shl 8) -bor ([uint32]$bytes[$p+3])
        $script:pIdx += 4; return $v
    }
    $readU16 = {
        $p = $script:pIdx
        $v = ([int]$bytes[$p] -shl 8) -bor [int]$bytes[$p+1]
        $script:pIdx += 2; return $v
    }
    $readVar = {
        param($end)
        $val = 0
        while ($script:pIdx -lt $end) {
            $b = $bytes[$script:pIdx++]
            $val = ($val -shl 7) -bor ($b -band 0x7F)
            if (($b -band 0x80) -eq 0) { break }
        }
        return $val
    }

    if ((& $readU32) -ne 0x4D546864) { throw "Некорректный MIDI-файл (отсутствует заголовок MThd)" }
    $hdrLen    = & $readU32
    $null      = & $readU16
    $numTracks = & $readU16
    $division  = & $readU16
    if ($division -le 0) { $division = 480 }
    $script:pIdx = 8 + $hdrLen

    $tempoEvents = [System.Collections.Generic.List[object]]::new()
    $tempoEvents.Add([PSCustomObject]@{ Tick = 0L; UsPerQuarter = 500000.0 })
    $smpteOffsetSec = 0.0
    $rawTrackData = @()

    for ($t = 0; $t -lt $numTracks -and ($script:pIdx + 8) -le $bytes.Length; $t++) {
        $chunkId  = & $readU32
        $chunkLen = & $readU32
        $chunkEnd = [Math]::Min($bytes.Length, $script:pIdx + [int]$chunkLen)
        if ($chunkId -ne 0x4D54726B) { $script:pIdx = $chunkEnd; continue }

        $ticks = 0L; $runStatus = 0; $trName = ""
        $chanProg = @{}
        for ($c = 0; $c -lt 16; $c++) { $chanProg[$c] = 0 }
        $openNotes = @{}
        $groupedNotes = @{}

        while ($script:pIdx -lt $chunkEnd) {
            $delta = & $readVar $chunkEnd
            $ticks += $delta
            if ($script:pIdx -ge $chunkEnd) { break }

            $status = $bytes[$script:pIdx]
            if ($status -lt 0x80) { $status = $runStatus }
            else { $script:pIdx++; if ($status -lt 0xF0) { $runStatus = $status } }

            if ($status -eq 0xFF) {
                $meta = $bytes[$script:pIdx++]
                $len  = & $readVar $chunkEnd
                $p    = $script:pIdx
                if ($meta -eq 0x51 -and $len -eq 3 -and ($p + 3) -le $chunkEnd) {
                    $us = ([int]$bytes[$p] -shl 16) -bor ([int]$bytes[$p+1] -shl 8) -bor [int]$bytes[$p+2]
                    if ($us -gt 0) {
                        $tempoEvents.Add([PSCustomObject]@{ Tick = $ticks; UsPerQuarter = [double]$us })
                    }
                } elseif ($meta -eq 0x54 -and $len -eq 5 -and ($p + 5) -le $chunkEnd) {
                    $hr = $bytes[$p] -band 0x1F
                    $mn = $bytes[$p+1]; $sc = $bytes[$p+2]; $fr = $bytes[$p+3]; $ff = $bytes[$p+4]
                    $smpteOffsetSec = ($hr * 3600.0) + ($mn * 60.0) + $sc + ($fr / 30.0) + ($ff / 3000.0)
                } elseif ($meta -eq 0x03 -and ($p + $len) -le $chunkEnd) {
                    $trName = [System.Text.Encoding]::UTF8.GetString($bytes, $p, $len).Trim()
                } elseif ($meta -eq 0x06 -and ($p + $len) -le $chunkEnd) {
                    $markerTxt = [System.Text.Encoding]::UTF8.GetString($bytes, $p, $len).Trim()
                    if ($markerTxt -match '^muscriptor:bar_offset=([0-9.\-]+)') {
                        $script:ParsedBarOffset = [double]::Parse($Matches.Item(1), [System.Globalization.CultureInfo]::InvariantCulture)
                    }
                }
                $script:pIdx += $len
            } elseif ($status -eq 0xF0 -or $status -eq 0xF7) {
                $len = & $readVar $chunkEnd
                $script:pIdx += $len
            } else {
                $cmd = $status -band 0xF0
                $ch  = $status -band 0x0F
                if ($cmd -eq 0xC0) {
                    $chanProg[$ch] = [int]$bytes[$script:pIdx++]
                } elseif ($cmd -eq 0xD0) {
                    $null = $bytes[$script:pIdx++]
                } else {
                    $d1 = [int]$bytes[$script:pIdx++]
                    $d2 = [int]$bytes[$script:pIdx++]
                    $k  = "$ch`_$d1"
                    if ($cmd -eq 0x90 -and $d2 -gt 0) {
                        $openNotes[$k] = @{ StartTick = $ticks; Vel = $d2; Prog = $chanProg[$ch] }
                    } elseif ($cmd -eq 0x80 -or ($cmd -eq 0x90 -and $d2 -eq 0)) {
                        if ($openNotes.ContainsKey($k)) {
                            $sObj = $openNotes[$k]
                            $grpKey = if ($ch -eq 9) { "9_0" } else { "$ch`_$($sObj.Prog)" }
                            if (-not $groupedNotes.ContainsKey($grpKey)) {
                                $groupedNotes[$grpKey] = @{
                                    Channel = $ch
                                    Program = if ($ch -eq 9) { 0 } else { $sObj.Prog }
                                    Notes   = [System.Collections.Generic.List[object]]::new()
                                }
                            }
                            $groupedNotes[$grpKey].Notes.Add(@{
                                Pitch = $d1; StartTick = $sObj.StartTick
                                EndTick = [Math]::Max($sObj.StartTick + 1, $ticks); Vel = $sObj.Vel
                            })
                            $openNotes.Remove($k)
                        }
                    }
                }
            }
        }
        $script:pIdx = $chunkEnd

        foreach ($gk in ($groupedNotes.Keys | Sort-Object)) {
            $gObj = $groupedNotes[$gk]
            if ($gObj.Notes.Count -gt 0) {
                $rawTrackData += [PSCustomObject]@{
                    Name = $trName; Program = $gObj.Program; Channel = $gObj.Channel; RawNotes = $gObj.Notes
                }
            }
        }
    }

    $realZeroTempo = $tempoEvents | Where-Object { $_.Tick -eq 0 -and $_.UsPerQuarter -ne 500000.0 } | Select-Object -First 1
    if ($null -ne $realZeroTempo) {
        $tempoEvents = [System.Collections.Generic.List[object]]::new([object[]]@($tempoEvents | Where-Object { -not ($_.Tick -eq 0 -and $_.UsPerQuarter -eq 500000.0) }))
    }

    $sortedTempos  = @($tempoEvents | Sort-Object Tick)
    $tempoSegments = [System.Collections.Generic.List[object]]::new()
    $accSec = $smpteOffsetSec
    for ($i = 0; $i -lt $sortedTempos.Count; $i++) {
        $cur = $sortedTempos[$i]
        if ($i -gt 0) {
            $prev = $sortedTempos[$i - 1]
            $dt = $cur.Tick - $prev.Tick
            $accSec += ($dt * ($prev.UsPerQuarter / 1000000.0)) / $division
        }
        $tempoSegments.Add([PSCustomObject]@{
            StartTick  = $cur.Tick
            StartSec   = $accSec
            SecPerTick = ($cur.UsPerQuarter / 1000000.0) / $division
        })
    }

    $tickToSec = {
        param([long]$tk)
        $seg = $tempoSegments
        for ($s = $tempoSegments.Count - 1; $s -ge 0; $s--) {
            if ($tk -ge $tempoSegments[$s].StartTick) {
                $seg = $tempoSegments[$s]
                break
            }
        }
        return $seg.StartSec + (($tk - $seg.StartTick) * $seg.SecPerTick)
    }

    $parsedTracks = @()
    foreach ($rt in $rawTrackData) {
        $idx = $parsedTracks.Count
        $assignedCh = if ($rt.Channel -eq 9) { 9 } else {
            $c = $idx % 15
            if ($c -ge 9) { $c + 1 } else { $c }
        }

        $label = if ($rt.Name) { $rt.Name } elseif ($rt.Channel -eq 9) { "Ударные (Drums)" } else { "Дорожка $($idx + 1) (GM #$($rt.Program + 1))" }

        $notesList = foreach ($rn in $rt.RawNotes) {
            $sSec = & $tickToSec $rn.StartTick
            $eSec = & $tickToSec $rn.EndTick
            [PSCustomObject]@{
                Pitch    = $rn.Pitch
                StartSec = $sSec
                DurSec   = [Math]::Max(0.08, ($eSec - $sSec) + 0.065)
                Vel      = $rn.Vel
            }
        }

        $parsedTracks += [PSCustomObject]@{
            Index   = $idx; Name = $label; Program = $rt.Program;
            Color   = $palette[$idx % $palette.Count]; Enabled = $true; Notes = @($notesList)
            Channel = $assignedCh
        }
    }

    $maxDur = 4.0
    foreach ($tr in $parsedTracks) {
        foreach ($n in $tr.Notes) {
            if (($n.StartSec + $n.DurSec) -gt $maxDur) { $maxDur = $n.StartSec + $n.DurSec }
        }
    }

    $firstTempoObj = $sortedTempos | Select-Object -First 1
    $firstUs = if ($firstTempoObj -and $firstTempoObj.UsPerQuarter -gt 0) { $firstTempoObj.UsPerQuarter } else { 500000.0 }

    return [PSCustomObject]@{
        Tracks       = $parsedTracks
        Bpm          = [Math]::Round(60000000.0 / $firstUs)
        DurationSec  = $maxDur + 0.5
        BarOffsetSec = $script:ParsedBarOffset
    }
}
