"""Tiny software renderer for QA previews (flat shaded, albedo sampled from atlas). Orthographic."""
import numpy as np
from PIL import Image, ImageDraw

def render(mesh, base_img, yaw=35, pitch=25, size=520, zoom=None, bg=(10, 14, 24), light=(0.5, 0.8, 0.35)):
    P, T, UV, N = mesh['P'], mesh['T'], mesh['UV'], mesh['N']
    ya, pa = np.radians(yaw), np.radians(pitch)
    Ry = np.array([[np.cos(ya), 0, np.sin(ya)], [0, 1, 0], [-np.sin(ya), 0, np.cos(ya)]])
    Rx = np.array([[1, 0, 0], [0, np.cos(pa), -np.sin(pa)], [0, np.sin(pa), np.cos(pa)]])
    R = Rx @ Ry
    Q = P @ R.T
    Nn = N @ R.T
    ext = np.abs(Q[:, :2]).max() if zoom is None else zoom
    sc = size * 0.46 / ext
    X = Q[:, 0] * sc + size / 2
    Y = -Q[:, 1] * sc + size / 2
    Z = Q[:, 2]
    tri = T
    fn = np.cross(Q[tri[:, 1]] - Q[tri[:, 0]], Q[tri[:, 2]] - Q[tri[:, 0]])
    vis = fn[:, 2] > 0
    order = np.argsort(Z[tri].mean(1))
    L = np.array(light) / np.linalg.norm(light)
    img = Image.new('RGB', (size, size), bg)
    d = ImageDraw.Draw(img)
    H, W = base_img.shape[:2]
    for t in order:
        if not vis[t]:
            continue
        a = tri[t]
        uv = UV[a].mean(0)
        c = base_img[min(int(uv[1] * H), H - 1), min(int(uv[0] * W), W - 1), :3] / 255.0
        n = Nn[a].mean(0); n /= (np.linalg.norm(n) + 1e-9)
        lam = 0.25 + 0.85 * max(0.0, float(n @ L))
        col = tuple(int(255 * min(1, x * lam)) for x in c)
        d.polygon([(X[a[0]], Y[a[0]]), (X[a[1]], Y[a[1]]), (X[a[2]], Y[a[2]])], fill=col)
    return img

def sheet(imgs, cols, size):
    rows = (len(imgs) + cols - 1) // cols
    out = Image.new('RGB', (cols * size, rows * size), (10, 14, 24))
    for i, im in enumerate(imgs):
        out.paste(im, ((i % cols) * size, (i // cols) * size))
    return out
