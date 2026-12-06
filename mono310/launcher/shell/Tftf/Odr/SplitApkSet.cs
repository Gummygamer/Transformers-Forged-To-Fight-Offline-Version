// Newly authored. Reads a split-APK package (.xapk, .apks, .apkm: a zip holding base.apk plus split APKs, or a single APK)
// as one set of APKs without unpacking it. The Netflix 3.0.1 release ships that way: the base APK has the on-demand
// pack indexes (assets/<pack>/toc.txt), default.apk has the bundles and images (assets/assetpack/...).
// Inner APKs stored without compression (the usual case) are read in place through a window on the file; a compressed
// one is unpacked to tempDir first.
using System;
using System.Collections.Generic;
using System.IO;
using System.IO.Compression;
using System.Text;

namespace Tftf.Odr
{
    public sealed class SplitApkSet : IDisposable
    {
        readonly List<ZipArchive> _apks = new List<ZipArchive>();
        readonly List<string> _temps = new List<string>();

        public static SplitApkSet Open(string path, string tempDir)
        {
            var set = new SplitApkSet();
            try
            {
                var outer = new ZipArchive(File.OpenRead(path), ZipArchiveMode.Read);
                bool isApk = false;
                foreach (var e in outer.Entries) if (e.FullName.StartsWith("assets/", StringComparison.Ordinal)) { isApk = true; break; }
                if (isApk) { set._apks.Add(outer); return set; }
                outer.Dispose();
                foreach (var inner in ReadDirectory(path))
                {
                    if (!inner.Name.EndsWith(".apk", StringComparison.OrdinalIgnoreCase) || inner.Name.IndexOf('/') >= 0) continue;
                    Stream s;
                    if (inner.Method == 0) s = new WindowStream(File.OpenRead(path), inner.DataOffset(path), inner.Size);
                    else
                    {
                        Directory.CreateDirectory(tempDir);
                        string tmp = Path.Combine(tempDir, "split_" + set._temps.Count + ".apk");
                        using (var z = new ZipArchive(File.OpenRead(path), ZipArchiveMode.Read))
                        using (var src = z.GetEntry(inner.Name).Open()) using (var dst = File.Create(tmp)) src.CopyTo(dst);
                        set._temps.Add(tmp);
                        s = File.OpenRead(tmp);
                    }
                    try { set._apks.Add(new ZipArchive(s, ZipArchiveMode.Read)); }
                    catch { s.Dispose(); }            // not an APK after all
                }
                return set;
            }
            catch { set.Dispose(); throw; }
        }

        /// <summary>The entry from whichever APK of the set has it (exact name, then ignoring case); null when none has.</summary>
        public ZipArchiveEntry Find(string fullName)
        {
            foreach (var z in _apks) { var e = z.GetEntry(fullName); if (e != null) return e; }
            foreach (var z in _apks)
                foreach (var e in z.Entries)
                    if (string.Equals(e.FullName, fullName, StringComparison.OrdinalIgnoreCase)) return e;
            return null;
        }

        public void Dispose()
        {
            foreach (var z in _apks) z.Dispose();
            _apks.Clear();
            foreach (var t in _temps) try { File.Delete(t); } catch { }
            _temps.Clear();
        }

        // ---- the outer zip's central directory (32-bit zips only: a split package is well under 4 GB) ----

        sealed class Inner
        {
            public string Name; public int Method; public long Size; public long HeaderOffset;
            public long DataOffset(string path)
            {
                using (var f = File.OpenRead(path))
                {
                    var h = new byte[30];
                    f.Position = HeaderOffset;
                    if (f.Read(h, 0, 30) != 30 || BitConverter.ToUInt32(h, 0) != 0x04034B50) throw new Exception("bad local header for " + Name);
                    return HeaderOffset + 30 + BitConverter.ToUInt16(h, 26) + BitConverter.ToUInt16(h, 28);
                }
            }
        }

        static List<Inner> ReadDirectory(string path)
        {
            var list = new List<Inner>();
            using (var f = File.OpenRead(path))
            {
                int tail = (int)Math.Min(f.Length, 65536 + 22);
                var b = new byte[tail];
                f.Position = f.Length - tail;
                ReadFully(f, b, tail);
                int eocd = -1;
                for (int i = tail - 22; i >= 0; i--) if (BitConverter.ToUInt32(b, i) == 0x06054B50) { eocd = i; break; }
                if (eocd < 0) throw new Exception("not a zip file");
                int count = BitConverter.ToUInt16(b, eocd + 10);
                uint cdSize = BitConverter.ToUInt32(b, eocd + 12), cdOffset = BitConverter.ToUInt32(b, eocd + 16);
                if (cdOffset == 0xFFFFFFFF || count == 0xFFFF) throw new Exception("zip64 packages are not supported");
                var cd = new byte[cdSize];
                f.Position = cdOffset;
                ReadFully(f, cd, (int)cdSize);
                int p = 0;
                for (int i = 0; i < count; i++)
                {
                    if (BitConverter.ToUInt32(cd, p) != 0x02014B50) throw new Exception("bad zip directory");
                    int n = BitConverter.ToUInt16(cd, p + 28), x = BitConverter.ToUInt16(cd, p + 30), c = BitConverter.ToUInt16(cd, p + 32);
                    list.Add(new Inner
                    {
                        Method = BitConverter.ToUInt16(cd, p + 10),
                        Size = BitConverter.ToUInt32(cd, p + 20),
                        HeaderOffset = BitConverter.ToUInt32(cd, p + 42),
                        Name = Encoding.UTF8.GetString(cd, p + 46, n),
                    });
                    p += 46 + n + x + c;
                }
            }
            return list;
        }

        static void ReadFully(Stream s, byte[] b, int n)
        {
            int o = 0;
            while (o < n) { int r = s.Read(b, o, n - o); if (r <= 0) throw new EndOfStreamException(); o += r; }
        }

        /// <summary>A read-only, seekable view of [start, start + length) of a stream.</summary>
        sealed class WindowStream : Stream
        {
            readonly Stream _s; readonly long _start, _length; long _pos;
            public WindowStream(Stream s, long start, long length) { _s = s; _start = start; _length = length; }
            public override bool CanRead { get { return true; } }
            public override bool CanSeek { get { return true; } }
            public override bool CanWrite { get { return false; } }
            public override long Length { get { return _length; } }
            public override long Position { get { return _pos; } set { _pos = value; } }
            public override void Flush() { }
            public override int Read(byte[] buffer, int offset, int count)
            {
                long left = _length - _pos;
                if (left <= 0) return 0;
                if (count > left) count = (int)left;
                _s.Position = _start + _pos;
                int n = _s.Read(buffer, offset, count);
                _pos += n;
                return n;
            }
            public override long Seek(long offset, SeekOrigin origin)
            {
                _pos = origin == SeekOrigin.Begin ? offset : origin == SeekOrigin.Current ? _pos + offset : _length + offset;
                return _pos;
            }
            public override void SetLength(long value) { throw new NotSupportedException(); }
            public override void Write(byte[] buffer, int offset, int count) { throw new NotSupportedException(); }
            protected override void Dispose(bool disposing) { if (disposing) _s.Dispose(); base.Dispose(disposing); }
        }
    }
}
