// WinForms can reuse any previous control's double buffer on a repaint.
// Exercise the real owner-drawn controls offscreen with deliberately stale pixels.
using System;
using System.Drawing;
using System.Reflection;
using System.Windows.Forms;
using ZuberHelper;

internal static class HelperPaint
{
    static readonly Color Night = Color.FromArgb(13, 24, 45);

    static void Paint(Control control, Bitmap canvas, Rectangle clip)
    {
        using (var g = Graphics.FromImage(canvas))
        using (var e = new PaintEventArgs(g, clip))
        {
            g.SetClip(clip);
            control.GetType().GetMethod("OnPaint", BindingFlags.NonPublic | BindingFlags.Instance)
                .Invoke(control, new object[] { e });
        }
    }

    static void Check(Control c, Rectangle clip)
    {
        using (var clean = new Bitmap(c.Width, c.Height))
        using (var reused = new Bitmap(c.Width, c.Height))
        {
            using (Graphics g = Graphics.FromImage(clean)) g.Clear(Night);
            using (Graphics g = Graphics.FromImage(reused)) g.Clear(Color.Magenta);
            Paint(c, clean, clip);
            Paint(c, reused, clip);
            for (int y = 0; y < c.Height; y++)
            for (int x = 0; x < c.Width; x++)
            {
                Color expected = clip.Contains(x, y) ? clean.GetPixel(x, y) : Color.Magenta;
                if (reused.GetPixel(x, y).ToArgb() != expected.ToArgb())
                    throw new Exception(c.GetType().Name + " left stale pixels or exceeded its clip at " + x + ", " + y);
            }
        }
    }

    static void Exercise(string name, int width, int height, params object[] args)
    {
        var type = typeof(Dashboard).GetNestedType(name, BindingFlags.NonPublic);
        using (var c = (Control)Activator.CreateInstance(type, args))
        {
            c.Text = "Sync now";
            foreach (float scale in new[] { .85f, 1f, 1.25f, 1.5f })
            using (var font = new Font("Segoe UI", 14*scale, FontStyle.Bold, GraphicsUnit.Pixel))
            {
                c.Font = font;
                c.Size = new Size((int)(width*scale), (int)(height*scale));
                foreach (bool enabled in new[] { false, true })
                {
                    c.Enabled = enabled;
                    if (c is CheckBox) ((CheckBox)c).Checked = enabled;
                    Check(c, c.ClientRectangle);
                    Check(c, new Rectangle(4, 3, c.Width / 3, c.Height / 2));
                }
            }
        }
    }

    [STAThread]
    static void Main()
    {
        Application.EnableVisualStyles();
        Application.SetCompatibleTextRenderingDefault(false);
        Exercise("Switch", 351, 56, "Use the shared directory");
        Exercise("Switch", 604, 56, "Automatic updates");
        Exercise("ActionButton", 118, 38, false);
        Exercise("ActionButton", 163, 47, true);
        Exercise("Selector", 122, 28);
        Console.WriteLine("Passed full and clipped repaints of all five helper controls at four scales.");
    }
}
