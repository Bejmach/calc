# Calc (temp name)

calculator with raylib gui

correctly handles order of operations and allows functions and constants like
sin(x), pow(x, y), PI, TAN

Iterators <x, y> + z => <x+z, y+z>

custom functions and consts from configuration file

because of the limitations of odin language, which lack in decimal type, the
calculator works on f64 which can produce floating point error when number is
longer than ~15 digits

Requirements: odin, raylib

## Instalation

### Linux

#### From source

1. Install odin language and raylib (or use `nix develop .` with flake provided
   in repo)

2. Copy this repo `git clone https://github.com/Bejmach/calc.git && cd calc`

3. Build the executable `odin build .`

4. Optional, pipe it to command for copying output, like wl-copy on wayland. See
   example in wl-clipboard-copy.sh

and add to path

I will finish nixos flake soon to allow for adding it to inputs probably

### Other OS

I dont use other systems to test it, so I would appreciate it if someone could
test how to do it. If I were to guess, install odin lang, use odin build ., add
to path

If you found some operation that should work but doesn't, run
`calc --debug --headless "<func>"` and send an issue with provided function and
output

## Additional info

If program does not copy result to clipboard, use `--no-copy` + make external
script to copy output. Copying is dependent on system implementation, so for
example wayland will copy for the duration of window, which closes right after
copying.

If cpu usage is high, try turning on vsync, from config. For some reason on my
setup (linux, nixos, hyprland) it takes whole cpu thread regardless of fps, and
with vsync it takes barely anything

I will write documentation soon

Im bad at writing detailed docs...
