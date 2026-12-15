import { Buffer } from 'node:buffer'
import process from 'node:process'
import { fileURLToPath } from 'node:url'
import { defineConfig, loadEnv } from 'vite'
import react from '@vitejs/plugin-react'
import tailwindcss from '@tailwindcss/vite'
import { validarConfigHomologacao } from './src/services/configHomologacao.js'

export default defineConfig(({ mode, command }) => {
  if (mode === 'estoque-homologacao') {
    if (command !== 'build') throw Error('Use o build isolado de homologação, não o servidor dev.');
    const env = loadEnv(mode, process.cwd(), 'FROTA_HOMOLOGACAO_')
    const config = validarConfigHomologacao({ref:env.FROTA_HOMOLOGACAO_REF,url:env.FROTA_HOMOLOGACAO_URL,chave:env.FROTA_HOMOLOGACAO_KEY,autorizada:env.FROTA_HOMOLOGACAO_AUTORIZADA,vercel:process.env.VERCEL==='1'})
    return {
      plugins:[react(),tailwindcss()],
      publicDir:false,
      define:{'import.meta.env.VITE_FROTA_CONFIG_HOMOLOGACAO':JSON.stringify(config),'import.meta.env.VITE_ESTOQUE_PREVIEW':'false'},
      build:{outDir:'dist-homologacao',rollupOptions:{input:fileURLToPath(new URL('./homologacao.html',import.meta.url))}},
    }
  }
  const demo = mode === 'estoque-preview' || (
    process.env.VERCEL === '1' && process.env.VERCEL_ENV !== 'production'
    && (!process.env.VERCEL_GIT_COMMIT_REF || process.env.VERCEL_GIT_COMMIT_REF === 'feat/etapa-1-gestao-pneus')
  )
  if (!demo) {
    const { VITE_SUPABASE_URL: url, VITE_SUPABASE_ANON_KEY: chave } = loadEnv(mode, process.cwd(), 'VITE_SUPABASE_')
    if (chave && !chave.startsWith('sb_publishable_')) {
      let papel
      try { papel = JSON.parse(Buffer.from(chave.split('.')[1], 'base64url')).role } catch { /* JWT inválido */ }
      if (papel !== 'anon') throw Error('VITE_SUPABASE_ANON_KEY deve conter somente uma chave pública Supabase.')
    }
    if (url) {
      const destino = new URL(url)
      if (destino.username || destino.password || (destino.protocol !== 'https:'
        && !(destino.protocol === 'http:' && ['localhost', '127.0.0.1', '[::1]'].includes(destino.hostname)))) {
        throw Error('VITE_SUPABASE_URL deve usar HTTPS ou um endereço HTTP local de testes.')
      }
    }
  }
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
