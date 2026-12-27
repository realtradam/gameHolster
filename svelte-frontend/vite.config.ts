import { defineConfig, type UserConfig, type ProxyOptions } from 'vite'
import { svelte } from '@sveltejs/vite-plugin-svelte'
import tailwind from '@tailwindcss/vite'

// The phone preview needs no Rails session, even on a shared tailnet host.
function previewProxy(gameFiles: boolean): ProxyOptions {
  return {
    // In dev, Rails serves games only on 127.0.0.1 and everything else only on other hosts.
    target: gameFiles ? 'http://127.0.0.1:3000' : 'http://localhost:3000',
    changeOrigin: true,
    bypass(req) {
      if (req.method !== 'GET') return false
      delete req.headers.cookie
      delete req.headers.authorization
      // Terminate the outer reverse proxy here; Rails is reached on loopback.
      delete req.headers['x-forwarded-host']
      delete req.headers['x-forwarded-proto']
    },
    configure(proxy) {
      proxy.on('proxyRes', (response) => {
        delete response.headers['set-cookie']
        if (gameFiles) {
          response.headers['content-security-policy'] =
            'sandbox allow-scripts allow-pointer-lock'
          response.headers['access-control-allow-origin'] = '*'
        }
      })
    },
  }
}
const catalog = {
  '^/api/v1/(games$|games_img/[^/?]+/[^/?]+/(card|char|title)\\.(avif|webp)$)': previewProxy(false),
}

export default defineConfig(({ mode }): UserConfig => ({
  cacheDir: mode === 'phone' ? 'node_modules/.vite-phone' : undefined,
  plugins: [svelte(), tailwind()],
  css: { postcss: { plugins: [] } },
  server: mode === 'phone' ? {
    host: '127.0.0.1',
    port: 4174,
    strictPort: true,
    proxy: catalog,
    hmr: { protocol: 'wss', clientPort: 8444 },
  } : { strictPort: true },
  preview: {
    strictPort: true,
    proxy:
      mode === 'game-files'
        ? { '^/game/[^/]+/[^/]+/.+': previewProxy(true) }
        : catalog,
  },
}))
