if (-not ([System.Management.Automation.PSTypeName]'StudioChordBufferV3').Type) {
Add-Type -TypeDefinition @"
using System;
using System.Collections.Generic;

public class ChordTimelineResult {
    public string[] ExactList;
    public string[] StrumList;
    public string DetectedKey;
}

public class StudioChordBufferV3 {
    private static readonly string[] NoteNames = new string[] { "C", "C#", "D", "Eb", "E", "F", "F#", "G", "Ab", "A", "Bb", "B" };

    // Классические профили Крумхансла-Шмуклера для определения мажора и минора
    private static readonly double[] MajProfile = new double[] { 6.35, 2.23, 3.48, 2.33, 4.38, 4.09, 2.52, 5.19, 2.39, 3.66, 2.29, 2.88 };
    private static readonly double[] MinProfile = new double[] { 6.33, 2.68, 3.52, 5.38, 2.60, 3.53, 2.54, 4.75, 3.98, 2.69, 3.34, 3.17 };

    public static string DetectGlobalKey(int[] pitches, int[] vels, double[] starts, double[] ends, int[] roles) {
        if (pitches == null || pitches.Length == 0) return "—";
        double[] chroma = new double[] { 0,0,0,0,0,0,0,0,0,0,0,0 };

        for (int i = 0; i < pitches.Length; i++) {
            int pc = ((pitches[i] % 12) + 12) % 12;
            double dur = Math.Max(0.05, Math.Min(4.0, ends[i] - starts[i]));
            double roleW = (roles[i] == 1) ? 2.2 : ((roles[i] == 2) ? 2.5 : 0.8);
            // Басовые ноты (ниже C3 = 48) дают дополнительный вес тонике
            double pitchW = (pitches[i] < 48) ? 1.6 : 1.0;
            chroma[pc] += dur * (vels[i] / 127.0) * roleW * pitchW;
        }

        string bestKey = "C";
        double bestCorr = -999999.0;

        for (int root = 0; root < 12; root++) {
            double scoreMaj = 0.0, scoreMin = 0.0;
            for (int k = 0; k < 12; k++) {
                double cVal = chroma[(root + k) % 12];
                scoreMaj += cVal * MajProfile[k];
                scoreMin += cVal * MinProfile[k];
            }
            if (scoreMaj > bestCorr) { bestCorr = scoreMaj; bestKey = NoteNames[root]; }
            if (scoreMin > bestCorr) { bestCorr = scoreMin; bestKey = NoteNames[root] + "m"; }
        }
        return bestKey;
    }

    private static bool[] BuildKeyMask(string keyName) {
        bool[] mask = new bool[] { false,false,false,false,false,false,false,false,false,false,false,false };
        if (string.IsNullOrEmpty(keyName) || keyName == "—") return null;
        bool isMinor = keyName.EndsWith("m");
        string rootStr = isMinor ? keyName.Substring(0, keyName.Length - 1) : keyName;
        int root = Array.IndexOf(NoteNames, rootStr);
        if (root < 0) return null;

        int[] intervals = isMinor ? new int[] { 0, 2, 3, 5, 7, 8, 10 } : new int[] { 0, 2, 4, 5, 7, 9, 11 };
        for (int i = 0; i < intervals.Length; i++) {
            mask[(root + intervals[i]) % 12] = true;
        }
        return mask;
    }

    private static string DetectBestInWeights(double[] pcWeights, double[] bassWeights, bool[] inKeyMask) {
        string bestName = "";
        double bestScore = -1.0;

        for (int root = 0; root < 12; root++) {
            if (pcWeights[root] <= 0.01) continue;
            string rName = NoteNames[root];
            int maj3  = (root + 4) % 12;
            int min3  = (root + 3) % 12;
            int perf5 = (root + 7) % 12;
            int dom7  = (root + 10) % 12;

            double vRoot = pcWeights[root] + (bassWeights != null ? bassWeights[root] * 2.8 : 0.0);
            double vMaj  = pcWeights[maj3] > 0.01 ? pcWeights[maj3] * 1.9 : -35.0;
            double vMin  = pcWeights[min3] > 0.01 ? pcWeights[min3] * 1.9 : -35.0;
            double v5    = pcWeights[perf5] * 1.25;

            // Аккорды, чьи звуки лежат в общей тональности песни, получают уверенный приоритет
            double keyMultMaj = (inKeyMask != null && inKeyMask[root] && inKeyMask[maj3] && inKeyMask[perf5]) ? 1.45 : 0.78;
            double keyMultMin = (inKeyMask != null && inKeyMask[root] && inKeyMask[min3] && inKeyMask[perf5]) ? 1.45 : 0.78;

            double scMaj = ((vRoot * 2.1) + vMaj + v5) * keyMultMaj;
            if (scMaj > bestScore) { bestScore = scMaj; bestName = rName; }

            double scMin = ((vRoot * 2.1) + vMin + v5) * keyMultMin;
            if (scMin > bestScore) { bestScore = scMin; bestName = rName + "m"; }

            if (pcWeights[maj3] > 0.01 && pcWeights[dom7] > 0.01) {
                double sc7 = (scMaj + pcWeights[dom7] * 1.05) * (inKeyMask != null && inKeyMask[root] ? 1.25 : 0.85);
                if (sc7 > bestScore) { bestScore = sc7; bestName = rName + "7"; }
            }
        }
        if (bestName == "") {
            double maxW = 0.0;
            for (int k = 0; k < 12; k++) {
                if (pcWeights[k] > maxW) { maxW = pcWeights[k]; bestName = NoteNames[k]; }
            }
        }
        return bestName;
    }

    public static ChordTimelineResult BuildAll(int[] pitches, int[] vels, double[] starts, double[] ends, int[] roles, double durationSec, double stepSec) {
        string globalKey = DetectGlobalKey(pitches, vels, starts, ends, roles);
        bool[] keyMask   = BuildKeyMask(globalKey);

        int slots = Math.Max(1, (int)Math.Ceiling((durationSec + 2.0) / stepSec) + 2);
        string[] exact = new string[slots];
        int count = pitches.Length;

        double[] pcWeights   = new double[] { 0,0,0,0,0,0,0,0,0,0,0,0 };
        double[] bassWeights = new double[] { 0,0,0,0,0,0,0,0,0,0,0,0 };

        // Проверяем, есть ли в миксе гитарная дорожка (role == 1)
        bool hasGuitarTrack = false;
        for (int i = 0; i < count; i++) {
            if (roles[i] == 1) { hasGuitarTrack = true; break; }
        }

        for (int s = 0; s < slots; s++) {
            double t = s * stepSec;
            Array.Clear(pcWeights, 0, 12);
            Array.Clear(bassWeights, 0, 12);
            bool any = false;

            // Широкое окно +-0.22 сек собирает гитарные переборы и бой в единый аккорд
            for (int i = 0; i < count; i++) {
                if (t >= starts[i] - 0.12 && t <= ends[i] + 0.14) {
                    int pc = ((pitches[i] % 12) + 12) % 12;
                    int r  = roles[i];

                    // Приоритет ролей: Гитара (1) -> x3.2, Бас (2) -> x2.2, Вокал/прочее (0) -> x0.55 (если есть гитара)
                    double mult = 1.0;
                    if (r == 1) mult = 3.2;
                    else if (r == 2) mult = 2.2;
                    else if (hasGuitarTrack) mult = 0.55;

                    double w = vels[i] * mult;
                    pcWeights[pc] += w;
                    if (r == 2 || pitches[i] < 50) {
                        bassWeights[pc] += w;
                    }
                    any = true;
                }
            }
            exact[s] = any ? DetectBestInWeights(pcWeights, bassWeights, keyMask) : "—";
        }

        // Режим «Бой»: сглаживаем короткие проходящие ноты (< 0.5 сек)
        string[] strum = new string[slots];
        bool[] isStable = new bool[slots];

        int idx = 0;
        while (idx < slots) {
            string cur = exact[idx];
            int runEnd = idx + 1;
            while (runEnd < slots && exact[runEnd] == cur) runEnd++;
            if (cur == "—" || (runEnd - idx) >= 5) {
                for (int k = idx; k < runEnd; k++) isStable[k] = true;
            }
            idx = runEnd;
        }

        string currentHeld = "—";
        for (int s = 0; s < slots; s++) {
            if (isStable[s] && exact[s] != "—") { currentHeld = exact[s]; break; }
        }

        for (int s = 0; s < slots; s++) {
            string val = exact[s];
            if (val == "—") {
                strum[s] = "—";
            } else if (isStable[s]) {
                currentHeld = val;
                strum[s] = currentHeld;
            } else {
                strum[s] = currentHeld;
            }
        }

        return new ChordTimelineResult {
            ExactList   = exact,
            StrumList   = strum,
            DetectedKey = globalKey
        };
    }
}
"@
}









if (-not ([System.Management.Automation.PSTypeName]'StudioTabBufferV2').Type) {
Add-Type -TypeDefinition @"
using System;
using System.Collections.Generic;

public class TabNoteItemV2 {
    public double StartSec;
    public int StringIdx;
    public int Fret;
    public int TrackIdx;
}

public class StudioTabBufferV2 {
    private static readonly int[] OpenMidi = new int[] { 40, 45, 50, 55, 59, 64 };

    public static TabNoteItemV2[] BuildTabs(
        int[] trackIndices, int[] pitches, int[] vels, double[] starts,
        string[] chordTimeline, double stepSec, Dictionary<string, int[]> chordShapes
    ) {
        int total = pitches.Length;
        var result = new List<TabNoteItemV2>(total);
        if (total == 0) return result.ToArray();

        var byTrack = new Dictionary<int, List<int>>();
        for (int i = 0; i < total; i++) {
            int tr = trackIndices[i];
            if (!byTrack.ContainsKey(tr)) byTrack[tr] = new List<int>();
            byTrack[tr].Add(i);
        }

        foreach (var kvp in byTrack) {
            int trIdx = kvp.Key;
            List<int> indices = kvp.Value;
            indices.Sort((a, b) => {
                int cmp = starts[a].CompareTo(starts[b]);
                return cmp != 0 ? cmp : pitches[b].CompareTo(pitches[a]);
            });

            double handFret = 2.0;
            int idx = 0;
            int nCount = indices.Count;

            while (idx < nCount) {
                var cluster = new List<int>();
                int first = indices[idx];
                cluster.Add(first);
                double t0 = starts[first];
                idx++;
                while (idx < nCount && (starts[indices[idx]] - t0) <= 0.035) {
                    cluster.Add(indices[idx]);
                    idx++;
                }

                int[] activeShape = null;
                if (chordTimeline != null && chordTimeline.Length > 0 && chordShapes != null) {
                    int slot = Math.Max(0, Math.Min(chordTimeline.Length - 1, (int)Math.Floor(t0 / stepSec)));
                    string cName = chordTimeline[slot];
                    if (!string.IsNullOrEmpty(cName) && chordShapes.ContainsKey(cName)) {
                        activeShape = chordShapes[cName];
                    }
                }

                bool[] usedStrings = new bool[] { false, false, false, false, false, false };


                for (int c = 0; c < cluster.Count; c++) {
                    int ni = cluster[c];
                    int rawPitch = pitches[ni];
                    int targetPc = ((rawPitch % 12) + 12) % 12;

                    int bestStr = -1;
                    int bestFret = 99;

                    if (activeShape != null) {
                        int bestPitchDiff = 999;
                        for (int s = 0; s < 6; s++) {
                            if (usedStrings[s]) continue;
                            int shapeFret = activeShape[s];
                            if (shapeFret < 0) continue;

                            int strPitch = OpenMidi[s] + shapeFret;
                            if ((strPitch % 12) == targetPc) {
                                int diff = Math.Abs(strPitch - rawPitch);
                                if (diff < bestPitchDiff) {
                                    bestPitchDiff = diff;
                                    bestStr = s;
                                    bestFret = shapeFret;
                                }
                            }
                        }
                    }

                    if (bestStr < 0) {
                        int p = rawPitch;
                        while (p < 40) p += 12;
                        while (p > 83) p -= 12;

                        double anchorFret = handFret;
                        if (activeShape != null) {
                            int sumF = 0, cntF = 0;
                            for (int s = 0; s < 6; s++) {
                                if (activeShape[s] > 0) { sumF += activeShape[s]; cntF++; }
                            }
                            anchorFret = (cntF > 0) ? ((double)sumF / cntF) : 1.5;
                        }

                        double bestCost = 9999.0;
                        for (int s = 0; s < 6; s++) {
                            if (usedStrings[s]) continue;
                            int fret = p - OpenMidi[s];
                            if (fret >= 0 && fret <= 17) {
                                double dist = (fret == 0) ? 0.5 : Math.Abs(fret - anchorFret);
                                double cost = (dist * 2.5) + (fret * 0.2);
                                if (cost < bestCost) {
                                    bestCost = cost;
                                    bestFret = fret;
                                    bestStr = s;
                                }
                            }
                        }
                    }

                    if (bestStr >= 0) {
                        usedStrings[bestStr] = true;
                        if (bestFret > 0) handFret = (handFret * 0.6) + (bestFret * 0.4);
                        result.Add(new TabNoteItemV2 {
                            StartSec  = starts[ni],
                            StringIdx = bestStr,
                            Fret      = bestFret,
                            TrackIdx  = trIdx
                        });
                    }
                }
            }
        }

        result.Sort((a, b) => a.StartSec.CompareTo(b.StartSec));
        return result.ToArray();
    }
}
"@
}






$script:GuitarChordShapes = @{
    "C"    = @(-1, 3, 2, 0, 1, 0); "Cm"  = @(-1, 3, 5, 5, 4, 3); "C7"  = @(-1, 3, 2, 3, 1, 0); "C#m" = @(-1, 4, 6, 6, 5, 4)
    "D"    = @(-1, -1, 0, 2, 3, 2); "Dm" = @(-1, -1, 0, 2, 3, 1); "D7"  = @(-1, -1, 0, 2, 1, 2); "Eb"  = @(-1, -1, 1, 3, 4, 3)
    "E"    = @(0, 2, 2, 1, 0, 0);  "Em"  = @(0, 2, 2, 0, 0, 0);  "E7"  = @(0, 2, 0, 1, 0, 0);  "F"   = @(1, 3, 3, 2, 1, 1)
    "Fm"   = @(1, 3, 3, 1, 1, 1);  "F#m" = @(2, 4, 4, 2, 2, 2);  "G"   = @(3, 2, 0, 0, 0, 3);  "Gm"  = @(3, 5, 5, 3, 3, 3)
    "G7"   = @(3, 2, 0, 0, 0, 1);  "Ab"  = @(4, 6, 6, 5, 4, 4);  "A"   = @(-1, 0, 2, 2, 2, 0); "Am"  = @(-1, 0, 2, 2, 1, 0)
    "A7"   = @(-1, 0, 2, 0, 2, 0); "Bb"  = @(-1, 1, 3, 3, 3, 1); "Bbm" = @(-1, 1, 3, 3, 2, 1); "B"   = @(-1, 2, 4, 4, 4, 2)
    "Bm"   = @(-1, 2, 4, 4, 3, 2); "B7"  = @(-1, 2, 1, 2, 0, 2)
}

$script:ChordBuffer = @{ Key = ""; StepSec = 0.1; Timeline = @() }

function global:Rebuild-StudioChordBuffer {
    param($State, [bool]$StrumMode)
    $listP = New-Object System.Collections.Generic.List[int]
    $listV = New-Object System.Collections.Generic.List[int]
    $listS = New-Object System.Collections.Generic.List[double]
    $listE = New-Object System.Collections.Generic.List[double]

    foreach ($tr in $State.Tracks) {
        if (-not $tr.Enabled -or $tr.Channel -eq 9) { continue }
        foreach ($n in $tr.Notes) {
            $listP.Add([int]$n.Pitch)
            $listV.Add([int]$n.Vel)
            $listS.Add([double]$n.StartSec)
            $listE.Add([double]($n.StartSec + $n.DurSec))
        }
    }

    $script:ChordBuffer.Timeline = [StudioChordBuffer]::BuildTimeline(
        $listP.ToArray(), $listV.ToArray(), $listS.ToArray(), $listE.ToArray(),
        [double]$State.DurationSec, $script:ChordBuffer.StepSec, $StrumMode
    )
}

$script:TabBuffer = @{
    Key   = ""
    Items = $null
}


function global:Get-BufferedTabItems {
    param($State)
    # Убеждаемся, что буфер аккордов уже построен
    $null = Get-BufferedChordAtSec -State $State -TimeSec $State.CurrentSec

    $isStrum = [bool]$State.GuitarStrumMode
    $mask = ""
    foreach ($tr in $State.Tracks) { $mask += $(if ($tr.Enabled) { "1" } else { "0" }) }
    $curKey = "$($State.Tracks.Count)|$($State.DurationSec)|$mask|$isStrum"

    if ($script:TabBuffer.Key -ne $curKey -or $null -eq $script:TabBuffer.Items) {
        $script:TabBuffer.Key   = $curKey
        $script:TabBuffer.Items = $null

        $listTr = New-Object System.Collections.Generic.List[int]
        $listP  = New-Object System.Collections.Generic.List[int]
        $listV  = New-Object System.Collections.Generic.List[int]
        $listS  = New-Object System.Collections.Generic.List[double]

        foreach ($tr in $State.Tracks) {
            if (-not $tr.Enabled -or $tr.Channel -eq 9) { continue }
            $tIdx = [int]$tr.Index
            foreach ($n in $tr.Notes) {
                $listTr.Add($tIdx)
                $listP.Add([int]$n.Pitch)
                $listV.Add([int]$n.Vel)
                $listS.Add([double]$n.StartSec)
            }
        }

        # Конвертируем словарь аппликатур в строго типизированный C# Dictionary<string, int[]>
        $csShapes = New-Object "System.Collections.Generic.Dictionary[string, int[]]"
        foreach ($k in $script:GuitarChordShapes.Keys) {
            $arr = [int[]]$script:GuitarChordShapes.Get_Item($k)
            $csShapes.Add([string]$k, $arr)
        }

        $activeTimeline = if ($isStrum) { $script:ChordBuffer.StrumList } else { $script:ChordBuffer.ExactList }

        $script:TabBuffer.Items = [StudioTabBufferV2]::BuildTabs(
            $listTr.ToArray(), $listP.ToArray(), $listV.ToArray(), $listS.ToArray(),
            $activeTimeline, [double]$script:ChordBuffer.StepSec, $csShapes
        )
    }
    return $script:TabBuffer.Items
}




$script:ChordBuffer = @{ Key = ""; StepSec = 0.1; ExactList = $null; StrumList = $null; DetectedKey = "—" }

function global:Get-BufferedChordAtSec {
    param($State, [double]$TimeSec)
    if (-not $State.ContainsKey("GuitarStrumMode")) { $State.GuitarStrumMode = $true }
    $isStrum = [bool]$State.GuitarStrumMode

    $mask = ""
    foreach ($tr in $State.Tracks) { $mask += $(if ($tr.Enabled) { "1" } else { "0" }) }
    $curKey = "$($State.Tracks.Count)|$($State.DurationSec)|$mask"

    if ($script:ChordBuffer.Key -ne $curKey -or $null -eq $script:ChordBuffer.ExactList) {
        $script:ChordBuffer.Key = $curKey

        $listP = New-Object System.Collections.Generic.List[int]
        $listV = New-Object System.Collections.Generic.List[int]
        $listS = New-Object System.Collections.Generic.List[double]
        $listE = New-Object System.Collections.Generic.List[double]
        $listR = New-Object System.Collections.Generic.List[int]

        foreach ($tr in $State.Tracks) {
            if (-not $tr.Enabled -or $tr.Channel -eq 9) { continue }

            # Определяем роль дорожки: 1 = Гитара, 2 = Бас, 0 = Остальные (вокал, синты, клавиши)
            $role = 0
            $tName = "$($tr.Name)"
            $prog  = if ($null -ne $tr.Program) { [int]$tr.Program } else { -1 }
            if ($tName -match "Guitar|Гитара|Acoustic|Nylon|Steel|Electric|Strum|Rhythm" -or ($prog -ge 24 -and $prog -le 31)) {
                $role = 1
            } elseif ($tName -match "Bass|Бас" -or ($prog -ge 32 -and $prog -le 39)) {
                $role = 2
            }

            foreach ($n in $tr.Notes) {
                $listP.Add([int]$n.Pitch)
                $listV.Add([int]$n.Vel)
                $listS.Add([double]$n.StartSec)
                $listE.Add([double]($n.StartSec + $n.DurSec))
                $listR.Add($role)
            }
        }

        $res = [StudioChordBufferV3]::BuildAll(
            $listP.ToArray(), $listV.ToArray(), $listS.ToArray(), $listE.ToArray(), $listR.ToArray(),
            [double]$State.DurationSec, $script:ChordBuffer.StepSec
        )
        $script:ChordBuffer.ExactList   = $res.ExactList
        $script:ChordBuffer.StrumList   = $res.StrumList
        $script:ChordBuffer.DetectedKey = $res.DetectedKey
        $State.DetectedKey = $res.DetectedKey
    }

    $targetList = if ($isStrum) { $script:ChordBuffer.StrumList } else { $script:ChordBuffer.ExactList }
    if ($null -eq $targetList -or $targetList.Length -eq 0) { return "—" }

    $rawSec = $TimeSec - [double]$State.SyncOffsetSec
    $idx = [int][Math]::Floor($rawSec / $script:ChordBuffer.StepSec)
    if ($idx -lt 0 -or $idx -ge $targetList.Length) { return "—" }
    return [string]$targetList[$idx]
}






function global:Draw-StudioGuitarCanvas {
    param($Graphics, [int]$Width, [int]$Height, $State)
    try {
        $t = $global:CurrentTheme
        $g = $Graphics
        $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
        $g.TextRenderingHint = [System.Drawing.Text.TextRenderingHint]::ClearTypeGridFit

        $chordName = Get-BufferedChordAtSec -State $State -TimeSec $State.CurrentSec


        # --- 1. ВЕРХНЯЯ ЛЕНТА АККОРДОВ (ИНТЕРАКТИВНЫЙ ТЕЛЕСУФЛЁР) ---
        $stripH = 48
        $brSurf  = New-Object System.Drawing.SolidBrush($t.Surface)
        $penBord = New-Object System.Drawing.Pen($t.Border, 1)
        $g.FillRectangle($brSurf, 0, 0, $Width, $stripH)
        $g.DrawLine($penBord, 0, $stripH, $Width, $stripH)

        $fSmall     = New-Object System.Drawing.Font("Segoe UI", 8.5)
        $fChordBig  = New-Object System.Drawing.Font("Segoe UI", 22, [System.Drawing.FontStyle]::Bold)
        $fChordStep = New-Object System.Drawing.Font("Segoe UI", 10, [System.Drawing.FontStyle]::Bold)
        $brTxt = New-Object System.Drawing.SolidBrush($t.TextPrimary)
        $brMut = New-Object System.Drawing.SolidBrush($t.TextMuted)
        $brAcc = New-Object System.Drawing.SolidBrush($t.AccentRed)

        $sfCenter = New-Object System.Drawing.StringFormat
        $sfCenter.Alignment = "Center"; $sfCenter.LineAlignment = "Center"

        $stripSlots = New-Object System.Collections.Generic.List[object]
        $stepSec  = 1.0
        $baseSlot = [Math]::Floor($State.CurrentSec / $stepSec)
        for ($i = -1; $i -le 8; $i++) {
        
            $slotStart = [Math]::Max(0.0, (($baseSlot + $i) * $stepSec))
            $slotProbe = $slotStart + 0.1
            if ($slotProbe -gt $State.DurationSec) { break }

            $cName = Get-BufferedChordAtSec -State $State -TimeSec $slotProbe
            $boxX  = 20 + ($i + 1) * 86
            #if (($boxX + 80) -gt ($Width - 174)) { break }

            #if (($boxX + 80) -gt ($keyX - 10)) { break }
            if (($boxX + 80) -gt $Width) { break }




            $rect = [System.Drawing.Rectangle]::new($boxX, 8, 78, 32)
            $stripSlots.Add([PSCustomObject]@{ Rect = $rect; StartSec = $slotStart; SlotIdx = $i })

            $isNow   = ($i -eq 0)
            $isHover = (-not $isNow -and $null -ne $State.HoverChordSlot -and "$($State.HoverChordSlot)" -eq "$i")
            $boxCol  = if ($isNow) { $t.AccentRed } elseif ($isHover) { $t.SurfaceAlt } else { $t.BgMain }
            $txtCol  = if ($isNow) { $t.BtnPrimaryText } else { $t.TextPrimary }
            $brBox    = New-Object System.Drawing.SolidBrush($boxCol)
            $brBoxTxt = New-Object System.Drawing.SolidBrush($txtCol)

            $g.FillRectangle($brBox, $rect)
            if ($isHover) {
                $penHover = New-Object System.Drawing.Pen($t.AccentRed, 2)
                $g.DrawRectangle($penHover, $rect)
                $penHover.Dispose()
            } else {
                $g.DrawRectangle($penBord, $rect)
            }
            $g.DrawString($cName, $fChordStep, $brBoxTxt, [System.Drawing.RectangleF]::new($boxX, 8, 78, 32), $sfCenter)
            $brBox.Dispose(); $brBoxTxt.Dispose()



        }
        $State.ChordStripSlots = $stripSlots












        $leftW   = 305
        $gapX    = 14
        $leftX   = 18
        $rightX  = $leftX + $leftW + $gapX
        $rightW  = [Math]::Max(220, ($Width - $rightX - 18))
        $boxH    = [Math]::Max(215, [Math]::Min(260, ($Height - $stripH - 28)))
        $topY    = $stripH + 14


        $headH    = 48
        $rowTopY  = [float]($topY + $headH + 12)
        $rowBotY  = [float]($topY + $boxH - 24)
        $rowStep  = ($rowBotY - $rowTopY) / 5.0
        $strNames = @("E", "A", "D", "G", "B", "e")
        $openMidi = @(40, 45, 50, 55, 59, 64)

        $g.FillRectangle($brSurf, $leftX,  $topY, $leftW,  $boxH)
        $g.DrawRectangle($penBord, $leftX,  $topY, $leftW,  $boxH)
        $g.DrawLine($penBord, $leftX, ($topY + $headH), ($leftX + $leftW), ($topY + $headH))

        $g.FillRectangle($brSurf, $rightX, $topY, $rightW, $boxH)
        $g.DrawRectangle($penBord, $rightX, $topY, $rightW, $boxH)
        $g.DrawLine($penBord, $rightX, ($topY + $headH), ($rightX + $rightW), ($topY + $headH))

        $g.DrawString($chordName, $fChordBig,  $brAcc, [System.Drawing.RectangleF]::new($leftX,  $topY, ($leftW - 76), $headH), $sfCenter)
        $g.DrawString("TAB",      $fChordStep, $brMut, [System.Drawing.RectangleF]::new($rightX, $topY, $rightW, $headH), $sfCenter)

        $modeRect = [System.Drawing.Rectangle]::new(($leftX + $leftW - 76), ($topY + 12), 66, 24)
        $State.StrumBtnRect = $modeRect
        $modeLabel = if ($State.GuitarStrumMode) { "Бой" } else { "Точно" }
        $modeBg    = if ($State.GuitarStrumMode) { $t.AccentRed } else { $t.SurfaceAlt }
        $modeFg    = if ($State.GuitarStrumMode) { $t.BtnPrimaryText } else { $t.TextPrimary }

        $brModeBg = New-Object System.Drawing.SolidBrush($modeBg)
        $brModeFg = New-Object System.Drawing.SolidBrush($modeFg)
        $g.FillRectangle($brModeBg, $modeRect)
        $g.DrawRectangle($penBord, $modeRect)
        $g.DrawString($modeLabel, $fSmall, $brModeFg, [System.Drawing.RectangleF]::new($modeRect.X, $modeRect.Y, $modeRect.Width, $modeRect.Height), $sfCenter)
        $brModeBg.Dispose(); $brModeFg.Dispose()

        $gx       = $leftX + 34
        $gw       = $leftW - 72
        $nutX     = $gx + $gw
        $fretStep = $gw / 5.0

        $penNut = New-Object System.Drawing.Pen($t.TextPrimary, 4)
        $g.DrawLine($penNut, $nutX, $rowTopY, $nutX, $rowBotY)
        $penNut.Dispose()

        $penFret = New-Object System.Drawing.Pen($t.TextMuted, 2.5)
        $brInlay = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::FromArgb(45, $t.TextMuted))

        for ($f = 1; $f -le 5; $f++) {
            $fx = [float]($nutX - $f * $fretStep)
            $g.DrawLine($penFret, $fx, $rowTopY, $fx, $rowBotY)

            $fretMidX = [float]($nutX - ($f - 0.5) * $fretStep)
            if ($f -eq 3 -or $f -eq 5) {
                $midY = [float](($rowTopY + $rowBotY) / 2.0)
                $g.FillEllipse($brInlay, ($fretMidX - 6), ($midY - 6), 12, 12)
            }
            $g.DrawString("$f", $fSmall, $brMut, [System.Drawing.RectangleF]::new(($fretMidX - 10), ($rowBotY + 4), 20, 16), $sfCenter)
        }
        $penFret.Dispose(); $brInlay.Dispose()

        for ($s = 0; $s -lt 6; $s++) {
            $sy  = [float]($rowTopY + $s * $rowStep)
            $lbl = [string]$strNames.GetValue($s)

            $g.DrawString($lbl, $fSmall, $brMut, ($leftX + 10), ($sy - 7))
            $g.DrawLine($penBord, $gx, $sy, $nutX, $sy)

            $g.DrawString($lbl, $fSmall, $brMut, ($rightX + 10), ($sy - 7))
            $g.DrawLine($penBord, ($rightX + 30), $sy, ($rightX + $rightW - 12), $sy)
        }

        if ($script:GuitarChordShapes.ContainsKey($chordName)) {
            $frets = $script:GuitarChordShapes.Get_Item($chordName)
            $minFret = 99
            for ($s = 0; $s -lt 6; $s++) {
                $fr = [int]$frets.GetValue($s)
                if ($fr -gt 0 -and $fr -lt $minFret) { $minFret = $fr }
            }

            $barCount = 0; $barFirst = -1; $barLast = -1; $hasOpenString = $false
            for ($s = 0; $s -lt 6; $s++) {
                $fr = [int]$frets.GetValue($s)
                if ($fr -eq 0) { $hasOpenString = $true }
                if ($fr -eq $minFret) {
                    $barCount++
                    if ($barFirst -lt 0) { $barFirst = $s }
                    $barLast = $s
                }
            }

            $spanCount = if ($barFirst -ge 0 -and $barLast -ge $barFirst) { ($barLast - $barFirst + 1) } else { 0 }
            $isBarre   = ($minFret -ge 1 -and $minFret -le 5 -and (-not $hasOpenString) -and ($barLast -eq 5) -and ($spanCount -ge 4) -and ($barCount -ge 2))

            if ($isBarre) {
                $barX  = [float]($nutX - ($minFret - 0.5) * $fretStep)
                $barY1 = [float]($rowTopY + $barFirst * $rowStep)
                $barY2 = [float]($rowTopY + $barLast  * $rowStep)

                $g.FillRectangle($brAcc, ($barX - 7), $barY1, 14, ($barY2 - $barY1))
                $g.FillEllipse($brAcc,   ($barX - 7), ($barY1 - 7), 14, 14)
                $g.FillEllipse($brAcc,   ($barX - 7), ($barY2 - 7), 14, 14)

                $penMuteBar = New-Object System.Drawing.Pen([System.Drawing.Color]::White, 2)
                for ($s = $barFirst; $s -le $barLast; $s++) {
                    if ([int]$frets.GetValue($s) -lt 0) {
                        $my = [float]($rowTopY + $s * $rowStep)
                        $g.DrawLine($penMuteBar, ($barX - 4), ($my - 4), ($barX + 4), ($my + 4))
                        $g.DrawLine($penMuteBar, ($barX - 4), ($my + 4), ($barX + 4), ($my - 4))
                    }
                }
                $penMuteBar.Dispose()
            }

            for ($s = 0; $s -lt 6; $s++) {
                $fr = [int]$frets.GetValue($s)
                $sy = [float]($rowTopY + $s * $rowStep)

                if ($fr -lt 0) {
                    if (-not ($isBarre -and $s -ge $barFirst -and $s -le $barLast)) {
                        $g.DrawString("×", $fChordStep, $brMut, ($nutX + 8), ($sy - 9))
                    }
                } elseif ($fr -eq 0) {
                    $g.DrawEllipse($penBord, ($nutX + 9), ($sy - 5), 10, 10)
                } elseif ($fr -le 5) {
                    if ($isBarre -and $fr -eq $minFret -and $s -ge $barFirst -and $s -le $barLast) { continue }
                    $fx = [float]($nutX - ($fr - 0.5) * $fretStep)
                    $g.FillEllipse($brAcc, ($fx - 8), ($sy - 8), 16, 16)
                }
            }
        }

        $playX  = $rightX + 54
        $penCur = New-Object System.Drawing.Pen($t.RollCursor, 2)
        $g.DrawLine($penCur, $playX, ($rowTopY - 8), $playX, ($rowBotY + 8))
        $penCur.Dispose()


        $State.GuitarHitAreas = @{
            StripRect   = [System.Drawing.Rectangle]::new(0, 0, $Width, $stripH)
            TabRect     = [System.Drawing.Rectangle]::new($rightX, $topY, $rightW, $boxH)
            PlayX       = $playX
            PxPerSecTab = $pxPerSecTab
        }








        $pxPerSecTab = 90.0
        
        
                $playX  = $rightX + 54
        $penCur = New-Object System.Drawing.Pen($t.RollCursor, 2)
        $g.DrawLine($penCur, $playX, ($rowTopY - 8), $playX, ($rowBotY + 8))
        $penCur.Dispose()

        $pxPerSecTab = 90.0

        
        $visSecTab   = [Math]::Max(1.0, (($rightW - 66) / $pxPerSecTab))
        $rawWinStart = ($State.CurrentSec - [double]$State.SyncOffsetSec) - 0.3
        $rawWinEnd   = ($State.CurrentSec - [double]$State.SyncOffsetSec) + $visSecTab

        $tabItems = Get-BufferedTabItems -State $State
        if ($null -ne $tabItems -and $tabItems.Count -gt 0) {
            # Бинарный поиск первой видимой ноты — мгновенно даже для часового трека!
            $lo = 0; $hi = $tabItems.Count - 1; $startIdx = $tabItems.Count
            while ($lo -le $hi) {
                $mid = [int](($lo + $hi) / 2)
                if ($tabItems.GetValue($mid).StartSec -ge $rawWinStart) {
                    $startIdx = $mid
                    $hi = $mid - 1
                } else {
                    $lo = $mid + 1
                }
            }

            $brWhite = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::White)
            $fTabNum = New-Object System.Drawing.Font("Segoe UI", 8, [System.Drawing.FontStyle]::Bold)

            # Кэш кистей и перьев по индексу дорожки, чтобы не создавать их на каждую ноту
            $trBrushes = @{}
            $trPens    = @{}
            foreach ($tr in $State.Tracks) {
                $trBrushes.Add([int]$tr.Index, (New-Object System.Drawing.SolidBrush($tr.Color)))
                $trPens.Add([int]$tr.Index,    (New-Object System.Drawing.Pen($tr.Color, 1.5)))
            }

            for ($i = $startIdx; $i -lt $tabItems.Count; $i++) {
                $item = $tabItems.GetValue($i)
                if ($item.StartSec -gt $rawWinEnd) { break }

                $ns = $item.StartSec + [double]$State.SyncOffsetSec
                $nx = [float]($playX + ($ns - $State.CurrentSec) * $pxPerSecTab)
                if ($nx -lt ($rightX + 24) -or $nx -gt ($rightX + $rightW - 12)) { continue }

                $ny = [float]($rowTopY + $item.StringIdx * $rowStep)
                $brNoteBg   = $trBrushes.Get_Item([int]$item.TrackIdx)
                $penNoteBox = $trPens.Get_Item([int]$item.TrackIdx)
                if ($null -eq $brNoteBg) { continue }

                $isHit = ([Math]::Abs($nx - $playX) -le 11.0)
                if ($isHit) {
                    $g.FillRectangle($brNoteBg, ($nx - 9), ($ny - 9), 18, 18)
                    $g.DrawString("$($item.Fret)", $fTabNum, $brWhite, [System.Drawing.RectangleF]::new(($nx - 9), ($ny - 9), 18, 18), $sfCenter)
                } else {
                    $g.FillRectangle($brSurf, ($nx - 8), ($ny - 8), 16, 16)
                    $g.DrawRectangle($penNoteBox, ($nx - 8), ($ny - 8), 16, 16)
                    $g.DrawString("$($item.Fret)", $fTabNum, $brNoteBg, [System.Drawing.RectangleF]::new(($nx - 8), ($ny - 8), 16, 16), $sfCenter)
                }
            }

            foreach ($b in $trBrushes.Values) { $b.Dispose() }
            foreach ($p in $trPens.Values)    { $p.Dispose() }
            $brWhite.Dispose(); $fTabNum.Dispose()
        }

        $brSurf.Dispose()
        $penBord.Dispose()
        $fSmall.Dispose()
        $fChordBig.Dispose()
        $fChordStep.Dispose()
        $brTxt.Dispose()
        $brMut.Dispose()
        $brAcc.Dispose()
    } catch {
        $errFont  = New-Object System.Drawing.Font("Consolas", 10)
        $errBrush = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::Red)
        $Graphics.DrawString("Ошибка GuitarView:`n$($_.Exception.Message)`nСтрока: $($_.InvocationInfo.ScriptLineNumber)", $errFont, $errBrush, 20, 20)
        $errFont.Dispose()
        $errBrush.Dispose()
    }
}










