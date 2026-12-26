param(
    [Parameter(Mandatory = $true)]
    [string]$Path
)

$ErrorActionPreference = "Stop"
$fullPath = (Resolve-Path $Path).Path

$code = @"
using System;
using System.IO.Compression;
using System.Collections.Generic;
using System.Globalization;
using System.Xml;

public class Verify3mfManifold {
    public static int Inspect(string zipPath) {
        using (var za = ZipFile.OpenRead(zipPath)) {
            Console.WriteLine("ZIP_ENTRIES:");
            foreach (var e in za.Entries) Console.WriteLine("  " + e.FullName + " (" + e.Length + " bytes)");
            var modelEntry = za.GetEntry("3D/3dmodel.model");
            if (modelEntry == null) { Console.WriteLine("ERROR: missing 3D/3dmodel.model"); return 1; }

            var doc = new XmlDocument();
            using (var s = modelEntry.Open()) doc.Load(s);

            var nsmgr = new XmlNamespaceManager(doc.NameTable);
            nsmgr.AddNamespace("m", "http://schemas.microsoft.com/3dmanufacturing/core/2015/02");

            Console.WriteLine("UNIT=" + doc.DocumentElement.GetAttribute("unit"));
            var bases = doc.SelectNodes("//m:basematerials/m:base", nsmgr);
            Console.WriteLine("BASE_MATERIALS_COUNT=" + bases.Count);
            foreach (XmlElement b in bases) {
                Console.WriteLine("  base name=\"" + b.GetAttribute("name") + "\" color=" + b.GetAttribute("displaycolor"));
            }

            var vNodes = doc.SelectNodes("//m:mesh/m:vertices/m:vertex", nsmgr);
            double minX = 1e9, maxX = -1e9, minY = 1e9, maxY = -1e9, minZ = 1e9, maxZ = -1e9;
            foreach (XmlElement v in vNodes) {
                double x = double.Parse(v.GetAttribute("x"), CultureInfo.InvariantCulture);
                double y = double.Parse(v.GetAttribute("y"), CultureInfo.InvariantCulture);
                double z = double.Parse(v.GetAttribute("z"), CultureInfo.InvariantCulture);
                if (x < minX) minX = x; if (x > maxX) maxX = x;
                if (y < minY) minY = y; if (y > maxY) maxY = y;
                if (z < minZ) minZ = z; if (z > maxZ) maxZ = z;
            }
            Console.WriteLine(string.Format(CultureInfo.InvariantCulture,
                "BBOX=({0:F3}..{1:F3}, {2:F3}..{3:F3}, {4:F3}..{5:F3})", minX, maxX, minY, maxY, minZ, maxZ));

            var tNodes = doc.SelectNodes("//m:mesh/m:triangles/m:triangle", nsmgr);
            var halfEdges = new Dictionary<long, int>();
            var matCounts = new SortedDictionary<string, int>();
            int degen = 0, validTris = 0;

            Action<int,int> addEdge = (u, v) => {
                long key = ((long)u << 32) | (uint)v;
                int c; halfEdges.TryGetValue(key, out c); halfEdges[key] = c + 1;
            };

            foreach (XmlElement t in tNodes) {
                int v1 = int.Parse(t.GetAttribute("v1"), CultureInfo.InvariantCulture);
                int v2 = int.Parse(t.GetAttribute("v2"), CultureInfo.InvariantCulture);
                int v3 = int.Parse(t.GetAttribute("v3"), CultureInfo.InvariantCulture);
                if (v1 == v2 || v2 == v3 || v1 == v3) { degen++; continue; }
                validTris++;
                addEdge(v1, v2); addEdge(v2, v3); addEdge(v3, v1);
                string p1 = t.HasAttribute("p1") ? t.GetAttribute("p1") : "(default)";
                int mc; matCounts.TryGetValue(p1, out mc); matCounts[p1] = mc + 1;
            }

            int openEdges = 0, dupDirected = 0;
            foreach (var kv in halfEdges) {
                int u = (int)(kv.Key >> 32);
                int v = (int)(kv.Key & 0xFFFFFFFF);
                if (kv.Value != 1) dupDirected++;
                long rev = ((long)v << 32) | (uint)u;
                int revCnt;
                if (!halfEdges.TryGetValue(rev, out revCnt) || revCnt != kv.Value) openEdges++;
            }

            string euler = (openEdges == 0) ? (vNodes.Count - (halfEdges.Count / 2) + validTris).ToString() : "N/A";
            Console.WriteLine(string.Format(CultureInfo.InvariantCulture,
                "VERTS={0}, TRIS={1}, DEGEN={2}, OPEN_EDGES={3}, DUP_DIRECTED={4}, EULER={5}",
                vNodes.Count, validTris, degen, openEdges, dupDirected, euler));
            Console.WriteLine("MATERIAL_TRI_DISTRIBUTION:");
            foreach (var kv in matCounts) Console.WriteLine("  p1=" + kv.Key + ": " + kv.Value + " tris");

            return (openEdges == 0 && degen == 0) ? 0 : 2;
        }
    }
}
"@

Add-Type -TypeDefinition $code -ReferencedAssemblies System.IO.Compression, System.IO.Compression.FileSystem, System.Xml
$exitCode = [Verify3mfManifold]::Inspect($fullPath)
exit $exitCode
