export const hoje = () => new Intl.DateTimeFormat("sv-SE", { dateStyle: "short", timeZone: "America/Sao_Paulo" }).format(new Date());
export const brl = n => Number(n).toLocaleString("pt-BR", { style: "currency", currency: "BRL" });

function escala(valor, digitos) {
  const [inteiro, fracao = ""] = String(valor).split(".");
  if (!/^\d+$/.test(inteiro) || !/^\d*$/.test(fracao) || fracao.length > digitos) return 0n;
  return BigInt(inteiro + fracao.padEnd(digitos, "0"));
}

export function centavosItem(quantidade, unitario) {
  return Number((escala(quantidade, 3) * escala(unitario, 4) + 50000n) / 100000n);
}

export function centavos(valor) {
  return Number(escala(valor, 2));
}

export const moeda = cent => (cent / 100).toFixed(2);

export function textoSeguro(valor) {
  if (typeof valor !== "string") return valor;
  let inicio = 0;
  while (inicio < valor.length && (valor.charCodeAt(inicio) <= 32 || /\s/u.test(valor[inicio]))) inicio++;
  return /^[=+\-@]/.test(valor.slice(inicio)) || /^[\t\r\n]/.test(valor) ? "'" + valor : valor;
}
