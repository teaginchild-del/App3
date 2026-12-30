// Packs index.html and everything it loads into one file: node build.mjs
import { mkdirSync, readFileSync, writeFileSync } from 'node:fs';

const dataUri = (path, type) => `data:${type};base64,${readFileSync(path, 'base64')}`;

function swap(html, from, to) {
  if (html.split(from).length !== 2) throw new Error(`Expected exactly one ${from}`);
  return html.replace(from, () => to);
}

// Keep the browser from reading library text as HTML.
const script = path => readFileSync(path, 'utf8')
  .replace(/<\/(?=script)/gi, '<\\/')
  .replaceAll('<!--', '\\x3c!--');

let html = readFileSync('index.html', 'utf8');
html = swap(html, '"logo.svg"', `"${dataUri('logo.svg', 'image/svg+xml')}"`);
html = swap(html, '"vendor/fredoka.woff2"', `"${dataUri('vendor/fredoka.woff2', 'font/woff2')}"`);
html = swap(html, '<script src="vendor/pdf-lib.min.js"></script>',
  `<script>/* @cantoo/pdf-lib 2.11.1, MIT licence, https://github.com/cantoo-scribe/pdf-lib */\n${script('vendor/pdf-lib.min.js')}</script>`);
html = swap(html, '<script src="vendor/tiff.js"></script>', `<script>${script('vendor/tiff.js')}</script>`);

mkdirSync('dist', { recursive: true });
writeFileSync('dist/Foliage.html', html);
