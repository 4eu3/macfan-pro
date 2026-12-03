from PIL import Image, ImageDraw
import math, os, subprocess, shutil

S = 1024
SS = 2
W = S * SS
img = Image.new("RGBA", (W, W), (0, 0, 0, 0))

# Background rounded square with vertical blue gradient.
bg = Image.new("RGBA", (W, W), (0, 0, 0, 0))
draw = ImageDraw.Draw(bg)
margin = 72 * SS
radius = 205 * SS
rect = (margin, margin, W - margin, W - margin)
# Build a gradient by drawing lines clipped to the rounded rectangle.
gradient = Image.new("RGBA", (W, W), (0, 0, 0, 0))
gdraw = ImageDraw.Draw(gradient)
top = (16, 140, 255)
bottom = (24, 63, 170)
for y in range(margin, W - margin):
    t = (y - margin) / max(1, (W - margin * 2))
    color = tuple(int(top[i] * (1 - t) + bottom[i] * t) for i in range(3)) + (255,)
    gdraw.line([(margin, y), (W - margin, y)], fill=color)
mask = Image.new("L", (W, W), 0)
ImageDraw.Draw(mask).rounded_rectangle(rect, radius=radius, fill=255)
bg.paste(gradient, (0, 0), mask)
# Soft inner highlight at the top.
shade = Image.new("RGBA", (W, W), (0, 0, 0, 0))
sdraw = ImageDraw.Draw(shade)
sdraw.rounded_rectangle((margin + 3 * SS, margin + 3 * SS, W - margin - 3 * SS, int(W * 0.52)), radius=radius, fill=(255, 255, 255, 30))
shade.putalpha(Image.composite(shade.getchannel("A"), Image.new("L", (W, W), 0), mask))
bg.alpha_composite(shade)

# Fan blades.
cx = cy = W // 2
blade = Image.new("RGBA", (W, W), (0, 0, 0, 0))
bd = ImageDraw.Draw(blade)
# A tapered blade pointing upward from the hub.
blade_points = [
    (cx - 38 * SS, cy - 80 * SS),
    (cx - 95 * SS, cy - 300 * SS),
    (cx - 35 * SS, cy - 385 * SS),
    (cx + 48 * SS, cy - 320 * SS),
    (cx + 64 * SS, cy - 145 * SS),
    (cx + 30 * SS, cy - 70 * SS),
]
bd.polygon(blade_points, fill=(245, 250, 255, 255))
# Rotate and composite each blade.
for i in range(7):
    angle = i * (360 / 7)
    rotated = blade.rotate(-angle, resample=Image.BICUBIC, center=(cx, cy))
    bg.alpha_composite(rotated)

# Hub.
d = ImageDraw.Draw(bg)
hub_r = 118 * SS
d.ellipse((cx - hub_r, cy - hub_r, cx + hub_r, cy + hub_r), fill=(245, 250, 255, 255))
inner_r = 66 * SS
d.ellipse((cx - inner_r, cy - inner_r, cx + inner_r, cy + inner_r), fill=(22, 92, 210, 255))
d.ellipse((cx - 26 * SS, cy - 26 * SS, cx + 26 * SS, cy + 26 * SS), fill=(255, 255, 255, 235))
# Subtle outline.
d.rounded_rectangle(rect, radius=radius, outline=(255, 255, 255, 55), width=3 * SS)

# Downsample.
img = bg.resize((S, S), Image.LANCZOS)
out_dir = os.path.join(os.path.dirname(__file__), "..", "Resources")
os.makedirs(out_dir, exist_ok=True)
png_path = os.path.join(out_dir, "AppIcon-1024.png")
img.save(png_path)

iconset = os.path.join(out_dir, "AppIcon.iconset")
shutil.rmtree(iconset, ignore_errors=True)
os.makedirs(iconset)
for size in [16, 32, 64, 128, 256, 512, 1024]:
    resized = img.resize((size, size), Image.LANCZOS)
    resized.save(os.path.join(iconset, f"icon_{size}x{size}.png"))
    if size <= 512:
        resized2 = img.resize((size * 2, size * 2), Image.LANCZOS)
        resized2.save(os.path.join(iconset, f"icon_{size}x{size}@2x.png"))
subprocess.run(["iconutil", "-c", "icns", iconset, "-o", os.path.join(out_dir, "AppIcon.icns")], check=True)
shutil.rmtree(iconset)
print("Created", os.path.join(out_dir, "AppIcon.icns"))
