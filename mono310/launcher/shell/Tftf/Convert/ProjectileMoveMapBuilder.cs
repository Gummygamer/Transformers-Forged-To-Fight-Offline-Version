// Newly authored. Scans donor 9.2.0 and Netflix 3.0.1 character bundles at install time to map projectile MoveSet
// aliases (e.g. "fire", "explode") to their real TextAsset move names in moves92.bundle / moves301.bundle.
using System;
using System.Collections.Generic;
using System.IO;
using System.IO.Compression;
using System.Text;

namespace Tftf.Convert
{
    public static class ProjectileMoveMapBuilder
    {
        public static int Build(string apk92Path, string moves92Path, string moves301Path, byte[][] extraBundles, string outFile)
        {
            var movesCabs = new Dictionary<string, Dictionary<long, string>>(StringComparer.OrdinalIgnoreCase);
            LoadMovesBundle(moves92Path, movesCabs);
            LoadMovesBundle(moves301Path, movesCabs);
            if (movesCabs.Count == 0) return 0;

            var map = new SortedDictionary<string, string>(StringComparer.Ordinal);
            if (!string.IsNullOrEmpty(apk92Path) && File.Exists(apk92Path))
            {
                using (var z = new ZipArchive(File.OpenRead(apk92Path), ZipArchiveMode.Read))
                {
                    foreach (var e in z.Entries)
                    {
                        string n = e.FullName;
                        if (!n.StartsWith("assets/assetpack/", StringComparison.Ordinal) || !n.EndsWith(".assetbundle", StringComparison.Ordinal)) continue;
                        if (n.IndexOf("_lw", StringComparison.Ordinal) >= 0 || n.IndexOf("portrait", StringComparison.Ordinal) >= 0 ||
                            n.IndexOf("dialogue", StringComparison.Ordinal) >= 0 || n.IndexOf("questboard", StringComparison.Ordinal) >= 0 ||
                            n.IndexOf("arena", StringComparison.Ordinal) >= 0) continue;
                        ScanBundleBytes(ReadEntry(e), movesCabs, map);
                    }
                }
            }
            if (extraBundles != null)
            {
                foreach (var b in extraBundles)
                    if (b != null && b.Length > 0) ScanBundleBytes(b, movesCabs, map);
            }

            var sb = new StringBuilder();
            foreach (var kv in map) sb.Append(kv.Key).Append('\t').Append(kv.Value).Append('\n');
            File.WriteAllText(outFile, sb.ToString(), Encoding.UTF8);
            return map.Count;
        }

        static byte[] ReadEntry(ZipArchiveEntry e)
        {
            using (var s = e.Open())
            {
                var ms = new MemoryStream((int)Math.Max(e.Length, 16));
                s.CopyTo(ms);
                return ms.ToArray();
            }
        }

        static void LoadMovesBundle(string path, Dictionary<string, Dictionary<long, string>> movesCabs)
        {
            if (string.IsNullOrEmpty(path) || !File.Exists(path)) return;
            var nodes = BundleRetarget.UnpackNodes(File.ReadAllBytes(path));
            if (nodes == null) return;
            foreach (var node in nodes)
            {
                if ((node.Flags & 4) == 0) continue;
                var sf = ParseFormat22(node.Data, readNamesOnly: true);
                if (sf == null) continue;
                Dictionary<long, string> dict;
                if (!movesCabs.TryGetValue(node.Name, out dict))
                {
                    dict = new Dictionary<long, string>();
                    movesCabs[node.Name] = dict;
                }
                foreach (var kv in sf.TextAssetNames)
                    if (!dict.ContainsKey(kv.Key)) dict[kv.Key] = kv.Value;
            }
        }

        static void ScanBundleBytes(byte[] bundleBytes, Dictionary<string, Dictionary<long, string>> movesCabs, SortedDictionary<string, string> outMap)
        {
            List<FsNode> nodes;
            try { nodes = BundleRetarget.UnpackNodes(bundleBytes); } catch { return; }
            if (nodes == null) return;
            foreach (var node in nodes)
            {
                if ((node.Flags & 4) == 0) continue;
                F22File sf;
                try { sf = ParseFormat22(node.Data, readNamesOnly: false); } catch { continue; }
                if (sf == null || sf.MoveSetTypeIndices.Count == 0) continue;

                var fidToMoves = new Dictionary<int, Dictionary<long, string>>();
                for (int i = 0; i < sf.Externals.Count; i++)
                {
                    string ep = sf.Externals[i];
                    foreach (var kv in movesCabs)
                        if (ep.IndexOf(kv.Key, StringComparison.OrdinalIgnoreCase) >= 0) { fidToMoves[i + 1] = kv.Value; break; }
                }
                if (fidToMoves.Count == 0) continue;

                foreach (var mb in sf.MoveSetObjects)
                {
                    try
                    {
                        var r = new ByteReader(node.Data, mb.DataStart);
                        int goFid = r.I32();
                        long goPid = r.I64();
                        r.U8(); r.Align(4);          // m_Enabled
                        r.I32(); r.I64();            // m_Script PPtr
                        r.AlignedString();           // m_Name
                        int count = r.I32();
                        if (count <= 0 || count > 256) continue;
                        string goName;
                        if (goFid != 0 || !sf.GameObjectNames.TryGetValue(goPid, out goName) || string.IsNullOrEmpty(goName)) continue;
                        for (int i = 0; i < count; i++)
                        {
                            string alias = r.AlignedString();
                            r.AlignedString();       // _animStateName
                            int aFid = r.I32();
                            long aPid = r.I64();
                            Dictionary<long, string> pidMap;
                            string realName;
                            if (!string.IsNullOrEmpty(alias) && fidToMoves.TryGetValue(aFid, out pidMap) &&
                                pidMap.TryGetValue(aPid, out realName) && !string.IsNullOrEmpty(realName) &&
                                !string.Equals(alias, realName, StringComparison.OrdinalIgnoreCase))
                            {
                                string key = goName + "\t" + alias;
                                if (!outMap.ContainsKey(key)) outMap[key] = realName;
                            }
                        }
                    }
                    catch { }
                }
            }
        }

        sealed class ObjSpan { public long PathId; public int DataStart; public int DataSize; }

        sealed class F22File
        {
            public readonly Dictionary<long, string> TextAssetNames = new Dictionary<long, string>();
            public readonly Dictionary<long, string> GameObjectNames = new Dictionary<long, string>();
            public readonly HashSet<int> MoveSetTypeIndices = new HashSet<int>();
            public readonly List<ObjSpan> MoveSetObjects = new List<ObjSpan>();
            public readonly List<string> Externals = new List<string>();
        }

        static F22File ParseFormat22(byte[] data, bool readNamesOnly)
        {
            if (data == null || data.Length < 48) return null;
            var r = new ByteReader(data);
            r.U32BE(); r.U32BE();
            uint version = r.U32BE();
            r.U32BE();
            if (version < 22) return null;
            if (r.U8() != 0) return null;            // little-endian only
            r.Bytes(3);
            r.U32BE();                               // metaSize
            ReadI64BE(r);                            // fileSize
            long dataOffset = ReadI64BE(r);
            ReadI64BE(r);                            // unknown

            r.CStr();                                // unityVersion
            r.I32();                                 // targetPlatform
            bool hasTypeTree = r.U8() != 0;
            int typeCount = r.I32();
            var classIds = new int[typeCount];
            var res = new F22File();
            for (int i = 0; i < typeCount; i++)
            {
                int classId = r.I32();
                classIds[i] = classId;
                r.U8();                              // isStripped
                r.I16();                             // scriptTypeIndex
                if (classId == 114) r.Bytes(16);     // scriptId
                r.Bytes(16);                         // oldTypeHash
                if (hasTypeTree)
                {
                    int nodeCount = r.I32();
                    int strSize = r.I32();
                    int nodesPos = r.Pos;
                    r.Pos += nodeCount * 32;
                    int strPos = r.Pos;
                    r.Pos += strSize;
                    if (!readNamesOnly && classId == 114 && TypeTreeHasField(data, nodesPos, nodeCount, strPos, "_moves"))
                        res.MoveSetTypeIndices.Add(i);
                    int depCount = r.I32();
                    r.Pos += depCount * 4;
                }
            }

            int objCount = r.I32();
            for (int i = 0; i < objCount; i++)
            {
                r.Align(4);
                long pathId = r.I64();
                long byteStart = r.I64();
                int byteSize = (int)r.U32();
                int typeIdx = r.I32();
                int cls = (typeIdx >= 0 && typeIdx < typeCount) ? classIds[typeIdx] : 0;
                int absStart = (int)(dataOffset + byteStart);
                if (absStart < 0 || absStart + byteSize > data.Length) continue;

                if (readNamesOnly)
                {
                    if (cls == 49)                   // TextAsset
                    {
                        var or = new ByteReader(data, absStart);
                        res.TextAssetNames[pathId] = or.AlignedString();
                    }
                }
                else if (cls == 1)                   // GameObject
                {
                    var or = new ByteReader(data, absStart);
                    int compCount = or.I32();
                    or.Pos += compCount * 12;        // PPtr<Component> = int32 fileId + int64 pathId
                    or.I32();                        // m_Layer
                    res.GameObjectNames[pathId] = or.AlignedString();
                }
                else if (cls == 114 && res.MoveSetTypeIndices.Contains(typeIdx))
                {
                    res.MoveSetObjects.Add(new ObjSpan { PathId = pathId, DataStart = absStart, DataSize = byteSize });
                }
            }

            if (readNamesOnly) return res;

            int scriptCount = r.I32();
            for (int i = 0; i < scriptCount; i++) { r.I32(); r.Align(4); r.I64(); }
            int extCount = r.I32();
            for (int i = 0; i < extCount; i++)
            {
                r.CStr();                            // tempEmpty
                r.Bytes(16);                         // guid
                r.I32();                             // type
                res.Externals.Add(r.CStr());
            }
            return res;
        }

        static long ReadI64BE(ByteReader r) { long hi = r.U32BE(); return (hi << 32) | r.U32BE(); }

        static bool TypeTreeHasField(byte[] data, int nodesPos, int nodeCount, int strPos, string fieldName)
        {
            for (int i = 0; i < nodeCount; i++)
            {
                int off = nodesPos + i * 32;
                int nameOff = BitConverter.ToInt32(data, off + 8);
                if ((nameOff & unchecked((int)0x80000000)) != 0) continue;
                int s = strPos + nameOff, e = s;
                while (e < data.Length && data[e] != 0) e++;
                if (e - s == fieldName.Length && Encoding.UTF8.GetString(data, s, e - s) == fieldName)
                    return true;
            }
            return false;
        }
    }
}
