# PDF Combiner

Combine PDF files in any order. Everything runs in the browser; files are never uploaded.

## Use it

Open `index.html` in a browser. There is nothing to install or build. Keep `logo.svg` and the `vendor` folder next to it.

`logo.ico` is for Windows desktop shortcuts.

1. Choose or drop in PDFs.
2. Drag the handles, or use the arrows, to set the order.
3. Name the file and click **Combine and download**.

## Limits

- PDFs that need a password to open can't be added. PDFs that only restrict printing or editing work.
- Filled-in form fields become plain page content, so the combined file isn't fillable.
- Bookmarks aren't carried over, and digital signatures won't be valid in the combined file.

## Third-party code

`vendor/pdf-lib.min.js` is [@cantoo/pdf-lib](https://github.com/cantoo-scribe/pdf-lib) 2.11.1 (MIT).
