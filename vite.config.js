import { defineConfig } from 'vite';
import react from '@vitejs/plugin-react';
import { viteSingleFile } from 'vite-plugin-singlefile';
import path from 'node:path';

// `npm run build:standalone` produces one self-contained HTML file that runs
// offline by double-clicking it (no server, no Base44), in local mode.
export default defineConfig(({ mode }) => {
  const standalone = mode === 'standalone';
  return {
    base: standalone ? './' : '/',
    plugins: [react(), ...(standalone ? [viteSingleFile()] : [])],
    resolve: { alias: { '@': path.resolve(import.meta.dirname, 'src') } },
    build: standalone ? { outDir: 'dist-standalone', emptyOutDir: true } : undefined,
    test: { environment: 'node', include: ['tests/**/*.test.js'] },
  };
});
