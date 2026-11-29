import process from 'node:process'
import { fileURLToPath } from 'node:url'
import { defineConfig } from 'vite'
import react from '@vitejs/plugin-react'
import tailwindcss from '@tailwindcss/vite'

export default defineConfig(({ mode }) => {
  const demo = mode === 'estoque-preview' || (
    process.env.VERCEL === '1' && process.env.VERCEL_ENV !== 'production'
    && (!process.env.VERCEL_GIT_COMMIT_REF || process.env.VERCEL_GIT_COMMIT_REF === 'feat/etapa-1-gestao-pneus')
  )
  return {
    plugins: [react(), tailwindcss()],
    define: { 'import.meta.env.VITE_ESTOQUE_PREVIEW': JSON.stringify(demo) },
    resolve: {
      alias: demo ? [{
        find: /^.*\/supabaseClient(?:\.js)?$/,
        replacement: fileURLToPath(new URL('./src/preview/supabaseClient.js', import.meta.url)),
      }] : [],
    },
  }
})
