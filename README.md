# MacCorsairXeneonBrightnessAdjuster

`setup-xeneon-edge.sh` installs a `xe` command and a Dock icon that set the brightness of a Corsair Xeneon Edge monitor.

## Supported computers

The script runs on an Apple Silicon Mac (M1 or later) with macOS 12 or later.

The Xeneon Edge must be connected over USB-C/DisplayPort Alt Mode or a supported built-in HDMI port, and it must answer DDC/CI brightness commands. The script finds the monitor by the name `Xeneon Edge` in `m1ddc display list all`.

[m1ddc](https://github.com/waydabber/m1ddc) controls the display. That tool runs on Apple Silicon only, so this script does not run on Intel Macs.

## Prerequisites

Install these before running the script:

- [Homebrew](https://brew.sh). The script installs `m1ddc` with `brew install m1ddc` when `m1ddc` is missing. It does not install Homebrew.
- Xcode Command Line Tools, which provide `swift`. The setup uses `swift` to draw the Dock icon. Install them with `xcode-select --install` if `swift` is not already available.
- `python3`, `sips`, `iconutil`, and `codesign`. These ship with macOS.

The `xe` command is installed at `~/.local/bin/xe`. Add that directory to `PATH` if it is not already there:

```shell
echo 'export PATH="$HOME/.local/bin:$PATH"' >> ~/.zshrc
```

Open a new terminal after changing `PATH`.

## Setup

From this directory:

```shell
chmod +x setup-xeneon-edge.sh
./setup-xeneon-edge.sh
```

The script installs `xe` for the current user, creates `~/Applications/XE.app`, and adds an **XE** icon to that user's Dock. Run it again to reinstall.

## Use

Set the brightness from 0 to 100. 100 is full brightness.

```shell
xe 40
```

Click the Dock icon to toggle the monitor. It sets brightness to 100 when the current level is 0, and to 0 at any other level.

If the monitor is not connected, `xe` prints `Xeneon Edge was not found`. The Dock icon does nothing in that case.
