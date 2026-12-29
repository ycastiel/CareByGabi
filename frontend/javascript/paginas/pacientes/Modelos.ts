export type VinculoPaciente = 'PACIENTE' | 'AVALIADO_EXTERNO' | 'AMBOS' | 'RESPONSAVEL'
export type SituacaoPaciente = 'ATIVO' | 'INATIVO'

export interface Paciente {
  id: string
  nome: string
  dataNascimento: string | null
  telefone: string | null
  email: string | null
  cpf: string | null
  vinculo: VinculoPaciente
  situacao: SituacaoPaciente
  convenio: string | null
  responsavelPrincipalId: string | null
  responsavelPrincipalNome: string | null
  observacoesAdministrativas: string | null
  criadoEm: string
  atualizadoEm: string
}
export type PacienteFormulario = Omit<Paciente, 'id' | 'responsavelPrincipalNome' | 'criadoEm' | 'atualizadoEm'>
