Add-Type -TypeDefinition @"
using System;
using System.IO;

public class StudioAudioAligner {
    // Универсальное чтение WAV (16-bit, 24-bit, 32-bit PCM и 32-bit IEEE Float)
    public static double[] ReadWavOnsets(string wavPath, double maxSeconds, double stepSec) {
        using (var fs = new FileStream(wavPath, FileMode.Open, FileAccess.Read, FileShare.ReadWrite))
        using (var br = new BinaryReader(fs)) {
            if (fs.Length < 44) return null;
            if (new string(br.ReadChars(4)) != "RIFF") return null;
            br.ReadInt32();
            if (new string(br.ReadChars(4)) != "WAVE") return null;

            ushort audioFormat = 1;
            int sampleRate = 44100;
            short channels = 2;
            short bitsPerSample = 16;
            long dataPos = -1;
            int dataBytes = 0;

            while (fs.Position + 8 <= fs.Length) {
                string chunkId = new string(br.ReadChars(4));
                int chunkSize = br.ReadInt32();
                long nextChunk = fs.Position + chunkSize + (chunkSize % 2);

                if (chunkId == "fmt ") {
                    audioFormat   = br.ReadUInt16();
                    channels      = br.ReadInt16();
                    sampleRate    = br.ReadInt32();
                    br.ReadInt32(); // byteRate
                    br.ReadInt16(); // blockAlign
                    bitsPerSample = br.ReadInt16();
                    if (audioFormat == 0xFFFE && chunkSize >= 40) {
                        br.ReadInt16(); // cbSize
                        br.ReadInt16(); // validBits
                        br.ReadInt32(); // channelMask
                        audioFormat = br.ReadUInt16(); // subFormat (1 = PCM, 3 = IEEE Float)
                    }
                } else if (chunkId == "data") {
                    dataPos = fs.Position;
                    dataBytes = chunkSize;
                    break;
                }
                fs.Position = Math.Min(fs.Length, nextChunk);
            }

            if (dataPos < 0 || sampleRate <= 0 || channels <= 0) return null;
            int bytesPerSample = bitsPerSample / 8;
            if (bytesPerSample < 2 || bytesPerSample > 4) return null;

            int bytesPerFrame = channels * bytesPerSample;
            int totalFrames = dataBytes / bytesPerFrame;
            int maxFrames = Math.Min(totalFrames, (int)(maxSeconds * sampleRate));
            int stepFrames = Math.Max(1, (int)(stepSec * sampleRate));
            int numBins = maxFrames / stepFrames;
            if (numBins < 20) return null;

            double[] rms = new double[numBins];
            fs.Position = dataPos;
            byte[] buf = new byte[stepFrames * bytesPerFrame];

            for (int b = 0; b < numBins; b++) {
                int read = fs.Read(buf, 0, buf.Length);
                if (read < bytesPerFrame) break;
                int framesInBin = read / bytesPerFrame;
                double sumSq = 0;

                for (int i = 0; i < framesInBin; i++) {
                    int off = i * bytesPerFrame;
                    double norm = 0.0;
                    if (audioFormat == 3 && bitsPerSample == 32) {
                        norm = BitConverter.ToSingle(buf, off);
                    } else if (bitsPerSample == 16) {
                        norm = BitConverter.ToInt16(buf, off) / 32768.0;
                    } else if (bitsPerSample == 24) {
                        int s24 = (buf[off] << 8) | (buf[off + 1] << 16) | (buf[off + 2] << 24);
                        norm = s24 / 2147483648.0;
                    } else if (bitsPerSample == 32) {
                        norm = BitConverter.ToInt32(buf, off) / 2147483648.0;
                    }
                    sumSq += norm * norm;
                }
                rms[b] = Math.Sqrt(sumSq / framesInBin);
            }

            // Комбинируем резкие атаки (производная) и общую огибающую громкости
            double[] env = new double[numBins];
            double maxVal = 1e-9;
            for (int i = 1; i < numBins; i++) {
                double diff = rms[i] - rms[i - 1];
                double onset = diff > 0 ? diff * 2.5 : 0.0;
                env[i] = onset + (rms[i] * 0.35);
                if (env[i] > maxVal) maxVal = env[i];
            }
            for (int i = 0; i < numBins; i++) env[i] /= maxVal;
            return env;
        }
    }

    public static double FindBestOffsetSec(double[] audioEnv, double[] midiEnv, double stepSec, double maxShiftSec) {
        if (audioEnv == null || midiEnv == null) return 0.0;
        int len = Math.Min(audioEnv.Length, midiEnv.Length);
        int maxLag = (int)Math.Round(maxShiftSec / stepSec);

        double bestScore = -1.0;
        int bestLag = 0;

        for (int lag = -maxLag; lag <= maxLag; lag++) {
            double dot = 0.0, normA = 0.0, normM = 0.0;
            for (int i = 0; i < len; i++) {
                int aIdx = i + lag;
                if (aIdx >= 0 && aIdx < len) {
                    dot   += midiEnv[i] * audioEnv[aIdx];
                    normM += midiEnv[i] * midiEnv[i];
                    normA += audioEnv[aIdx] * audioEnv[aIdx];
                }
            }
            if (normA <= 1e-9 || normM <= 1e-9) continue;

            double score = dot / Math.Sqrt(normA * normM);
            // Лёгкое предпочтение ближайшему к нулю пику (чтобы не перескакивать на соседний такт)
            double zeroBias = 1.0 - (Math.Abs(lag) * stepSec * 0.08);


            double total = score * zeroBias;

            if (total > bestScore) {
                bestScore = total;
                bestLag = lag;
            }
        }
        return Math.Round(bestLag * stepSec, 3);
    }
}
"@

function global:Invoke-StudioAutoSync {
    param(
        [string]$AudioPath,
        [array]$Tracks
    )
    if ([string]::IsNullOrWhiteSpace($AudioPath) -or -not (Test-Path $AudioPath) -or $null -eq $Tracks -or $Tracks.Count -eq 0) {
        return @{ Ok = $false; Reason = "NoFiles"; OffsetSec = 0.0 }
    }

    $stepSec = 0.005   # Точность 5 мс
    $maxSec  = 40.0    # Анализируем первые 40 секунд

    $wavToRead = $AudioPath
    $tempWav   = ""

    if (-not $AudioPath.EndsWith(".wav", [System.StringComparison]::OrdinalIgnoreCase)) {
        $ffmpeg = Get-Command "ffmpeg" -ErrorAction SilentlyContinue
        if (-not $ffmpeg) {
            $localFf = Join-Path $script:BaseDir "ffmpeg.exe"
            if (Test-Path $localFf) { $ffmpeg = @{ Source = $localFf } }
        }
        if (-not $ffmpeg) {
            return @{ Ok = $false; Reason = "MissingFfmpeg"; OffsetSec = 0.0 }
        }

        $tempWav = Join-Path ([System.IO.Path]::GetTempPath()) ("muscriptor_sync_" + [guid]::NewGuid().ToString("N") + ".wav")
        Start-Process -FilePath $ffmpeg.Source -ArgumentList @("-y", "-t", "40", "-i", "`"$AudioPath`"", "-ac", "1", "-ar", "16000", "`"$tempWav`"") -NoNewWindow -Wait | Out-Null
        if (Test-Path $tempWav) {
            $wavToRead = $tempWav
        } else {
            return @{ Ok = $false; Reason = "FfmpegError"; OffsetSec = 0.0 }
        }
    }

    try {
        $audioEnv = [StudioAudioAligner]::ReadWavOnsets($wavToRead, $maxSec, $stepSec)
        if ($null -eq $audioEnv) {
            return @{ Ok = $false; Reason = "UnsupportedWav"; OffsetSec = 0.0 }
        }




        $numBins = $audioEnv.Length
        $midiEnv = New-Object double[] $numBins
        foreach ($tr in $Tracks) {
            if (-not $tr.Enabled) { continue }
            $weight = if ($tr.Channel -eq 9) { 1.4 } else { 1.0 }
            foreach ($n in $tr.Notes) {
                if ($n.StartSec -ge $maxSec) { continue }
                $startBin = [int][Math]::Floor($n.StartSec / $stepSec)
                $endBin   = [int][Math]::Min(($numBins - 1), [Math]::Floor(($n.StartSec + [Math]::Min(0.25, $n.DurSec)) / $stepSec))
                $velNorm  = ($n.Vel / 127.0) * $weight

                for ($b = $startBin; $b -le $endBin; $b++) {
                    if ($b -ge 0 -and $b -lt $numBins) {
                        $decay = if ($b -eq $startBin) { 1.0 } else { 0.35 }
                        $midiEnv[$b] += $velNorm * $decay
                    }
                }
            }
        }

$offsetSec = [StudioAudioAligner]::FindBestOffsetSec($audioEnv, $midiEnv, $stepSec, 0.60)

        return @{ Ok = $true; Reason = "OK"; OffsetSec = $offsetSec }





        
        
    } finally {
        if ($tempWav -and (Test-Path $tempWav)) {
            Remove-Item $tempWav -Force -ErrorAction SilentlyContinue
        }
    }
}
