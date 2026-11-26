Register-StudioPage -PageId "page4" -Builder {
    param($Container, $Theme, $Session)

    [WinMidiSequencer]::Init()


    $rootDir = if ($global:BaseDir) { $global:BaseDir } else { "C:\MuScriptor_Console" }
    $fsCfg   = Read-SingleIniSection -FilePath (Join-Path $rootDir "config\deps.ini") -TargetSection "FluidSynth"

    $fsBin = if ($fsCfg.BinDir)    { $fsCfg.BinDir.Trim() }    else { "C:\muscriptor-window\bin" }
    $fsSf  = if ($fsCfg.SoundFont) { $fsCfg.SoundFont.Trim() } else { "C:\muscriptor-window\public\soundfonts\MuseScore_General.sf3" }
    $fsGn  = if ($fsCfg.Gain)      { [double]$fsCfg.Gain }     else { 0.85 }

    [WinMidiSequencer]::ConfigureFluidSynth($fsBin, $fsSf, $fsGn)
    [WinMidiSequencer]::Init()

    if ($script:MainForm) {
        $script:MainForm.Text = "MuScriptor Studio — $([WinMidiSequencer]::ActiveEngineName)"
    }






    $script:P4 = @{
        Tracks             = @()
        FirstNoteRawSec = 0.0
        AutoSyncAudio = $false
        Bpm                = 120
        DurationSec        = 10.0
        MidiDurationSec    = 0.0
        AudioDurationSec   = 0.0
        IsPlaying          = $false
        CurrentSec         = 0.0
        SyncOffsetSec      = 0.0
        MixValue           = $(if ($null -ne $Session.MixSnapshot -and $null -ne $Session.MixSnapshot.MixValue) { [int]$Session.MixSnapshot.MixValue } elseif ($null -ne $Session.ResumeMix) { [int]$Session.ResumeMix } else { 50 })
        PanBalance         = $(if ($null -ne $Session.MixSnapshot -and $null -ne $Session.MixSnapshot.PanBalance) { [int]$Session.MixSnapshot.PanBalance } elseif ($null -ne $Session.ResumePan) { [int]$Session.ResumePan } else { 0 })
        SplitEars          = $(if ($null -ne $Session.MixSnapshot -and $null -ne $Session.MixSnapshot.SplitEars) { [bool]$Session.MixSnapshot.SplitEars } else { [bool]$Session.ResumeSplit })
        AudioVolPct        = 100
        MidiVolPct         = 100
        ViewMode           = "pianoroll"
        SheetTrack         = 0
        HasAudio           = $false
        PlayStartSw        = [System.Diagnostics.Stopwatch]::new()
        PlayOffset         = 0.0
        Canvas             = $null
        Toolbar            = $null
        TrackList          = $null
        PlayTimer          = $null
        SessionRef         = $Session
        PlayToggleCallback = $null
        StopCallback       = $null
        AutoAlignCallback  = $null
        SetSyncCallback    = $null
        UpdateTransportUi  = $null
    }


$script:P4.AutoAlignCallback = $runAutoAlignFn


    function script:Load-TracksIntoSequencer {
        param($Tracks)
        [WinMidiSequencer]::ClearNotes()
        [WinMidiSequencer]::ResetAllTrackParams()
        foreach ($tr in $Tracks) {
            [WinMidiSequencer]::SetTrackEnabled($tr.Index, $tr.Enabled)
            foreach ($n in $tr.Notes) {
                [WinMidiSequencer]::AddNote($tr.Index, $tr.Channel, $tr.Program, $n.Pitch, $n.Vel, $n.StartSec, ($n.StartSec + $n.DurSec))
            }
        }
    }




function script:Set-AutoIntroTrim {
        if ($script:P4) { $script:P4.CurtainSyncOffset = 0.0; $script:P4.SyncOffsetSec = 0.0 }; [WinMidiSequencer]::SyncOffsetSec = 0.0
    $minStart = [double]::PositiveInfinity
    $maxPitch = -1
    foreach ($tr in $script:P4.Tracks) {
        foreach ($n in $tr.Notes) {
            if ($n.StartSec -lt $minStart) { $minStart = [double]$n.StartSec }
            if ($n.Pitch -gt $maxPitch)    { $maxPitch = [int]$n.Pitch }
        }
    }
    $firstRaw = if ([double]::IsInfinity($minStart) -or $minStart -lt 0) { 0.0 } else { [Math]::Round($minStart, 3) }
    $script:P4.FirstNoteRawSec = $firstRaw
    $startPos = [Math]::Max(0.0, ($firstRaw + [double]$script:P4.SyncOffsetSec))
    $script:P4.CurrentSec = $startPos
    $script:P4.PlayOffset = $startPos
    $script:P4.ScrollSec  = 0.0

    if ($maxPitch -ge 0) {
        $script:P4.ScrollPitch = [Math]::Min(108.0, [double]($maxPitch + 2))
    }

    [WinMidiSequencer]::Seek($startPos)
    if ($script:P4.UpdateTransportUi) {
        $m0 = [int][Math]::Floor($startPos / 60); $s0 = [int]($startPos % 60)
        $tm0 = [int][Math]::Floor($script:P4.DurationSec / 60); $ts0 = [int]($script:P4.DurationSec % 60)
        & $script:P4.UpdateTransportUi $false ("{0}:{1:D2} / {2}:{3:D2}" -f $m0, $s0, $tm0, $ts0)
    }
}






    function script:Apply-StudioMixer {
        if ($script:P4 -and $script:P4.SessionRef) { $script:P4.SessionRef.ResumeMix = [int]$script:P4.MixValue; $script:P4.SessionRef.ResumePan = [int]$script:P4.PanBalance; $script:P4.SessionRef.ResumeSplit = [bool]$script:P4.SplitEars }
        $st = if ($global:StudioP4) { $global:StudioP4 } else { $script:P4 }; if ($null -eq $st) { return }
        $m  = [Math]::Max(0, [Math]::Min(100, $st.MixValue))
        if ($m -le 50) {
            $st.AudioVolPct = 100
            $st.MidiVolPct  = [int]([Math]::Round([Math]::Pow(($m / 50.0), 0.5) * 100))
        } else {
            $st.AudioVolPct = [int]([Math]::Round([Math]::Pow(((100 - $m) / 50.0), 0.5) * 100))
            $st.MidiVolPct  = 100
        }

        [WinMidiSequencer]::MidiVolPct    = $st.MidiVolPct
        [WinMidiSequencer]::PanBalance    = $st.PanBalance
        [WinMidiSequencer]::SplitEars     = $st.SplitEars
        [WinMidiSequencer]::SyncOffsetSec = $st.SyncOffsetSec

        $audioPan = if ($st.SplitEars) { -100 } else { $st.PanBalance }
        if ($st.HasAudio) {
            [WinAudioMci]::SetVolume($st.AudioVolPct, $audioPan)
        }
    }

    function script:Reset-StudioPlayback {
        $st = if ($global:StudioP4) { $global:StudioP4 } else { $script:P4 }; if ($null -eq $st) { return }
        $st.IsPlaying = $false
        if ($st.PlayTimer) { $st.PlayTimer.Stop() }
        $st.CurrentSec = 0.0
        $st.PlayOffset = 0.0
        [WinMidiSequencer]::Pause()
        [WinMidiSequencer]::Seek(0.0)
        if ($st.HasAudio) { [WinAudioMci]::Pause() }
        if ($st.UpdateTransportUi) { & $st.UpdateTransportUi $false "0:00 / 0:00" }
        if ($st.Canvas) { $st.Canvas.Invalidate() }
    }

    $togglePlayFn = {
        $st = if ($global:StudioP4) { $global:StudioP4 } else { $script:P4 }; if ($null -eq $st) { return }
        if ($st.Tracks.Count -eq 0) { return }
        if ($st.IsPlaying) {
            $st.IsPlaying = $false
            $st.PlayTimer.Stop()
            [WinMidiSequencer]::Pause()
            if ($st.HasAudio) { [WinAudioMci]::Pause() }
            if ($st.UpdateTransportUi) { & $st.UpdateTransportUi $false $null }
        } else {
            if ($st.CurrentSec -ge ($st.DurationSec - 0.2)) {
                $st.CurrentSec = 0.0
                $st.PlayOffset = 0.0
            }
            $st.IsPlaying = $true
            $st.PlayOffset = $st.CurrentSec
            $st.PlayStartSw.Restart()
            Apply-StudioMixer
            
            
            [WinMidiSequencer]::SetRate($st.PlaybackRate)
[WinMidiSequencer]::Play($st.CurrentSec)
if ($st.HasAudio) {
    [WinAudioMci]::PlayFrom($st.CurrentSec)
    [WinAudioMci]::SetSpeed($st.PlaybackRate)
    $aPan = if ($st.SplitEars) { -100 } else { $st.PanBalance }
    [WinAudioMci]::SetVolume($st.AudioVolPct, $aPan)
}

            
            

            $st.PlayTimer.Start()
            if ($st.UpdateTransportUi) { & $st.UpdateTransportUi $true $null }
        }
    }



    $runAutoAlignFn = {
        $st = if ($global:StudioP4) { $global:StudioP4 } else { $script:P4 }; if ($null -eq $st) { return }
        if ($st.Tracks.Count -eq 0 -or -not $st.HasAudio) {
            [System.Windows.Forms.MessageBox]::Show("Сначала загрузите оба файла: MIDI и Аудио.", "Автосинхронизация", "OK", "Information") | Out-Null
            return $false
        }

        $res = Invoke-StudioAutoSync -AudioPath $st.SessionRef.AudioPath -Tracks $st.Tracks
        if (-not $res.Ok) {
            if ($res.Reason -eq "MissingFfmpeg") {
                [System.Windows.Forms.MessageBox]::Show(
                    "Для автоматической синхронизации MP3/FLAC требуется ffmpeg.exe (положите его в папку $rootDir\ или в PATH).`n`nДля файлов .WAV автосинхронизация работает напрямую без ffmpeg.",
                    "Не найден ffmpeg.exe",
                    "OK",
                    "Warning"
                ) | Out-Null
            } else {
                [System.Windows.Forms.MessageBox]::Show("Не удалось проанализировать формат аудиофайла ($($res.Reason)).", "Автосинхронизация", "OK", "Warning") | Out-Null
            }
            return $false
        }

        if ($st.SetSyncCallback) {
            & $st.SetSyncCallback $res.OffsetSec
        } else {
            $st.SyncOffsetSec = $res.OffsetSec
            [WinMidiSequencer]::SyncOffsetSec = $res.OffsetSec
        }
        return $true
    }








    $script:P4.PlayToggleCallback = $togglePlayFn
    $script:P4.StopCallback       = { Reset-StudioPlayback }
    $script:P4.AutoAlignCallback  = $runAutoAlignFn

    $activeSnap = if ($null -ne $global:StudioMixSnapshot) { $global:StudioMixSnapshot } else { $Session.MixSnapshot }; if ($null -ne $activeSnap) { $script:P4.MixValue = [int]$activeSnap.MixValue; $script:P4.PanBalance = [int]$activeSnap.PanBalance; $script:P4.SplitEars = [bool]$activeSnap.SplitEars }; $toolbar = New-StudioPlayerToolbar -State $script:P4 -Callbacks @{
        PlaybackRate = 1.0
<#        
          OnSynthSwitched = {
            param([bool]$IsFluid)
            $newOff = if ($IsFluid) { 0.0 } else { -0.200 }
            $script:P4.SyncOffsetSec = $newOff
            [WinMidiSequencer]::SyncOffsetSec = $newOff
            if ($script:P4.SetSyncCallback) { & $script:P4.SetSyncCallback $newOff }
        }
#>
        
        
OnSpeedChanged = {
    param([double]$NewRate)
    $st = if ($global:StudioP4) { $global:StudioP4 } else { $script:P4 }; if ($null -eq $st) { return }
    if ($st.IsPlaying) {
        $st.PlayOffset = $st.CurrentSec
        $st.PlayStartSw.Restart()
    }
    [WinMidiSequencer]::SetRate($NewRate)
    if ($st.HasAudio) { [WinAudioMci]::SetSpeed($NewRate) }
}


        
        
        
        OnMixerChanged = { Apply-StudioMixer }
        OnViewChanged  = { $script:P4.Canvas.Invalidate() }
        OnHome = {
            Reset-StudioPlayback
            $script:P4.SessionRef.ResumePlaying = $false
            $script:P4.SessionRef.ResumeSec = 0.0; $script:P4.SessionRef.MixSnapshot = $null; $global:StudioMixSnapshot = $null; $global:StudioMixerState = $null; $global:StudioTrackScrollY = 0; $global:StudioActiveTrackIndex = -1
            Navigate-StudioPage -TargetId "page1"
        }
        OnPrint    = { Print-StudioSheet -State $script:P4 }
        
        
        OnOpenMidi = {
            $dlg = New-Object System.Windows.Forms.OpenFileDialog
            $dlg.Filter = "MIDI файлы (*.mid;*.midi;*.kar;*.rmi)|*.mid;*.midi;*.kar;*.rmi|Все файлы (*.*)|*.*"
            if ($dlg.ShowDialog() -eq "OK") {
                Reset-StudioPlayback
                # При открытии нового MIDI сбрасываем камеру в 0:00 и очищаем старое аудио (чтобы не накладывалось от прошлой песни)
                $script:P4.ScrollSec        = 0.0
                $script:P4.HasAudio         = $false
                $script:P4.AudioDurationSec = 0.0
                $script:P4.SessionRef.AudioPath = ""
                [WinAudioMci]::Close()
                & $script:P4.Toolbar.SetAudioText (T "BtnAudio")

                $parsed = Parse-StudioMidiFile -FilePath $dlg.FileName
                $script:P4.Tracks          = $parsed.Tracks
                $script:P4.Bpm             = $parsed.Bpm
                $script:P4.MidiDurationSec = $parsed.DurationSec
                $script:P4.DurationSec     = [Math]::Max(1.0, $script:P4.MidiDurationSec)
                $script:P4.SheetTrack      = 0
                $script:P4.SessionRef.MidiPath = $dlg.FileName; $script:P4.SessionRef.MixSnapshot = $null; $global:StudioMixSnapshot = $null; $global:StudioMixerState = $null; $global:StudioTrackScrollY = 0; $global:StudioActiveTrackIndex = -1; [WinMidiSequencer]::ActiveTrackIndex = -1

                Load-TracksIntoSequencer -Tracks $script:P4.Tracks
                $activeSnap = if ($null -ne $global:StudioMixSnapshot) { $global:StudioMixSnapshot } else { $Session.MixSnapshot }; if ($null -ne $activeSnap) {
            $snap = $activeSnap
            if ($null -ne $snap.ActiveTrackIndex) { [WinMidiSequencer]::ActiveTrackIndex = [int]$snap.ActiveTrackIndex }
            [WinMidiSequencer]::SetTrackParam(-1, "Vol",   [double]$snap.MasterVol)
            [WinMidiSequencer]::SetTrackParam(-1, "Speed", $(if ([double]$snap.MasterSpeed -gt 0) { [double]$snap.MasterSpeed } else { 100.0 }))
            [WinMidiSequencer]::SetTrackParam(-1, "Shift", [double]$snap.MasterShift)
            if ($null -ne $snap.MasterPan)        { [WinMidiSequencer]::SetTrackParam(-1, "Pan",        [double]$snap.MasterPan) }
            if ($null -ne $snap.MasterSustain)    { [WinMidiSequencer]::SetTrackParam(-1, "Sustain",    [double]$snap.MasterSustain) }
            if ($null -ne $snap.MasterBrightness) { [WinMidiSequencer]::SetTrackParam(-1, "Brightness", [double]$snap.MasterBrightness) }
            if ($null -ne $snap.MasterAttack)     { [WinMidiSequencer]::SetTrackParam(-1, "Attack",     [double]$snap.MasterAttack) }
            if ($null -ne $snap.MasterChorus)     { [WinMidiSequencer]::SetTrackParam(-1, "Chorus",     [double]$snap.MasterChorus) }
            if ($null -ne $snap.MasterVibrato)    { [WinMidiSequencer]::SetTrackParam(-1, "Vibrato",    [double]$snap.MasterVibrato) }
            $script:P4.SyncOffsetSec     = [double]$snap.SyncOffsetSec
            $script:P4.FirstNoteRawSec   = [double]$snap.FirstNoteRawSec
            $script:P4.CurtainSyncOffset = if ($null -ne $snap.CurtainSyncOffset) { [double]$snap.CurtainSyncOffset } else { 0.0 }
            $script:P4.MixValue          = [int]$snap.MixValue
            $script:P4.PanBalance        = [int]$snap.PanBalance
            $script:P4.SplitEars         = [bool]$snap.SplitEars
            [WinMidiSequencer]::SyncOffsetSec = [double]$snap.SyncOffsetSec
            if ($snap.Tracks) {
                foreach ($tsItem in $snap.Tracks) {
                    $tIdx = [int]$tsItem.Index
                    [WinMidiSequencer]::SetTrackEnabled($tIdx, [bool]$tsItem.Enabled)
                    foreach ($pKey in @("Vol","Speed","Shift","Pan","Sustain","Brightness","Attack","Chorus","Vibrato")) {
                        if ($null -ne $tsItem[$pKey]) { [WinMidiSequencer]::SetTrackParam($tIdx, $pKey, [double]$tsItem[$pKey]) }
                    }
                    foreach ($trObj in $script:P4.Tracks) {
                        if ([int]$trObj.Index -eq $tIdx) { $trObj.Enabled = [bool]$tsItem.Enabled; break }
                    }
                }
            }
        } else {
            [WinMidiSequencer]::ActiveTrackIndex = -1; $global:StudioTrackScrollY = 0; $global:StudioActiveTrackIndex = -1;
            Set-AutoIntroTrim; if ($script:P4) { $script:P4.CurtainSyncOffset = [double]$script:P4.SyncOffsetSec; $script:P4.HideGhostOrig = $true }
        }

                & $script:P4.TrackList.Refresh $script:P4.Tracks ([ref]$script:P4.SheetTrack)
        if ($script:P4.Toolbar -and $script:P4.Toolbar.SyncMixerUi) { & $script:P4.Toolbar.SyncMixerUi }
        Apply-StudioMixer
                $script:P4.Canvas.Invalidate()
            }
        }
        OnOpenAudio = {
            $dlg = New-Object System.Windows.Forms.OpenFileDialog
            $dlg.Filter = "Аудиофайлы (*.mp3;*.wav;*.flac;*.ogg)|*.mp3;*.wav;*.flac;*.ogg"
            if ($dlg.ShowDialog() -eq "OK") {
                [WinAudioMci]::Close()
                [WinAudioMci]::Open($dlg.FileName)
                $script:P4.HasAudio         = $true
                $script:P4.AudioDurationSec = [WinAudioMci]::GetLengthSec()
                $script:P4.DurationSec      = [Math]::Max($script:P4.MidiDurationSec, $script:P4.AudioDurationSec)
                $script:P4.SessionRef.AudioPath = $dlg.FileName
                & $script:P4.Toolbar.SetAudioText (T "BtnAudioLoaded")
                Apply-StudioMixer

                if ($script:P4.IsPlaying) {
                    $nowSec = $script:P4.PlayOffset + $script:P4.PlayStartSw.Elapsed.TotalSeconds
                    if ($nowSec -lt $script:P4.AudioDurationSec) {
                        [WinAudioMci]::PlayFrom($nowSec)
                        $aPan = if ($script:P4.SplitEars) { -100 } else { $script:P4.PanBalance }
                        [WinAudioMci]::SetVolume($script:P4.AudioVolPct, $aPan)
                    }
                }
                $script:P4.Canvas.Invalidate()
            }
        }

        
        
        
        
        
        
        
        
    }
    $script:P4.Toolbar = $toolbar

$global:StudioP4 = $script:P4
    $trackList = New-StudioTrackList -OnChanged {
        $script:P4.SyncOffsetSec = [WinMidiSequencer]::SyncOffsetSec
        $effDur = [WinMidiSequencer]::GetEffectiveDurationSec()
        $script:P4.DurationSec = [Math]::Max(1.0, [Math]::Max([double]$script:P4.AudioDurationSec, $effDur))
        if ($script:P4.RedrawCanvas) {
            & $script:P4.RedrawCanvas
        } elseif ($script:P4.Canvas) {
            $script:P4.Canvas.Invalidate($true)
        }
    }



    
    
    
    
    $script:P4.TrackList = $trackList










    $canvas = New-StudioPianoRoll -State $script:P4 -OnSeek {
        param([double]$NewSec)
        $st = if ($global:StudioP4) { $global:StudioP4 } else { $script:P4 }; if ($null -eq $st) { return }
        $st.CurrentSec = $NewSec
        $st.PlayOffset = $NewSec
        $st.PlayStartSw.Restart()
        [WinMidiSequencer]::Seek($NewSec)
        if ($st.HasAudio -and $st.IsPlaying) { [WinAudioMci]::PlayFrom($NewSec) }

        $m  = [int][Math]::Floor($NewSec / 60); $sec = [int]($NewSec % 60)
        $tm = [int][Math]::Floor($st.DurationSec / 60); $ts = [int]($st.DurationSec % 60)
        if ($st.UpdateTransportUi) { & $st.UpdateTransportUi $st.IsPlaying ("{0}:{1:D2} / {2}:{3:D2}" -f $m, $sec, $tm, $ts) }
        $st.Canvas.Invalidate()
    }
    $script:P4.Canvas = $canvas






    $onSeekHandler = {
        param([double]$TargetSec)
        $st = if ($global:StudioP4) { $global:StudioP4 } else { $script:P4 }; if ($null -eq $st) { return }
        $st.CurrentSec = [Math]::Max(0.0, [Math]::Min($st.DurationSec, $TargetSec))
        $st.PlayOffset = $st.CurrentSec
        $st.PlayStartSw.Restart()
        [WinMidiSequencer]::Seek($st.CurrentSec)
        if ($st.HasAudio -and $st.IsPlaying) {
            [WinAudioMci]::PlayFrom($st.CurrentSec)
            [WinAudioMci]::SetSpeed($st.PlaybackRate)
        }
        $st.Canvas.Invalidate($true)
    }
    $script:P4.SeekCallback = $onSeekHandler











    $Container.Controls.Clear()
    $Container.Controls.Add($canvas)
    $Container.Controls.Add($trackList.Control)
    $Container.Controls.Add($toolbar.Control)
    $canvas.BringToFront()

    $playTimer = New-Object System.Windows.Forms.Timer
    $playTimer.Interval = 33
    $script:P4.PlayTimer = $playTimer

    $playTimer.Add_Tick({
        $st = if ($global:StudioP4) { $global:StudioP4 } else { $script:P4 }; if ($null -eq $st) { return }
        if (-not $st.IsPlaying) { return }

        [WinMidiSequencer]::SyncOffsetSec = $st.SyncOffsetSec


        $swSec = $st.PlayOffset + ($st.PlayStartSw.Elapsed.TotalSeconds * $st.PlaybackRate)
        $nowSec = $swSec


        $nowSec = $swSec
        if ($st.HasAudio -and $swSec -gt 0.05 -and $swSec -lt ($st.AudioDurationSec - 0.15)) {
            $mciSec = [WinAudioMci]::GetPositionSec()
            if ($mciSec -gt 0.02 -and [Math]::Abs($mciSec - $swSec) -lt 1.5) {
                $nowSec = $mciSec
                [WinMidiSequencer]::SyncToAudio($mciSec)
            }
        }








        if ($nowSec -ge $st.DurationSec) {
            $st.IsPlaying  = $false
            $st.PlayTimer.Stop()
            $st.CurrentSec = $st.DurationSec
            $st.PlayOffset = $st.DurationSec
            [WinMidiSequencer]::Pause()
            if ($st.HasAudio) { [WinAudioMci]::Pause() }

            $tm = [int][Math]::Floor($st.DurationSec / 60); $ts = [int]($st.DurationSec % 60)
            if ($st.UpdateTransportUi) { & $st.UpdateTransportUi $false ("{0}:{1:D2} / {0}:{1:D2}" -f $tm, $ts) }
            $st.Canvas.Invalidate()
            return
        }

        $st.CurrentSec = $nowSec
        $m  = [int][Math]::Floor($nowSec / 60); $sec = [int]($nowSec % 60)
        $tm = [int][Math]::Floor($st.DurationSec / 60); $ts = [int]($st.DurationSec % 60)
        if ($st.UpdateTransportUi) { & $st.UpdateTransportUi $true ("{0}:{1:D2} / {2}:{3:D2}" -f $m, $sec, $tm, $ts) }
        $st.Canvas.Invalidate()
        
        
                if ($st.UpdateTransportUi) { & $st.UpdateTransportUi $true ("{0}:{1:D2} / {2}:{3:D2}" -f $m, $sec, $tm, $ts) }
        $st.Canvas.Invalidate()
    })

    if ($Session.MidiPath -and (Test-Path $Session.MidiPath)) {
                $parsed = Parse-StudioMidiFile -FilePath $Session.MidiPath
        $thSec4 = Read-SingleIniSection -FilePath (Join-Path $rootDir "config\themes.ini") -TargetSection $global:CurrentTheme.Id
        $gc4 = @{
            0 = Parse-IniRgb $thSec4.InstGroupDrums      ([System.Drawing.Color]::FromArgb(217, 119, 6))
            1 = Parse-IniRgb $thSec4.InstGroupGuitars    ([System.Drawing.Color]::FromArgb(37, 99, 235))
            2 = Parse-IniRgb $thSec4.InstGroupKeys       ([System.Drawing.Color]::FromArgb(124, 58, 237))
            3 = Parse-IniRgb $thSec4.InstGroupStrings    ([System.Drawing.Color]::FromArgb(219, 39, 119))
            4 = Parse-IniRgb $thSec4.InstGroupBrass      ([System.Drawing.Color]::FromArgb(220, 38, 38))
            5 = Parse-IniRgb $thSec4.InstGroupWoodwind   ([System.Drawing.Color]::FromArgb(13, 148, 136))
            6 = Parse-IniRgb $thSec4.InstGroupSynthVocal ([System.Drawing.Color]::FromArgb(22, 163, 74))
        }
        $getGrpInfo = {
            param($tr)
            $p = [int]$tr.Program; $nm = "$($tr.Name)".ToLower()
            if ([int]$tr.Channel -eq 9 -or $nm -match 'drum|timpani|perc|xyloph|vibraph|marimba') { return @(0, $p) }
            if (($p -ge 24 -and $p -le 39) -or $nm -match 'guitar|bass') { return @(1, $p) }
            if (($p -ge 0 -and $p -le 7) -or ($p -ge 16 -and $p -le 23) -or $nm -match 'piano|organ|harpsi|clav') { return @(2, $p) }
            if (($p -ge 40 -and $p -le 51) -or $nm -match 'violin|viola|cello|contrabass|harp|string') { return @(3, $p) }
            if (($p -ge 56 -and $p -le 63) -or $nm -match 'trumpet|trombone|tuba|horn|brass') { return @(4, $p) }
            if (($p -ge 64 -and $p -le 79) -or $nm -match 'sax|oboe|bassoon|clarinet|flute|piccolo|pipe') { return @(5, $p) }
            return @(6, $p)
        }
        $sortedTracks = @($parsed.Tracks | Sort-Object { (& $getGrpInfo $_)[0] }, { (& $getGrpInfo $_)[1] }, { [int]$_.Index })
        $grpBuckets = @{}
        foreach ($tr in $sortedTracks) {
            $gId = (& $getGrpInfo $tr)[0]
            if (-not $grpBuckets.ContainsKey($gId)) { $grpBuckets[$gId] = [System.Collections.Generic.List[object]]::new() }
            $grpBuckets[$gId].Add($tr)
        }
        foreach ($gId in $grpBuckets.Keys) {
            $list = $grpBuckets[$gId]; $cnt = $list.Count; $bc = $gc4[$gId]
            for ($k = 0; $k -lt $cnt; $k++) {
                $tNorm = if ($cnt -le 1) { 0.0 } else { ($k / [double]($cnt - 1)) - 0.5 }
                $d = [int][Math]::Round($tNorm * 144)
                $list[$k].Color = [System.Drawing.Color]::FromArgb(255,
                    [Math]::Max(18, [Math]::Min(245, ($bc.R + $d))),
                    [Math]::Max(18, [Math]::Min(245, ($bc.G + [int]($d * 0.55)))),
                    [Math]::Max(18, [Math]::Min(245, ($bc.B - [int]($d * 0.85)))))
            }
        }
        $script:P4.Tracks          = $sortedTracks
        $script:P4.Bpm             = $parsed.Bpm
        $script:P4.MidiDurationSec = $parsed.DurationSec
        $script:P4.DurationSec     = [Math]::Max($script:P4.MidiDurationSec, $script:P4.AudioDurationSec)
        $script:P4.SheetTrack      = 0
        Load-TracksIntoSequencer -Tracks $script:P4.Tracks
        $activeSnap = if ($null -ne $global:StudioMixSnapshot) { $global:StudioMixSnapshot } else { $Session.MixSnapshot }; if ($null -ne $activeSnap) {
            $snap = $activeSnap
            if ($null -ne $snap.ActiveTrackIndex) { [WinMidiSequencer]::ActiveTrackIndex = [int]$snap.ActiveTrackIndex }
            [WinMidiSequencer]::SetTrackParam(-1, "Vol",   [double]$snap.MasterVol)
            [WinMidiSequencer]::SetTrackParam(-1, "Speed", $(if ([double]$snap.MasterSpeed -gt 0) { [double]$snap.MasterSpeed } else { 100.0 }))
            [WinMidiSequencer]::SetTrackParam(-1, "Shift", [double]$snap.MasterShift)
            if ($null -ne $snap.MasterPan)        { [WinMidiSequencer]::SetTrackParam(-1, "Pan",        [double]$snap.MasterPan) }
            if ($null -ne $snap.MasterSustain)    { [WinMidiSequencer]::SetTrackParam(-1, "Sustain",    [double]$snap.MasterSustain) }
            if ($null -ne $snap.MasterBrightness) { [WinMidiSequencer]::SetTrackParam(-1, "Brightness", [double]$snap.MasterBrightness) }
            if ($null -ne $snap.MasterAttack)     { [WinMidiSequencer]::SetTrackParam(-1, "Attack",     [double]$snap.MasterAttack) }
            if ($null -ne $snap.MasterChorus)     { [WinMidiSequencer]::SetTrackParam(-1, "Chorus",     [double]$snap.MasterChorus) }
            if ($null -ne $snap.MasterVibrato)    { [WinMidiSequencer]::SetTrackParam(-1, "Vibrato",    [double]$snap.MasterVibrato) }
            $script:P4.SyncOffsetSec     = [double]$snap.SyncOffsetSec
            $script:P4.FirstNoteRawSec   = [double]$snap.FirstNoteRawSec
            $script:P4.CurtainSyncOffset = if ($null -ne $snap.CurtainSyncOffset) { [double]$snap.CurtainSyncOffset } else { 0.0 }
            $script:P4.MixValue          = [int]$snap.MixValue
            $script:P4.PanBalance        = [int]$snap.PanBalance
            $script:P4.SplitEars         = [bool]$snap.SplitEars
            [WinMidiSequencer]::SyncOffsetSec = [double]$snap.SyncOffsetSec
            if ($snap.Tracks) {
                foreach ($tsItem in $snap.Tracks) {
                    $tIdx = [int]$tsItem.Index
                    [WinMidiSequencer]::SetTrackEnabled($tIdx, [bool]$tsItem.Enabled)
                    foreach ($pKey in @("Vol","Speed","Shift","Pan","Sustain","Brightness","Attack","Chorus","Vibrato")) {
                        if ($null -ne $tsItem[$pKey]) { [WinMidiSequencer]::SetTrackParam($tIdx, $pKey, [double]$tsItem[$pKey]) }
                    }
                    foreach ($trObj in $script:P4.Tracks) {
                        if ([int]$trObj.Index -eq $tIdx) { $trObj.Enabled = [bool]$tsItem.Enabled; break }
                    }
                }
            }
        } else {
            [WinMidiSequencer]::ActiveTrackIndex = -1; $global:StudioTrackScrollY = 0; $global:StudioActiveTrackIndex = -1;
            Set-AutoIntroTrim; if ($script:P4) { $script:P4.CurtainSyncOffset = [double]$script:P4.SyncOffsetSec; $script:P4.HideGhostOrig = $true }
        }

        & $script:P4.TrackList.Refresh $script:P4.Tracks ([ref]$script:P4.SheetTrack)
        if ($script:P4.Toolbar -and $script:P4.Toolbar.SyncMixerUi) { & $script:P4.Toolbar.SyncMixerUi }
        Apply-StudioMixer
    }
    if ($Session.AudioPath -and (Test-Path $Session.AudioPath)) {
        [WinAudioMci]::Open($Session.AudioPath)
        $script:P4.HasAudio         = $true
        $script:P4.AudioDurationSec = [WinAudioMci]::GetLengthSec()
        $script:P4.DurationSec      = [Math]::Max($script:P4.MidiDurationSec, $script:P4.AudioDurationSec)
        & $script:P4.Toolbar.SetAudioText (T "BtnAudioLoaded")
        Apply-StudioMixer
    }

    if ($Session.ResumeSec -gt 0 -or $Session.ResumePlaying) {
        $script:P4.CurrentSec    = [double]$Session.ResumeSec
        $script:P4.PlayOffset    = $script:P4.CurrentSec
        
        
        
        $script:P4.SyncOffsetSec = if ($null -ne $Session.ResumeSync) { $Session.ResumeSync } else { 0.0 }
        if ($script:P4.SetSyncCallback) { & $script:P4.SetSyncCallback $script:P4.SyncOffsetSec }

        $m  = [int][Math]::Floor($script:P4.CurrentSec / 60); $sec = [int]($script:P4.CurrentSec % 60)
        $tm = [int][Math]::Floor($script:P4.DurationSec / 60); $ts = [int]($script:P4.DurationSec % 60)
        if ($script:P4.UpdateTransportUi) {
            & $script:P4.UpdateTransportUi $false ("{0}:{1:D2} / {2}:{3:D2}" -f $m, $sec, $tm, $ts)
        }
        if ($Session.ResumePlaying) {
            $Session.ResumePlaying = $false
            & $togglePlayFn
        }
    }



    $script:PageKeyHandler = {
        param($e)
        $st = if ($global:StudioP4) { $global:StudioP4 } else { $script:P4 }; if ($null -eq $st) { return }
        switch ($e.KeyCode) {
            "Space" { if ($st.PlayToggleCallback) { & $st.PlayToggleCallback }; $e.Handled = $true }
            "Home"  { if ($st.JumpStartCallback)  { & $st.JumpStartCallback };  $e.Handled = $true }
            "End"   { if ($st.JumpEndCallback)    { & $st.JumpEndCallback };    $e.Handled = $true }
            "F"     { if ($st.JumpCursorCallback) { & $st.JumpCursorCallback }; $e.Handled = $true }
            "Left"  {
                if ($st.ViewMode -eq "guitar" -and $st.SeekCallback) {
                    & $st.SeekCallback ([Math]::Max(0.0, ($st.CurrentSec - 2.0)))
                } elseif ($st.StepSyncCallback) {
                    & $st.StepSyncCallback -1
                }
                $e.Handled = $true
            }
            "Right" {
                if ($st.ViewMode -eq "guitar" -and $st.SeekCallback) {
                    & $st.SeekCallback ([Math]::Min($st.DurationSec, ($st.CurrentSec + 2.0)))
                } elseif ($st.StepSyncCallback) {
                    & $st.StepSyncCallback 1
                }
                $e.Handled = $true
            }
            "D0"    { if ($e.Control -and $st.ResetSyncCallback) { & $st.ResetSyncCallback; $e.Handled = $true } }
        }
    }









    $script:PageCleanup = {
        $st = if ($global:StudioP4) { $global:StudioP4 } else { $script:P4 }; if ($null -eq $st) { return }
                $trSnap = @()
        foreach ($tr in $st.Tracks) {
            $idx = [int]$tr.Index
            $trSnap += @{
                Index=$idx; Name=$tr.Name; Channel=$tr.Channel; Program=$tr.Program; Enabled=[bool]$tr.Enabled; NoteCount=$tr.Notes.Count
                Vol=[WinMidiSequencer]::GetTrackParam($idx,"Vol"); Speed=[WinMidiSequencer]::GetTrackParam($idx,"Speed"); Shift=[WinMidiSequencer]::GetTrackParam($idx,"Shift")
                Pan=[WinMidiSequencer]::GetTrackParam($idx,"Pan"); Sustain=[WinMidiSequencer]::GetTrackParam($idx,"Sustain"); Brightness=[WinMidiSequencer]::GetTrackParam($idx,"Brightness")
                Attack=[WinMidiSequencer]::GetTrackParam($idx,"Attack"); Chorus=[WinMidiSequencer]::GetTrackParam($idx,"Chorus"); Vibrato=[WinMidiSequencer]::GetTrackParam($idx,"Vibrato")
            }
        }
        if ($global:StudioActivePageId -ne "page1") { $global:StudioMixSnapshot = @{
            MidiPath=$st.SessionRef.MidiPath; Bpm=$st.Bpm; DurationSec=$st.DurationSec; MidiDurationSec=$st.MidiDurationSec; AudioDurationSec=$st.AudioDurationSec
            SyncOffsetSec=$st.SyncOffsetSec; FirstNoteRawSec=$st.FirstNoteRawSec; CurtainSyncOffset=$(if ($st.ContainsKey("CurtainSyncOffset")) { [double]$st.CurtainSyncOffset } else { 0.0 }); MixValue=$st.MixValue; PanBalance=$st.PanBalance
            SplitEars=$st.SplitEars; AudioVolPct=$st.AudioVolPct; MidiVolPct=$st.MidiVolPct; HasAudio=$st.HasAudio
            ActiveTrackIndex=[WinMidiSequencer]::ActiveTrackIndex; MasterVol=[WinMidiSequencer]::GetTrackParam(-1,"Vol"); MasterSpeed=[WinMidiSequencer]::GetTrackParam(-1,"Speed"); MasterShift=[WinMidiSequencer]::GetTrackParam(-1,"Shift"); MasterPan=[WinMidiSequencer]::GetTrackParam(-1,"Pan"); MasterSustain=[WinMidiSequencer]::GetTrackParam(-1,"Sustain"); MasterBrightness=[WinMidiSequencer]::GetTrackParam(-1,"Brightness"); MasterAttack=[WinMidiSequencer]::GetTrackParam(-1,"Attack"); MasterChorus=[WinMidiSequencer]::GetTrackParam(-1,"Chorus"); MasterVibrato=[WinMidiSequencer]::GetTrackParam(-1,"Vibrato")
            Tracks=$trSnap
        }; if ($st.SessionRef) { $st.SessionRef.MixSnapshot = $global:StudioMixSnapshot } }
        $st.SessionRef.ResumeSec     = $st.CurrentSec
        $st.SessionRef.ResumePlaying = $st.IsPlaying
        $st.SessionRef.ResumeMix     = $st.MixValue
        $st.SessionRef.ResumePan     = $st.PanBalance
        $st.SessionRef.ResumeSplit   = $st.SplitEars
        $st.SessionRef.ResumeSync    = $st.SyncOffsetSec

        if ($st.PlayTimer) { $st.PlayTimer.Stop(); $st.PlayTimer.Dispose() }
        [WinMidiSequencer]::Shutdown()
        [WinAudioMci]::Close()
    }
}

        
        
        
        
        
        
        
