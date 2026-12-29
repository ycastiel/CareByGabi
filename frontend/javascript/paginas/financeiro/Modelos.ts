/** Valores decimais sempre como strings: a API não perde precisão monetária no JSON. */
export type SituacaoCobranca = 'PENDENTE' | 'PARCIAL' | 'PAGA' | 'CANCELADA'
export type MetodoPagamento = 'PIX' | 'DINHEIRO' | 'CARTAO' | 'TRANSFERENCIA' | 'OUTRO'

export interface Cobranca {
  id: string
  pacienteId: string
  pacienteNome: string
  servicoId: string | null
  servicoNome: string | null
  descricao: string
  valor: string
  valorRecebido: string
  saldoAberto: string
  vencimentoEm: string
  situacao: SituacaoCobranca
  criadoEm: string
}
export interface CobrancaFormulario {
  pacienteId: string
  servicoId: string | null
  descricao: string
  valor: string
  vencimentoEm: string
}
export interface Pagamento {
  id: string
  cobrancaId: string
  valor: string
  metodo: MetodoPagamento
  recebidoEm: string
  referencia: string | null
  observacaoAdministrativa: string | null
}
export interface PagamentoFormulario {
  valor: string
  metodo: MetodoPagamento
  referencia: string | null
  observacaoAdministrativa: string | null
}
