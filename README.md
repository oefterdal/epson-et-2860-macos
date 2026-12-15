# EPSON ET-2860 open-source driver for macOS (Apple Silicon)

Epson's own GPL driver, **ESC/P-R 1.8.10** (`epson-inkjet-printer-escpr`, published for Linux),
built natively for arm64 and installed as a plain CUPS filter. It needs no Rosetta, so it keeps working
after Rosetta is retired in macOS 28.

**Printing only.** Scanning is not included. Try Image Capture, which may find the scanner without a driver.

> This is an unofficial community build. It is not affiliated with or supported by Seiko Epson Corporation.
> "EPSON" is a trademark of Seiko Epson Corporation.

## Requirements

- A Mac with Apple Silicon, macOS 12 or later
- Xcode Command Line Tools (`xcode-select --install`). Homebrew and autotools are not needed.

## Install

```sh
git clone <this repo> && cd <repo>
./install.sh 192.168.1.50       # your printer's IP; also adds a queue named "ET2860_OSS"
# or just ./install.sh and add the printer yourself in System Settings
```

`install.sh` builds the filter, runs a smoke test with `cupsfilter` (text → PDF → raster → ESC/P-R,
no printer needed) and then installs, which asks for your password through `sudo`:

| What | Where |
|---|---|
| Filters | `/Library/Printers/escpr-oss/filter/epson-escpr`, `epson-escpr-wrapper` |
| PPD | `/Library/Printers/PPDs/Contents/Resources/EPSON-ET-2860-escpr-oss.ppd.gz` |

The driver shows up as **"EPSON ET-2860 Series, ESC/P-R open source (Apple Silicon)"**.

To add the printer manually, go to System Settings → Printers & Scanners → Add Printer → IP tab.
Set Protocol to *HP Jetdirect – Socket*, then under Use choose *Select Software…* and pick the driver above.
If port 9100 doesn't answer, use `lpd://<ip>/PASSTHRU` as the device URI instead.

Test print:

```sh
lp -d ET2860_OSS /path/to/file.pdf
```

Your existing Epson queue and driver are left alone. Test this one first, then remove the old one if you like.

## Uninstall

```sh
./uninstall.sh
```

This removes the `ET2860_OSS` queue, the PPD and `/Library/Printers/escpr-oss`.

## What's in here

- `source/`: upstream Epson escpr 1.8.10 with only `lib/`, `src/` and the ET-2860 PPD.
  Upstream tarball SHA-256: `05bba6cfff028b46272d8d430dd421491c0c71b9f813ba33d611e3a3dcaa138e`.
  It is identical across two independent mirrors, including Fedora's src.rpm.
- These patches are already applied in `source/`; copies are in `patches/`:
  1. `01-fedora-fix-gcc15-build-failures.patch` adds missing declarations, so the code builds with modern clang.
  2. `02-wrapper-read-PPD-from-env.patch` makes the wrapper read the PPD from `$PPD`, which CUPS
     passes to every filter, before asking cupsd. This works inside the macOS cupsd sandbox.
- `build.sh` is a plain `cc` build, with no autotools. Notes:
  - `-D__unix=1`: Epson's code picks its POSIX code paths with `#if defined(unix) || defined(__unix)`,
    and Apple clang doesn't define those macros.
  - `-fcommon`: the library and the filter both define `jobFnc`, which relied on the old common-symbol default.
  - The filter path is compiled into the wrapper. The filters live under `/Library/Printers` because
    `/usr/libexec/cups/filter` is SIP-protected, and the PPD points there by absolute path.

## Other Epson models

Upstream escpr supports many more Epson inkjets. Swap in the matching PPD from the upstream tarball
and adjust `PPD_NAME`, `QUEUE` and the NickName in `install.sh`. This is untested.

## License

GPL-2.0-or-later, the same license as upstream. See `LICENSE`.
# epson-et-2860-macos
# epson-et-2860-macos
