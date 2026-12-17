import { defineConfig, loadEnv } from 'vite'
import react from '@vitejs/plugin-react'
import tailwindcss from '@tailwindcss/vite'
import { validarConfigSupabase } from './src/services/configSupabase.mjs'

export default defineConfig(({ mode }) => {
  // Impede a inclusão acidental de uma chave administrativa no bundle.
  validarConfigSupabase(loadEnv(mode, '.', 'VITE_'))
  return { plugins: [react(), tailwindcss()] }
})
