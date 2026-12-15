// vitest.config.js
import { defineConfig } from 'vitest/config';

export default defineConfig({
  test: {
    environment: 'happy-dom',
    globals: true,
    include: ['tests/unit/**/*.test.js'],
    setupFiles: ['tests/setup/vitest-setup.js'],
    testTimeout: 10000,
    hookTimeout: 10000,
    isolate: true,
    clearMocks: true,
    restoreMocks: true,
  },
  resolve: {
    alias: {
      '@': '/js',
    },
  },
});
