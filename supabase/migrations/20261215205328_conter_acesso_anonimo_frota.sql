-- Migração aplicada exclusivamente no ControlePneus-Frota em 2026-12-15.
-- Contenção inicial: mantém os grants autenticados existentes.
SET LOCAL lock_timeout = '5s';
REVOKE ALL PRIVILEGES ON TABLE public.calibragem, public.carros, public.coletas, public.contagem_pneus_view, public.empresas_reformadoras, public.equipamentos, public.estatisticas_sulco_view, public.garagens, public.itens_coleta, public.movimentacoes, public.pneus FROM anon, PUBLIC;
REVOKE EXECUTE ON FUNCTION public.atualizar_pneu_pos_inventario(), public.check_estoque_venculo(), public.contar_pneus_reforma(), public.contar_total_pneus(), public.dashboard_pneus_real_v3(), public.get_pneus_stats(), public.get_pneus_stats_definitivo(), public.mover_pneu_para_estoque(text,text) FROM anon, PUBLIC;
