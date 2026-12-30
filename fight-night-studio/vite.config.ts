import { defineConfig } from 'vite';
import react from '@vitejs/plugin-react';
import { viteSingleFile } from 'vite-plugin-singlefile';

// One self-contained HTML file: runs by double-click on a Mac, no server or network.
export default defineConfig({
  base: './',
  plugins: [react(), viteSingleFile()],
});
