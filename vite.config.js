import { defineConfig } from 'vite'
import elmPlugin from 'vite-plugin-elm'

export default defineConfig({
  plugins: [elmPlugin()],
  server: {
    port: 5173,
    proxy: {
      '/auth': 'http://localhost:3000',
      '/activities': 'http://localhost:3000',
      '/me': 'http://localhost:3000',
    },
  },
})
