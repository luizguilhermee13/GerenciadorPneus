import { createClient } from "@supabase/supabase-js";

const url = import.meta.env.VITE_SUPABASE_URL;
const chave = import.meta.env.VITE_SUPABASE_ANON_KEY;
export const erroConfigSupabase = url && chave ? "" : "Configure VITE_SUPABASE_URL e VITE_SUPABASE_ANON_KEY para iniciar.";
export const supabase = erroConfigSupabase ? null : createClient(url, chave);
