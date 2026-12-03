import {defineConfig} from '../vendor/littlecity/node_modules/vitest/dist/config.js';
import {atlasAdapter} from './atlas-adapter';
import {fileURLToPath} from 'node:url';
export default defineConfig({
  plugins:[atlasAdapter()],
  root:fileURLToPath(new URL('../vendor/littlecity',import.meta.url)),
  resolve:{alias:{'@':fileURLToPath(new URL('../vendor/littlecity/src',import.meta.url)),vitest:fileURLToPath(new URL('../vendor/littlecity/node_modules/vitest/dist/index.js',import.meta.url))}},
  test:{include:[fileURLToPath(new URL('./tests/**/*.test.ts',import.meta.url))],environment:'node'}
});
