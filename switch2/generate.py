import json
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

story = json.loads(Path("../Server/fixtures/story_act1_848e4d3.json").read_text())
grid = story["map"]["grid"]
# The server indexes grid[x][y]. This fixture is one linear path.
x, y = 0, 1
assert grid[x][y]["start"]
stages = []
while not grid[x][y].get("final"):
    forward = [p for p in grid[x][y]["links"] if p["x"] > x]
    if len(forward) != 1 or forward[0]["y"] != y:
        raise ValueError("Expected a linear Act 1 path")
    x = forward[0]["x"]
    node = grid[x][y]
    key = node["boss"]
    stages.append((node["lab"], key.split("_")[0], node["entities"][key]["level"]))

with open("out/data.h", "w") as f:
    print("static const Stage stages[] = {", file=f)
    for label, name, level in stages:
        print('{%s,%s,%d},' % (json.dumps(label.upper()), json.dumps(name.upper()), level), file=f)
    print("};", file=f)
    font = ImageFont.truetype("DejaVuSansMono-Bold.ttf", 18)
    print("static const unsigned short glyph[95][22] = {", file=f)
    for i in range(32, 127):
        img = Image.new("1", (12, 22))
        ImageDraw.Draw(img).text((0, 0), chr(i), font=font, fill=1)
        rows = [sum(bool(img.getpixel((x, y))) << x for x in range(12)) for y in range(22)]
        print("{" + ",".join(map(str, rows)) + "},", file=f)
    print("};", file=f)
