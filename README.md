# EPSON ET-2860 open-source driver for macOS (Apple Silicon)

[![build](https://github.com/oEfterdal/epson-et-2860-macos/actions/workflows/build.yml/badge.svg)](https://github.com/oEfterdal/epson-et-2860-macos/actions/workflows/build.yml)

Epson's own GPL driver, **ESC/P-R 1.8.10** (`epson-inkjet-printer-escpr`, published for Linux),
built natively for arm64 and installed as a plain CUPS filter. It needs no Rosetta, so it keeps working
after Rosetta is retired in macOS 28.

**Printing only.** Scanning is not included. Try Image Capture, which may find the scanner without a driver.

> This is an unofficial community build. It is not affiliated with or supported by Seiko Epson Corporation.
> "EPSON" is a trademark of Seiko Epson Corporation.

Requires a Mac with Apple Silicon running macOS 12 or later.

## Install from a release (no compiler needed)

Download the latest release from the [Releases](https://github.com/oEfterdal/epson-et-2860-macos/releases) page.

- **`.pkg`** (if present): signed and notarized. Double-click to install, then add the printer as described in [Add the printer](#add-the-printer).
- **`.tar.gz`**: unpack it and run the installer:

  ```sh
  tar -xzf epson-et-2860-macos-*-arm64.tar.gz
  cd epson-et-2860-macos-*-arm64
  ./install.sh 192.168.1.50    # your printer's IP; also adds a queue named "ET2860_OSS"
  ```

The binaries are built by [GitHub Actions](.github/workflows/build.yml) from the tagged source,
and `SHA256SUMS.txt` is attached to every release. If you'd rather not trust prebuilt binaries,
build from source.

## Build and install from source

Needs Xcode Command Line Tools (`xcode-select --install`). Homebrew and autotools are not needed.

```sh
git clone https://github.com/oEfterdal/epson-et-2860-macos.git
cd epson-et-2860-macos
./install.sh 192.168.1.50       # or just ./install.sh
```

`install.sh` builds the filter or uses the prebuilt one, installs it (asking for your password
through `sudo`), and then runs `selftest.sh`. The self-test prints a test job through the real CUPS scheduler
to a temporary queue that sends to a local port, and checks that an ESC/P-R job comes out. No printer is needed:

| What | Where |
|---|---|
| Filters | `/Library/Printers/escpr-oss/filter/epson-escpr`, `epson-escpr-wrapper` |
| PPD | `/Library/Printers/PPDs/Contents/Resources/EPSON-ET-2860-escpr-oss.ppd.gz` |

## Add the printer

If you ran `install.sh` with an IP, the queue `ET2860_OSS` already exists. Otherwise:

1. Go to System Settings → Printers & Scanners → Add Printer → **IP** tab.
2. Enter your printer's IP and set Protocol to *HP Jetdirect – Socket*.
3. Under Use, choose *Select Software…* and pick **"EPSON ET-2860 Series, ESC/P-R open source (Apple Silicon)"**.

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

This removes the `ET2860_OSS` queue, the PPD and `/Library/Printers/escpr-oss`. It also works after a `.pkg` install.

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
- `make-ppd.sh` rewrites the upstream PPD for macOS: it sets the absolute filter path and the driver name.

## Other Epson models

Upstream escpr supports many more Epson inkjets. Swap in the matching PPD from the upstream tarball
and adjust the PPD name, queue name and NickName in `install.sh` and `make-ppd.sh`. This is untested.

## Releasing

See [RELEASING.md](RELEASING.md).

## License

GPL-2.0-or-later, the same license as upstream. See `LICENSE`.
