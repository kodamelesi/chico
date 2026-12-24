# Turns each character's source drawing (sheet1.png) into the sprite sheet
# the application loads (sheet.png).
#
# Source: 6 columns x 3 rows, not on an exact pixel grid:
#   row 1: idle x4, sit x2      row 2: walk x6      row 3: sleep x2, drag x2, fall x2
# Result: one animation per row (idle, walk, sit, sleep, drag, fall) in
# equal square frames, every drawing standing on the same line.
#
# The existing sheet.png is kept once as sheet.96.png before being replaced.
param([int]$Frame = 320, [int]$BottomGap = 8)
$ErrorActionPreference = 'Stop'

Add-Type -ReferencedAssemblies System.Drawing -TypeDefinition @'
using System;
using System.Collections.Generic;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.Drawing.Imaging;
using System.Runtime.InteropServices;

public static class SheetPacker
{
    const int SrcCols = 6, SrcRows = 3;
    // Source alpha below Low is background-removal residue (a faint red
    // fringe); at High and above the drawing is meant to be solid.
    const int Low = 40, High = 245;
    const int MinPart = 150; // smaller detached specks are dropped

    // {source row, source column, target row, target column}
    static readonly int[][] Layout = {
        new[]{0,0,0,0}, new[]{0,1,0,1}, new[]{0,2,0,2}, new[]{0,3,0,3},                               // idle
        new[]{1,0,1,0}, new[]{1,1,1,1}, new[]{1,2,1,2}, new[]{1,3,1,3}, new[]{1,4,1,4}, new[]{1,5,1,5}, // walk
        new[]{0,4,2,0}, new[]{0,5,2,1},                                                               // sit
        new[]{2,0,3,0}, new[]{2,1,3,1},                                                               // sleep
        new[]{2,2,4,0}, new[]{2,3,4,1},                                                               // drag
        new[]{2,4,5,0}, new[]{2,5,5,1} };                                                             // fall

    class Part { public int MinX, MinY, MaxX, MaxY, Area, Label; public long SumX, SumY; }

    static int[] Load(string file, out int w, out int h)
    {
        using (var src = (Bitmap)Image.FromFile(file))
        using (var bmp = new Bitmap(src.Width, src.Height, PixelFormat.Format32bppArgb))
        {
            w = src.Width; h = src.Height;
            using (var g = Graphics.FromImage(bmp)) { g.CompositingMode = CompositingMode.SourceCopy; g.DrawImage(src, 0, 0, w, h); }
            var d = bmp.LockBits(new Rectangle(0, 0, w, h), ImageLockMode.ReadOnly, PixelFormat.Format32bppArgb);
            var px = new int[w * h];
            Marshal.Copy(d.Scan0, px, 0, px.Length);
            bmp.UnlockBits(d);
            return px;
        }
    }

    public static string Pack(string sourceFile, string targetFile, int frame, int bottomGap)
    {
        int w, h;
        var px = Load(sourceFile, out w, out h);
        double cellW = (double)w / SrcCols, cellH = (double)h / SrcRows;

        // Find every connected blob of visible pixels.
        var label = new int[w * h];
        var parts = new List<Part>();
        var stack = new Stack<int>();
        for (int i = 0; i < px.Length; i++)
        {
            if (label[i] != 0 || ((px[i] >> 24) & 255) < Low) continue;
            var p = new Part { MinX = w, MinY = h, Label = parts.Count + 1 };
            label[i] = p.Label; stack.Push(i);
            while (stack.Count > 0)
            {
                int q = stack.Pop(), x = q % w, y = q / w;
                p.Area++; p.SumX += x; p.SumY += y;
                if (x < p.MinX) p.MinX = x; if (x > p.MaxX) p.MaxX = x;
                if (y < p.MinY) p.MinY = y; if (y > p.MaxY) p.MaxY = y;
                for (int dy = -1; dy <= 1; dy++) for (int dx = -1; dx <= 1; dx++)
                {
                    int nx = x + dx, ny = y + dy;
                    if (nx < 0 || ny < 0 || nx >= w || ny >= h) continue;
                    int k = ny * w + nx;
                    if (label[k] == 0 && ((px[k] >> 24) & 255) >= Low) { label[k] = p.Label; stack.Push(k); }
                }
            }
            parts.Add(p);
        }

        // A drawing is every blob whose centre lies in its source cell.
        var owner = new int[parts.Count + 1]; // label -> source cell index, or -1
        var box = new Rectangle[SrcRows * SrcCols];
        var found = new bool[SrcRows * SrcCols];
        int dropped = 0;
        foreach (var p in parts)
        {
            owner[p.Label] = -1;
            if (p.Area < MinPart) { dropped++; continue; }
            int c = Math.Min(SrcCols - 1, (int)(p.SumX / p.Area / cellW));
            int r = Math.Min(SrcRows - 1, (int)(p.SumY / p.Area / cellH));
            int cell = r * SrcCols + c;
            owner[p.Label] = cell;
            var b = Rectangle.FromLTRB(p.MinX, p.MinY, p.MaxX + 1, p.MaxY + 1);
            box[cell] = found[cell] ? Rectangle.Union(box[cell], b) : b;
            found[cell] = true;
        }

        int largest = 0;
        for (int i = 0; i < box.Length; i++)
        {
            if (!found[i]) throw new Exception("No drawing found in source cell " + (i / SrcCols + 1) + "," + (i % SrcCols + 1));
            largest = Math.Max(largest, Math.Max(box[i].Width, box[i].Height));
        }
        if (largest > frame - bottomGap - 2)
            throw new Exception("A drawing is " + largest + " px; it does not fit a " + frame + " px frame. Use a larger -Frame.");

        int outW = 6 * frame, outH = 6 * frame;
        var dst = new int[outW * outH];
        foreach (var m in Layout)
        {
            int cell = m[0] * SrcCols + m[1];
            var b = box[cell];
            // Sideways the drawing keeps its place relative to the middle of
            // its source cell, so the artist's spacing between frames
            // survives; it is only pushed back if it would leave the frame.
            double cellCenter = (m[1] + 0.5) * cellW;
            int left = (int)Math.Round(frame / 2.0 + (b.Left - cellCenter));
            left = Math.Max(1, Math.Min(left, frame - 1 - b.Width));
            int top = frame - bottomGap - b.Height; // standing on the common line

            for (int y = 0; y < b.Height; y++)
                for (int x = 0; x < b.Width; x++)
                {
                    int s = (b.Top + y) * w + b.Left + x;
                    if (label[s] == 0 || owner[label[s]] != cell) continue;
                    int a = (px[s] >> 24) & 255;
                    a = a >= High ? 255 : (a - Low) * 255 / (High - Low);
                    if (a <= 0) continue;
                    dst[(m[2] * frame + top + y) * outW + m[3] * frame + left + x] = (a << 24) | (px[s] & 0x00FFFFFF);
                }
        }

        using (var bmp = new Bitmap(outW, outH, PixelFormat.Format32bppArgb))
        {
            var d = bmp.LockBits(new Rectangle(0, 0, outW, outH), ImageLockMode.WriteOnly, PixelFormat.Format32bppArgb);
            Marshal.Copy(dst, 0, d.Scan0, dst.Length);
            bmp.UnlockBits(d);
            bmp.Save(targetFile, ImageFormat.Png);
        }
        return string.Format("{0} blobs, {1} specks dropped, largest drawing {2} px", parts.Count, dropped, largest);
    }
}
'@

$root = Join-Path (Split-Path $PSScriptRoot) 'assets\characters'
foreach ($dir in Get-ChildItem $root -Directory) {
  $source = Join-Path $dir.FullName 'sheet1.png'
  if (-not (Test-Path $source)) { continue }
  $target = Join-Path $dir.FullName 'sheet.png'
  $backup = Join-Path $dir.FullName 'sheet.96.png'
  if ((Test-Path $target) -and -not (Test-Path $backup)) { Copy-Item $target $backup }
  $info = [SheetPacker]::Pack($source, $target, $Frame, $BottomGap)
  "{0}: {1} -> sheet.png ({2} px frames)" -f $dir.Name, $info, $Frame
}
