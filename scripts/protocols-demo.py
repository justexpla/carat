#!/usr/bin/env python3
"""What carat's terminal engine can do: run it inside carat.

    scripts/protocols-demo.py           everything that needs no keys
    scripts/protocols-demo.py --keys    then show the keys as the Kitty keyboard protocol sends them
    scripts/protocols-demo.py --notify  then send a desktop notification in 5 s (switch tabs meanwhile)
    scripts/protocols-demo.py --progress  then show progress on the tab: running, error, paused, unknown

Only the Python standard library: the pictures are made here.
"""
import base64
import math
import os
import select
import struct
import sys
import termios
import time
import tty
import zlib

ESC = "\x1b"
CSI = ESC + "["
OSC = ESC + "]"
ST = ESC + "\\"


def out(text):
    sys.stdout.write(text)
    sys.stdout.flush()


def title(text):
    out(f"\n{CSI}1;4m{text}{CSI}0m\n")


# QUERIES ##########################################################################################

def query(sequence, end, timeout=0.5):
    """Send a query and read the terminal's answer up to the byte `end`."""
    fd = sys.stdin.fileno()
    old = termios.tcgetattr(fd)
    try:
        tty.setraw(fd)
        out(sequence)
        answer = b""
        deadline = time.time() + timeout
        while time.time() < deadline:
            ready, _, _ = select.select([fd], [], [], deadline - time.time())
            if not ready:
                break
            answer += os.read(fd, 1024)
            if answer.endswith(end):
                break
        return answer.decode(errors="replace")
    finally:
        termios.tcsetattr(fd, termios.TCSADRAIN, old)


def show(label, answer):
    shown = answer.replace(ESC, "ESC ") if answer else f"{CSI}31mno answer{CSI}0m"
    out(f"  {label:<34} {shown}\n")


def queries():
    title("The terminal answers programs")
    show("Name and version (XTVERSION)", query(f"{CSI}>q", ST.encode()))
    show("Dark or light theme (996)", query(f"{CSI}?996n", b"n"))
    show("Size in cells (CSI 18 t)", query(f"{CSI}18t", b"t"))
    show("Cell size in pixels (CSI 16 t)", query(f"{CSI}16t", b"t"))
    show("Kitty keyboard flags (CSI ? u)", query(f"{CSI}?u", b"u"))
    show("Synchronized output (DECRQM 2026)", query(f"{CSI}?2026$p", b"y"))
    show("Background color (OSC 11)", query(f"{OSC}11;?{ST}", ST.encode()))


# TEXT #############################################################################################

def text_styles():
    title("Text")
    out(f"  {CSI}1mbold{CSI}0m  {CSI}3mitalic{CSI}0m  {CSI}2mfaint{CSI}0m  {CSI}7minverse{CSI}0m  "
        f"{CSI}9mstrikethrough{CSI}0m  {CSI}53moverline{CSI}0m\n")
    out(f"  Underlines: {CSI}4:1msingle{CSI}0m  {CSI}4:2mdouble{CSI}0m  {CSI}4:3mcurly{CSI}0m  "
        f"{CSI}4:4mdotted{CSI}0m  {CSI}4:5mdashed{CSI}0m\n")
    out(f"  Colored, as editors mark errors: {CSI}4:3;58:2::255:60:60mmisspeled{CSI}0m "
        f"{CSI}4:3;58:5:220mwarning{CSI}0m {CSI}4:1;58:2::80:160:255mlink-like{CSI}0m\n")
    line = "".join(f"{CSI}48;2;{int(255 * (1 - i / 63))};{int(255 * math.sin(math.pi * i / 63))};{int(255 * i / 63)}m "
                   for i in range(64))
    out(f"  24-bit color: {line}{CSI}0m\n")
    out("  Wide and combined: 日本語テキスト  emoji 🚀🖥️  e\u0301 n\u0303\n")


# LINKS ############################################################################################

def links():
    title("Links (hold Ctrl and point, Ctrl+click opens)")
    url = "https://github.com/ghostty-org/ghostty"
    out(f"  Made by the program (OSC 8): {OSC}8;;{url}{ST}the Ghostty repository{OSC}8;;{ST}\n")
    out("  Plain text: see https://mitchellh.com/writing/libghostty-1-0 for the details.\n")


# IMAGES ###########################################################################################

def png(width, height, pixel):
    """A PNG file of RGBA pixels: pixel(x, y) -> (r, g, b, a)."""
    raw = bytearray()
    for y in range(height):
        raw.append(0)
        for x in range(width):
            raw.extend(pixel(x, y))

    def chunk(kind, data):
        return struct.pack(">I", len(data)) + kind + data + struct.pack(">I", zlib.crc32(kind + data) & 0xFFFFFFFF)

    header = struct.pack(">IIBBBBB", width, height, 8, 6, 0, 0, 0)
    return (b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", header)
            + chunk(b"IDAT", zlib.compress(bytes(raw), 9)) + chunk(b"IEND", b""))


def kitty(control, payload=b""):
    """A Kitty graphics command; long payloads go in chunks of 4096."""
    data = base64.b64encode(payload).decode()
    if len(data) <= 4096:
        out(f"{ESC}_G{control};{data}{ST}")
        return
    chunks = [data[i:i + 4096] for i in range(0, len(data), 4096)]
    for i, part in enumerate(chunks):
        more = 1 if i < len(chunks) - 1 else 0
        out(f"{ESC}_G{control + ',' if i == 0 else ''}m={more};{part}{ST}")


def hsv(h, s, v):
    i = int(h * 6) % 6
    f = h * 6 - int(h * 6)
    p, q, t = v * (1 - s), v * (1 - f * s), v * (1 - (1 - f) * s)
    r, g, b = [(v, t, p), (q, v, p), (p, v, t), (p, q, v), (t, p, v), (v, p, q)][i]
    return int(r * 255), int(g * 255), int(b * 255)


def images():
    title("Images (Kitty graphics protocol)")

    # A still picture: a CRT-ish screen with a sun.
    def picture(x, y):
        w, h = 240, 120
        dx, dy = x - w * 0.7, y - h * 0.45
        if dx * dx + dy * dy < 28 * 28:
            return (255, 200, 60, 255)
        if y > h * 0.7:
            stripe = (y // 4) % 2
            return (30, 90 + 40 * stripe, 50, 255)
        sky = int(40 + 120 * y / h)
        return (sky // 2, sky // 3, sky, 255)

    out("  A PNG, scaled to 24x6 cells:\n  ")
    kitty("a=T,f=100,q=2,c=24,r=6", png(240, 120, picture))
    out("\n" * 6)

    # An animation: 12 frames of a turning color wheel, played by the terminal itself.
    size = 48
    frames = []
    for n in range(12):
        def wheel(x, y, n=n):
            dx, dy = x - size / 2, y - size / 2
            if dx * dx + dy * dy > (size / 2) ** 2:
                return (0, 0, 0, 0)
            angle = (math.atan2(dy, dx) / (2 * math.pi) + n / 12) % 1
            return (*hsv(angle, 1, 1), 255)
        frames.append(bytes(b for y in range(size) for x in range(size) for b in wheel(x, y)))

    out("  An animation (12 frames, looped by the terminal):\n  ")
    image_id = 4242
    kitty(f"a=t,f=32,o=z,i={image_id},s={size},v={size},q=2", zlib.compress(frames[0]))
    for frame in frames[1:]:
        kitty(f"a=f,f=32,o=z,i={image_id},s={size},v={size},z=80,q=2", zlib.compress(frame))
    kitty(f"a=a,i={image_id},r=1,z=80,q=2")
    kitty(f"a=p,i={image_id},c=8,r=4,q=2")
    kitty(f"a=a,i={image_id},s=3,v=1,q=2")
    out("\n" * 4)


# KEYS #############################################################################################

def keys():
    title("Keys, as the Kitty keyboard protocol reports them (q quits)")
    out("  Try Ctrl+letters (also on the Russian layout), Shift+Enter, Alt+keys, F-keys, the keypad.\n")
    fd = sys.stdin.fileno()
    old = termios.tcgetattr(fd)
    out(f"{CSI}>11u")  # disambiguate + report press/release + report all keys as escape codes
    try:
        tty.setraw(fd)
        while True:
            data = os.read(fd, 64).decode(errors="replace")
            out("  " + data.replace(ESC, "ESC ") + "\r\n")
            if data in ("q", f"{CSI}113u"):
                break
    finally:
        out(f"{CSI}<u")
        termios.tcsetattr(fd, termios.TCSADRAIN, old)


def notify():
    title("A desktop notification in 5 seconds: switch to another tab or hide carat")
    time.sleep(5)
    out(f"{OSC}777;notify;carat demo;The build has finished{ST}")
    out("  Sent (OSC 777). carat shows it only when this tab is out of sight.\n")


def progress():
    title("Progress on the tab (OSC 9;4)")

    def report(state, value=None, text=""):
        out(f"{OSC}9;4;{state}{';' + str(value) if value is not None else ''}{ST}")
        if text:
            out(f"  {text}\n")

    report(1, 0, "Running: 0 to 100%")
    for value in range(0, 101, 5):
        report(1, value)
        time.sleep(0.25)
    report(2, 60, "Error at 60%")
    time.sleep(3)
    report(4, 60, "Paused at 60%")
    time.sleep(3)
    report(3, None, "Running, no number")
    time.sleep(4)
    report(0, None, "Done: the tab is plain again")


def main():
    if not sys.stdin.isatty():
        sys.exit("Run it in a terminal.")
    queries()
    text_styles()
    links()
    images()
    if "--keys" in sys.argv:
        keys()
    if "--notify" in sys.argv:
        notify()
    if "--progress" in sys.argv:
        progress()
    out("\n")


if __name__ == "__main__":
    main()
