export type ModalidadeAgendamento = 'PRESENCIAL' | 'ONLINE'
export type SituacaoAgendamento = 'AGENDADO' | 'CONFIRMADO' | 'REALIZADO' | 'CANCELADO' | 'NAO_COMPARECEU'

export interface Agendamento {
  id: string
  pacienteId: string
  pacienteNome: string
  servicoId: string
  servicoNome: string
  inicioEm: string
  fimEm: string
  modalidade: ModalidadeAgendamento
  situacao: SituacaoAgendamento
  linkReuniao: string | null
  observacaoAdministrativa: string | null
  criadoEm: string
  atualizadoEm: string
}
export type AgendamentoFormulario = Omit<Agendamento,
  'id' | 'pacienteNome' | 'servicoNome' | 'criadoEm' | 'atualizadoEm'>
