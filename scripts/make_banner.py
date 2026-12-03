from PIL import Image, ImageDraw, ImageFilter, ImageFont
import os, math

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
W, H = 1600, 680
S = 2
img = Image.new('RGBA', (W*S, H*S), '#07111F')
draw = ImageDraw.Draw(img)

# Background gradient
for y in range(H*S):
    t = y / (H*S)
    c = (int(7 + 8*t), int(17 + 27*t), int(31 + 46*t))
    draw.line([(0,y),(W*S,y)], fill=c)

# radial glows
glow = Image.new('RGBA', (W*S,H*S), (0,0,0,0))
gd = ImageDraw.Draw(glow)
gd.ellipse((-250*S, -350*S, 1150*S, 480*S), fill=(10,132,255,70))
gd.ellipse((850*S, 70*S, 1850*S, 900*S), fill=(0,200,255,38))
glow = glow.filter(ImageFilter.GaussianBlur(120*S))
img.alpha_composite(glow)

# subtle grid
grid = Image.new('RGBA', (W*S,H*S), (0,0,0,0))
g = ImageDraw.Draw(grid)
for x in range(0, W*S, 48*S):
    g.line([(x,0),(x,H*S)], fill=(255,255,255,7))
for y in range(0, H*S, 48*S):
    g.line([(0,y),(W*S,y)], fill=(255,255,255,7))
img.alpha_composite(grid)

font_path = '/System/Library/Fonts/SFNS.ttf'
def font(size, weight='Regular'):
    f = ImageFont.truetype(font_path, size*S)
    try: f.set_variation_by_name(weight)
    except Exception: pass
    return f

def text(x, y, s, size, color, weight='Regular'):
    draw.text((x*S, y*S), s, font=font(size, weight), fill=color, anchor='la')

# app icon
icon = Image.open(os.path.join(ROOT, 'Resources/AppIcon-1024.png')).convert('RGBA')
icon = icon.resize((124*S,124*S), Image.LANCZOS)
# shadow
shadow = Image.new('RGBA',(160*S,160*S),(0,0,0,0))
sd = ImageDraw.Draw(shadow)
sd.rounded_rectangle((18*S,22*S,142*S,146*S), radius=32*S, fill=(0,0,0,150))
shadow = shadow.filter(ImageFilter.GaussianBlur(18*S))
img.alpha_composite(shadow, (78*S, 94*S))
img.alpha_composite(icon, (80*S, 88*S))

# top pill
pill_text = 'v1.0.0   •   macOS 14+   •   Apple Silicon'
f = font(16, 'Medium')
bbox = draw.textbbox((0,0), pill_text, font=f)
pw, ph = bbox[2]-bbox[0], bbox[3]-bbox[1]
px, py = 80*S, 36*S
draw.rounded_rectangle((px, py, px+pw+40*S, py+38*S), radius=19*S, fill=(13,34,61,255), outline=(43,73,113,255), width=1*S)
draw.text((px+20*S, py+9*S), pill_text, font=f, fill=(190,218,255,255))

# Title and tagline
text(80, 238, 'MacFan Pro', 92, (255,255,255,255), 'Bold')
text(83, 352, 'Quiet when it can be.', 36, (163,190,228,255), 'Regular')
text(83, 398, 'Cool when it matters.', 36, (163,190,228,255), 'Regular')

# Feature chips
chips = ['Native SMC sensors', 'Menu bar dashboard', 'Auto Max rules']
x = 84
y = 492
for chip in chips:
    f = font(15, 'Medium')
    bbox = draw.textbbox((0,0), chip, font=f)
    cw = bbox[2]-bbox[0]
    draw.rounded_rectangle((x*S, y*S, (x+cw+32)*S, (y+34)*S), radius=10*S, fill=(12,32,58,255), outline=(42,73,116,255), width=1*S)
    draw.text((x*S+16*S, y*S+8*S), chip, font=f, fill=(195,218,250,255))
    x += cw + 46

text(83, 590, 'Open source  •  MIT  •  Fan control for Apple Silicon', 17, (116,149,193,255), 'Regular')

# right screenshot composition
shot = Image.open(os.path.join(ROOT, 'docs/popover.png')).convert('RGBA')
# trim transparent margins? keep
target_h = 590*S
scale = target_h / shot.height
shot = shot.resize((int(shot.width*scale), target_h), Image.LANCZOS)
# glow behind
bg = Image.new('RGBA', (shot.width+200*S, shot.height+200*S), (0,0,0,0))
bd = ImageDraw.Draw(bg)
bd.rounded_rectangle((90*S,90*S,bg.width-90*S,bg.height-90*S), radius=40*S, fill=(0,110,255,75))
bg = bg.filter(ImageFilter.GaussianBlur(50*S))
img.alpha_composite(bg, (W*S - shot.width - 115*S, 45*S))
# shadow
sh = Image.new('RGBA',(shot.width+140*S, shot.height+140*S),(0,0,0,0))
sd = ImageDraw.Draw(sh)
sd.rounded_rectangle((70*S,80*S,sh.width-70*S,sh.height-80*S), radius=34*S, fill=(0,0,0,185))
sh = sh.filter(ImageFilter.GaussianBlur(24*S))
img.alpha_composite(sh, (W*S - shot.width - 120*S, 52*S))
img.alpha_composite(shot, (W*S - shot.width - 130*S, 42*S))

# top-right small status item representation
# footer line
draw.line([(80*S, 640*S),(W*S-80*S,640*S)], fill=(31,55,84,255), width=1*S)
text(80, 652, 'github.com/4eu3/macfan-pro', 14, (92,124,168,255), 'Regular')

img = img.resize((W,H), Image.LANCZOS).convert('RGB')
out = os.path.join(ROOT,'docs/banner.png')
img.save(out, quality=95)
img.resize((1280,544), Image.LANCZOS).save(os.path.join(ROOT,'docs/social-preview.png'), quality=95)
print('saved', out)
