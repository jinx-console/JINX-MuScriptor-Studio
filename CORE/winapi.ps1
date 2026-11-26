Add-Type -TypeDefinition @"
using System;
using System.Runtime.InteropServices;
using System.Windows.Forms;
using System.Drawing;
using System.Drawing.Drawing2D;

public class DoubleBufferedPanel : Panel {
    public DoubleBufferedPanel() {
        this.DoubleBuffered = true;
        this.ResizeRedraw = true;
    }
}








public class WinAudioMci {
    [DllImport("winmm.dll", CharSet = CharSet.Unicode)]
    private static extern int mciSendString(string command, System.Text.StringBuilder returnValue, int returnLength, IntPtr winHandle);

    [DllImport("winmm.dll")]
    private static extern int waveOutSetVolume(IntPtr hwo, uint dwVolume);

    private static string _lastPath = "";

    public static void ResetAppMixer() {
        waveOutSetVolume(IntPtr.Zero, uint.MaxValue);
    }

    public static void Open(string path) {
        if (string.IsNullOrEmpty(path)) return;
        _lastPath = path;
        ResetAppMixer();
        Close();
        mciSendString("open \"" + path + "\" type mpegvideo alias bgtrack", null, 0, IntPtr.Zero);
        mciSendString("set bgtrack time format milliseconds", null, 0, IntPtr.Zero);
    }

    public static void PlayFrom(double sec) {
        ResetAppMixer();
        int ms = Math.Max(0, (int)(sec * 1000.0));
        if (ms <= 50 && !string.IsNullOrEmpty(_lastPath)) {
            Open(_lastPath);
            mciSendString("play bgtrack", null, 0, IntPtr.Zero);
            return;
        }
        int err = mciSendString("play bgtrack from " + ms, null, 0, IntPtr.Zero);
        if (err != 0 && !string.IsNullOrEmpty(_lastPath)) {
            Open(_lastPath);
            mciSendString("play bgtrack from " + ms, null, 0, IntPtr.Zero);
        }
    }

    public static void Pause() { mciSendString("pause bgtrack", null, 0, IntPtr.Zero); }

    public static void Stop() {
        mciSendString("stop bgtrack", null, 0, IntPtr.Zero);
        mciSendString("seek bgtrack to start", null, 0, IntPtr.Zero);
    }

    public static void Close() {
        mciSendString("stop bgtrack", null, 0, IntPtr.Zero);
        mciSendString("close bgtrack", null, 0, IntPtr.Zero);
    }

    public static void SetVolume(int volPct, int pan = 0) {
        double v = Math.Max(0, Math.Min(100, volPct)) * 10.0;
        double p = Math.Max(-100, Math.Min(100, pan)) / 100.0;
        int leftVol  = (int)Math.Round(v * (p <= 0 ? 1.0 : (1.0 - p)));
        int rightVol = (int)Math.Round(v * (p >= 0 ? 1.0 : (1.0 + p)));
        mciSendString("setaudio bgtrack left volume to " + leftVol, null, 0, IntPtr.Zero);
        mciSendString("setaudio bgtrack right volume to " + rightVol, null, 0, IntPtr.Zero);
    }

    public static double GetPositionSec() {
        var sb = new System.Text.StringBuilder(64);
        if (mciSendString("status bgtrack position", sb, sb.Capacity, IntPtr.Zero) != 0) return -1.0;
        long ms; return long.TryParse(sb.ToString().Trim(), out ms) ? (ms / 1000.0) : -1.0;
    }

    public static double GetLengthSec() {
        var sb = new System.Text.StringBuilder(64);
        if (mciSendString("status bgtrack length", sb, sb.Capacity, IntPtr.Zero) != 0) return 0.0;
        long ms; return long.TryParse(sb.ToString().Trim(), out ms) ? (ms / 1000.0) : 0.0;
    }

    public static void SetSpeed(double rate) {
        int mciSpeed = Math.Max(250, Math.Min(1500, (int)Math.Round(rate * 1000.0)));
        mciSendString("set bgtrack speed " + mciSpeed, null, 0, IntPtr.Zero);
    }
}

public class StudioGradientSlider : Control {
    public int Minimum { get; set; }
    public int Maximum { get; set; }
    private int _val;
    public int Value {
        get { return _val; }
        set {
            int clamped = Math.Max(Minimum, Math.Min(Maximum, value));
            if (_val != clamped) { _val = clamped; this.Invalidate(); if (ValueChanged != null) ValueChanged(this, EventArgs.Empty); }
        }
    }
    public Color LeftColor { get; set; }
    public Color CenterColor { get; set; }
    public Color RightColor { get; set; }
    public Color ThumbColor { get; set; }
    public Color BorderColor { get; set; }
    public event EventHandler ValueChanged;
    private bool _dragging = false;

    public StudioGradientSlider() {
        this.DoubleBuffered = true; this.Minimum = 0; this.Maximum = 100; this._val = 50;
        this.LeftColor = Color.FromArgb(37, 99, 235); this.CenterColor = Color.FromArgb(200, 30, 50);
        this.RightColor = Color.FromArgb(22, 138, 72); this.ThumbColor = Color.White;
        this.BorderColor = Color.FromArgb(160, 166, 180); this.Cursor = Cursors.Hand;
    }
    private void UpdateFromMouse(int x) {
        int pad = 8; int usable = Math.Max(1, this.Width - pad * 2);
        double ratio = Math.Max(0.0, Math.Min(1.0, (double)(x - pad) / usable));
        this.Value = Minimum + (int)Math.Round(ratio * (Maximum - Minimum));
    }
    protected override void OnMouseDown(MouseEventArgs e) { base.OnMouseDown(e); if (e.Button == MouseButtons.Left) { _dragging = true; UpdateFromMouse(e.X); } }
    protected override void OnMouseMove(MouseEventArgs e) { base.OnMouseMove(e); if (_dragging) UpdateFromMouse(e.X); }
    protected override void OnMouseUp(MouseEventArgs e) { base.OnMouseUp(e); _dragging = false; }
    protected override void OnPaint(PaintEventArgs e) {
        Graphics g = e.Graphics;
        g.SmoothingMode = SmoothingMode.None;
        int pad = 8;
        int trackH = 11;
        int y = (this.Height - trackH) / 2;
        int w = Math.Max(10, this.Width - pad * 2);
        Rectangle rLeft = new Rectangle(pad, y, w / 2, trackH);
        Rectangle rRight = new Rectangle(pad + w / 2, y, w - w / 2, trackH);

        Color baseBg = (this.Parent != null) ? this.Parent.BackColor : this.BackColor;
        using (var brBase = new SolidBrush(baseBg)) { g.FillRectangle(brBase, pad, y, w, trackH); }

        Color cL = Color.FromArgb(135, LeftColor);
        Color cC = Color.FromArgb(135, CenterColor);
        Color cR = Color.FromArgb(135, RightColor);
        using (var brL = new LinearGradientBrush(rLeft, cL, cC, 0f)) { g.FillRectangle(brL, rLeft); }
        using (var brR = new LinearGradientBrush(rRight, cC, cR, 0f)) { g.FillRectangle(brR, rRight); }
        using (var penB = new Pen(Color.FromArgb(150, BorderColor), 1f)) { g.DrawRectangle(penB, pad, y, w, trackH); }

        double ratio = (Maximum > Minimum) ? (double)(_val - Minimum) / (Maximum - Minimum) : 0.5;
        int tx = pad + (int)Math.Round(ratio * w);
        Rectangle thumb = new Rectangle(tx - 4, y - 4, 8, trackH + 8);
        Color frameCol = (baseBg.GetBrightness() < 0.5f) ? Color.FromArgb(235, 240, 248) : Color.FromArgb(30, 35, 45);
        using (var penT = new Pen(frameCol, 1.6f)) { g.DrawRectangle(penT, thumb); }
    }
}

public static class ModernGfx {
    public static GraphicsPath RoundRect(Rectangle r, int radius) {
        int d = radius * 2; GraphicsPath path = new GraphicsPath();
        if (d <= 0) { path.AddRectangle(r); return path; }
        path.AddArc(r.X, r.Y, d, d, 180, 90); path.AddArc(r.Right - d, r.Y, d, d, 270, 90);
        path.AddArc(r.Right - d, r.Bottom - d, d, d, 0, 90); path.AddArc(r.X, r.Bottom - d, d, d, 90, 90);
        path.CloseFigure(); return path;
    }
}

public class StudioNetCheck {
    public volatile bool Done = false;
    public volatile bool Ok = false;
    public void StartAsync(string url, int timeoutMs) {
        Done = false;
        Ok = false;
        System.Threading.Thread th = new System.Threading.Thread(() => {
            try {
                System.Net.ServicePointManager.SecurityProtocol = System.Net.SecurityProtocolType.Tls12;
                System.Net.HttpWebRequest req = (System.Net.HttpWebRequest)System.Net.WebRequest.Create(url);
                req.Method = "HEAD";
                req.Timeout = timeoutMs;
                req.ReadWriteTimeout = timeoutMs;
                req.AllowAutoRedirect = true;
                using (System.Net.HttpWebResponse resp = (System.Net.HttpWebResponse)req.GetResponse()) {
                    Ok = true;
                }
            } catch {
                Ok = false;
            } finally {
                Done = true;
            }
        });
        th.IsBackground = true;
        th.Start();
    }
}

public class StudioModernButton : Control {
    public Color FillColor { get; set; }
    public Color HoverColor { get; set; }
    public Color BorderColor { get; set; }
    public Color AccentBarColor { get; set; }
    public int BorderSize { get; set; }
    public string Variant { get; set; } // "SharpTile", "Chamfer", "Capsule", "Ghost", "Button3D"
    private bool _hover = false;
    private bool _pressed = false;

    public StudioModernButton() {
        this.SetStyle(
            ControlStyles.SupportsTransparentBackColor |
            ControlStyles.OptimizedDoubleBuffer |
            ControlStyles.AllPaintingInWmPaint |
            ControlStyles.UserPaint, true);
        this.BackColor = Color.Transparent;
        this.DoubleBuffered = true;
        this.Cursor = Cursors.Hand;
        this.BorderSize = 1;
        this.Variant = "SharpTile";
        this.AccentBarColor = Color.Empty;
        this.FillColor = Color.White;
        this.HoverColor = Color.FromArgb(236, 238, 243);
        this.BorderColor = Color.FromArgb(200, 205, 215);
    }

    protected override void OnMouseEnter(EventArgs e) { base.OnMouseEnter(e); _hover = true; this.Invalidate(); }
    protected override void OnMouseLeave(EventArgs e) { base.OnMouseLeave(e); _hover = false; _pressed = false; this.Invalidate(); }
    protected override void OnMouseDown(MouseEventArgs e) { base.OnMouseDown(e); if (e.Button == MouseButtons.Left) { _pressed = true; this.Invalidate(); } }
    protected override void OnMouseUp(MouseEventArgs e) { base.OnMouseUp(e); _pressed = false; this.Invalidate(); }

    private static GraphicsPath CreateButtonPath(string variant, float x, float y, float w, float h) {
        GraphicsPath gp = new GraphicsPath();
        if (variant == "Capsule") {
            if (w <= h + 1.0f) {
                float d = Math.Max(4.0f, Math.Min(w, h));
                gp.AddEllipse(x + (w - d) * 0.5f, y + (h - d) * 0.5f, d, d);
            } else {
                float d = Math.Max(4.0f, h);
                gp.AddArc(x, y, d, d, 90, 180);
                gp.AddArc(x + w - d, y, d, d, 270, 180);
                gp.CloseFigure();
            }
        } else if (variant == "Chamfer") {
            float c = Math.Min(5.0f, Math.Min(w, h) * 0.28f);
            gp.AddPolygon(new PointF[] {
                new PointF(x + c, y),
                new PointF(x + w - c, y),
                new PointF(x + w, y + c),
                new PointF(x + w, y + h - c),
                new PointF(x + w - c, y + h),
                new PointF(x + c, y + h),
                new PointF(x, y + h - c),
                new PointF(x, y + c)
            });
        } else {
            gp.AddRectangle(new RectangleF(x, y, w, h));
        }
        return gp;
    }

    protected override void OnPaint(PaintEventArgs e) {
        Graphics g = e.Graphics;
        string v = string.IsNullOrEmpty(Variant) ? "SharpTile" : Variant;
        bool isRound = (v == "Capsule" || v == "Chamfer" || v == "Button3D");
        g.SmoothingMode = isRound ? SmoothingMode.AntiAlias : SmoothingMode.None;

        bool hasShadow = false;
        float padR = hasShadow ? 2.0f : 1.0f;
        float padB = hasShadow ? 3.0f : 1.0f;
        float w = Math.Max(4.0f, this.Width - padR);
        float h = Math.Max(4.0f, this.Height - padB);
        float ox = 0.0f;
        float oy = (_pressed && hasShadow) ? 1.5f : 0.0f;

        Color bg = _hover ? HoverColor : FillColor;

        if (v == "Button3D") {
            float d = Math.Max(6.0f, Math.Min(w, h));
            float cx = (this.Width - d) * 0.5f;
            float cy = ((this.Height - 2.0f) - d) * 0.5f + (_pressed ? 1.2f : 0.0f);

            // 1. Глубокая тень круглой пуговицы
            if (!_pressed) {
                using (var brSh2 = new SolidBrush(Color.FromArgb(45, 0, 0, 0))) { g.FillEllipse(brSh2, cx, cy + 2.2f, d, d); }
                using (var brSh1 = new SolidBrush(Color.FromArgb(80, 0, 0, 0))) { g.FillEllipse(brSh1, cx, cy + 1.2f, d, d); }
            }

            // 2. Чистая плоская круглая плиточка с контуром
            RectangleF rectBtn = new RectangleF(cx, cy, d, d);
            using (var brCircle = new SolidBrush(bg)) {
                g.FillEllipse(brCircle, rectBtn);
            }
            Color rimCol = (BorderSize > 0) ? BorderColor : Color.FromArgb(65, 255, 255, 255);
            using (var penRim = new Pen(rimCol, 1.0f)) {
                g.DrawEllipse(penRim, rectBtn);
            }

            Rectangle txtCircle = new Rectangle((int)Math.Round(cx) - 2, (int)Math.Round(cy), (int)Math.Round(d) + 4, (int)Math.Round(d));
            TextRenderer.DrawText(g, this.Text, this.Font, txtCircle, this.ForeColor,
                TextFormatFlags.HorizontalCenter | TextFormatFlags.VerticalCenter | TextFormatFlags.NoPadding);
            return;
        }

        // 1. Чистая непрозрачная подложка (без тёмной пелены сажи) + мягкий пастельный оттенок цвета из конфига
        using (var path = CreateButtonPath(v, ox, oy, w, h)) {
            if (bg.A < 255) {
                Color baseSurf = (this.Parent != null && this.Parent.BackColor.A == 255) ? this.Parent.BackColor : Color.White;
                using (var brBase = new SolidBrush(baseSurf)) { g.FillPath(brBase, path); }
                int lift = (baseSurf.GetBrightness() >= 0.5f) ? 32 : 18;
                Color cleanTint = Color.FromArgb(bg.A,
                    Math.Min(255, bg.R + lift),
                    Math.Min(255, bg.G + lift),
                    Math.Min(255, bg.B + lift));
                using (var brTint = new SolidBrush(cleanTint)) { g.FillPath(brTint, path); }
            } else {
                using (var br = new SolidBrush(bg)) { g.FillPath(br, path); }
            }

            if (v == "SharpTile" || v == "Chamfer") {
                using (var penTop = new Pen(Color.FromArgb(34, 255, 255, 255), 1.0f)) {
                    g.DrawLine(penTop, ox + 1, oy + 1, ox + w - 1, oy + 1);
                }
            }

            if (!AccentBarColor.IsEmpty && v == "SharpTile") {
                using (var brAcc = new SolidBrush(AccentBarColor)) {
                    g.FillRectangle(brAcc, ox + 1, oy + h - 2.0f, Math.Max(2.0f, w - 1.0f), 2.0f);
                }
            }

            if (BorderSize > 0) {
                using (var pen = new Pen(BorderColor, Math.Max(1.0f, BorderSize))) { g.DrawPath(pen, path); }
            } else {
                using (var penRim = new Pen(Color.FromArgb(55, 255, 255, 255), 1.0f)) { g.DrawPath(penRim, path); }
            }
        }

        // 3. Текст без обрезки троеточием на компактных кнопках
        Rectangle txtRect = new Rectangle(1, (int)oy, Math.Max(4, this.Width - 2), (int)h);
        TextFormatFlags flags = TextFormatFlags.HorizontalCenter | TextFormatFlags.VerticalCenter | TextFormatFlags.NoPadding;
        if (this.Width > 46) flags |= TextFormatFlags.EndEllipsis;
        TextRenderer.DrawText(g, this.Text, this.Font, txtRect, this.ForeColor, flags); base.OnPaint(e);
    }
}

public class StudioModernToggle : Control {
    private bool _checked = false;
    public bool Checked {
        get { return _checked; }
        set { if (_checked != value) { _checked = value; this.Invalidate(); if (CheckedChanged != null) CheckedChanged(this, EventArgs.Empty); } }
    }
    public Color ActiveColor { get; set; }
    public Color OffTrackColor { get; set; }
    public Color KnobColor { get; set; }
    public Color OffKnobColor { get; set; }
    public event EventHandler CheckedChanged;
    public StudioModernToggle() {
        this.DoubleBuffered = true; this.Cursor = Cursors.Hand; this.ActiveColor = Color.FromArgb(200, 30, 50);
        this.OffTrackColor = Color.Empty; this.KnobColor = Color.White; this.OffKnobColor = Color.Empty; this.Size = new Size(125, 26);
    }
    protected override void OnClick(EventArgs e) { base.OnClick(e); this.Checked = !this.Checked; }
    protected override void OnPaint(PaintEventArgs e) {
        Graphics g = e.Graphics;
        g.SmoothingMode = SmoothingMode.AntiAlias;
        Color bgRef = (this.Parent != null) ? this.Parent.BackColor : this.BackColor;
        bool isDark = bgRef.GetBrightness() < 0.5f;

        Color offTrk = !OffTrackColor.IsEmpty && OffTrackColor.GetBrightness() < 0.65f
            ? OffTrackColor
            : (isDark ? Color.FromArgb(40, 44, 54) : Color.FromArgb(192, 198, 210));
        Color offBdr = isDark ? Color.FromArgb(72, 78, 94) : Color.FromArgb(156, 163, 178);
        Color offKnb = !OffKnobColor.IsEmpty
            ? OffKnobColor
            : (isDark ? Color.FromArgb(128, 136, 152) : Color.FromArgb(245, 247, 250));

        int swW = 36, swH = 20, swY = (this.Height - swH) / 2;
        Rectangle track = new Rectangle(1, swY, swW, swH);
        using (var path = ModernGfx.RoundRect(track, swH / 2)) {
            using (var br = new SolidBrush(_checked ? ActiveColor : offTrk)) { g.FillPath(br, path); }
            if (!_checked) {
                using (var pen = new Pen(offBdr, 1f)) { g.DrawPath(pen, path); }
            }
        }
        int knobD = 14, knobX = _checked ? (track.Right - knobD - 3) : (track.X + 3), knobY = swY + (swH - knobD) / 2;
        using (var brK = new SolidBrush(_checked ? KnobColor : offKnb)) { g.FillEllipse(brK, knobX, knobY, knobD, knobD); }
        if (!string.IsNullOrEmpty(this.Text)) {
            TextRenderer.DrawText(g, this.Text, this.Font, new Rectangle(swW + 8, 0, Math.Max(10, this.Width - swW - 8), this.Height), this.ForeColor, TextFormatFlags.Left | TextFormatFlags.VerticalCenter);
        }
    }
}

public class WinMidiOut {
    [DllImport("winmm.dll")]
    public static extern int midiOutOpen(out IntPtr lphMidiOut, int uDeviceID, IntPtr dwCallback, IntPtr dwInstance, int dwFlags);

    [DllImport("winmm.dll")]
    public static extern int midiOutShortMsg(IntPtr hMidiOut, uint dwMsg);

    [DllImport("winmm.dll")]
    public static extern int midiOutSetVolume(IntPtr hMidiOut, uint dwVolume);

    [DllImport("winmm.dll")]
    public static extern int midiOutReset(IntPtr hMidiOut);

    [DllImport("winmm.dll")]
    public static extern int midiOutClose(IntPtr hMidiOut);

    public static uint PackMsg(int status, int data1, int data2) {
        return (uint)((status & 0xFF) | ((data1 & 0xFF) << 8) | ((data2 & 0xFF) << 16));
    }
}














public class StudioModernCombo : ComboBox {
    public Color SurfaceColor { get; set; }
    public Color BorderColor { get; set; }
    public Color AccentColor { get; set; }
    public StudioModernCombo() {
        this.DrawMode = DrawMode.OwnerDrawFixed; this.DropDownStyle = ComboBoxStyle.DropDownList; this.FlatStyle = FlatStyle.Flat;
        this.ItemHeight = 22; this.SurfaceColor = Color.White; this.BorderColor = Color.FromArgb(215, 219, 228); this.AccentColor = Color.FromArgb(200, 30, 50);
    }
    protected override void OnDrawItem(DrawItemEventArgs e) {
        if (e.Index < 0 || e.Index >= this.Items.Count) return;
        bool sel = (e.State & DrawItemState.Selected) == DrawItemState.Selected;
        using (var br = new SolidBrush(sel ? AccentColor : SurfaceColor)) { e.Graphics.FillRectangle(br, e.Bounds); }
        TextRenderer.DrawText(e.Graphics, this.Items[e.Index].ToString(), this.Font, new Rectangle(e.Bounds.X + 8, e.Bounds.Y, e.Bounds.Width - 16, e.Bounds.Height), sel ? Color.White : this.ForeColor, TextFormatFlags.Left | TextFormatFlags.VerticalCenter);
    }
}

public class StudioTriangleFader : Control {
    public bool IsVertical { get; set; }
    public double Minimum { get; set; }
    public double Maximum { get; set; }
    public double DefaultValue { get; set; }
    private double _val;
    private bool _detentArmed = false;
    private bool _inDetentHold = false;


    public double ApplyDetent(double candidate) {
        double span = Math.Max(0.001, Maximum - Minimum);
        int usablePx = Math.Max(20, (IsVertical ? this.Height : this.Width) - 16);
        double leftRoom  = Math.Abs(DefaultValue - Minimum);
        double rightRoom = Math.Abs(Maximum - DefaultValue);
        double minSide   = Math.Min(leftRoom, rightRoom);
        // На широком бегунке Shift: ~16 px зона захвата и ~28 px удержание в лунке (с защитой узкого края)
        double pxSnap = (!IsVertical && this.Width > 180) ? 16.0 : 13.0;
        double snapR  = span * (pxSnap / usablePx);
        if (minSide > 0.001 && snapR > minSide * 0.85) snapR = minSide * 0.85;
        if (snapR < span * 0.06) snapR = span * 0.06;
        double holdR  = snapR * 1.75; // ощутимая пауза-удержание в центре (~28 px на широком)
        double resetR = holdR * 1.25; // взвод заново сразу после выхода из лунки
        double dist   = Math.Abs(candidate - DefaultValue);
        if (dist > resetR) {
            _detentArmed = true;
            _inDetentHold = false;
            return candidate;
        }
        if (_inDetentHold) {
            if (dist <= holdR) return DefaultValue;
            _inDetentHold = false;
            return candidate;
        }
        if (_detentArmed && dist <= snapR) {
            _detentArmed = false;
            _inDetentHold = true;
            return DefaultValue;
        }
        return candidate;
    }
    public double ApplyStepDetent(double oldVal, double newVal) {
        double span = Math.Max(0.001, Maximum - Minimum);
        double resetR = span * 0.015;
        if (Math.Abs(oldVal - DefaultValue) >= resetR) {
            _detentArmed = true;
        }
        bool crossed = (oldVal < DefaultValue && newVal >= DefaultValue) || (oldVal > DefaultValue && newVal <= DefaultValue);
        if (_detentArmed && crossed) {
            _detentArmed = false;
            _inDetentHold = false;
            return DefaultValue;
        }
        return newVal;
    }
    
    public double Value {
        get { return _val; }
        set {
            double clamped = Math.Max(Minimum, Math.Min(Maximum, Math.Round(value, 3)));
            if (Math.Abs(_val - clamped) > 0.0001) {
                _val = clamped;
                this.Invalidate();
                if (ValueChanged != null) ValueChanged(this, EventArgs.Empty);
            }
        }
    }
    public Color TrackColor { get; set; }
    public Color FillColor { get; set; }
    public Color FlagColor { get; set; }
    public Color BorderColor { get; set; }
    public event EventHandler ValueChanged;
    private bool _dragging = false;

    public StudioTriangleFader() {
        this.DoubleBuffered = true;
        this.SetStyle(ControlStyles.Selectable, true);
        this.IsVertical = true;
        this.Minimum = -50.0;
        this.Maximum = 50.0;
        this.DefaultValue = 0.0;
        this._val = 0.0;
        this.TrackColor = Color.FromArgb(200, 205, 215);
        this.FillColor = Color.FromArgb(217, 38, 38);
        this.FlagColor = Color.FromArgb(217, 38, 38);
        this.BorderColor = Color.FromArgb(140, 146, 160);
        this.Cursor = Cursors.Hand;
    }

    private void UpdateFromPoint(int x, int y) {
        double ratio;
        if (IsVertical) {
            int pad = 8;
            int usable = Math.Max(1, this.Height - pad * 2);
            ratio = 1.0 - Math.Max(0.0, Math.Min(1.0, (double)(y - pad) / usable));
        } else {
            int pad = 8;
            int usable = Math.Max(1, this.Width - pad * 2);
            ratio = Math.Max(0.0, Math.Min(1.0, (double)(x - pad) / usable));
        }
        double span = Maximum - Minimum;
        double raw = Minimum + ratio * span;
        double step = (Control.ModifierKeys & Keys.Shift) == Keys.Shift ? (span * 0.001) : (span * 0.005);
        if (step < 0.001) step = 0.001;
        double stepped = Math.Round(raw / step) * step;
        double prev = _val;
        double next = ApplyDetent(stepped);
        this.Value = next;
        bool landed = (Math.Abs(prev - DefaultValue) > 0.0005 && Math.Abs(_val - DefaultValue) <= 0.0005);
        bool crossed = (prev < DefaultValue && _val > DefaultValue) || (prev > DefaultValue && _val < DefaultValue);
        
    }















    protected override void OnMouseDown(MouseEventArgs e) {
        base.OnMouseDown(e);
        this.Focus();
        if (e.Button == MouseButtons.Left) {
            _dragging = true;
            _inDetentHold = false;
            if (Math.Abs(_val - DefaultValue) > 0.001) _detentArmed = true;
            UpdateFromPoint(e.X, e.Y);
        }
    }

    protected override void OnMouseDoubleClick(MouseEventArgs e) {
        base.OnMouseDoubleClick(e);
        if (e.Button == MouseButtons.Left) this.Value = DefaultValue;
    }

    protected override void OnMouseMove(MouseEventArgs e) {
        base.OnMouseMove(e);
        if (_dragging) UpdateFromPoint(e.X, e.Y);
    }

    protected override void OnMouseUp(MouseEventArgs e) {
        base.OnMouseUp(e);
        _dragging = false;
    }

    protected override void OnMouseWheel(MouseEventArgs e) {
        base.OnMouseWheel(e);
        double step = (Control.ModifierKeys & Keys.Shift) == Keys.Shift ? 5.0 : 0.5;
        this.Value += (e.Delta > 0 ? step : -step);
    }

    protected override bool IsInputKey(Keys keyData) {
        Keys k = keyData & Keys.KeyCode;
        if (k == Keys.Up || k == Keys.Down || k == Keys.Left || k == Keys.Right) return true;
        return base.IsInputKey(keyData);
    }

    protected override void OnKeyDown(KeyEventArgs e) {
        base.OnKeyDown(e);
        double step = e.Shift ? 5.0 : 0.5;
        if (e.KeyCode == Keys.Up || e.KeyCode == Keys.Right) { this.Value += step; e.Handled = true; }
        else if (e.KeyCode == Keys.Down || e.KeyCode == Keys.Left) { this.Value -= step; e.Handled = true; }
        else if (e.KeyCode == Keys.D0 || e.KeyCode == Keys.NumPad0) { this.Value = DefaultValue; e.Handled = true; }
    }

    protected override void OnPaint(PaintEventArgs e) {
        Graphics g = e.Graphics;
        g.SmoothingMode = SmoothingMode.AntiAlias;
        double range = Math.Max(0.0001, Maximum - Minimum);
        double ratio = (_val - Minimum) / range;
        double defRatio = (DefaultValue - Minimum) / range;

        if (IsVertical) {
            int pad = 8;
            int trackH = Math.Max(10, this.Height - pad * 2);
            int cx = this.Width / 2 - 3;

            using (var penBg = new Pen(TrackColor, 3f)) {
                g.DrawLine(penBg, cx, pad, cx, pad + trackH);
            }
            int defY = pad + (int)Math.Round((1.0 - defRatio) * trackH);
            using (var penTick = new Pen(BorderColor, 1.2f)) {
                g.DrawLine(penTick, cx - 5, defY, cx + 5, defY);
            }
            int valY = pad + (int)Math.Round((1.0 - ratio) * trackH);
            using (var penFill = new Pen(FillColor, 3f)) {
                g.DrawLine(penFill, cx, defY, cx, valY);
            }
            Point[] tri = new Point[] {
                new Point(cx + 2, valY),
                new Point(cx + 12, valY - 6),
                new Point(cx + 12, valY + 6)
            };
            using (var brFlag = new SolidBrush(FlagColor)) { g.FillPolygon(brFlag, tri); }
        } else {
            int pad = 8;
            int trackW = Math.Max(10, this.Width - pad * 2);
            int cy = this.Height / 2 + 3;

            using (var penBg = new Pen(TrackColor, 3f)) {
                g.DrawLine(penBg, pad, cy, pad + trackW, cy);
            }
            int defX = pad + (int)Math.Round(defRatio * trackW);
            using (var penTick = new Pen(BorderColor, 1.2f)) {
                g.DrawLine(penTick, defX, cy - 5, defX, cy + 5);
            }
            int valX = pad + (int)Math.Round(ratio * trackW);
            using (var penFill = new Pen(FillColor, 3f)) {
                g.DrawLine(penFill, defX, cy, valX, cy);
            }
            Point[] tri = new Point[] {
                new Point(valX, cy - 2),
                new Point(valX - 6, cy - 12),
                new Point(valX + 6, cy - 12)
            };
            using (var brFlag = new SolidBrush(FlagColor)) { g.FillPolygon(brFlag, tri); }
        }
    }
}



public class StudioFlatScrollBar : Control {
    public bool IsVertical { get; set; }
    private int _min = 0;
    private int _max = 100;
    private int _val = 0;
    private int _viewport = 20;

    public int Minimum { get { return _min; } set { _min = value; Invalidate(); } }
    public int Maximum { get { return _max; } set { _max = Math.Max(_min + 1, value); Invalidate(); } }
    public int ViewportSize { get { return _viewport; } set { _viewport = Math.Max(1, value); Invalidate(); } }
    public int Value {
        get { return _val; }
        set {
            int c = Math.Max(_min, Math.Min(_max, value));
            if (_val != c) {
                _val = c;
                Invalidate();
                if (Scrolled != null) Scrolled(this, EventArgs.Empty);
            }
        }
    }

    public Color TrackColor { get; set; }
    public Color ThumbColor { get; set; }
    public Color ThumbHoverColor { get; set; }
    public Color BorderColor { get; set; }
    public event EventHandler Scrolled;

    private bool _dragging = false;
    private bool _hover = false;
    private int _dragOffset = 0;

    public StudioFlatScrollBar() {
        this.DoubleBuffered = true;
        this.IsVertical = true;
        this.TrackColor = Color.FromArgb(238, 240, 245);
        this.ThumbColor = Color.FromArgb(175, 182, 196);
        this.ThumbHoverColor = Color.FromArgb(217, 38, 38);
        this.BorderColor = Color.FromArgb(210, 214, 224);
        this.Cursor = Cursors.Hand;
    }

    public void SetRangeSilent(int max, int val, int viewport) {
        _max = Math.Max(_min + 1, max);
        _viewport = Math.Max(1, viewport);
        _val = Math.Max(_min, Math.Min(_max, val));
        Invalidate();
    }

    private Rectangle GetThumbRect() {
        int trackLen = IsVertical ? this.Height : this.Width;
        if (trackLen <= 4) return Rectangle.Empty;
        double total = (_max - _min) + _viewport;
        int thumbLen = Math.Max(22, Math.Min(trackLen, (int)Math.Round(trackLen * (_viewport / Math.Max(1.0, total)))));
        int travel = Math.Max(1, trackLen - thumbLen);
        double ratio = (double)(_val - _min) / Math.Max(1, _max - _min);
        int pos = (int)Math.Round(ratio * travel);

        return IsVertical
            ? new Rectangle(1, pos, Math.Max(2, this.Width - 2), thumbLen)
            : new Rectangle(pos, 1, thumbLen, Math.Max(2, this.Height - 2));
    }

    protected override void OnMouseEnter(EventArgs e) { base.OnMouseEnter(e); _hover = true; Invalidate(); }
    protected override void OnMouseLeave(EventArgs e) { base.OnMouseLeave(e); _hover = false; Invalidate(); }

    protected override void OnMouseDown(MouseEventArgs e) {
        base.OnMouseDown(e);
        if (e.Button != MouseButtons.Left) return;
        Rectangle tr = GetThumbRect();
        int mPos = IsVertical ? e.Y : e.X;
        int tPos = IsVertical ? tr.Y : tr.X;
        int tLen = IsVertical ? tr.Height : tr.Width;

        if (tr.Contains(e.Location)) {
            _dragging = true;
            _dragOffset = mPos - tPos;
        } else {
            int trackLen = IsVertical ? this.Height : this.Width;
            int travel = Math.Max(1, trackLen - tLen);
            double ratio = Math.Max(0.0, Math.Min(1.0, (double)(mPos - tLen / 2) / travel));
            this.Value = _min + (int)Math.Round(ratio * (_max - _min));
            _dragging = true;
            _dragOffset = tLen / 2;
        }
    }

    protected override void OnMouseMove(MouseEventArgs e) {
        base.OnMouseMove(e);
        if (!_dragging) return;
        Rectangle tr = GetThumbRect();
        int trackLen = IsVertical ? this.Height : this.Width;
        int tLen = IsVertical ? tr.Height : tr.Width;
        int travel = Math.Max(1, trackLen - tLen);
        int mPos = IsVertical ? e.Y : e.X;
        double ratio = Math.Max(0.0, Math.Min(1.0, (double)(mPos - _dragOffset) / travel));
        this.Value = _min + (int)Math.Round(ratio * (_max - _min));
    }

    protected override void OnMouseUp(MouseEventArgs e) { base.OnMouseUp(e); _dragging = false; }

    protected override void OnPaint(PaintEventArgs e) {
        Graphics g = e.Graphics;
        g.SmoothingMode = SmoothingMode.AntiAlias;
        using (var brBg = new SolidBrush(TrackColor)) {
            g.FillRectangle(brBg, 0, 0, this.Width, this.Height);
        }
        Rectangle tr = GetThumbRect();
        Color tCol = (_hover || _dragging) ? ThumbHoverColor : ThumbColor;
        using (var path = ModernGfx.RoundRect(tr, Math.Min(4, Math.Min(tr.Width, tr.Height) / 2)))
        using (var brThumb = new SolidBrush(tCol)) {
            g.FillPath(brThumb, path);
        }
    }
}
public static class FluidSynthNative {
    [DllImport("kernel32.dll", CharSet = CharSet.Unicode, SetLastError = true)]
    public static extern bool SetDllDirectory(string lpPathName);

    [DllImport("libfluidsynth-3.dll", CallingConvention = CallingConvention.Cdecl)]
    public static extern IntPtr new_fluid_settings();
    [DllImport("libfluidsynth-3.dll", CallingConvention = CallingConvention.Cdecl)]
    public static extern void delete_fluid_settings(IntPtr settings);
    [DllImport("libfluidsynth-3.dll", CallingConvention = CallingConvention.Cdecl)]
    public static extern int fluid_settings_setstr(IntPtr settings, byte[] name, byte[] str);
    [DllImport("libfluidsynth-3.dll", CallingConvention = CallingConvention.Cdecl)]
    public static extern int fluid_settings_setint(IntPtr settings, byte[] name, int val);
    [DllImport("libfluidsynth-3.dll", CallingConvention = CallingConvention.Cdecl)]
    public static extern int fluid_settings_setnum(IntPtr settings, byte[] name, double val);

    [DllImport("libfluidsynth-3.dll", CallingConvention = CallingConvention.Cdecl)]
    public static extern IntPtr new_fluid_synth(IntPtr settings);
    [DllImport("libfluidsynth-3.dll", CallingConvention = CallingConvention.Cdecl)]
    public static extern void delete_fluid_synth(IntPtr synth);
    [DllImport("libfluidsynth-3.dll", CallingConvention = CallingConvention.Cdecl)]
    public static extern int fluid_synth_sfload(IntPtr synth, byte[] filename, int reset_presets);

    [DllImport("libfluidsynth-3.dll", CallingConvention = CallingConvention.Cdecl)]
    public static extern IntPtr new_fluid_audio_driver(IntPtr settings, IntPtr synth);
    [DllImport("libfluidsynth-3.dll", CallingConvention = CallingConvention.Cdecl)]
    public static extern void delete_fluid_audio_driver(IntPtr driver);

    [DllImport("libfluidsynth-3.dll", CallingConvention = CallingConvention.Cdecl)]
    public static extern int fluid_synth_noteon(IntPtr synth, int chan, int key, int vel);
    [DllImport("libfluidsynth-3.dll", CallingConvention = CallingConvention.Cdecl)]
    public static extern int fluid_synth_noteoff(IntPtr synth, int chan, int key);
    [DllImport("libfluidsynth-3.dll", CallingConvention = CallingConvention.Cdecl)]
    public static extern int fluid_synth_cc(IntPtr synth, int chan, int num, int val);
    [DllImport("libfluidsynth-3.dll", CallingConvention = CallingConvention.Cdecl)]
    public static extern int fluid_synth_program_change(IntPtr synth, int chan, int program);
    [DllImport("libfluidsynth-3.dll", CallingConvention = CallingConvention.Cdecl)]
    public static extern int fluid_synth_write_s16(IntPtr synth, int len, short[] lout, int loff, int lincr, short[] rout, int roff, int rincr);

    public static byte[] ToUtf8Z(string s) {
        if (s == null) s = "";
        byte[] b = System.Text.Encoding.UTF8.GetBytes(s);
        byte[] z = new byte[b.Length + 1];
        Array.Copy(b, z, b.Length);
        return z;
    }
}

 public static class WinMfAudioDecoder {
    [DllImport("mfplat.dll")] private static extern int MFStartup(int version, int dwFlags);
    [DllImport("mfplat.dll")] private static extern int MFShutdown();
    [DllImport("mfreadwrite.dll", CharSet = CharSet.Unicode)] private static extern int MFCreateSourceReaderFromURL(string pwszURL, IntPtr pAttributes, out IntPtr ppSourceReader);
    [DllImport("mfplat.dll")] private static extern int MFCreateMediaType(out IntPtr ppMFType);

    private static readonly Guid MFMediaType_Audio = new Guid("73647561-0000-0010-8000-00AA00389B71");
    private static readonly Guid MFAudioFormat_PCM = new Guid("00000001-0000-0010-8000-00AA00389B71");
    private static readonly Guid MF_MT_MAJOR_TYPE = new Guid("48eba18e-f8c9-4687-bf11-0a74c9f96a8f");
    private static readonly Guid MF_MT_SUBTYPE = new Guid("f7e34c9a-42e8-4714-b74b-cb29d72c35e5");
    private static readonly Guid MF_MT_AUDIO_NUM_CHANNELS = new Guid("37e48bf5-645e-4c5b-89de-ada9e29b696a");
    private static readonly Guid MF_MT_AUDIO_SAMPLES_PER_SECOND = new Guid("5faeeae7-0290-4c31-9e8a-c534f68d9dba");
    private static readonly Guid MF_MT_AUDIO_BITS_PER_SAMPLE = new Guid("f2deb57f-40fa-4764-aa33-ed4f2d1ff669");

    [ComImport, Guid("70ae66f2-c809-4e4f-8915-bdcb406b7993"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    private interface IMFSourceReader {
        void GetStreamSelection(int idx, out bool sel); void SetStreamSelection(int idx, bool sel);
        void GetNativeMediaType(int idx, int mIdx, out IntPtr pType); void GetCurrentMediaType(int idx, out IntPtr pType);
        void SetCurrentMediaType(int idx, IntPtr res, IntPtr pType); void SetCurrentPosition(ref Guid fmt, IntPtr pos);
        void ReadSample(int idx, int flags, out int actIdx, out int sFlags, out long ts, out IntPtr pSample);
    }
    [ComImport, Guid("2cd2d921-c447-44a7-a13c-4adabfc247e3"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    private interface IMFAttributes {
        void GetItem(ref Guid k, IntPtr v); void GetItemType(ref Guid k, out int t); void CompareItem(ref Guid k, IntPtr v, out bool r);
        void Compare(IntPtr t, int m, out bool r); void GetUINT32(ref Guid k, out int v); void GetUINT64(ref Guid k, out long v);
        void GetDouble(ref Guid k, out double v); void GetGUID(ref Guid k, out Guid v); void GetStringLength(ref Guid k, out int l);
        void GetString(ref Guid k, [Out, MarshalAs(UnmanagedType.LPWStr)] System.Text.StringBuilder v, int c, out int l);
        void GetAllocatedString(ref Guid k, out IntPtr v, out int l); void GetBlobSize(ref Guid k, out int s);
        void GetBlob(ref Guid k, [Out] byte[] b, int s, out int p); void GetUnknown(ref Guid k, ref Guid r, out IntPtr p);
        void SetItem(ref Guid k, IntPtr v); void DeleteItem(ref Guid k); void DeleteAllItems();
        void SetUINT32(ref Guid k, int v); void SetUINT64(ref Guid k, long v); void SetDouble(ref Guid k, double v); void SetGUID(ref Guid k, ref Guid v);
    }
    [ComImport, Guid("c40a00f2-b93a-4d80-ae8c-5a1c634f58e4"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    private interface IMFSample {
        void GetItem(ref Guid k, IntPtr v); void GetItemType(ref Guid k, out int t); void CompareItem(ref Guid k, IntPtr v, out bool r);
        void Compare(IntPtr t, int m, out bool r); void GetUINT32(ref Guid k, out int v); void GetUINT64(ref Guid k, out long v);
        void GetDouble(ref Guid k, out double v); void GetGUID(ref Guid k, out Guid v); void GetStringLength(ref Guid k, out int l);
        void GetString(ref Guid k, [Out, MarshalAs(UnmanagedType.LPWStr)] System.Text.StringBuilder v, int c, out int l);
        void GetAllocatedString(ref Guid k, out IntPtr v, out int l); void GetBlobSize(ref Guid k, out int s);
        void GetBlob(ref Guid k, [Out] byte[] b, int s, out int p); void GetUnknown(ref Guid k, ref Guid r, out IntPtr p);
        void SetItem(ref Guid k, IntPtr v); void DeleteItem(ref Guid k); void DeleteAllItems();
        void SetUINT32(ref Guid k, int v); void SetUINT64(ref Guid k, long v); void SetDouble(ref Guid k, double v); void SetGUID(ref Guid k, ref Guid v);
        void GetSampleFlags(out int f); void SetSampleFlags(int f); void GetSampleTime(out long t); void SetSampleTime(long t);
        void GetSampleDuration(out long d); void SetSampleDuration(long d); void GetBufferCount(out int c);
        void GetBufferByIndex(int i, out IntPtr b); void ConvertToContiguousBuffer(out IntPtr b);
    }
    [ComImport, Guid("045FA593-8799-42b8-BC8D-8968C6453507"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    private interface IMFMediaBuffer {
        void Lock(out IntPtr p, out int max, out int cur); void Unlock();
        void GetCurrentLength(out int cur); void SetCurrentLength(int cur); void GetMaxLength(out int max);
    }

    public static string FfmpegPath = ""; public static string PythonPath = "";
    public static float[] DecodeStereoFloat(string filePath, int targetSampleRate) {
        if (string.IsNullOrEmpty(filePath) || !System.IO.File.Exists(filePath)) return new float[0];
        WinAudioMci.Close();
        float[] mtaResult = new float[0];
        var mtaThread = new System.Threading.Thread(() => {
            mtaResult = DecodeStereoFloatCore(filePath, targetSampleRate);
        });
        mtaThread.SetApartmentState(System.Threading.ApartmentState.MTA);
        mtaThread.Start();
        mtaThread.Join();
        return mtaResult;
    }
    private static float[] DecodeStereoFloatCore(string filePath, int targetSampleRate) {
        MFStartup(0x00020070, 0);
        IntPtr pReader = IntPtr.Zero, pType = IntPtr.Zero;
        try {
            if (MFCreateSourceReaderFromURL(filePath, IntPtr.Zero, out pReader) < 0 || pReader == IntPtr.Zero) return new float[0];
            var reader = (IMFSourceReader)Marshal.GetObjectForIUnknown(pReader);
            reader.SetStreamSelection(-2, false); reader.SetStreamSelection(-3, true);
            MFCreateMediaType(out pType);
            var attr = (IMFAttributes)Marshal.GetObjectForIUnknown(pType);
            Guid gMaj = MF_MT_MAJOR_TYPE, gSub = MF_MT_SUBTYPE, gCh = MF_MT_AUDIO_NUM_CHANNELS, gSr = MF_MT_AUDIO_SAMPLES_PER_SECOND, gBps = MF_MT_AUDIO_BITS_PER_SAMPLE;
            Guid vAud = MFMediaType_Audio, vPcm = MFAudioFormat_PCM;
            attr.SetGUID(ref gMaj, ref vAud); attr.SetGUID(ref gSub, ref vPcm);
            attr.SetUINT32(ref gCh, 2); attr.SetUINT32(ref gSr, targetSampleRate); attr.SetUINT32(ref gBps, 16);
            reader.SetCurrentMediaType(-3, IntPtr.Zero, pType);
            var outList = new System.Collections.Generic.List<float>(targetSampleRate * 60);
            while (true) {
                int actIdx = 0, flags = 0; long ts = 0; IntPtr pSample = IntPtr.Zero;
                reader.ReadSample(-3, 0, out actIdx, out flags, out ts, out pSample);
                if ((flags & 2) != 0) break;
                if (pSample != IntPtr.Zero) {
                    var sample = (IMFSample)Marshal.GetObjectForIUnknown(pSample);
                    IntPtr pBuf = IntPtr.Zero; sample.ConvertToContiguousBuffer(out pBuf);
                    if (pBuf != IntPtr.Zero) {
                        var buf = (IMFMediaBuffer)Marshal.GetObjectForIUnknown(pBuf);
                        IntPtr ptr = IntPtr.Zero; int maxLen = 0, curLen = 0;
                        buf.Lock(out ptr, out maxLen, out curLen);
                        int samples = curLen / 2; short[] tmp = new short[samples];
                        if (samples > 0) Marshal.Copy(ptr, tmp, 0, samples);
                        buf.Unlock();
                        for (int i = 0; i < samples; i++) outList.Add(tmp[i] / 32768.0f);
                        Marshal.Release(pBuf);
                    }
                    Marshal.Release(pSample);
                }
            }
            if (outList.Count > 0) return outList.ToArray();
        } catch {}
        finally { if (pType != IntPtr.Zero) Marshal.Release(pType); if (pReader != IntPtr.Zero) Marshal.Release(pReader); MFShutdown(); }
        // Нативное декодирование через установленный пакет soundfile (MP3, WAV, FLAC, OGG -> 32-bit stereo float)
        try {
            string pyExe = !string.IsNullOrEmpty(PythonPath) ? PythonPath : "python.exe";
            string pyCode = "import sys,soundfile as sf,numpy as np;d,sr=sf.read(sys.argv[1],dtype='float32',always_2d=True);d=np.repeat(d,2,axis=1) if d.shape[1]==1 else d[:,:2];tsr=int(sys.argv[2]);idx=np.linspace(0,len(d)-1,int(round(len(d)*tsr/sr))) if sr!=tsr and len(d)>0 else None;d=np.column_stack([np.interp(idx,np.arange(len(d)),d[:,c]) for c in range(2)]).astype(np.float32) if idx is not None else d;sys.stdout.buffer.write(d.tobytes())";
            var psi = new System.Diagnostics.ProcessStartInfo {
                FileName = pyExe,
                Arguments = string.Format("-c \"{0}\" \"{1}\" {2}", pyCode, filePath, targetSampleRate),
                UseShellExecute = false, RedirectStandardOutput = true, CreateNoWindow = true
            };
            using (var proc = System.Diagnostics.Process.Start(psi)) {
                using (var ms = new System.IO.MemoryStream()) {
                    proc.StandardOutput.BaseStream.CopyTo(ms);
                    proc.WaitForExit(30000);
                    byte[] raw = ms.ToArray();
                    if (raw.Length >= 8) {
                        float[] res = new float[raw.Length / 4];
                        Buffer.BlockCopy(raw, 0, res, 0, res.Length * 4);
                        return res;
                    }
                }
            }
        } catch {}
        return new float[0];
    }
}

public class MidiNoteEvent {
    public int TrackIndex;
    public int Channel;
    public int Program;
    public int Pitch;
    public int Velocity;
    public double StartSec;
    public double EndSec;
}

public class WinMidiSequencer {
    public class TrackSettings {
        public double Vol = 0.0;
        public double Speed = 100.0;
        public double Shift = 0.0;
        public double Pan = 0.0;
        public double Sustain = 0.0;
        public double Brightness = 0.0;
        public double Attack = 0.0;
        public double Chorus = 0.0;
        public double Vibrato = 0.0;
    }

    private static System.Collections.Generic.List<MidiNoteEvent> _notes = new System.Collections.Generic.List<MidiNoteEvent>();
    private static bool[] _trackEnabled = new bool[64];
    private static TrackSettings[] _trackCfg = new TrackSettings[64];
    private static TrackSettings _masterCfg = new TrackSettings();
    private static double[] _trackAnchorSec = new double[64];
    private static int[] _trackChannel = new int[64];
    private static int[,] _activeCount = new int[16, 128];

    private static string _fsBinDir = "";
    private static string _fsSfPath = "";
    private static double _fsGain = 0.85;
    private static IntPtr _fsSettings = IntPtr.Zero;
    private static IntPtr _fsSynth = IntPtr.Zero;
    private static IntPtr _fsDriver = IntPtr.Zero;
    private static bool _useFluid = false;
    private static IntPtr _hOut = IntPtr.Zero;

    private static volatile bool _paused = true;
    private static volatile bool _running = false;
    private static volatile bool _dirtyCc = false;
    private static volatile bool _forceResync = false;
    private static double _baseSec = 0.0;
    private static System.Diagnostics.Stopwatch _sw = new System.Diagnostics.Stopwatch();
    private static System.Threading.Thread _thread = null;

    public static int MidiVolPct = 100;
    public static int PanBalance = 0;
    public static bool SplitEars = false;
    public static double SyncOffsetSec = 0.0;
    public static double PlaybackRate = 1.0;
    public static int ActiveTrackIndex = 0;
    public static string ActiveEngineName = "Windows MIDI";

    public static bool IsFluidActive() { return _useFluid; }
    public static bool IsFluidAvailable() { return _fsSynth != IntPtr.Zero || (!string.IsNullOrEmpty(_fsBinDir) && !string.IsNullOrEmpty(_fsSfPath) && System.IO.File.Exists(_fsSfPath)); }

    public static void ConfigureFluidSynth(string binDir, string sfPath, double gain) {
        _fsBinDir = binDir ?? "";
        _fsSfPath = sfPath ?? "";
        _fsGain = gain > 0 ? gain : 0.85;
    }

        private static bool _preferFluid = true;
    private static bool _gmInitStarted = false;
    private static readonly object _audioLock = new object();

    public static void SwitchEngine(bool useFluid) {
        _preferFluid = useFluid;
        lock (_audioLock) {
            StopAllNotes();
            if (useFluid && _fsSynth != IntPtr.Zero) {
                _useFluid = true;
                ActiveEngineName = "FluidSynth SF3";
            } else {
                _useFluid = false;
                if (_hOut == IntPtr.Zero) {
                    try { WinMidiOut.midiOutOpen(out _hOut, -1, IntPtr.Zero, IntPtr.Zero, 0); } catch {}
                }
                ActiveEngineName = "Windows MIDI";
            }
            _forceResync = true;
        }
    }

    public static void SwitchEngine(string mode) {
        SwitchEngine(mode != "gm" && mode != "False" && mode != "false");
    }

    public static void Init() {
        for (int i = 0; i < 64; i++) {
            if (_trackCfg[i] == null) _trackCfg[i] = new TrackSettings();
        }
        if (_fsSynth == IntPtr.Zero && !string.IsNullOrEmpty(_fsBinDir) && !string.IsNullOrEmpty(_fsSfPath) && System.IO.File.Exists(_fsSfPath)) {
            try {
                FluidSynthNative.SetDllDirectory(_fsBinDir);
                _fsSettings = FluidSynthNative.new_fluid_settings();
                FluidSynthNative.fluid_settings_setstr(_fsSettings, FluidSynthNative.ToUtf8Z("audio.driver"), FluidSynthNative.ToUtf8Z("waveout"));
                FluidSynthNative.fluid_settings_setint(_fsSettings, FluidSynthNative.ToUtf8Z("audio.period-size"), 1024);
                FluidSynthNative.fluid_settings_setint(_fsSettings, FluidSynthNative.ToUtf8Z("audio.periods"), 4);
                FluidSynthNative.fluid_settings_setnum(_fsSettings, FluidSynthNative.ToUtf8Z("synth.gain"), _fsGain);
                _fsSynth = FluidSynthNative.new_fluid_synth(_fsSettings);
                if (FluidSynthNative.fluid_synth_sfload(_fsSynth, FluidSynthNative.ToUtf8Z(_fsSfPath), 1) >= 0) {
                    _fsDriver = FluidSynthNative.new_fluid_audio_driver(_fsSettings, _fsSynth);
                }
            } catch {}
        }
        _useFluid = _preferFluid && (_fsDriver != IntPtr.Zero);
        ActiveEngineName = _useFluid ? "FluidSynth SF3" : "Windows MIDI";

        if (!_preferFluid && _hOut == IntPtr.Zero) { try { WinMidiOut.midiOutOpen(out _hOut, -1, IntPtr.Zero, IntPtr.Zero, 0); } catch {} } if (!_gmInitStarted && _hOut == IntPtr.Zero) {
            _gmInitStarted = true;
            System.Threading.ThreadPool.QueueUserWorkItem(_ => {
                lock (_audioLock) {
                    if (_hOut == IntPtr.Zero) {
                        try { WinMidiOut.midiOutOpen(out _hOut, -1, IntPtr.Zero, IntPtr.Zero, 0); } catch {}
                    }
                }
            });
        }
        if (!_running) {
            _running = true;
            _thread = new System.Threading.Thread(Loop);
            _thread.IsBackground = true;
            _thread.Start();
        }
    }

    public static void ClearNotes() {
        lock (_notes) { _notes.Clear(); }
        for (int i = 0; i < 64; i++) { _trackAnchorSec[i] = -1.0; _trackChannel[i] = -1; }
    }

    public static void ResetAllTrackParams() {
        _masterCfg = new TrackSettings();
        for (int i = 0; i < 64; i++) _trackCfg[i] = new TrackSettings();
        _dirtyCc = true;
    }

    public static void ResetTrackParams(int trackIdx) {
        if (trackIdx < 0) _masterCfg = new TrackSettings();
        else if (trackIdx < 64) _trackCfg[trackIdx] = new TrackSettings();
        _dirtyCc = true;
    }

    public static void SetTrackEnabled(int trackIdx, bool enabled) {
        if (trackIdx >= 0 && trackIdx < 64) {
            _trackEnabled[trackIdx] = enabled;
            if (!enabled) {
                int ch = _trackChannel[trackIdx];
                if (ch >= 0 && ch < 16) {
                    for (int p = 0; p < 128; p++) {
                        if (_activeCount[ch, p] > 0) { SendNoteOff(ch, p); _activeCount[ch, p] = 0; }
                    }
                    SendCC(ch, 64, 0); SendCC(ch, 123, 0); SendCC(ch, 120, 0);
                }
            } else {
                _forceResync = true;
            }
        }
    }

    public static void AddNote(int trackIdx, int ch, int prog, int pitch, int vel, double startSec, double endSec) {
        lock (_notes) {
            _notes.Add(new MidiNoteEvent { TrackIndex = trackIdx, Channel = ch, Program = prog, Pitch = pitch, Velocity = vel, StartSec = startSec, EndSec = endSec });
        }
        if (trackIdx >= 0 && trackIdx < 64) {
            _trackChannel[trackIdx] = ch;
            if (_trackAnchorSec[trackIdx] < 0 || startSec < _trackAnchorSec[trackIdx]) _trackAnchorSec[trackIdx] = startSec;
        }
    }

    public static void SetTrackParam(int trackIdx, string key, double val) {
        TrackSettings cfg = (trackIdx < 0) ? _masterCfg : (trackIdx < 64 ? _trackCfg[trackIdx] : null);
        if (cfg == null) return;
        switch (key) {
            case "Vol": cfg.Vol = val; break;
            case "Speed": cfg.Speed = val; break;
            case "Shift": cfg.Shift = val; break;
            case "Pan": cfg.Pan = val; break;
            case "Sustain": cfg.Sustain = val; break;
            case "Brightness": cfg.Brightness = val; break;
            case "Attack": cfg.Attack = val; break;
            case "Chorus": cfg.Chorus = val; break;
            case "Vibrato": cfg.Vibrato = val; break;
        }
        _dirtyCc = true;
    }

    public static double GetTrackParam(int trackIdx, string key) {
        TrackSettings cfg = (trackIdx < 0) ? _masterCfg : (trackIdx < 64 ? _trackCfg[trackIdx] : null);
        if (cfg == null) return 0.0;
        switch (key) {
            case "Vol": return cfg.Vol;
            case "Speed": return cfg.Speed;
            case "Shift": return cfg.Shift;
            case "Pan": return cfg.Pan;
            case "Sustain": return cfg.Sustain;
            case "Brightness": return cfg.Brightness;
            case "Attack": return cfg.Attack;
            case "Chorus": return cfg.Chorus;
            case "Vibrato": return cfg.Vibrato;
        }
        return 0.0;
    }

    public static double GetEffectiveDurationSec() {
        double maxEnd = 0.0;
        lock (_notes) {
            for (int i = 0; i < _notes.Count; i++) {
                var n = _notes[i];
                var tc = (n.TrackIndex >= 0 && n.TrackIndex < 64) ? _trackCfg[n.TrackIndex] : null;
                var mc = _masterCfg;
                double trSpd = (tc != null && tc.Speed > 0) ? tc.Speed : 100.0;
                double msSpd = (mc != null && mc.Speed > 0) ? mc.Speed : 100.0;
                double rate = (trSpd / 100.0) * (msSpd / 100.0);
                double anchor = (n.TrackIndex >= 0 && n.TrackIndex < 64 && _trackAnchorSec[n.TrackIndex] >= 0) ? _trackAnchorSec[n.TrackIndex] : n.StartSec;
                double sSec = anchor + ((n.StartSec - anchor) / rate) + ((tc != null) ? tc.Shift : 0.0) + ((mc != null) ? mc.Shift : 0.0);
                double sust = ((tc != null) ? tc.Sustain : 0.0) + ((mc != null) ? mc.Sustain : 0.0);
                double sustScale = sust >= 0.0 ? (1.0 + (sust / 50.0) * 1.8) : Math.Max(0.15, 1.0 + (sust / 50.0) * 0.85);
                double eSec = sSec + Math.Max(0.03, (n.EndSec - n.StartSec) / rate) * sustScale;
                if (eSec > maxEnd) maxEnd = eSec;
            }
        }
        return maxEnd;
    }

    public static double GetEffectiveDurationSec(double baseDur) {
        return Math.Max(baseDur, GetEffectiveDurationSec());
    }

    public static void Play(double fromSec) { _baseSec = fromSec; _sw.Restart(); _paused = false; }
    public static void Pause() { if (!_paused) { _baseSec += _sw.Elapsed.TotalSeconds * PlaybackRate; _sw.Stop(); _paused = true; StopAllNotes(); } }
    public static void Seek(double sec) { _baseSec = sec; if (!_paused) _sw.Restart(); _forceResync = true; StopAllNotes(); }
    public static void SetRate(double rate) { if (!_paused) { _baseSec += _sw.Elapsed.TotalSeconds * PlaybackRate; _sw.Restart(); } PlaybackRate = rate > 0.05 ? rate : 1.0; }
    public static void SyncToAudio(double audioSec) {
        double cur = _paused ? _baseSec : (_baseSec + _sw.Elapsed.TotalSeconds * PlaybackRate);
        if (Math.Abs(cur - audioSec) > 0.08) { _baseSec = audioSec; if (!_paused) _sw.Restart(); }
    }

    private static void SendProgram(int ch, int prog) {
        lock (_audioLock) {
            if (_useFluid && _fsSynth != IntPtr.Zero) FluidSynthNative.fluid_synth_program_change(_fsSynth, ch, prog);
            else if (_hOut != IntPtr.Zero) WinMidiOut.midiOutShortMsg(_hOut, WinMidiOut.PackMsg(0xC0 | (ch & 0x0F), prog, 0));
        }
    }

    private static void SendCC(int ch, int cc, int val) {
        int v = Math.Max(0, Math.Min(127, val));
        lock (_audioLock) {
            if (_useFluid && _fsSynth != IntPtr.Zero) FluidSynthNative.fluid_synth_cc(_fsSynth, ch, cc, v);
            else if (_hOut != IntPtr.Zero) WinMidiOut.midiOutShortMsg(_hOut, WinMidiOut.PackMsg(0xB0 | (ch & 0x0F), cc, v));
        }
    }

    private static void SendNoteOn(int ch, int pitch, int vel) {
        lock (_audioLock) {
            if (_useFluid && _fsSynth != IntPtr.Zero) FluidSynthNative.fluid_synth_noteon(_fsSynth, ch, pitch, vel);
            else if (_hOut != IntPtr.Zero) WinMidiOut.midiOutShortMsg(_hOut, WinMidiOut.PackMsg(0x90 | (ch & 0x0F), pitch, vel));
        }
    }

    private static void SendNoteOff(int ch, int pitch) {
        lock (_audioLock) {
            if (_useFluid && _fsSynth != IntPtr.Zero) FluidSynthNative.fluid_synth_noteoff(_fsSynth, ch, pitch);
            else if (_hOut != IntPtr.Zero) WinMidiOut.midiOutShortMsg(_hOut, WinMidiOut.PackMsg(0x80 | (ch & 0x0F), pitch, 0));
        }
    }

    private static void ApplyTrackLiveCC(int tr) {
        if (tr < 0 || tr >= 64) return;
        int ch = _trackChannel[tr];
        if (ch < 0 || ch >= 16) return;
        var tc = _trackCfg[tr]; var mc = _masterCfg;
double pShift = ((tc != null) ? tc.Pan : 0.0) + ((mc != null) ? mc.Pan : 0.0);
int pan = SplitEars ? 127 : Math.Max(0, Math.Min(127, (int)Math.Round(64.0 + ((PanBalance + pShift) * 63.0 / 100.0))));
SendCC(ch, 10, pan);
double bShift = ((tc != null) ? tc.Brightness : 0.0) + ((mc != null) ? mc.Brightness : 0.0);
double aShift = ((tc != null) ? tc.Attack : 0.0) + ((mc != null) ? mc.Attack : 0.0);
double cShift = ((tc != null) ? tc.Chorus : 0.0) + ((mc != null) ? mc.Chorus : 0.0);
double vShift = ((tc != null) ? tc.Vibrato : 0.0) + ((mc != null) ? mc.Vibrato : 0.0);
SendCC(ch, 74, (int)Math.Round(64.0 + (bShift / 50.0) * 63.0));
SendCC(ch, 73, (int)Math.Round((aShift / 50.0) * 127.0));
SendCC(ch, 93, (int)Math.Round((cShift / 50.0) * 127.0));
SendCC(ch, 1,  (int)Math.Round((vShift / 50.0) * 127.0));
}
public static void StopAllNotes() {
for (int ch = 0; ch < 16; ch++) {
    for (int p = 0; p < 128; p++) {
        if (_activeCount[ch, p] > 0) SendNoteOff(ch, p);
    }
}
Array.Clear(_activeCount, 0, _activeCount.Length);
if (_useFluid && _fsSynth != IntPtr.Zero) {
for (int ch = 0; ch < 16; ch++) { SendCC(ch, 64, 0); SendCC(ch, 123, 0); SendCC(ch, 120, 0); }
} else if (_hOut != IntPtr.Zero) {
WinMidiOut.midiOutReset(_hOut);
}
}
    public static string RenderMixToFile(
        string outWavPath, string audioPath, string mixMode,
        int sampleRate, int bitDepth, double trimStartSec,
        double totalDurationSec, double syncOffsetSec,
        int audioVolPct, int midiVolPct, int panBalance, bool splitEars,
        Action<int, string> onProgress
    ) {
        var sw = System.Diagnostics.Stopwatch.StartNew();
        Action<int, string> log = (pct, msg) => {
            if (onProgress != null) {
                string stamp = string.Format("[{0:00.00}s] ", sw.Elapsed.TotalSeconds);
                onProgress(pct, stamp + msg);
            }
        };

        try {
            Pause();
            double effDur = Math.Max(1.0, totalDurationSec - Math.Max(0.0, trimStartSec));
            int totalFrames = (int)Math.Ceiling(effDur * sampleRate);
            float[] mixL = new float[totalFrames];
            float[] mixR = new float[totalFrames];

            int mTot = (int)(effDur / 60), sTot = (int)(effDur % 60);
            log(2, string.Format("INIT   | Mode: {0} | {1} Hz / {2}-bit | Duration: {3}:{4:D2} ({5:N0} frames)", mixMode, sampleRate, bitDepth, mTot, sTot, totalFrames));

            bool includeMidi  = (mixMode == "Both" || mixMode == "MidiOnly") && _notes.Count > 0 && midiVolPct > 0;
            bool fileOk = !string.IsNullOrEmpty(audioPath) && System.IO.File.Exists(audioPath);
bool includeAudio = (mixMode == "Both" || mixMode == "AudioOnly") && fileOk && audioVolPct > 0;
log(76, string.Format("AUDIO  | Check: mode={0} | fileExists={1} | audioVol={2}% | path={3}", mixMode, fileOk, audioVolPct, audioPath ?? "null"));

            if (includeMidi) {
                var evList = new System.Collections.Generic.List<MidiNoteEvent>();
                int activeTracks = 0;
                for (int t = 0; t < 64; t++) if (_trackEnabled[t]) activeTracks++;

                lock (_notes) {
                    for (int i = 0; i < _notes.Count; i++) {
                        var n = _notes[i];
                        if (n.TrackIndex >= 0 && n.TrackIndex < 64 && !_trackEnabled[n.TrackIndex]) continue;
                        var tc = (n.TrackIndex >= 0 && n.TrackIndex < 64) ? _trackCfg[n.TrackIndex] : null;
                        var mc = _masterCfg;
                        double rate = (((tc != null && tc.Speed > 0) ? tc.Speed : 100.0) / 100.0) * (((mc != null && mc.Speed > 0) ? mc.Speed : 100.0) / 100.0);
                        double anchor = (n.TrackIndex >= 0 && n.TrackIndex < 64 && _trackAnchorSec[n.TrackIndex] >= 0) ? _trackAnchorSec[n.TrackIndex] : n.StartSec;
                        double sSec = anchor + ((n.StartSec - anchor) / rate) + ((tc != null) ? tc.Shift : 0.0) + ((mc != null) ? mc.Shift : 0.0) + syncOffsetSec - trimStartSec;
                        double sust = ((tc != null) ? tc.Sustain : 0.0) + ((mc != null) ? mc.Sustain : 0.0);
                        double sustScale = sust >= 0.0 ? (1.0 + (sust / 50.0) * 1.8) : Math.Max(0.15, 1.0 + (sust / 50.0) * 0.85);
                        double eSec = sSec + Math.Max(0.03, (n.EndSec - n.StartSec) / rate) * sustScale;
                        if (eSec <= 0.0 || sSec >= effDur) continue;
                        double trScale = Math.Max(0.0, (((tc != null) ? tc.Vol : 0.0) + ((mc != null) ? mc.Vol : 0.0) + 50.0) / 50.0);
                        evList.Add(new MidiNoteEvent {
                            TrackIndex = n.TrackIndex, Channel = n.Channel, Program = n.Program,
                            Pitch = n.Pitch, Velocity = Math.Max(1, Math.Min(127, (int)Math.Round(n.Velocity * trScale))),
                            StartSec = Math.Max(0.0, sSec), EndSec = Math.Min(effDur, eSec)
                        });
                    }
                }

                log(10, string.Format("MIDI   | Queued {0:N0} note events (MIDI Vol: {1}%, Sync: {2:+0.000;-0.000;0.000}s)", evList.Count, midiVolPct, syncOffsetSec));

                bool renderedByFluid = false;
                if (!string.IsNullOrEmpty(_fsBinDir) && !string.IsNullOrEmpty(_fsSfPath) && System.IO.File.Exists(_fsSfPath)) {
                    IntPtr offSet = IntPtr.Zero, offSyn = IntPtr.Zero;
                    try {
                        offSet = FluidSynthNative.new_fluid_settings();
                        FluidSynthNative.fluid_settings_setnum(offSet, FluidSynthNative.ToUtf8Z("synth.sample-rate"), (double)sampleRate);
                        FluidSynthNative.fluid_settings_setnum(offSet, FluidSynthNative.ToUtf8Z("synth.gain"), 0.55);
                        FluidSynthNative.fluid_settings_setint(offSet, FluidSynthNative.ToUtf8Z("synth.polyphony"), 256);
                        offSyn = FluidSynthNative.new_fluid_synth(offSet);
                        if (FluidSynthNative.fluid_synth_sfload(offSyn, FluidSynthNative.ToUtf8Z(_fsSfPath), 1) >= 0) {
                            log(14, "SYNTH  | FluidSynth SF3 offline engine initialized -> rendering blocks...");
                            int[] lastP = new int[16];
                            for (int c = 0; c < 16; c++) {
                                lastP[c] = -1;
                                FluidSynthNative.fluid_synth_cc(offSyn, c, 7, 100);
                                FluidSynthNative.fluid_synth_cc(offSyn, c, 11, Math.Max(0, Math.Min(127, (int)Math.Round((midiVolPct / 100.0) * 127.0))));
                                FluidSynthNative.fluid_synth_cc(offSyn, c, 10, Math.Max(0, Math.Min(127, splitEars ? 127 : (int)Math.Round(64.0 + (panBalance * 63.0 / 100.0)))));
                            }
                            for (int tr = 0; tr < 64; tr++) {
                                int ch = _trackChannel[tr];
                                if (ch < 0 || ch >= 16) continue;
                                var tc = _trackCfg[tr]; var mc = _masterCfg;
                                double bShift = ((tc != null) ? tc.Brightness : 0.0) + ((mc != null) ? mc.Brightness : 0.0);
                                double aShift = ((tc != null) ? tc.Attack : 0.0) + ((mc != null) ? mc.Attack : 0.0);
                                double cShift = ((tc != null) ? tc.Chorus : 0.0) + ((mc != null) ? mc.Chorus : 0.0);
                                double vShift = ((tc != null) ? tc.Vibrato : 0.0) + ((mc != null) ? mc.Vibrato : 0.0);
                                FluidSynthNative.fluid_synth_cc(offSyn, ch, 74, Math.Max(0, Math.Min(127, (int)Math.Round(64.0 + (bShift / 50.0) * 63.0))));
                                FluidSynthNative.fluid_synth_cc(offSyn, ch, 73, Math.Max(0, Math.Min(127, (int)Math.Round((aShift / 50.0) * 127.0))));
                                FluidSynthNative.fluid_synth_cc(offSyn, ch, 93, Math.Max(0, Math.Min(127, (int)Math.Round((cShift / 50.0) * 127.0))));
                                FluidSynthNative.fluid_synth_cc(offSyn, ch, 1,  Math.Max(0, Math.Min(127, (int)Math.Round((vShift / 50.0) * 127.0))));
                            }
                            var onMap  = new System.Collections.Generic.Dictionary<int, System.Collections.Generic.List<MidiNoteEvent>>();
                            var offMap = new System.Collections.Generic.Dictionary<int, System.Collections.Generic.List<MidiNoteEvent>>();
                            int block = 512;
                            foreach (var ev in evList) {
                                int bOn = Math.Max(0, (int)(ev.StartSec * sampleRate) / block);
                                int bOff = Math.Max(bOn + 1, (int)(ev.EndSec * sampleRate) / block);
                                if (!onMap.ContainsKey(bOn)) onMap[bOn] = new System.Collections.Generic.List<MidiNoteEvent>();
                                onMap[bOn].Add(ev);
                                if (!offMap.ContainsKey(bOff)) offMap[bOff] = new System.Collections.Generic.List<MidiNoteEvent>();
                                offMap[bOff].Add(ev);
                            }
                            short[] lBuf = new short[block]; short[] rBuf = new short[block];
                            int totalBlocks = (totalFrames + block - 1) / block;
                            int nextStepPct = 20;
                            for (int b = 0; b < totalBlocks; b++) {
                                System.Collections.Generic.List<MidiNoteEvent> listOff, listOn;
                                if (offMap.TryGetValue(b, out listOff)) foreach (var ev in listOff) FluidSynthNative.fluid_synth_noteoff(offSyn, ev.Channel, ev.Pitch);
                                if (onMap.TryGetValue(b, out listOn)) {
                                    foreach (var ev in listOn) {
                                        if (lastP[ev.Channel] != ev.Program) { lastP[ev.Channel] = ev.Program; FluidSynthNative.fluid_synth_program_change(offSyn, ev.Channel, ev.Program); }
                                        FluidSynthNative.fluid_synth_noteon(offSyn, ev.Channel, ev.Pitch, ev.Velocity);
                                    }
                                }
                                int framesNow = Math.Min(block, totalFrames - b * block);
                                FluidSynthNative.fluid_synth_write_s16(offSyn, framesNow, lBuf, 0, 1, rBuf, 0, 1);
                                int baseIdx = b * block;
                                for (int k = 0; k < framesNow; k++) { mixL[baseIdx + k] += lBuf[k] / 32768.0f; mixR[baseIdx + k] += rBuf[k] / 32768.0f; }

                                int curPct = (int)((b * 100L) / Math.Max(1, totalBlocks));
                                if (curPct >= nextStepPct) {
                                    double renSec = (double)(baseIdx + framesNow) / sampleRate;
                                    double rtMult = renSec / Math.Max(0.001, sw.Elapsed.TotalSeconds);
int uiPct = 15 + (int)(curPct * 0.60);
log(uiPct, string.Format("SYNTH  | {0,3}% ({1}:{2:D2} / {3}:{4:D2}) | Speed: {5:0.0}x realtime", curPct, (int)(renSec / 60), (int)(renSec % 60), mTot, sTot, rtMult));
nextStepPct += 20;
}
}
renderedByFluid = true;
}
} finally {
if (offSyn != IntPtr.Zero) FluidSynthNative.delete_fluid_synth(offSyn);
if (offSet != IntPtr.Zero) FluidSynthNative.delete_fluid_settings(offSet);
}
}
if (!renderedByFluid) {
log(20, "SYNTH  | Built-in polyphonic C# soft-synth fallback -> rendering...");
double mScale = (midiVolPct / 100.0) * 0.22;
double panR = splitEars ? 1.0 : Math.Max(0.0, Math.Min(1.0, 0.5 + (panBalance / 200.0)));
double panL = splitEars ? 0.0 : (1.0 - panR);
foreach (var ev in evList) {
int sIdx = Math.Max(0, (int)(ev.StartSec * sampleRate));
int eIdx = Math.Min(totalFrames, (int)(ev.EndSec * sampleRate));
double freq = 440.0 * Math.Pow(2.0, (ev.Pitch - 69) / 12.0);
double amp = (ev.Velocity / 127.0) * mScale;
int len = Math.Max(1, eIdx - sIdx);
for (int i = 0; i < len; i++) {
double t = (double)i / sampleRate;
double env = Math.Min(1.0, t / 0.012) * Math.Min(1.0, (double)(len - i) / (sampleRate * 0.04));
double w = (Math.Sin(2.0 * Math.PI * freq * t) + 0.35 * Math.Sin(4.0 * Math.PI * freq * t)) * amp * env;
mixL[sIdx + i] += (float)(w * panL * 1.4); mixR[sIdx + i] += (float)(w * panR * 1.4);
}
}
log(75, "SYNTH  | 100% soft-synth mix completed");
}
}
if (includeAudio) {
log(78, string.Format("AUDIO  | Decoding backing track (Audio Vol: {0}%, Pan: {1})...", audioVolPct, panBalance));
float[] audStereo = WinMfAudioDecoder.DecodeStereoFloat(audioPath, sampleRate);
int audFrames = audStereo.Length / 2;
int skipFrames = Math.Max(0, (int)(trimStartSec * sampleRate));
double aScale = audioVolPct / 100.0;
double aPanL = splitEars ? 1.0 : Math.Max(0.0, Math.Min(1.0, 0.5 - (panBalance / 200.0))) * 2.0;
double aPanR = splitEars ? 0.0 : Math.Max(0.0, Math.Min(1.0, 0.5 + (panBalance / 200.0))) * 2.0;
aPanL = Math.Min(1.2, aPanL); aPanR = Math.Min(1.2, aPanR);
for (int i = 0; i < totalFrames; i++) {
int srcIdx = skipFrames + i;
if (srcIdx >= audFrames) break;
mixL[i] += (float)(audStereo[srcIdx * 2]     * aScale * aPanL);
mixR[i] += (float)(audStereo[srcIdx * 2 + 1] * aScale * aPanR);
}
log(84, string.Format("AUDIO  | Mixed {0:N0} backing frames into stereo bus", Math.Min(totalFrames, Math.Max(0, audFrames - skipFrames))));
}
float peak = 0.00001f;
for (int i = 0; i < totalFrames; i++) {
float al = Math.Abs(mixL[i]), ar = Math.Abs(mixR[i]);
if (al > peak) peak = al;
if (ar > peak) peak = ar;
}
double peakDb = 20.0 * Math.Log10(Math.Min(1.0, peak));
log(88, string.Format("MASTER | Soft-limiter & PCM encode | Peak: {0:0.0} dBFS | Writing WAV...", peakDb));
string dir = System.IO.Path.GetDirectoryName(outWavPath);
if (!string.IsNullOrEmpty(dir) && !System.IO.Directory.Exists(dir)) System.IO.Directory.CreateDirectory(dir);
int bps = (bitDepth == 24) ? 3 : 2;
int dataBytes = totalFrames * 2 * bps;
using (var fs = new System.IO.FileStream(outWavPath, System.IO.FileMode.Create, System.IO.FileAccess.Write))
using (var bw = new System.IO.BinaryWriter(fs)) {
bw.Write(System.Text.Encoding.ASCII.GetBytes("RIFF")); bw.Write(36 + dataBytes);
bw.Write(System.Text.Encoding.ASCII.GetBytes("WAVE")); bw.Write(System.Text.Encoding.ASCII.GetBytes("fmt "));
bw.Write(16); bw.Write((short)1); bw.Write((short)2); bw.Write(sampleRate);
bw.Write(sampleRate * 2 * bps); bw.Write((short)(2 * bps)); bw.Write((short)bitDepth);
bw.Write(System.Text.Encoding.ASCII.GetBytes("data")); bw.Write(dataBytes);
for (int i = 0; i < totalFrames; i++) {
float l = mixL[i]; float r = mixR[i];
if (l > 0.98f) l = 0.98f + (float)Math.Tanh(l - 0.98f) * 0.019f;
if (l < -0.98f) l = -0.98f + (float)Math.Tanh(l + 0.98f) * 0.019f;
if (r > 0.98f) r = 0.98f + (float)Math.Tanh(r - 0.98f) * 0.019f;
if (r < -0.98f) r = -0.98f + (float)Math.Tanh(r + 0.98f) * 0.019f;
if (bitDepth == 24) {
int il = Math.Max(-8388608, Math.Min(8388607, (int)Math.Round(l * 8388607.0)));
int ir = Math.Max(-8388608, Math.Min(8388607, (int)Math.Round(r * 8388607.0)));
bw.Write((byte)(il & 0xFF)); bw.Write((byte)((il >> 8) & 0xFF)); bw.Write((byte)((il >> 16) & 0xFF));
bw.Write((byte)(ir & 0xFF)); bw.Write((byte)((ir >> 8) & 0xFF)); bw.Write((byte)((ir >> 16) & 0xFF));
} else {
bw.Write((short)Math.Max(-32768, Math.Min(32767, (int)Math.Round(l * 32767.0))));
bw.Write((short)Math.Max(-32768, Math.Min(32767, (int)Math.Round(r * 32767.0))));
}
}
}
double totalRt = effDur / Math.Max(0.001, sw.Elapsed.TotalSeconds);
log(95, string.Format("WAV    | Written {0:0.00} MB in {1:0.00}s ({2:0.0}x realtime)", (dataBytes + 44) / 1048576.0, sw.Elapsed.TotalSeconds, totalRt));
return "OK";
} catch (Exception ex) { return "ERR: " + ex.Message; }
}public static void Shutdown() {
_paused = true;
_running = false;
StopAllNotes();
if (_fsDriver != IntPtr.Zero)   { FluidSynthNative.delete_fluid_audio_driver(_fsDriver); _fsDriver = IntPtr.Zero; }
if (_fsSynth != IntPtr.Zero)    { FluidSynthNative.delete_fluid_synth(_fsSynth); _fsSynth = IntPtr.Zero; }
if (_fsSettings != IntPtr.Zero) { FluidSynthNative.delete_fluid_settings(_fsSettings); _fsSettings = IntPtr.Zero; }
_useFluid = false;
if (_hOut != IntPtr.Zero) { WinMidiOut.midiOutClose(_hOut); _hOut = IntPtr.Zero; } _gmInitStarted = false;
_thread = null;
}







    private static void Loop() {
        var started = new System.Collections.Generic.HashSet<int>();
        var ended = new System.Collections.Generic.HashSet<int>();
        int[] lastProg = new int[0x10];
        for (int c = 0; c < 16; c++) lastProg[c] = -1;
        double lastNow = -1.0;
        int prevMidiVol = 100;








        while (_running) {
       
            if (_paused || (!_useFluid && _hOut == IntPtr.Zero)) {
                started.Clear();
                ended.Clear();
                for (int c = 0; c < 16; c++) lastProg[c] = -1;
                lastNow = -1.0;
                System.Threading.Thread.Sleep(5);
                continue;
            }


            if (MidiVolPct != prevMidiVol) {
                if (MidiVolPct > 0 && prevMidiVol == 0) _forceResync = true;
                prevMidiVol = MidiVolPct;
                for (int tr = 0; tr < 64; tr++) {
                    var c = _trackCfg[tr];
                    var m = _masterCfg;
                    double vShift = ((c != null) ? c.Vol : 0.0) + ((m != null) ? m.Vol : 0.0);
                    double trVolScale = Math.Max(0.0, (vShift + 50.0) / 50.0);
                    int expr = Math.Max(0, Math.Min(127, (int)Math.Round((MidiVolPct / 100.0) * 127.0 * trVolScale)));
                    int ch = -1;
                    lock (_notes) {
                        for (int i = 0; i < _notes.Count; i++) {
                            if (_notes[i].TrackIndex == tr) { ch = _notes[i].Channel; break; }
                        }
                    }
                    if (ch >= 0) SendCC(ch, 11, expr);
                }
            }







            if (_forceResync) {
                _forceResync = false;
                Array.Clear(_activeCount, 0, _activeCount.Length);
                started.Clear();
                ended.Clear();
                for (int c = 0; c < 16; c++) lastProg[c] = -1;
                for (int tr = 0; tr < 64; tr++) ApplyTrackLiveCC(tr);
            }


         if (_dirtyCc) {
             _dirtyCc = false;
             for (int tr = 0; tr < 64; tr++) {
                 if (_trackChannel[tr] >= 0) ApplyTrackLiveCC(tr);
             }
         }



double now = _baseSec + (_sw.Elapsed.TotalSeconds * PlaybackRate);



            if (now < lastNow - 0.05) {
                started.Clear();
                ended.Clear();
                for (int c = 0; c < 16; c++) lastProg[c] = -1;
            }
            lastNow = now;





            lock (_notes) {
                for (int i = 0; i < _notes.Count; i++) {
                    var n = _notes[i];
                    var tc = _trackCfg[n.TrackIndex];
                    var mc = _masterCfg;

                    double trSpd = (tc != null && tc.Speed > 0) ? tc.Speed : 100.0;
                    double msSpd = (mc != null && mc.Speed > 0) ? mc.Speed : 100.0;
                    double totalRate = (trSpd / 100.0) * (msSpd / 100.0);
                    double anchor = (n.TrackIndex >= 0 && n.TrackIndex < 64 && _trackAnchorSec[n.TrackIndex] >= 0) ? _trackAnchorSec[n.TrackIndex] : n.StartSec;


double trShift = (tc != null) ? tc.Shift : 0.0;
double msShift = (mc != null) ? mc.Shift : 0.0;
double scaledStart = anchor + ((n.StartSec - anchor) / totalRate) + trShift + msShift;



                    double origDur = Math.Max(0.03, (n.EndSec - n.StartSec) / totalRate);




                    double sust = ((tc != null) ? tc.Sustain : 0.0) + ((mc != null) ? mc.Sustain : 0.0);
                    double sustScale = sust >= 0.0
                        ? (1.0 + (sust / 50.0) * 1.8)
                        : Math.Max(0.15, 1.0 + (sust / 50.0) * 0.85);
                    double effEnd = scaledStart + origDur * sustScale;
                    
                    if (effEnd <= now && !started.Contains(i)) {
                        started.Add(i);
                        ended.Add(i);
                        continue;
                    }

                    
                    if (effEnd < now - 0.5) continue;

                    if (scaledStart > now + 0.1) continue;


                    if (scaledStart <= now && effEnd > now && !started.Contains(i)) {
                        started.Add(i);
                        if (_trackEnabled[n.TrackIndex] && MidiVolPct > 0) {
                            if (lastProg[n.Channel] != n.Program) {
                                SendProgram(n.Channel, n.Program);
                                lastProg[n.Channel] = n.Program;
                                ApplyTrackLiveCC(n.TrackIndex);
                            }
                            double volShift = ((tc != null) ? tc.Vol : 0.0) + ((mc != null) ? mc.Vol : 0.0);
                            double trVolScale = Math.Max(0.0, (volShift + 50.0) / 50.0);
                            int scaledVel = Math.Max(1, Math.Min(127, (int)Math.Round(n.Velocity * trVolScale)));

                            SendNoteOn(n.Channel, n.Pitch, scaledVel);
                            _activeCount[n.Channel, n.Pitch]++;
                        }
                    } else if (effEnd <= now && started.Contains(i) && !ended.Contains(i)) {
                        ended.Add(i);
                        if (_activeCount[n.Channel, n.Pitch] > 0) {
                            _activeCount[n.Channel, n.Pitch]--;
                            if (_activeCount[n.Channel, n.Pitch] == 0) {
                                SendNoteOff(n.Channel, n.Pitch);
                            }
                        }
                    }
                }
            }
            System.Threading.Thread.Sleep(2);
        }
        


        
    }





}
"@ -ReferencedAssemblies System.Windows.Forms, System.Drawing


