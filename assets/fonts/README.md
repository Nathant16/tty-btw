# tty-btw console font

`tty-btw-16.psf.gz` is a 16x32 PSF2 console font for the Linux kernel VT.

It combines:

- Terminus 4.49 glyphs for ASCII and box drawing (SIL OFL, see
  `OFL-Terminus.txt`);
- JetBrainsMono Nerd Font glyphs for Cyrillic, Greek, `λ`, `▸` and the
  Arch icon `U+F303` (SIL OFL, see `OFL-JetBrainsMono.txt`).

The font is limited to 256 glyphs because the kernel VT rejects larger PSF2
fonts. It is installed by the tty-btw installer as `tty-btw-16`.

Rebuild with `tools/build-console-font.py`; the Terminus source PSF is
available in the `terminus-font` package.
