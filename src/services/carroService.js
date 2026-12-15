import { supabase } from "./supabaseClient";

export const carroService = {
  async getAll() {
    const carros = [];
    for (;;) {
      let consulta = supabase.from("carros").select("*").order("id").limit(500);
      if (carros.length) consulta = consulta.gt("id", carros.at(-1).id);
      const { data, error } = await consulta;
      if (error) throw error;
      if (!data.length) break;
      carros.push(...data);
    }
    return carros.sort((a, b) => (a.numero_carro ?? "").localeCompare(b.numero_carro ?? "", "pt-BR", { numeric: true }));
  },
};
