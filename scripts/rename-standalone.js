// Give the single-file build a recognizable name.
import { renameSync } from 'node:fs';
renameSync('dist-standalone/index.html', 'dist-standalone/QBO-Match.html');
console.log('Built dist-standalone/QBO-Match.html');
