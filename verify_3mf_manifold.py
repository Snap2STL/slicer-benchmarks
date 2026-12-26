#!/usr/bin/env python3
"""
Zero-dependency 3MF Manifold & Multi-Color Material Verifier.
Checks:
  - 3MF unit metadata & bounding box (Z=0 bed alignment)
  - <basematerials> color declarations & per-triangle material distribution
  - Half-edge topology: open edges, duplicate directed edges (non-manifold), degenerate triangles
  - Euler characteristic (V - E + F)
"""

import sys
import zipfile
import xml.etree.ElementTree as ET
from collections import defaultdict

NS = {"m": "http://schemas.microsoft.com/3dmanufacturing/core/2015/02"}


def inspect_3mf(path: str) -> int:
    with zipfile.ZipFile(path, "r") as zf:
        entries = zf.namelist()
        print("ZIP_ENTRIES:")
        for name in entries:
            info = zf.getinfo(name)
            print(f"  {name} ({info.file_size} bytes)")
        if "3D/3dmodel.model" not in entries:
            print("ERROR: missing 3D/3dmodel.model")
            return 1
        xml_bytes = zf.read("3D/3dmodel.model")

    root = ET.fromstring(xml_bytes)
    print(f"UNIT={root.attrib.get('unit', '(missing)')}")

    bases = root.findall(".//m:basematerials/m:base", NS)
    print(f"BASE_MATERIALS_COUNT={len(bases)}")
    for b in bases:
        print(f'  base name="{b.attrib.get("name", "")}" color={b.attrib.get("displaycolor", "")}')

    verts = root.findall(".//m:mesh/m:vertices/m:vertex", NS)
    xs, ys, zs = [], [], []
    for v in verts:
        xs.append(float(v.attrib["x"]))
        ys.append(float(v.attrib["y"]))
        zs.append(float(v.attrib["z"]))
    print(
        f"BBOX=({min(xs):.3f}..{max(xs):.3f}, "
        f"{min(ys):.3f}..{max(ys):.3f}, "
        f"{min(zs):.3f}..{max(zs):.3f})"
    )

    tris = root.findall(".//m:mesh/m:triangles/m:triangle", NS)
    half_edges = defaultdict(int)
    mat_counts = defaultdict(int)
    degen = 0
    valid_tris = 0

    for t in tris:
        v1 = int(t.attrib["v1"])
        v2 = int(t.attrib["v2"])
        v3 = int(t.attrib["v3"])
        if v1 == v2 or v2 == v3 or v1 == v3:
            degen += 1
            continue
        valid_tris += 1
        half_edges[(v1, v2)] += 1
        half_edges[(v2, v3)] += 1
        half_edges[(v3, v1)] += 1
        p1 = t.attrib.get("p1", "(default)")
        mat_counts[p1] += 1

    open_edges = 0
    dup_directed = 0
    for (u, v), cnt in half_edges.items():
        if cnt != 1:
            dup_directed += 1
        if half_edges.get((v, u), 0) != cnt:
            open_edges += 1

    undirected_edges = len(half_edges) // 2 if open_edges == 0 else -1
    euler = len(verts) - undirected_edges + valid_tris if undirected_edges >= 0 else "N/A"
    print(
        f"VERTS={len(verts)}, TRIS={valid_tris}, DEGEN={degen}, "
        f"OPEN_EDGES={open_edges}, DUP_DIRECTED={dup_directed}, EULER={euler}"
    )
    print("MATERIAL_TRI_DISTRIBUTION:")
    for k in sorted(mat_counts.keys()):
        print(f"  p1={k}: {mat_counts[k]} tris")

    return 0 if (open_edges == 0 and degen == 0) else 2


if __name__ == "__main__":
    if len(sys.argv) < 2:
        print("Usage: python3 verify_3mf_manifold.py <path-to-file.3mf>")
        sys.exit(1)
    sys.exit(inspect_3mf(sys.argv[1]))
