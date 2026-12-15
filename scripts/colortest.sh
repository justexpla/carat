#!/usr/bin/env bash
# Prints styles, colors (16/256/truecolor), box drawing, unicode and wide chars to eyeball terminal rendering.
e=$'\e'; r="$e[0m"
echo "${e}[1m== carat vs guake: terminal test ==${r}"
echo "Plain:  The quick brown fox jumps over the lazy dog 0123456789"
echo "Styles: ${e}[1mbold${r} ${e}[2mdim${r} ${e}[3mitalic${r} ${e}[4munderline${r} ${e}[5mblink${r} ${e}[7mreverse${r} ${e}[9mstrike${r} ${e}[1;3;4mbold+italic+under${r}"
for b in 0 1; do l=""; for c in 0 1 2 3 4 5 6 7; do l+="${e}[$((b?90+c:30+c))m color$((b*8+c)) "; done; echo "FG:   $l$r"; done
for b in 0 1; do l=""; for c in 0 1 2 3 4 5 6 7; do l+="${e}[$((b?100+c:40+c))m  $((b*8+c))  "; done; echo "BG:   $l$r"; done
echo -n "Bold: "; for c in 1 2 3 4 5 6; do echo -n "${e}[1;3${c}m bold$c "; done; echo "$r"
for row in 0 1 2; do l=""; for c in $(seq $((16+row*72)) $((16+row*72+71))); do l+="${e}[48;5;${c}m "; done; echo "256:  $l$r"; done
l=""; for c in $(seq 232 255); do l+="${e}[48;5;${c}m  "; done; echo "Gray: $l$r"
for ch in r g b; do l=""; for i in $(seq 0 4 255); do case $ch in r) l+="${e}[48;2;$i;0;0m ";; g) l+="${e}[48;2;0;$i;0m ";; b) l+="${e}[48;2;0;0;${i}m ";; esac; done; echo "RGB $ch: $l$r"; done
l=""; for i in $(seq 0 63); do h=$((i*6)); l+="${e}[48;2;$(( (255*(64-i))/64 ));$(( (255*i)/64 ));$(( 128+i ))m "; done; echo "Mix:  $l$r"
echo "Box:  ┌──┬──┐ ╔══╦══╗ ╭──╮ ┏━━┓  ░░▒▒▓▓██  ▁▂▃▄▅▆▇█"
echo "      ├──┼──┤ ╠══╬══╣ │  │ ┃  ┃  ▏▎▍▌▋▊▉█  ◢◣◤◥"
echo "      └──┴──┘ ╚══╩══╝ ╰──╯ ┗━━┛  ⣿⡇⠿⠛⠉ braille"
echo "Arrows/math: ← ↑ → ↓ ↔ ⇒ ⇔ ∀ ∃ ∑ ∏ √ ∞ ≈ ≠ ≤ ≥ ± × ÷ π λ Ω µ"
echo "Symbols: ✓ ✗ ★ ☆ ♠ ♣ ♥ ♦ ● ○ ◆ ◇ ■ □ ▲ ▼ ♪ ☀ ☂ ⚡ ⌘ ⌥ ⏎ ⌫ © ® ™ € £ ¥"
echo "Text:  Кириллица: Съешь же ещё этих мягких французских булок"
echo "       Ελληνικά, Deutsch: Größe, Français: déjà vu, Español: ñandú"
echo "Wide:  漢字 かな カナ 한글 | emoji: 😀 🚀 🐧 🔥 ✅ 👍🏽 🇺🇦"
echo "Code:  => -> != === <= >= :: && || /* */ <!-- --> www |> <|> ~~"
echo "Prompt-like: ${e}[1;32muser@host${r}:${e}[1;34m~/projects/carat${r}\$ ${e}[33mgit${r} status"
echo "Log:   ${e}[32m[ OK ]${r} started   ${e}[33m[WARN]${r} slow disk   ${e}[31m[FAIL]${r} oops   ${e}[36m[INFO]${r} done"
echo "${e}[38;5;208mOrange 256${r} ${e}[38;2;255;105;180mHotPink RGB${r} ${e}[1;38;2;0;200;255mBold DeepSky${r} ${e}[4;58;2;255;0;0mred underline${r}"
echo "Tabs:	a	bb	ccc	dddd	end"
echo "Long: $(printf 'x%.0s' $(seq 1 150))"
