using System;
using System.Drawing;
using System.Drawing.Imaging;
using System.Runtime.InteropServices;
using System.Collections.Generic;

namespace LucidSnooker.Automation
{
    public sealed class BallRegion
    {
        public int index { get; set; }
        public int value { get; set; }
        public double screen_x { get; set; }
        public double screen_y { get; set; }
        public double radius_pixels { get; set; }
    }

    public sealed class ImageMetrics
    {
        public double mean_red { get; set; }
        public double mean_green { get; set; }
        public double mean_blue { get; set; }
        public double mean_luminance { get; set; }
        public double mean_saturation { get; set; }
        public double clipped_any_fraction { get; set; }
        public double near_white_fraction { get; set; }
        public double dark_fraction { get; set; }
    }

    public sealed class BallRoiMetrics
    {
        public int index { get; set; }
        public int value { get; set; }
        public int sample_pixels { get; set; }
        public double clipped_any_fraction { get; set; }
        public double near_white_fraction { get; set; }
        public double mean_luminance { get; set; }
        public bool valid { get; set; }
    }

    public sealed class PixelAuditResult
    {
        public string schema { get; set; }
        public string status { get; set; }
        public int width { get; set; }
        public int height { get; set; }
        public long compared_pixels { get; set; }
        public double mean_absolute_channel_difference { get; set; }
        public double changed_pixel_fraction_over_8 { get; set; }
        public ImageMetrics image_a { get; set; }
        public ImageMetrics image_b { get; set; }
        public BallRoiMetrics[] ball_rois_a { get; set; }
        public BallRoiMetrics[] ball_rois_b { get; set; }
        public double white_ball_clipped_fraction_a { get; set; }
        public double white_ball_clipped_fraction_b { get; set; }
        public double red_balls_mean_clipped_fraction_a { get; set; }
        public double red_balls_mean_clipped_fraction_b { get; set; }
    }

    public static class PixelAudit
    {
        private sealed class PixelBuffer : IDisposable
        {
            public Bitmap Bitmap;
            public byte[] Bytes;
            public int Width;
            public int Height;
            public int Stride;

            public PixelBuffer(string path)
            {
                using (Bitmap source = new Bitmap(path))
                {
                    Width = source.Width;
                    Height = source.Height;
                    Bitmap = new Bitmap(Width, Height, PixelFormat.Format32bppArgb);
                    using (Graphics g = Graphics.FromImage(Bitmap))
                    {
                        g.DrawImageUnscaled(source, 0, 0);
                    }
                }

                Rectangle rect = new Rectangle(0, 0, Width, Height);
                BitmapData data = Bitmap.LockBits(rect, ImageLockMode.ReadOnly, PixelFormat.Format32bppArgb);
                try
                {
                    Stride = Math.Abs(data.Stride);
                    Bytes = new byte[Stride * Height];
                    Marshal.Copy(data.Scan0, Bytes, 0, Bytes.Length);
                }
                finally
                {
                    Bitmap.UnlockBits(data);
                }
            }

            public void Dispose()
            {
                if (Bitmap != null) Bitmap.Dispose();
            }
        }

        private static int Offset(PixelBuffer p, int x, int y)
        {
            return y * p.Stride + x * 4;
        }

        private static ImageMetrics MeasureImage(PixelBuffer p)
        {
            double rSum = 0, gSum = 0, bSum = 0, lumaSum = 0, satSum = 0;
            long clipped = 0, white = 0, dark = 0;
            long count = (long)p.Width * p.Height;
            for (int y = 0; y < p.Height; y++)
            {
                for (int x = 0; x < p.Width; x++)
                {
                    int o = Offset(p, x, y);
                    int b = p.Bytes[o], g = p.Bytes[o + 1], r = p.Bytes[o + 2];
                    int max = Math.Max(r, Math.Max(g, b));
                    int min = Math.Min(r, Math.Min(g, b));
                    rSum += r; gSum += g; bSum += b;
                    lumaSum += 0.2126 * r + 0.7152 * g + 0.0722 * b;
                    satSum += max == 0 ? 0.0 : (double)(max - min) / max;
                    if (r >= 250 || g >= 250 || b >= 250) clipped++;
                    if (r >= 250 && g >= 250 && b >= 250) white++;
                    if (max <= 5) dark++;
                }
            }
            return new ImageMetrics {
                mean_red = rSum / count,
                mean_green = gSum / count,
                mean_blue = bSum / count,
                mean_luminance = lumaSum / count,
                mean_saturation = satSum / count,
                clipped_any_fraction = (double)clipped / count,
                near_white_fraction = (double)white / count,
                dark_fraction = (double)dark / count
            };
        }

        private static BallRoiMetrics[] MeasureBalls(PixelBuffer p, BallRegion[] regions)
        {
            List<BallRoiMetrics> results = new List<BallRoiMetrics>();
            foreach (BallRegion region in regions)
            {
                double radius = Math.Max(2.0, region.radius_pixels * 0.72);
                int left = Math.Max(0, (int)Math.Floor(region.screen_x - radius));
                int right = Math.Min(p.Width - 1, (int)Math.Ceiling(region.screen_x + radius));
                int top = Math.Max(0, (int)Math.Floor(region.screen_y - radius));
                int bottom = Math.Min(p.Height - 1, (int)Math.Ceiling(region.screen_y + radius));
                long count = 0, clipped = 0, white = 0;
                double luma = 0;
                double rr = radius * radius;
                for (int y = top; y <= bottom; y++)
                {
                    for (int x = left; x <= right; x++)
                    {
                        double dx = x - region.screen_x;
                        double dy = y - region.screen_y;
                        if (dx * dx + dy * dy > rr) continue;
                        int o = Offset(p, x, y);
                        int b = p.Bytes[o], g = p.Bytes[o + 1], r = p.Bytes[o + 2];
                        int max = Math.Max(r, Math.Max(g, b));
                        if (r >= 250 || g >= 250 || b >= 250) clipped++;
                        if (r >= 250 && g >= 250 && b >= 250) white++;
                        luma += 0.2126 * r + 0.7152 * g + 0.0722 * b;
                        count++;
                    }
                }
                results.Add(new BallRoiMetrics {
                    index = region.index,
                    value = region.value,
                    sample_pixels = (int)count,
                    clipped_any_fraction = count == 0 ? 0 : (double)clipped / count,
                    near_white_fraction = count == 0 ? 0 : (double)white / count,
                    mean_luminance = count == 0 ? 0 : luma / count,
                    valid = count >= 12 && left < right && top < bottom &&
                        region.screen_x - radius >= 0 && region.screen_x + radius < p.Width &&
                        region.screen_y - radius >= 0 && region.screen_y + radius < p.Height
                });
            }
            return results.ToArray();
        }

        private static double MeanClipped(BallRoiMetrics[] metrics, int value)
        {
            double sum = 0;
            int count = 0;
            foreach (BallRoiMetrics m in metrics)
            {
                if (m.value == value && m.valid) { sum += m.clipped_any_fraction; count++; }
            }
            return count == 0 ? 0 : sum / count;
        }

        public static PixelAuditResult Analyze(string pathA, string pathB, BallRegion[] regionsA, BallRegion[] regionsB)
        {
            using (PixelBuffer a = new PixelBuffer(pathA))
            using (PixelBuffer b = new PixelBuffer(pathB))
            {
                if (a.Width != b.Width || a.Height != b.Height)
                    throw new InvalidOperationException("A/B capture dimensions differ.");
                if (regionsA == null || regionsB == null || regionsA.Length != regionsB.Length)
                    throw new InvalidOperationException("A/B ball region arrays differ.");

                for (int i = 0; i < regionsA.Length; i++)
                {
                    BallRegion ra = regionsA[i], rb = regionsB[i];
                    if (ra.index != rb.index || ra.value != rb.value ||
                        Math.Abs(ra.screen_x - rb.screen_x) > 0.5 ||
                        Math.Abs(ra.screen_y - rb.screen_y) > 0.5 ||
                        Math.Abs(ra.radius_pixels - rb.radius_pixels) > 0.5)
                        throw new InvalidOperationException("A/B fixed camera or ball ROI metadata differs.");
                }

                long changed = 0;
                double difference = 0;
                long pixels = (long)a.Width * a.Height;
                for (int y = 0; y < a.Height; y++)
                {
                    for (int x = 0; x < a.Width; x++)
                    {
                        int oa = Offset(a, x, y), ob = Offset(b, x, y);
                        int db = Math.Abs(a.Bytes[oa] - b.Bytes[ob]);
                        int dg = Math.Abs(a.Bytes[oa + 1] - b.Bytes[ob + 1]);
                        int dr = Math.Abs(a.Bytes[oa + 2] - b.Bytes[ob + 2]);
                        difference += db + dg + dr;
                        if (Math.Max(dr, Math.Max(dg, db)) > 8) changed++;
                    }
                }

                BallRoiMetrics[] roiA = MeasureBalls(a, regionsA);
                BallRoiMetrics[] roiB = MeasureBalls(b, regionsB);
                foreach (BallRoiMetrics roi in roiA) {
                    if (!roi.valid) throw new InvalidOperationException("A ball ROI is outside the captured view or too small.");
                }
                foreach (BallRoiMetrics roi in roiB) {
                    if (!roi.valid) throw new InvalidOperationException("B ball ROI is outside the captured view or too small.");
                }
                return new PixelAuditResult {
                    schema = "lucid-pixel-audit-v1",
                    status = "PIXEL_AUDIT_COMPLETED_NOT_VISUALLY_ACCEPTED",
                    width = a.Width,
                    height = a.Height,
                    compared_pixels = pixels,
                    mean_absolute_channel_difference = difference / (pixels * 3.0),
                    changed_pixel_fraction_over_8 = (double)changed / pixels,
                    image_a = MeasureImage(a),
                    image_b = MeasureImage(b),
                    ball_rois_a = roiA,
                    ball_rois_b = roiB,
                    white_ball_clipped_fraction_a = MeanClipped(roiA, 0),
                    white_ball_clipped_fraction_b = MeanClipped(roiB, 0),
                    red_balls_mean_clipped_fraction_a = MeanClipped(roiA, 1),
                    red_balls_mean_clipped_fraction_b = MeanClipped(roiB, 1)
                };
            }
        }
    }
}
