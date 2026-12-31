// node samples.cjs make <file>   writes a two-page PDF;   node samples.cjs count <file>   prints its page count
const { readFileSync, writeFileSync } = require('node:fs');
const { PDFDocument } = require('../vendor/pdf-lib.min.js');
const [, , action, file] = process.argv;
(async () => {
  if (action === 'count') return console.log((await PDFDocument.load(readFileSync(file))).getPageCount());
  const doc = await PDFDocument.create();
  doc.addPage(); doc.addPage();
  writeFileSync(file, await doc.save());
})();
