import { defineConfig } from 'vitest/config';
import react from '@vitejs/plugin-react';
import path from 'path';

export default defineConfig({
  plugins: [react()],
  test: {
    globals: true,
    environment: 'jsdom',
    setupFiles: ['./src/test-setup.ts'],
    include: ['src/**/*.{test,spec}.{ts,tsx}'],
    // The sidebar ownership tests settle a handful of mocked probes under
    // parallel load; the default 5s ceiling kills them mid-flight.
    testTimeout: 15000,
    // e2e.test.ts / e2e.verify.mts are node:test files (run via `node --test`
    // in the "test" script), not vitest tests — keep vitest from bundling them.
    exclude: ['**/e2e.test.ts', '**/e2e.verify.mts'],
  },
  resolve: {
    alias: {
      '@': path.resolve(import.meta.dirname, './src'),
    },
  },
});
