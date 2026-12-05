param(
  [string]$Source = 'E:\POBR\AgentFiles\POBR-iconALPHA.png',
  [string]$AndroidRes = 'E:\POBR\PobRemote_M\android\app\src\main\res',
  [string[]]$IcoPaths = @(
    'E:\POBR\PobRemote_C\windows\runner\resources\app_icon.ico',
    'E:\POBR\PobRemote_M\windows\runner\resources\app_icon.ico'
  )
)

Add-Type -AssemblyName System.Drawing
$drawingAssembly = [System.Drawing.Bitmap].Assembly.Location

$code = @'
using System;
using System.Collections.Generic;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.Drawing.Imaging;
using System.IO;
using System.Runtime.InteropServices;

public static class PobrIconTool
{
    public static void Generate(string source, string androidRes, string[] icoPaths)
    {
        using (Bitmap src = new Bitmap(source))
        {
            string[] dirs = { "mipmap-mdpi", "mipmap-hdpi", "mipmap-xhdpi", "mipmap-xxhdpi", "mipmap-xxxhdpi" };
            int[] sizes = { 48, 72, 96, 144, 192 };
            for (int i = 0; i < dirs.Length; i++)
            {
                string dir = Path.Combine(androidRes, dirs[i]);
                Directory.CreateDirectory(dir);
                using (Bitmap resized = Resize(src, sizes[i]))
                {
                    resized.Save(Path.Combine(dir, "ic_launcher.png"), ImageFormat.Png);
                }
            }
            foreach (string ico in icoPaths)
            {
                string parent = Path.GetDirectoryName(ico);
                if (!string.IsNullOrEmpty(parent)) Directory.CreateDirectory(parent);
                WriteIco(src, ico);
            }
        }
    }

    static Bitmap Resize(Bitmap source, int size)
    {
        Bitmap result = new Bitmap(size, size, PixelFormat.Format32bppArgb);
        using (Graphics g = Graphics.FromImage(result))
        {
            g.InterpolationMode = InterpolationMode.HighQualityBicubic;
            g.PixelOffsetMode = PixelOffsetMode.HighQuality;
            g.SmoothingMode = SmoothingMode.HighQuality;
            g.DrawImage(source, new Rectangle(0, 0, size, size), 0, 0, source.Width, source.Height, GraphicsUnit.Pixel);
        }
        return result;
    }

    static byte[] PngData(Bitmap bitmap)
    {
        using (MemoryStream stream = new MemoryStream())
        {
            bitmap.Save(stream, ImageFormat.Png);
            return stream.ToArray();
        }
    }

    static byte[] GetBgra(Bitmap bitmap)
    {
        int width = bitmap.Width;
        int height = bitmap.Height;
        BitmapData data = bitmap.LockBits(new Rectangle(0, 0, width, height), ImageLockMode.ReadOnly, PixelFormat.Format32bppArgb);
        try
        {
            int stride = Math.Abs(data.Stride);
            byte[] raw = new byte[stride * height];
            Marshal.Copy(data.Scan0, raw, 0, raw.Length);
            byte[] bottomUp = new byte[width * height * 4];
            for (int y = 0; y < height; y++)
            {
                int srcOffset = (height - 1 - y) * stride;
                Buffer.BlockCopy(raw, srcOffset, bottomUp, y * width * 4, width * 4);
            }
            return bottomUp;
        }
        finally
        {
            bitmap.UnlockBits(data);
        }
    }

    static byte[] BmpEntry(Bitmap bitmap)
    {
        int width = bitmap.Width;
        int height = bitmap.Height;
        byte[] pixels = GetBgra(bitmap);
        using (MemoryStream stream = new MemoryStream())
        using (BinaryWriter writer = new BinaryWriter(stream))
        {
            writer.Write(40);
            writer.Write(width);
            writer.Write(height * 2);
            writer.Write((short)1);
            writer.Write((short)32);
            writer.Write(0);
            writer.Write(0);
            writer.Write(0);
            writer.Write(0);
            writer.Write(0);
            writer.Write(0);
            writer.Write(pixels);
            int maskStride = ((width + 31) / 32) * 4;
            writer.Write(new byte[maskStride * height]);
            writer.Flush();
            return stream.ToArray();
        }
    }

    static void WriteIco(Bitmap source, string path)
    {
        int[] sizes = { 256, 128, 64, 48, 32, 16 };
        List<byte[]> images = new List<byte[]>();
        for (int i = 0; i < sizes.Length; i++)
        {
            using (Bitmap resized = Resize(source, sizes[i]))
            {
                images.Add(sizes[i] >= 128 ? PngData(resized) : BmpEntry(resized));
            }
        }
        using (MemoryStream stream = new MemoryStream())
        using (BinaryWriter writer = new BinaryWriter(stream))
        {
            writer.Write((short)0);
            writer.Write((short)1);
            writer.Write((short)images.Count);
            int offset = 6 + images.Count * 16;
            for (int i = 0; i < images.Count; i++)
            {
                int dim = sizes[i];
                writer.Write((byte)(dim >= 256 ? 0 : dim));
                writer.Write((byte)(dim >= 256 ? 0 : dim));
                writer.Write((byte)0);
                writer.Write((byte)0);
                writer.Write((short)1);
                writer.Write((short)32);
                writer.Write(images[i].Length);
                writer.Write(offset);
                offset += images[i].Length;
            }
            for (int i = 0; i < images.Count; i++)
            {
                writer.Write(images[i]);
            }
            writer.Flush();
            File.WriteAllBytes(path, stream.ToArray());
        }
    }
}
'@

Add-Type -TypeDefinition $code -ReferencedAssemblies $drawingAssembly -ErrorAction Stop
[PobrIconTool]::Generate($Source, $AndroidRes, $IcoPaths)
Write-Output 'icons generated'
