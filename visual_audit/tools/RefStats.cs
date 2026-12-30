using System;
using System.Collections.Generic;
using System.Drawing;
using System.Drawing.Imaging;
using System.Globalization;
using System.Text;

public static class RefStats
{
    public static string Analyze(string path)
    {
        var sb = new StringBuilder();
        using (var bmp = new Bitmap(path))
        {
            int w = bmp.Width, h = bmp.Height;
            var rect = new Rectangle(0, 0, w, h);
            BitmapData data = bmp.LockBits(rect, ImageLockMode.ReadOnly, PixelFormat.Format24bppRgb);
            int stride = data.Stride;
            byte[] buf = new byte[stride * h];
            System.Runtime.InteropServices.Marshal.Copy(data.Scan0, buf, 0, buf.Length);
            bmp.UnlockBits(data);

            long[] hist = new long[256];
            long total = (long)w * h;
            double feltR = 0, feltG = 0, feltB = 0; long feltN = 0;
            double feltSat = 0, feltHue = 0;
            long clipAll250 = 0, clipAll245 = 0, pureWhite = 0;
            double lumaSum = 0;

            // bright mask for blob detection
            byte[] bright = new byte[total];

            for (int y = 0; y < h; y++)
            {
                int row = y * stride;
                for (int x = 0; x < w; x++)
                {
                    int i = row + x * 3;
                    byte b = buf[i], g = buf[i + 1], r = buf[i + 2];
                    double luma = 0.2126 * r + 0.7152 * g + 0.0722 * b;
                    hist[(int)Math.Min(255, Math.Round(luma))]++;
                    lumaSum += luma;

                    int mn = Math.Min(r, Math.Min(g, b));
                    int mx = Math.Max(r, Math.Max(g, b));
                    if (mn >= 250) clipAll250++;
                    if (mn >= 245) clipAll245++;
                    if (mn >= 255) pureWhite++;

                    if (g > r + 12 && g > b + 12 && g > 55 && g < 215 && mx - mn > 15 && luma < 190)
                    {
                        feltR += r; feltG += g; feltB += b; feltN++;
                        double fmax = mx, fmin = mn;
                        double sat = fmax <= 0 ? 0 : (fmax - fmin) / fmax;
                        feltSat += sat;
                        double hue;
                        double rr = r / 255.0, gg = g / 255.0, bb = b / 255.0;
                        double cmax = Math.Max(rr, Math.Max(gg, bb)), cmin = Math.Min(rr, Math.Min(gg, bb));
                        double d = cmax - cmin;
                        if (d < 1e-9) hue = 0;
                        else if (cmax == gg) hue = 60 * (((bb - rr) / d) % 6);
                        else if (cmax == bb) hue = 60 * (((rr - gg) / d) + 2);
                        else hue = 60 * (((gg - bb) / d) + 4);
                        if (hue < 0) hue += 360;
                        feltHue += hue;
                    }

                    if (mn >= 200 && (mx - mn) <= 40) bright[(long)y * w + x] = 1;
                }
            }

            Func<double, int> pct = p =>
            {
                long target = (long)(total * p);
                long acc = 0;
                for (int v = 0; v < 256; v++) { acc += hist[v]; if (acc >= target) return v; }
                return 255;
            };

            sb.AppendLine("{");
            sb.AppendLine("  \"file\": \"" + path.Replace("\\", "/") + "\",");
            sb.AppendLine("  \"width\": " + w + ", \"height\": " + h + ",");
            sb.Append("  \"luma\": {");
            sb.Append("\"mean\": " + (lumaSum / total).ToString("F3", CultureInfo.InvariantCulture));
            sb.Append(", \"p1\": " + pct(0.01));
            sb.Append(", \"p5\": " + pct(0.05));
            sb.Append(", \"p50\": " + pct(0.50));
            sb.Append(", \"p90\": " + pct(0.90));
            sb.Append(", \"p99\": " + pct(0.99));
            sb.Append(", \"p999\": " + pct(0.999));
            sb.AppendLine(" },");
            sb.Append("  \"clip\": {");
            sb.Append("\"min_rgb_ge_250_pct\": " + (100.0 * clipAll250 / total).ToString("F4", CultureInfo.InvariantCulture));
            sb.Append(", \"min_rgb_ge_245_pct\": " + (100.0 * clipAll245 / total).ToString("F4", CultureInfo.InvariantCulture));
            sb.Append(", \"pure_255_pct\": " + (100.0 * pureWhite / total).ToString("F5", CultureInfo.InvariantCulture));
            sb.AppendLine(" },");
            sb.Append("  \"felt\": {");
            if (feltN > 0)
            {
                sb.Append("\"pixels\": " + feltN);
                sb.Append(", \"mean_rgb\": [" + (feltR / feltN).ToString("F1", CultureInfo.InvariantCulture) + ", " + (feltG / feltN).ToString("F1", CultureInfo.InvariantCulture) + ", " + (feltB / feltN).ToString("F1", CultureInfo.InvariantCulture) + "]");
                sb.Append(", \"mean_saturation\": " + (feltSat / feltN).ToString("F3", CultureInfo.InvariantCulture));
                sb.Append(", \"mean_hue_deg\": " + (feltHue / feltN).ToString("F1", CultureInfo.InvariantCulture));
            }
            else sb.Append("\"pixels\": 0");
            sb.AppendLine(" },");

            // connected components on bright mask
            var comps = new List<string>();
            bool[] seen = new bool[total];
            var stack = new Stack<int>();
            int[] dx = { 1, -1, 0, 0 };
            int[] dy = { 0, 0, 1, -1 };
            for (int y0 = 0; y0 < h; y0++)
            {
                for (int x0 = 0; x0 < w; x0++)
                {
                    long idx0 = (long)y0 * w + x0;
                    if (bright[idx0] == 0 || seen[idx0]) continue;
                    int area = 0, minx = x0, maxx = x0, miny = y0, maxy = y0;
                    int clipped = 0;
                    stack.Clear();
                    stack.Push((int)idx0);
                    seen[idx0] = true;
                    while (stack.Count > 0)
                    {
                        int cur = stack.Pop();
                        int cy = cur / w, cx = cur % w;
                        area++;
                        if (cx < minx) minx = cx; if (cx > maxx) maxx = cx;
                        if (cy < miny) miny = cy; if (cy > maxy) maxy = cy;
                        int bi = cy * stride + cx * 3;
                        if (Math.Min(buf[bi], Math.Min(buf[bi + 1], buf[bi + 2])) >= 250) clipped++;
                        for (int k = 0; k < 4; k++)
                        {
                            int nx = cx + dx[k], ny = cy + dy[k];
                            if (nx < 0 || ny < 0 || nx >= w || ny >= h) continue;
                            long ni = (long)ny * w + nx;
                            if (bright[ni] == 0 || seen[ni]) continue;
                            seen[ni] = true;
                            stack.Push((int)ni);
                        }
                    }
                    if (area >= 150)
                    {
                        comps.Add("{\"area\": " + area + ", \"bbox\": [" + minx + ", " + miny + ", " + (maxx - minx + 1) + ", " + (maxy - miny + 1) + "], \"clipped_px\": " + clipped + ", \"clipped_pct\": " + (100.0 * clipped / area).ToString("F2", CultureInfo.InvariantCulture) + "}");
                    }
                }
            }

            sb.AppendLine("  \"bright_blobs\": [");
            for (int i = 0; i < comps.Count && i < 12; i++)
            {
                sb.Append("    " + comps[i] + (i == comps.Count - 1 || i == 11 ? "" : ","));
                sb.AppendLine();
            }
            sb.AppendLine("  ]");
            sb.AppendLine("}");
        }
        return sb.ToString();
    }
}
