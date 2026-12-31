# Foliage

A page is also called a leaf.

Combine PDFs and images into one PDF, in any order. Everything runs in the browser; files are never uploaded.

## Use it

- **Windows program:** download and open [`Foliage-Setup.exe`](https://github.com/teaginchild-del/App3/raw/claude/bold-cerf-lo5u8d/Foliage-Setup.exe).
  It installs for the current user (no administrator rights) and adds desktop and Start menu icons.
  Open a newer one to update, or remove it in Windows **Settings > Apps**. It isn't code-signed yet, so
  Windows may warn about it.
- **Any computer:** open `Foliage.html` in a browser.

1. Choose or drop in PDFs and images (JPG, PNG, TIFF, WebP, GIF, BMP).
2. Drag the handles, or use the arrows, to set the order.
3. Name the file and click **Combine and download**.

## Developing

Open `index.html` in a browser to try changes. `./build.sh` (needs Node and Go) makes `dist/Foliage.html`
and `dist/Foliage.exe`. The program in `desktop/` shows that same page in a window, using the WebView2
engine that comes with Windows, and `desktop/setup.iss` (Inno Setup) makes the installer. Each push builds
all of it, then installs and uses it on Windows. After that passes, copy the build's `Foliage-Setup.exe` over
the one here, which is the one people download.

After changing the icon, copy `logo.ico` to `desktop/winres/icon.ico` and run
`go run github.com/tc-hib/go-winres@latest make --arch amd64` in `desktop/`.

## For IT

- `Foliage-Setup.exe /VERYSILENT` installs without windows. Files go in `%LOCALAPPDATA%\Programs\Foliage`;
  the window's settings and cache go in `%LOCALAPPDATA%\Foliage`. Uninstalling removes both.
- It needs the Microsoft Edge WebView2 Runtime, which is part of Windows 11.
- The program doesn't start scripts or other programs, apart from Microsoft's WebView2 processes. It doesn't
  update itself or listen on the network.
- The page can only run its own scripts, and every web request it makes is refused. Files stay on the computer.
  WebView2 itself is Microsoft's and may contact Microsoft, as Edge does.
- Version 1 (`Foliage.exe`) copied itself into place, ran PowerShell to make its icons, and loaded a DLL from memory.
  Version 2 does none of that and replaces version 1 when installed.

## Limits

- HEIC photos and Word or Excel files can't be added. Save them as JPG or PDF first.
- PDFs that need a password to open can't be added. PDFs that only restrict printing or editing work.
- Filled-in form fields become plain page content, so the combined file isn't fillable.
- Bookmarks aren't carried over, and digital signatures won't be valid in the combined file.

## Third-party code

`vendor/pdf-lib.min.js` is [@cantoo/pdf-lib](https://github.com/cantoo-scribe/pdf-lib) 2.11.1 (MIT).

`vendor/fredoka.woff2` is the [Fredoka](https://github.com/hafontia/Fredoka-One) typeface (SIL Open Font License).

`vendor/tiff.js` is [UTIF2](https://github.com/photopea/UTIF.js) 4.1.0 (MIT) with the inflate half of [pako](https://github.com/nodeca/pako) 1.0.11 (MIT and Zlib).
