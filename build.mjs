// Packs index.html and everything it loads into one file: node build.mjs
import { createHash } from 'node:crypto';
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

html = html.replace(/\r\n?/g, '\n'); // browsers do this before checking the hashes
// Only these exact scripts may run, and the page can't send anything anywhere.
const hashes = [...html.matchAll(/<script>([\s\S]*?)<\/script>/g)]
  .map(m => `'sha256-${createHash('sha256').update(m[1]).digest('base64')}'`);
if (hashes.length !== 3) throw new Error('Expected three scripts');
const policy = `default-src 'none'; script-src ${hashes.join(' ')}; style-src 'unsafe-inline'; img-src data: blob:; font-src data:; base-uri 'none'; form-action 'none'`;
html = swap(html, '<meta charset="utf-8">', `<meta charset="utf-8">\n<meta http-equiv="Content-Security-Policy" content="${policy}">`);

mkdirSync('dist', { recursive: true });
writeFileSync('dist/Foliage.html', html);
