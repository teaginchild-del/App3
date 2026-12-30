# Foliage

A page is also called a leaf.

Combine PDFs and images into one PDF, in any order. Everything runs in the browser; files are never uploaded.

## Use it

- **Windows program:** download and open [`Foliage.exe`](https://github.com/teaginchild-del/App3/raw/claude/bold-cerf-lo5u8d/Foliage.exe). The first time, it copies itself to
  `%LOCALAPPDATA%\Programs\Foliage` and adds desktop and Start menu icons. Opening a newer
  `Foliage.exe` updates that copy. It isn't code-signed, so Windows may show "Windows protected
  your PC"; choose **More info → Run anyway**.
- **Any computer:** open `Foliage.html` in a browser.

1. Choose or drop in PDFs and images (JPG, PNG, TIFF, WebP, GIF, BMP).
2. Drag the handles, or use the arrows, to set the order.
3. Name the file and click **Combine and download**.

## Developing

Open `index.html` in a browser to try changes. `./build.sh` (needs Node and Go) makes `dist/Foliage.html`
and `dist/Foliage.exe`. After the Windows test passes, copy that over the `Foliage.exe` here, which is the one people download. The program in `desktop/` shows that same page in a window, using the WebView2
engine that comes with Windows. Each push builds both and tries the program on Windows.

After changing the icon, copy `logo.ico` to `desktop/winres/icon.ico` and run
`go run github.com/tc-hib/go-winres@latest make --arch amd64` in `desktop/`.

## Limits

- HEIC photos and Word or Excel files can't be added. Save them as JPG or PDF first.
- PDFs that need a password to open can't be added. PDFs that only restrict printing or editing work.
- Filled-in form fields become plain page content, so the combined file isn't fillable.
- Bookmarks aren't carried over, and digital signatures won't be valid in the combined file.

## Third-party code

`vendor/pdf-lib.min.js` is [@cantoo/pdf-lib](https://github.com/cantoo-scribe/pdf-lib) 2.11.1 (MIT).

`vendor/fredoka.woff2` is the [Fredoka](https://github.com/hafontia/Fredoka-One) typeface (SIL Open Font License).

`vendor/tiff.js` is [UTIF2](https://github.com/photopea/UTIF.js) 4.1.0 (MIT) with the inflate half of [pako](https://github.com/nodeca/pako) 1.0.11 (MIT and Zlib).
