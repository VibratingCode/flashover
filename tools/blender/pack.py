"""Pack baked frames into looping flipbook sheets. pack.py <work dir> <textures dir>
flame.png: rgb colour, a coverage (8 x 4 frames). smoke.png: rgb light from left, right and above rolled into r, a coverage."""
import sys, glob, numpy as np
from PIL import Image
work, out = sys.argv[1:3]
def frames(k): return [np.asarray(Image.open(f).convert('RGBA')).astype(np.float32) / 255 for f in sorted(glob.glob(f'{work}/{k}/f_*.png'))]
def loop(fr, n):                               # cross-fade the tail into the head so it repeats without a jump
    o = len(fr) - n
    return [fr[i] * (i / o) + fr[n + i] * (1 - i / o) if i < o else fr[i] for i in range(n)]
def sheet(fr, cols, border):
    h, w = fr[0].shape[:2]; rows = -(-len(fr) // cols); S = np.zeros((h * rows, w * cols, 4), np.float32)
    yy, xx = np.mgrid[0:h, 0:w]; e = np.minimum(np.minimum(xx, w - 1 - xx) / (w * border), np.minimum(yy, h - 1 - yy) / (h * border)).clip(0, 1)[..., None]
    for i, f in enumerate(fr): S[i // cols * h:(i // cols + 1) * h, i % cols * w:(i % cols + 1) * w] = f * e
    return S
for k, name in (('flame', 'flame_sheet'), ('puff', 'puff_sheet')):
    fr = frames(k)
    if not fr: continue
    print(k, len(fr), 'max', max(f.max(axis=(0, 1)).max() for f in fr), 'mean a', np.mean([f[..., 3].mean() for f in fr]))
    fr = loop(fr, 32) if k == 'flame' else fr[:32]
    if k == 'flame':                           # rounded, ragged foot instead of the floor of the simulation box
        h, w = fr[0].shape[:2]; yy, xx = np.mgrid[0:h, 0:w]; x = (xx / w - 0.5) * 2; y = 1 - yy / h
        fr = [f * np.clip((y - 0.05 - 0.10 * x * x - 0.02 * np.sin(x * 9 + i)) / 0.13, 0, 1)[..., None] ** 1.3 for i, f in enumerate(fr)]
    if k == 'puff':                            # follow the cloud and let it fill its frame
        out_ = []
        for i, f in enumerate(fr):
            h, w = f.shape[:2]; yy, xx = np.mgrid[0:h, 0:w]; m = f[..., 3].sum() + 1e-6; cx, cy = (xx * f[..., 3]).sum() / m, (yy * f[..., 3]).sum() / m; q = 40 + 14 * (i / 31)
            im = Image.fromarray((f.clip(0, 1) * 255).astype(np.uint8)).crop((int(cx - q), int(cy - q), int(cx + q), int(cy + q))).resize((w, h), Image.BICUBIC); g = np.asarray(im).astype(np.float32) / 255
            r = np.hypot(xx / w - 0.5, yy / h - 0.5) * 2; g = g * np.clip((1.0 - r) / 0.25, 0, 1)[..., None]; g *= 1.0 + 0.9 * (1 - g[..., 3:]) * g[..., 3:]; out_.append(g)
        fr = out_
    S = sheet(fr, 8, 0.05)
    Image.fromarray((S.clip(0, 1) * 255 + 0.5).astype(np.uint8)).save(f'{out}/{name}.png'); print(name, S.shape)
