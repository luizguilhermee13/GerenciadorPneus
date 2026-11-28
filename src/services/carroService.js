import { supabase } from "./supabaseClient";

export const carroService = {
  async getAll() {
    const { data, error } = await supabase
      .from("carros")
      .select("*")
      .order("numero_carro", { ascending: true });

    if (error) throw error;
    return data ?? [];
  },
};
