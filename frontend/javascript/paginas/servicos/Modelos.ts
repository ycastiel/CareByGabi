export type CategoriaServico = 'CLINICO' | 'ORGANIZACIONAL' | 'OUTRO'

export interface Servico {
  id: string
  nome: string
  categoria: CategoriaServico
  descricao: string | null
  duracaoMinutos: number
  valorPadrao: number | null
  ativo: boolean
  criadoEm: string
}
export type ServicoFormulario = Omit<Servico, 'id' | 'criadoEm'>
