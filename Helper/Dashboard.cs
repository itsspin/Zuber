using System;
using System.ComponentModel;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.IO;
using System.Windows.Forms;

namespace ZuberHelper
{
    internal sealed class Dashboard : Form
    {
        static readonly Color Night = Color.FromArgb(13, 24, 45);
        static readonly Color Navy = Color.FromArgb(24, 42, 68);
        static readonly Color Edge = Color.FromArgb(52, 78, 108);
        static readonly Color White = Color.FromArgb(239, 247, 255);
        static readonly Color Soft = Color.FromArgb(179, 201, 226);
        static readonly Color Mint = Color.FromArgb(97, 235, 215);
        static readonly Color Amber = Color.FromArgb(255, 207, 113);
        readonly Timer timer = new Timer { Interval = 10 * 60 * 1000 };
        readonly ToolTip hints = CreateHints();
        readonly Label folder, status, details, breakdown;
        readonly Label[] figures = new Label[4];
        readonly Bitmap mark;
        readonly ComboBox realm, side;
        readonly CheckBox shared, refresh;
        readonly Button browse, sync;
        readonly float scale;
        bool busy, installed, synced, previewReady, closeAfterSync;
        readonly string settings = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData),
                                                "ZuberHelper", "preferences.txt");

        public Dashboard()
        {
            Text = "Zuber Helper 1.0.1";
            Icon = Icon.ExtractAssociatedIcon(Application.ExecutablePath);
            using (var file = typeof(Dashboard).Assembly.GetManifestResourceStream("Header.png"))
                if (file != null) using (var logo = Image.FromStream(file)) mark = new Bitmap(logo);
            StartPosition = FormStartPosition.CenterScreen;
            FormBorderStyle = FormBorderStyle.FixedSingle;
            MaximizeBox = false;
            DoubleBuffered = true;
            BackColor = Night;
            ForeColor = White;
            AutoScaleMode = AutoScaleMode.None;
            using (Graphics g = CreateGraphics())
                scale = Math.Min(g.DpiX / 96f, Math.Min((Screen.PrimaryScreen.WorkingArea.Height - 60) / 558f,
                                                        (Screen.PrimaryScreen.WorkingArea.Width - 24) / 652f));
            ClientSize = Area(0, 0, 652, 558).Size;
            SuspendLayout();
            string[] choice = Preferences();
            Caption("Zuber Helper", 85, 19, 300, 36, 26, White, true);
            Caption("Summoner discovery for WoW Forever", 87, 55, 316, 24, 14, Soft);

            string[] titles = { "Shared drivers", "Riders", "Clickers", "Total names" };
            string[] descriptions = {
                "All drivers in this realm and faction's shared directory. Only current in-game offers appear on Ride.",
                "Riders in the same directory. Only the count is saved.",
                "Clickers in the same directory. Only the count is saved.",
                "All three roles in this shared directory. These are registrations, not an online player count."
            };
            for (int i = 0; i < titles.Length; i++)
            {
                int x = 46 + i * 150;
                var heading=Caption(titles[i], x, 112, 122, 21, 14, Soft);
                figures[i] = Caption("–", x - 1, 133, 122, 36, 27, i==3 ? White : Mint, true);
                hints.SetToolTip(heading, descriptions[i]);
                hints.SetToolTip(figures[i], descriptions[i]);
            }
            breakdown = Caption("", 46, 175, 566, 24, 13, Soft);
            hints.SetToolTip(breakdown, "Driver hints combine the directory and local history. Recent means seen within 48 hours. Zuber learns channels from live offers. Sync after logout or /reload.");
            Caption("WoW Forever folder", 24, 225, 340, 22, 14, White, true);
            folder = Caption(choice[0], 36, 255, 450, 36, 14, White);
            browse = Add(new ActionButton(false) { Text = "Browse…" }, 510, 254, 118, 38, 14, true);
            browse.Click += Browse;

            shared = Add(new Switch("Read helper.wuber.io at sync. No uploads.")
                { Text = "Use shared directory", Checked = choice[1] == "shared" }, 24, 308, 351, 56, 15, true);
            hints.SetToolTip(shared, "Checks the public list for your realm and faction. If unavailable, uses recent" +
                " local hints from the shared directory or Wuber Helper. Switch off to use Zuber alone.");
            Caption("Realm", 382, 309, 126, 20, 12, Soft);
            Caption("Faction", 515, 309, 113, 20, 12, Soft);
            realm = Picker("Realm", 382, 122, Sync.Realms, Array.IndexOf(Sync.Realms, choice[2]));
            side = Picker("Faction", 515, 113, new[] { "Horde", "Alliance" }, choice[3] == "H" ? 0 : 1);
            shared.CheckedChanged += SourceChanged;
            realm.SelectedIndexChanged += SourceChanged;
            side.SelectedIndexChanged += SourceChanged;
            refresh = Add(new Switch("After syncing, refresh every 10 minutes until you close this window.")
                { Text = "Keep updated while open" }, 24, 373, 604, 56, 15, true);
            refresh.CheckedChanged += delegate { timer.Enabled = refresh.Checked && synced && !busy; };
            timer.Tick += delegate { if (refresh.Checked && synced) Start(true, true); };

            status = Caption("Reading local files…", 24, 447, 420, 23, 15, Mint, true);
            details = Caption("", 24, 471, 420, 41, 13, Soft);
            details.TextAlign = ContentAlignment.TopLeft;
            sync = Add(new ActionButton(true) { Text = "Sync now", Enabled = false }, 465, 454, 163, 47, 15, true);
            sync.Click += delegate { Start(previewReady); };
            Caption("Restart WoW after first install. Use /reload for updates and /zub helper for status.",
                24, 519, 607, 23, 13, Soft);
            ResumeLayout(false);
        }

        // Remember explicit choices only. Opening the app always starts with a
        // local preview, even when the last session was set to refresh.
        string[] Preferences()
        {
            try
            {
                FileInfo info = new FileInfo(settings);
                if (info.Exists && info.Length <= 2048 && (info.Attributes & FileAttributes.ReparsePoint) == 0)
                {
                    string[] p = File.ReadAllLines(settings);
                    if (p.Length == 4 && p[0].Length > 3 && p[0][1] == ':' && p[0][2] == '\\' &&
                        p[0].IndexOfAny(Path.GetInvalidPathChars()) < 0 && Path.GetFullPath(p[0]) == p[0] &&
                        (p[1] == "shared" || p[1] == "local") && Array.IndexOf(Sync.Realms, p[2]) >= 0 &&
                        (p[3] == "H" || p[3] == "A")) return p;
                }
            }
            catch (IOException) { }
            catch (UnauthorizedAccessException) { }
            catch (ArgumentException) { }
            catch (NotSupportedException) { }
            return new[] { Sync.DefaultRoot(), "shared", Sync.Realms[5], "H" };
        }

        bool Remember(string path, bool include, string world, string faction)
        {
            try
            {
                DirectoryInfo dir = Directory.CreateDirectory(Path.GetDirectoryName(settings));
                if ((dir.Attributes & FileAttributes.ReparsePoint) != 0 ||
                    (File.Exists(settings) && (File.GetAttributes(settings) & FileAttributes.ReparsePoint) != 0)) return false;
                File.WriteAllLines(settings, new[] { path, include ? "shared" : "local", world, faction });
                return true;
            }
            catch (IOException) { return false; }
            catch (UnauthorizedAccessException) { return false; }
        }

        Rectangle Area(int x, int y, int w, int h)
        {
            return Rectangle.Round(new RectangleF(x * scale, y * scale, w * scale, h * scale));
        }

        T Add<T>(T widget, int x, int y, int w, int h, int size, bool bold = false) where T : Control
        {
            widget.Font = new Font("Segoe UI", size * scale, bold ? FontStyle.Bold : FontStyle.Regular, GraphicsUnit.Pixel);
            widget.Bounds = Area(x, y, w, h);
            Controls.Add(widget);
            return widget;
        }

        Label Caption(string caption, int x, int y, int w, int h, int size, Color color, bool bold = false)
        {
            return Add(new Label { Text = caption, AutoEllipsis = true, UseMnemonic = false, BackColor = Color.Transparent,
                ForeColor = color, TextAlign = ContentAlignment.MiddleLeft }, x, y, w, h, size, bold);
        }

        ComboBox Picker(string name, int x, int width, string[] items, int selected)
        {
            ComboBox box = Add(new Selector { AccessibleName = name, DropDownStyle = ComboBoxStyle.DropDownList,
                DrawMode = DrawMode.OwnerDrawFixed, FlatStyle = FlatStyle.Flat, BackColor = Navy,
                ForeColor = White }, x, 332, width, 28, 14);
            box.ItemHeight = Area(0, 0, 0, 20).Height;
            box.DrawItem += delegate(object sender, DrawItemEventArgs e) {
                if (e.Index < 0) return;
                bool active = (e.State & DrawItemState.Selected) != 0 && (e.State & DrawItemState.ComboBoxEdit) == 0;
                using (Brush b = new SolidBrush(active ? Edge : Navy)) e.Graphics.FillRectangle(b, e.Bounds);
                TextRenderer.DrawText(e.Graphics, items[e.Index], box.Font, e.Bounds, box.Enabled ? White : Soft,
                    TextFormatFlags.VerticalCenter | TextFormatFlags.SingleLine | TextFormatFlags.EndEllipsis);
                e.DrawFocusRectangle();
            };
            box.Items.AddRange(items);
            box.SelectedIndex = selected;
            return box;
        }

        protected override void OnShown(EventArgs e)
        {
            base.OnShown(e);
            Start(false);
        }

        void Browse(object sender, EventArgs e)
        {
            timer.Stop();
            using (FolderBrowserDialog dialog = new FolderBrowserDialog {
                SelectedPath = folder.Text, Description = "Choose the _forever_ folder inside World of Warcraft.",
                ShowNewFolderButton = false })
            {
                if (dialog.ShowDialog(this) == DialogResult.OK)
                {
                    folder.Text = dialog.SelectedPath;
                    SourceChanged(sender, e);
                }
                else timer.Enabled = refresh.Checked && synced;
            }
        }

        void SourceChanged(object sender, EventArgs e)
        {
            refresh.Checked = synced = false;
            Start(false);
        }

        void SetBusy(bool working)
        {
            busy = working;
            shared.Enabled = refresh.Enabled = browse.Enabled = sync.Enabled = !working;
            side.Enabled = realm.Enabled = shared.Checked && !working;
        }

        void Message(string heading, string line, Color accent)
        {
            status.ForeColor = accent;
            status.Text = heading;
            details.Text = line;
            hints.SetToolTip(details, line);
        }

        void Start(bool write, bool automatic = false)
        {
            if (busy || IsDisposed || Disposing) return;
            timer.Stop();
            SetBusy(true);
            string path = folder.Text, world = realm.Text, faction = side.SelectedIndex == 0 ? "H" : "A";
            bool include = shared.Checked;
            hints.SetToolTip(folder, path);
            Message(write ? "Syncing…" : "Checking local files…", "", Soft);
            if (!write)
            {
                foreach (Label value in figures) value.Text = "–";
                breakdown.Text = "";
            }
            BackgroundWorker work = new BackgroundWorker();
            work.DoWork += delegate(object sender, DoWorkEventArgs e) {
                e.Result = Sync.Run(path, include, write, world, faction);
            };
            work.RunWorkerCompleted += delegate(object sender, RunWorkerCompletedEventArgs e) {
                work.Dispose();
                if (IsDisposed || Disposing) return;
                SetBusy(false);
                if (closeAfterSync) { Close(); return; }
                if (e.Error != null)
                {
                    synced = refresh.Checked = false;
                    previewReady = write;
                    sync.Text = write ? "Retry sync" : "Check again";
                    Message(write ? "Sync stopped" : "Check the game folder", e.Error.Message, Amber);
                    return;
                }
                Display((Report)e.Result, write);
                if (write && !automatic && !Remember(path, include, world, faction))
                    Message(status.Text, details.Text + " Could not remember your settings.", Amber);
                timer.Enabled = refresh.Checked && synced;
            };
            work.RunWorkerAsync();
        }

        void Display(Report report, bool write)
        {
            bool firstInstall = !installed && write;
            previewReady = true;
            installed = report.Installed;
            synced = write;
            int[] counts={report.ListDrivers,report.Riders,report.Clickers,report.ListDrivers+report.Riders+report.Clickers};
            for (int i=0;i<counts.Length;i++)
                figures[i].Text=report.ListDrivers<0 ? "–" : counts[i].ToString("N0");
            breakdown.Text=String.Format("{0:N0} driver hints   ·   {1:N0} seen in 48h   ·   {2:N0} local   ·   {3:N0} channels   ·   {4:N0} server IDs",
                report.Drivers, report.Recent, report.Local, report.Routes, report.Servers);
            sync.Text = installed ? "Sync now" : "Install helper";
            string title = !write ? "Local preview" : firstInstall ? "Installed   ·   Restart WoW" :
                (report.Changed ? "Updated" : "No changes") + "   ·   " + DateTime.Now.ToShortTimeString();
            string hint = write ? "Open /zub helper in game to check your directory." :
                shared.Checked ? "Sync to fetch " + realm.Text + " " + side.Text + " hints and save them with your local directory." :
                "Only Zuber's local discoveries will be used.";
            Message(title, String.IsNullOrWhiteSpace(report.Note) ? hint : report.Note, Mint);
        }

        protected override void OnFormClosing(FormClosingEventArgs e)
        {
            if (busy && e.CloseReason == CloseReason.UserClosing)
            {
                e.Cancel = closeAfterSync = true;
                Message("Finishing before closing…", "", Soft);
            }
            base.OnFormClosing(e);
        }

        protected override void Dispose(bool disposing)
        {
            if (disposing) { timer.Dispose(); hints.Dispose(); if (mark!=null) mark.Dispose(); }
            base.Dispose(disposing);
        }

        static ToolTip CreateHints()
        {
            var tip = new ToolTip { AutoPopDelay = 14000, OwnerDraw = true };
            const TextFormatFlags flags = TextFormatFlags.NoPrefix | TextFormatFlags.WordBreak;
            tip.Popup += delegate(object sender, PopupEventArgs e) {
                if (e.AssociatedControl == null) return;
                using (Font font = SystemFonts.MessageBoxFont)
                {
                    int width = Math.Min(24 * font.Height, Screen.FromControl(e.AssociatedControl).WorkingArea.Width - 40);
                    var text = TextRenderer.MeasureText(tip.GetToolTip(e.AssociatedControl), font,
                        new Size(width, Int32.MaxValue), flags);
                    e.ToolTipSize = new Size(Math.Min(text.Width, width) + 20, text.Height + 16);
                }
            };
            tip.Draw += delegate(object sender, DrawToolTipEventArgs e) {
                using (var bg = new SolidBrush(Navy)) e.Graphics.FillRectangle(bg, e.Bounds);
                ControlPaint.DrawBorder(e.Graphics, e.Bounds, Edge, ButtonBorderStyle.Solid);
                using (Font font = SystemFonts.MessageBoxFont)
                    TextRenderer.DrawText(e.Graphics, e.ToolTipText, font,
                        Rectangle.Inflate(e.Bounds, -10, -8), White, flags | TextFormatFlags.EndEllipsis);
            };
            return tip;
        }

        static void Card(Graphics g, Rectangle rect, int radius, Color top, Color bottom, Color line)
        {
            using (GraphicsPath path = new GraphicsPath())
            using (LinearGradientBrush fill = new LinearGradientBrush(rect, top, bottom, 90f))
            using (Pen border = new Pen(line))
            {
                int d = 2 * radius;
                path.AddArc(rect.Left, rect.Top, d, d, 180, 90);
                path.AddArc(rect.Right - d, rect.Top, d, d, 270, 90);
                path.AddArc(rect.Right - d, rect.Bottom - d, d, d, 0, 90);
                path.AddArc(rect.Left, rect.Bottom - d, d, d, 90, 90);
                path.CloseFigure();
                g.FillPath(fill, path);
                g.DrawPath(border, path);
            }
        }

        // Draw a small portal over the night skyline at the user's display resolution.
        static void Horizon(Graphics g)
        {
            GraphicsState state = g.Save();
            g.SetClip(new Rectangle(0, 0, 652, 100), CombineMode.Intersect);
            using (GraphicsPath sky = new GraphicsPath())
            {
                sky.AddEllipse(307, -48, 444, 210);
                using (PathGradientBrush glow = new PathGradientBrush(sky))
                {
                    glow.CenterColor = Color.FromArgb(44, 139, 162);
                    glow.SurroundColors = new[] { Night };
                    g.FillPath(glow, sky);
                }
            }
            Random stars = new Random(91);
            for (int i = 0; i < 69; i++)
                g.FillEllipse(i % 3 == 0 ? Brushes.AliceBlue : Brushes.LightCyan,
                    stars.Next(374, 650), stars.Next(1, 84), 1.4f, 1.4f);
            for (int layer = 0; layer <= 1; layer++)
            using (Brush ridge = new SolidBrush(layer == 0 ? Color.FromArgb(32, 60, 98) : Night))
                for (int x = 365; x < 666; x += 13)
                {
                    int y = stars.Next(45, 70) + 14 * layer;
                    g.FillPolygon(ridge, new[] { new Point(x - 33, 100), new Point(x, y), new Point(x + 44, 100) });
                }
            using (Brush portal = new LinearGradientBrush(new Rectangle(496, 18, 72, 72),
                Color.FromArgb(30, 237, 211), Color.FromArgb(38, 78, 166), 75f))
            using (Pen rim = new Pen(Mint, 2))
            using (Pen arc = new Pen(Color.FromArgb(154, 177, 255, 255), 1.4f))
            {
                g.FillEllipse(portal, 496, 18, 72, 72);
                g.DrawEllipse(rim, 496, 18, 72, 72);
                for (int r = 6; r < 46; r += 7)
                    g.DrawArc(arc, 532-r, 54-r, r*2, r*2, 16*r, 252);
                using (Brush steps = new SolidBrush(Night)) g.FillRectangle(steps, 484, 85, 101, 14);
                g.DrawLine(rim, 493, 85, 571, 85);
                g.DrawLine(arc, 486, 90, 578, 90);
                g.DrawLine(arc, 478, 95, 586, 95);
            }
            g.Restore(state);
        }

        protected override void OnPaint(PaintEventArgs e)
        {
            base.OnPaint(e);
            if (scale <= 0) return;
            Graphics g = e.Graphics;
            GraphicsState saved = g.Save();
            g.SmoothingMode = SmoothingMode.AntiAlias;
            g.ScaleTransform(scale, scale);
            if (e.ClipRectangle.Top < 102 * scale)
            {
                Horizon(g);
                if (mark != null)
                {
                    g.InterpolationMode=InterpolationMode.HighQualityBicubic;
                    using (var mask = new GraphicsPath())
                    {
                        var state=g.Save();
                        mask.AddEllipse(25,23,49,49);
                        g.SetClip(mask,CombineMode.Intersect);
                        g.DrawImage(mark,25,23,49,49);
                        g.Restore(state);
                    }
                }
                else if (Icon != null)
                {
                    GraphicsState state = g.Save();
                    g.ResetTransform();
                    g.DrawIcon(Icon, Area(25, 23, 49, 49));
                    g.Restore(state);
                }
            }
            Card(g, new Rectangle(24, 100, 604, 110), 14, Navy, Color.FromArgb(18, 34, 58), Edge);
            Card(g, new Rectangle(24, 254, 472, 38), 9, Navy, Navy, Edge);
            using (Pen line = new Pen(Edge))
            {
                for (int i=0;i<3;i++) g.DrawLine(line, 172+i*150, 118, 172+i*150, 162);
                g.DrawLine(line, 24, 437, 628, 437);
            }
            g.Restore(saved);
        }

        // ButtonBase can skip background painting and reuse a sibling's buffer.
        // Clear the entire invalidated area, including the corners and text gaps.
        const ControlStyles Painted = ControlStyles.UserPaint | ControlStyles.AllPaintingInWmPaint |
            ControlStyles.OptimizedDoubleBuffer | ControlStyles.ResizeRedraw | ControlStyles.Opaque;
        const TextFormatFlags CaptionFlags = TextFormatFlags.PreserveGraphicsClipping |
            TextFormatFlags.PreserveGraphicsTranslateTransform | TextFormatFlags.NoPrefix |
            TextFormatFlags.SingleLine | TextFormatFlags.EndEllipsis;

        static Graphics StartPaint(PaintEventArgs e)
        {
            Graphics g = e.Graphics;
            using (var bg = new SolidBrush(Night)) g.FillRectangle(bg, e.ClipRectangle);
            g.SmoothingMode = SmoothingMode.AntiAlias;
            return g;
        }

        sealed class Selector : ComboBox
        {
            public Selector()
            {
                SetStyle(Painted, true);
            }

            protected override void OnPaint(PaintEventArgs e)
            {
                Graphics g = StartPaint(e);
                Card(g, new Rectangle(0, 0, Width - 1, Height - 1), Height / 4, Navy, Navy, Focused ? Mint : Edge);
                Color shade = Enabled ? White : Soft;
                TextRenderer.DrawText(g, Text, Font, new Rectangle(Height / 4, 0, Width - Height, Height),
                    shade, TextFormatFlags.VerticalCenter | CaptionFlags);
                int x = Width - Height / 2, y = Height / 2, r = Height / 7;
                using (Pen arrow = new Pen(shade, 1.7f))
                    g.DrawLines(arrow, new[] { new Point(x-r, y-r/2), new Point(x, y+r/2), new Point(x+r, y-r/2) });
            }
        }

        sealed class ActionButton : Button
        {
            readonly bool primary;
            public ActionButton(bool primary)
            {
                this.primary = primary;
                Cursor = Cursors.Hand;
                FlatStyle = FlatStyle.Flat;
                SetStyle(Painted, true);
            }
            protected override void OnPaint(PaintEventArgs e)
            {
                Graphics g = StartPaint(e);
                bool hover = Enabled && ClientRectangle.Contains(PointToClient(MousePosition));
                bool main = Enabled && primary;
                Color top = main ? (hover ? Color.Aquamarine : Mint) : (hover ? Edge : Navy);
                Card(g, new Rectangle(0, 0, Width - 1, Height - 1), Height / 4, top,
                    main ? Color.FromArgb(43, 185, 204) : Navy, Focused ? White : main ? Mint : Edge);
                TextRenderer.DrawText(g, Text, Font, ClientRectangle, main ? Night : Enabled ? White : Soft,
                    TextFormatFlags.HorizontalCenter | TextFormatFlags.VerticalCenter | CaptionFlags);
            }
        }

        sealed class Switch : CheckBox
        {
            public Switch(string description)
            {
                AccessibleDescription = description;
                Cursor = Cursors.Hand;
                AutoSize = false;
                SetStyle(Painted, true);
            }
            protected override void OnPaint(PaintEventArgs e)
            {
                Graphics g = StartPaint(e);
                int r = Math.Max(5, Height / 6), d = 2 * r, y = Height / 2 - r;
                Color color = Checked && Enabled ? Mint : Edge;
                Card(g, new Rectangle(1, y, d * 2, d), r, color, color, Focused ? White : color);
                g.FillEllipse(Checked && Enabled ? Brushes.MidnightBlue : Brushes.White,
                    Checked ? d + 4 : 4, y + 3, d - 6, d - 6);
                int x = d * 2 + 13;
                TextRenderer.DrawText(g, Text, Font, new Rectangle(x, 2, Width - x, Height / 2),
                    Enabled ? White : Soft, TextFormatFlags.VerticalCenter | CaptionFlags);
                using (Font info = new Font(Font.FontFamily, Font.Size * .86f, GraphicsUnit.Pixel))
                    TextRenderer.DrawText(g, AccessibleDescription, info, new Rectangle(x, Height / 2, Width - x, Height / 2),
                        Soft, TextFormatFlags.Top | CaptionFlags);
            }
        }
    }
}
