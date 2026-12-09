<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/icon-dark.png">
    <img src="docs/icon-light.png" width="128" alt="Isomer">
  </picture>
</p>

<h1 align="center">Isomer</h1>

<p align="center">
  Convert files right in Finder with a right-click.<br>
  Images, videos, audio, PDFs, documents and archives. Free, no ads, everything stays on your Mac.
</p>

<p align="center">
  <b>English</b> · <a href="docs/README.de.md">Deutsch</a>
</p>

<p align="center">
  <a href="https://github.com/zzuuuiii/Isomer/releases/latest/download/Isomer.dmg"><b>Download</b></a>
  &nbsp;·&nbsp;
  <a href="https://github.com/zzuuuiii/Isomer/releases">What’s new</a>
</p>

<p align="center">
  <a href="https://github.com/zzuuuiii/Isomer/releases/latest"><img src="https://img.shields.io/github/v/release/zzuuuiii/Isomer?label=Version&labelColor=0A84FF&color=2E3543" alt="Version"></a>
  <img src="https://img.shields.io/badge/macOS-14%2B-2E3543?labelColor=5E5CE6" alt="macOS 14 or later">
  <img src="https://img.shields.io/badge/Apple%20Silicon-D97706" alt="Apple Silicon">
  <a href="LICENSE"><img src="https://img.shields.io/badge/License-GPL--3.0-2E3543?labelColor=30A14E" alt="License GPL-3.0"></a>
</p>

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/window-dark.png">
    <img src="docs/window-light.png" width="400" alt="The Convert window with format, size and options">
  </picture>
</p>

---

## How it works

1. Right-click one or more files in Finder.
2. Choose **Convert…**
3. Pick a format and options, then click **Convert**.

The result is saved next to the original. The original stays untouched and existing files are never overwritten.

You can also open Isomer like any other app and drop files into its window or onto its Dock icon. Options, progress and the result then all appear in that one window.

## What it does

| Kind | Options |
| --- | --- |
| **Images**<br><sub>JPEG, PNG, HEIC, WebP, AVIF, TIFF, GIF, JPEG XL, RAW, PSD, SVG …</sub> | other format, PDF, animated GIF to MP4, resize (4K, Full HD …), reduce file size, remove location and camera data, combine into one PDF |
| **Videos**<br><sub>MOV, MP4, MKV, AVI, WebM …</sub> | MP4, MOV, MKV, WebM, GIF, audio only (MP3, M4A, WAV, FLAC, AIFF, Opus), Full HD, 720p, 480p, reduce file size, remove sound |
| **Audio**<br><sub>MP3, M4A, WAV, FLAC, AIFF, OGG …</sub> | MP3, M4A, WAV, FLAC, AIFF, Opus, reduce file size |
| **PDF** | make smaller, save pages separately, split into two halves, choose pages, merge, to JPEG, PNG, Word or text |
| **Documents**<br><sub>Word, ODT, RTF, HTML, text, Markdown, EPUB</sub> | PDF, Word, OpenDocument, RTF, plain text, HTML, e-book (EPUB) |
| **Archives**<br><sub>ZIP, TAR, TAR.GZ, TAR.XZ, TAR.BZ2, 7-Zip</sub> | ZIP, TAR, TAR.GZ, TAR.XZ, TAR.BZ2, 7-Zip |

### Many files at once

Files of the same kind can be converted together, even in different formats, for example JPEG, PNG and HEIC to WebP in one go. Videos and audio files together become audio, images and PDFs together become one PDF. Files dropped onto the open window are added to the selection.

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/multiple-dark.png">
    <img src="docs/multiple-light.png" width="400" alt="The window with three selected images">
  </picture>
</p>

### Progress

Short conversions run silently. If one takes longer, a window like Finder’s copy progress appears, with time remaining and a stop button.

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/progress-dark.png">
    <img src="docs/progress-light.png" width="404" alt="Progress window">
  </picture>
</p>

### Settings and updates

When Isomer is open, its menu has **Check for Updates…** and a few checkmarks: keep the window in front, remember the last choice, ask where to save, show the result in Finder, move originals to the Trash, and check for updates automatically.

## Install

1. Download [**Isomer.dmg**](https://github.com/zzuuuiii/Isomer/releases/latest/download/Isomer.dmg), open it and drag **Isomer** onto **Applications**.
2. Open Isomer once from your Applications folder. macOS blocks it the first time because it isn’t notarized by Apple. Go to **System Settings → Privacy & Security**, scroll down and click **Open Anyway** next to Isomer.
3. **Convert…** now shows up in the right-click menu.

The helper tools are inside the app, so there is nothing else to install. When you use it from the right-click menu it only runs during the conversion and has no Dock or menu bar icon. The app is in English and German, following your system language.

## FAQ

<details>
<summary><b>“Convert…” is missing from the right-click menu</b></summary>

- Depending on how many items there are, it sits under **Services** or **Quick Actions**.
- Isomer has to be in the Applications folder and must have been opened once.
- In **System Settings → Keyboard → Keyboard Shortcuts → Services → Files and Folders**, “Convert…” must be turned on.
- If that doesn’t help, log out and back in.
</details>

<details>
<summary><b>Where does the new file go?</b></summary>

Into the same folder as the original. If the name is taken, a number is added. Splitting a PDF creates its own folder.
</details>

<details>
<summary><b>Are my files uploaded?</b></summary>

No. Everything happens on your Mac. The only network request is the optional update check.
</details>

<details>
<summary><b>Uninstall</b></summary>

Move `Isomer` from the Applications folder to the Trash.
</details>

## Build it yourself

Requirements: Xcode Command Line Tools and Homebrew with `ffmpeg`, `ghostscript`, `pngquant` and `webp`.

```sh
./build.sh               # build, bundle helper tools, create DMG, install to /Applications
./build.sh --no-install  # build and create DMG only
python3 source-archive.py ~/Library/Caches/Isomer.noindex/Isomer.app   # Isomer-Source.zip for the release
```

## License

Isomer is licensed under the [GNU GPL 3.0](LICENSE). The app bundles free software, including [FFmpeg](https://ffmpeg.org) (GPL), [Ghostscript](https://ghostscript.com) (AGPL), [pngquant](https://pngquant.org) (GPL) and [libwebp](https://chromium.googlesource.com/webm/libwebp) (BSD). Their license texts are inside the app under `Contents/Resources/Licenses`. The complete source code of the bundled versions is attached to every release as `Isomer-Source.zip`.
