// Presses the buttons inside the running Foliage.exe through its debugging port.
const wait = ms => new Promise(r => setTimeout(r, ms));
let target, last;
for (let i = 0; i < 60 && !target; i++) {
  try {
    const pages = await (await fetch('http://127.0.0.1:9333/json')).json();
    last = JSON.stringify(pages);
    target = pages.find(p => p.type === 'page' && p.url.includes('Foliage.html'));
  } catch (e) { last = String(e.cause ?? e); }
  if (!target) await wait(500);
}
if (!target) throw new Error('could not connect to the page: ' + last);
const socket = new WebSocket(target.webSocketDebuggerUrl);
await new Promise((ok, no) => { socket.onopen = ok; socket.onerror = no; });

const result = await new Promise(done => {
  socket.onmessage = e => done(JSON.parse(e.data));
  socket.send(JSON.stringify({ id: 1, method: 'Runtime.evaluate', params: { awaitPromise: true, returnByValue: true, expression: `(async () => {
    const canvas = document.createElement('canvas');
    canvas.width = 900; canvas.height = 600;
    const photo = await new Promise(r => canvas.toBlob(r, 'image/jpeg'));
    const doc = await PDFDocument.create();
    doc.addPage(); doc.addPage();
    await addFiles([new File([await doc.save()], 'two pages.pdf'), new File([photo], 'photo.jpeg', { type: 'image/jpeg' })]);
    const summary = $('summary').textContent;
    $('outname').value = 'from-exe';
    $('combine').click();
    while (!$('status').textContent.startsWith('Saved')) await new Promise(r => setTimeout(r, 100));
    return summary + ' | ' + $('status').textContent + ' | ' + $('motion').textContent;
  })()` } }));
  setTimeout(() => done({ error: 'timed out' }), 30000);
});
console.log(JSON.stringify(result.result?.result?.value ?? result));
if (result.result?.result?.value !== '2 files, 3 pages | Saved from-exe.pdf (3 pages). | Pause motion') process.exit(1);
await wait(2000);
process.exit(0);
