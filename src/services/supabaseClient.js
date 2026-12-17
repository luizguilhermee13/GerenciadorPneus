import { createClient } from "@supabase/supabase-js";
import { validarConfigSupabase } from "./configSupabase.mjs";

const { url, chave } = validarConfigSupabase(import.meta.env);
export const supabase = createClient(url, chave);
