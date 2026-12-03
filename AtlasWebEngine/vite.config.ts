import { fileURLToPath } from 'node:url';
import { defineConfig } from 'vite';
import { viteSingleFile } from 'vite-plugin-singlefile';
import { atlasAdapter } from './atlas-adapter';

const root = fileURLToPath(new URL('../vendor/littlecity', import.meta.url));

// The One Thing atlas engine: a single offline page driven from Swift through
// window.__atlas. The Vite root is the vendored Little City checkout so its
// `import.meta.glob('/src/**')` registries (rules, gens, life systems) resolve;
// the engine's own entry lives outside the vendor tree to keep it pristine.
// WKWebView loadFileURL (and file:// generally) blocks ES module graphs, so the
// whole engine ships as one classic inline script (viteSingleFile).
export default defineConfig({
  root,
  base: './',
  plugins: [atlasAdapter(), viteSingleFile()],
  publicDir: false,
  resolve: { alias: { '@': fileURLToPath(new URL('../vendor/littlecity/src', import.meta.url)) } },
  build: {
    target: 'es2022',
    outDir: fileURLToPath(new URL('./dist', import.meta.url)),
    emptyOutDir: true,
    rollupOptions: { input: fileURLToPath(new URL('../vendor/littlecity/atlas/index.html', import.meta.url)) },
  },
});
