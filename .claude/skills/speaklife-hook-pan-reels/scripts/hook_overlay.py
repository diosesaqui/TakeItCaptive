"""Burn an IG-native hook (white bold text, thin black stroke, top-centered) onto a 9:16 clip,
optionally laying a music bed under it.

usage: hook_overlay.py in.mp4 out.mp4 "line 1|line 2|line 3|line 4" [music.mp3]

Use "|" to force line breaks (recommended: 4 lines, like native IG text).
Without "|" the text is word-wrapped. Font auto-shrinks so the widest line fits.
"""
import subprocess
import sys
import tempfile

from PIL import Image, ImageDraw, ImageFont

FONT = "/usr/share/fonts/opentype/inter/Inter-Bold.otf"
W, H = 1080, 1920
MAX_LINE_W = 990  # ~45px side margins
TOP_Y = int(H * 0.115)


def layout(hook, draw):
    size = 56
    font = ImageFont.truetype(FONT, size)
    if "|" in hook:
        lines = [l.strip() for l in hook.split("|")]
        while size > 40 and max(draw.textlength(l, font=font) for l in lines) > MAX_LINE_W:
            size -= 2
            font = ImageFont.truetype(FONT, size)
        return lines, font
    lines, cur = [], ""
    for w in hook.split():
        t = (cur + " " + w).strip()
        if draw.textlength(t, font=font) > MAX_LINE_W and cur:
            lines.append(cur)
            cur = w
        else:
            cur = t
    if cur:
        lines.append(cur)
    return lines, font


def main():
    src, out, hook = sys.argv[1], sys.argv[2], sys.argv[3]
    music = sys.argv[4] if len(sys.argv) > 4 else None

    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    lines, font = layout(hook, d)
    y, lh = TOP_Y, int(font.size * 1.25)
    for ln in lines:
        x = (W - d.textlength(ln, font=font)) / 2
        d.text((x, y), ln, font=font, fill="white", stroke_width=3, stroke_fill=(0, 0, 0, 200))
        y += lh
    png = tempfile.mktemp(suffix=".png")
    img.save(png)

    vf = (f"[0:v]scale={W}:{H}:force_original_aspect_ratio=increase,crop={W}:{H},setsar=1[b];"
          f"[b][1:v]overlay=0:0[v]")
    cmd = ["ffmpeg", "-y", "-v", "error", "-i", src, "-i", png]
    if music:
        cmd += ["-i", music, "-filter_complex", vf + ";[2:a]afade=t=in:d=0.4,volume=0.9[a]",
                "-map", "[v]", "-map", "[a]", "-shortest"]
    else:
        cmd += ["-filter_complex", vf, "-map", "[v]", "-map", "0:a?"]
    cmd += ["-c:v", "libx264", "-preset", "slow", "-crf", "18", "-pix_fmt", "yuv420p",
            "-c:a", "aac", "-b:a", "192k", "-movflags", "+faststart", out]
    subprocess.run(cmd, check=True)
    print(out, lines, f"font={font.size}px")


if __name__ == "__main__":
    main()
