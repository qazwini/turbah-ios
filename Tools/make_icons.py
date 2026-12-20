"""Draws every app icon, plus the previews shown in the icon picker. Needs Xcode (Icon Composer's ictool)
and, optionally, ImageMagick to shrink the previews.

The turbah's shapes come from the original icon artwork (appIcon.ai), saved as turbah-art.svg next to this
script: the face, four carved pieces and the sides, in that order.

Run from anywhere: python3 Tools/make_icons.py
"""
import json, pathlib, re, shutil, subprocess

HERE = pathlib.Path(__file__).resolve().parent
ROOT = HERE.parent / "Turbah"
ICONS = ROOT / "AppIcons"
PREVIEWS = ROOT / "Assets.xcassets/IconPreviews"

paths = [re.search(r'd="([^"]*)"', p).group(1) for p in re.findall(r"<path[^>]*>", (HERE / "turbah-art.svg").read_text())]
FACE, CARVING, SIDES = paths[0], paths[1:5], paths[5]

# Clay: the face's light and base colour, then the sides' top and bottom (the carving uses the sides' top).
CLAY = ("#D8C0A5", "#C9AE93", "#A38E7B", "#8F7A66")

# The file name, the background colour and the clay.
LOOKS = {
    "AppIcon": ("#261F6B", CLAY),
    "AppIconNight": ("#120E26", CLAY),
    "AppIconPurple": ("#4C37B8", CLAY),
    "AppIconGreen": ("#0F4A39", CLAY),
    "AppIconTeal": ("#0E5A63", CLAY),
    "AppIconBlue": ("#1A4C8A", CLAY),
    "AppIconMaroon": ("#5A1626", CLAY),
    "AppIconSlate": ("#363B44", CLAY),
    "AppIconCream": ("#EDE3D6", CLAY),
}


def svg(body, defs=""):
    """The 1000-unit artwork drawn onto Icon Composer's 1024-point canvas."""
    return (f'<svg xmlns="http://www.w3.org/2000/svg" width="1024" height="1024" viewBox="0 0 1024 1024">'
            f'<defs>{defs}</defs><g transform="translate(512 512) scale(1.024) translate(-500 -500)">{body}</g></svg>')


def gradient(name, top, bottom, x1=0, x2=0):
    return (f'<linearGradient id="{name}" x1="{x1}" y1="0" x2="{x2}" y2="1">'
            f'<stop offset="0" stop-color="{top}"/><stop offset="1" stop-color="{bottom}"/></linearGradient>')


def group(name, glass, shadow):
    return {"layers": [{"image-name": f"{name}.svg", "name": name, "glass": glass}], "lighting": "individual",
            "shadow": {"kind": "neutral", "opacity": shadow}, "specular": glass,
            "translucency": {"enabled": False, "value": 0.3}}


def srgb(color):
    return "srgb:" + ",".join(f"{int(color[i:i + 2], 16) / 255:.5f}" for i in (1, 3, 5)) + ",1.00000"


def write(folder, background, clay):
    """The flat carving on a glass face and glass sides, each lit on its own."""
    light, base, side, side_low = clay
    shutil.rmtree(folder, ignore_errors=True)
    (folder / "Assets").mkdir(parents=True)
    art = {
        "Carving": svg("".join(f'<path fill="{side}" d="{d}"/>' for d in CARVING)),
        "Face": svg(f'<path fill="url(#face)" d="{FACE}"/>', gradient("face", light, base, 0.2, 0.6)),
        "Sides": svg(f'<path fill="url(#sides)" d="{SIDES}"/>', gradient("sides", side, side_low)),
    }
    for name, image in art.items():
        (folder / "Assets" / f"{name}.svg").write_text(image)
    icon = {
        "fill": {"automatic-gradient": srgb(background)},
        "groups": [group("Carving", False, 0), group("Face", True, 0.3), group("Sides", True, 0.45)],
        "supported-platforms": {"squares": "shared"},
    }
    (folder / "icon.json").write_text(json.dumps(icon, indent=2) + "\n")
    return folder


def render(folder, output, size):
    xcode = pathlib.Path(subprocess.check_output(["xcode-select", "-p"], text=True).strip()).parent
    tool = xcode / "Applications/Icon Composer.app/Contents/Executables/ictool"
    subprocess.run([tool, folder, "--export-image", "--output-file", output, "--platform", "iOS", "--rendition",
                    "Default", "--width", str(size), "--height", str(size), "--scale", "1"],
                   check=True, stdout=subprocess.DEVNULL)


if __name__ == "__main__":
    info = {"info": {"author": "xcode", "version": 1}}
    PREVIEWS.mkdir(parents=True, exist_ok=True)
    (PREVIEWS / "Contents.json").write_text(json.dumps(info, indent=2) + "\n")
    for name, (background, clay) in LOOKS.items():
        folder = write(ICONS / f"{name}.icon", background, clay)
        image = PREVIEWS / f"{name}Preview.imageset"
        image.mkdir(exist_ok=True)
        render(folder, image / "preview.png", 288)
        if shutil.which("magick"):  # ictool writes 16-bit images, four times the size they need to be
            subprocess.run(["magick", image / "preview.png", "-strip", "-depth", "8", image / "preview.png"], check=True)
        (image / "Contents.json").write_text(json.dumps(
            {"images": [{"filename": "preview.png", "idiom": "universal", "scale": "3x"}], **info}, indent=2) + "\n")
    print("wrote", ", ".join(LOOKS))
