import { supabase } from "./supabaseClient";

export const carroService = {
  async getAll() {
    const carros = [];
    const tamanho = 500;
    for (let inicio = 0; ; inicio += tamanho) {
      const { data, error } = await supabase.from("carros").select("*")
        .order("numero_carro").order("id").range(inicio, inicio + tamanho - 1);
      if (error) throw error;
      carros.push(...data);
      if (data.length < tamanho) return carros;
    }
  },
};
