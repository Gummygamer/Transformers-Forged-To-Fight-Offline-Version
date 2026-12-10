// Newly authored. Extracts dependency-free Unity 2020.3.31f1 compiled Shaders (ClassID 48, Format 22) directly from
// the user's own 9.2.0 APK at install time on Android and packs them into a Format-22 SerializedFile node ('cab-shaders92')
// inside resources.bundle, stamped with the running player's exact Unity version string.
using System;
using System.Collections.Generic;
using System.IO;
using System.IO.Compression;
using System.Text;

namespace Tftf.Convert
{
    public sealed class NativeShaderPack
    {
        public const string NodeName = "cab-shaders92";
        public readonly Dictionary<string, long> PidOf = new Dictionary<string, long>(StringComparer.Ordinal);
        readonly List<byte[]> _rawShaders = new List<byte[]>();
        readonly byte[] _shaderTypeEntry;   // exact 23-byte Format-22 ClassID=48 type entry cloned from 9.2.0
        readonly int _targetPlatform;

        public int Count { get { return _rawShaders.Count; } }

        internal NativeShaderPack(byte[] shaderTypeEntry, int targetPlatform, List<KeyValuePair<string, byte[]>> shaders)
        {
            _shaderTypeEntry = shaderTypeEntry;
            _targetPlatform = targetPlatform;
            shaders.Sort((a, b) => string.Compare(a.Key, b.Key, StringComparison.Ordinal));
            for (int i = 0; i < shaders.Count; i++)
            {
                PidOf[shaders[i].Key] = i + 1;
                _rawShaders.Add(shaders[i].Value);
            }
        }

        /// <summary>Builds a Unity 2020.3 Format-22 SerializedFile (HasTypeTree=false) holding all extracted Shaders.</summary>
        public byte[] BuildSerializedFile(string unityVersion)
        {
            string ver = string.IsNullOrEmpty(unityVersion) ? BundleRetarget.PlayerEngine : unityVersion;
            var meta = new ByteWriter();
            meta.CStr(ver);
            meta.I32(_targetPlatform);
            meta.U8(0);                                     // enableTypeTree = false
            meta.I32(1);                                    // typeCount = 1 (Shader)
            meta.Bytes(_shaderTypeEntry);

            var dataBlob = new ByteWriter();
            meta.I32(_rawShaders.Count);
            for (int i = 0; i < _rawShaders.Count; i++)
            {
                meta.Align(4);
                dataBlob.Align(8);
                long byteStart = dataBlob.Length;
                byte[] raw = _rawShaders[i];
                dataBlob.Bytes(raw);
                meta.I64(i + 1);                            // pathId (1..N)
                meta.I64(byteStart);                        // byteStart (u64)
                meta.I32(raw.Length);                       // byteSize (u32)
                meta.I32(0);                                // typeId index (0)
            }
            meta.I32(0); meta.I32(0); meta.I32(0);          // scriptTypes, externals, refTypes
            meta.U8(0);                                     // userInformation = ""

            byte[] metaBytes = meta.ToArray();
            byte[] blobBytes = dataBlob.ToArray();
            const int headerSize = 48;
            long dataOffset = (headerSize + metaBytes.Length + 15) & ~15;
            if (dataOffset < 4096) dataOffset = 4096;
            int padLen = (int)(dataOffset - (headerSize + metaBytes.Length));
            long fileSize = dataOffset + blobBytes.Length;

            var w = new ByteWriter();
            w.U32BE(0); w.U32BE(0); w.U32BE(22); w.U32BE(0);
            w.U8(0); w.U8(0); w.U8(0); w.U8(0);             // little-endian + reserved
            w.U32BE((uint)metaBytes.Length);
            w.I64BE(fileSize);
            w.I64BE(dataOffset);
            w.I64BE(0);
            w.Bytes(metaBytes);
            if (padLen > 0) w.Bytes(new byte[padLen]);
            w.Bytes(blobBytes);
            return w.ToArray();
        }
    }

    public static class NativeShaderExtractor
    {
        // Keep dynamic font / text shaders on the Alpha8-safe TFTF/Text fallback.
        static readonly string[] SkipPrefixes = {
            "Unlit/Text", "Unlit/Dynamic Font", "Hidden/Unlit/Text",
            "EBG/UI/AdditiveText", "EBG/UI/HologramText"
        };

        static bool ShouldSkip(string name)
        {
            if (string.IsNullOrEmpty(name)) return true;
            foreach (var p in SkipPrefixes)
                if (name.StartsWith(p, StringComparison.Ordinal)) return true;
            return false;
        }

        public static NativeShaderPack Extract(string apk92Path, IEnumerable<string> wantedShaderNames)
        {
            if (string.IsNullOrEmpty(apk92Path) || !File.Exists(apk92Path) || wantedShaderNames == null) return null;

            // Precompute length-prefixed UTF-8 needles for every wanted shader name.
            var needles = new List<KeyValuePair<string, byte[]>>();
            var seenWanted = new HashSet<string>(StringComparer.Ordinal);
            foreach (var nm in wantedShaderNames)
            {
                if (ShouldSkip(nm) || !seenWanted.Add(nm)) continue;
                byte[] utf8 = Encoding.UTF8.GetBytes(nm);
                byte[] needle = new byte[4 + utf8.Length];
                needle[0] = (byte)(utf8.Length & 0xFF);
                needle[1] = (byte)((utf8.Length >> 8) & 0xFF);
                needle[2] = (byte)((utf8.Length >> 16) & 0xFF);
                needle[3] = (byte)((utf8.Length >> 24) & 0xFF);
                Buffer.BlockCopy(utf8, 0, needle, 4, utf8.Length);
                needles.Add(new KeyValuePair<string, byte[]>(nm, needle));
            }
            if (needles.Count == 0) return null;

            var found = new Dictionary<string, byte[]>(StringComparer.Ordinal);
            byte[] shaderTypeEntry = null;
            int targetPlatform = 13;

            using (var z = new ZipArchive(File.OpenRead(apk92Path), ZipArchiveMode.Read))
            {
                foreach (var e in z.Entries)
                {
                    string fn = e.FullName;
                    if (!fn.StartsWith("assets/bin/Data/", StringComparison.Ordinal)) continue;
                    if (fn.EndsWith(".resS", StringComparison.Ordinal) || fn.EndsWith(".resource", StringComparison.Ordinal) ||
                        fn.IndexOf(".split", StringComparison.Ordinal) >= 0 || fn == "assets/bin/Data/globalgamemanagers") continue;
                    if (e.Length < 64 || e.Length > 8 * 1024 * 1024) continue;

                    byte[] data;
                    using (var s = e.Open())
                    {
                        var ms = new MemoryStream((int)e.Length);
                        s.CopyTo(ms);
                        data = ms.ToArray();
                    }
                    try { ScanFormat22File(data, needles, found, ref shaderTypeEntry, ref targetPlatform); } catch { }
                    if (found.Count == needles.Count) break;
                }
            }

            if (found.Count == 0 || shaderTypeEntry == null) return null;
            var list = new List<KeyValuePair<string, byte[]>>(found);
            return new NativeShaderPack(shaderTypeEntry, targetPlatform, list);
        }

        static void ScanFormat22File(byte[] data, List<KeyValuePair<string, byte[]>> needles,
            Dictionary<string, byte[]> found, ref byte[] shaderTypeEntry, ref int targetPlatform)
        {
            if (data.Length < 64) return;
            var r = new ByteReader(data);
            r.U32BE(); r.U32BE();
            if (r.U32BE() != 22) return;
            r.U32BE();
            if (r.U8() != 0) return;                        // little-endian only
            r.Bytes(3);
            r.U32BE();                                      // metaSize
            ReadI64BE(r);                                   // fileSize
            long dataOffset = ReadI64BE(r);
            ReadI64BE(r);                                   // unknown

            r.CStr();                                       // unityVersion
            int plat = r.I32();
            if (r.U8() != 0) return;                        // require HasTypeTree == false (9.2.0 player data)
            int typeCount = r.I32();
            if (typeCount <= 0 || typeCount > 10000) return;
            int shaderTypeIdx = -1;
            byte[] localShaderEntry = null;
            for (int i = 0; i < typeCount; i++)
            {
                int startPos = r.Pos;
                int classId = r.I32();
                r.U8(); r.I16();
                if (classId == 114) r.Bytes(16);
                r.Bytes(16);
                if (classId == 48)
                {
                    shaderTypeIdx = i;
                    int len = r.Pos - startPos;
                    localShaderEntry = new byte[len];
                    Buffer.BlockCopy(data, startPos, localShaderEntry, 0, len);
                }
            }
            if (shaderTypeIdx < 0) return;

            int objCount = r.I32();
            if (objCount <= 0 || objCount > 500000) return;
            var shaderSpans = new List<KeyValuePair<int, int>>();
            for (int i = 0; i < objCount; i++)
            {
                r.Align(4);
                r.I64();                                    // pathId
                long byteStart = r.I64();
                int byteSize = (int)r.U32();
                int typeIdx = r.I32();
                if (typeIdx == shaderTypeIdx)
                {
                    int absStart = (int)(dataOffset + byteStart);
                    if (absStart >= 0 && absStart + byteSize <= data.Length)
                        shaderSpans.Add(new KeyValuePair<int, int>(absStart, byteSize));
                }
            }
            if (shaderSpans.Count == 0) return;

            // Only accept dependency-free shader files (externals == 0).
            int scriptCount = r.I32();
            for (int i = 0; i < scriptCount; i++) { r.I32(); r.Align(4); r.I64(); }
            int extCount = r.I32();
            if (extCount != 0) return;

            foreach (var sp in shaderSpans)
            {
                string bestName = null;
                int bestPos = int.MaxValue;
                foreach (var kv in needles)
                {
                    if (found.ContainsKey(kv.Key)) continue;
                    int pos = IndexOfBytes(data, sp.Key, sp.Value, kv.Value);
                    if (pos >= 0 && pos < bestPos)
                    {
                        bestPos = pos;
                        bestName = kv.Key;
                    }
                }
                if (bestName != null)
                {
                    var raw = new byte[sp.Value];
                    Buffer.BlockCopy(data, sp.Key, raw, 0, sp.Value);
                    found[bestName] = raw;
                    if (shaderTypeEntry == null) { shaderTypeEntry = localShaderEntry; targetPlatform = plat; }
                }
            }
        }

        static long ReadI64BE(ByteReader r) { long hi = r.U32BE(); return (hi << 32) | r.U32BE(); }

        static int IndexOfBytes(byte[] hay, int start, int count, byte[] needle)
        {
            int nLen = needle.Length;
            int end = start + count - nLen;
            byte b0 = needle[0], b1 = needle[1], b2 = needle[2], b3 = needle[3];
            for (int i = start; i <= end; i += 4)           // aligned strings always start on 4-byte boundaries
            {
                if (hay[i] != b0 || hay[i + 1] != b1 || hay[i + 2] != b2 || hay[i + 3] != b3) continue;
                bool ok = true;
                for (int j = 4; j < nLen; j++)
                    if (hay[i + j] != needle[j]) { ok = false; break; }
                if (ok) return i;
            }
            return -1;
        }
    }
}
