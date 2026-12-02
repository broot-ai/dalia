import { defineConfig } from 'vite';
import react from '@vitejs/plugin-react';

// base: './' — чтобы сборка работала и в корне домена (Cloudflare Pages, Vercel),
// и в подпапке (GitHub Pages). Маршрутизация через hash (#/...), поэтому
// серверные правила переадресации не нужны.
export default defineConfig({
  base: './',
  plugins: [react()],
  build: {
    target: 'es2020',
    sourcemap: false,
    chunkSizeWarningLimit: 900,
  },
  test: {
    environment: 'node',
    include: ['src/**/*.test.ts'],
  },
} as any);
