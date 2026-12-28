import type { Paciente } from '../pacientes/Modelos'
import type { Agendamento } from '../agendamentos/Modelos'
import type { Servico } from '../servicos/Modelos'
import type { Prontuario } from '../prontuarios/Modelos'

export interface DadosClinica {
  pacientes: Paciente[]
  servicos: Servico[]
  agendamentos: Agendamento[]
  prontuarios: Prontuario[]
}

export type Tela = 'inicio' | 'pacientes' | 'agenda' | 'servicos' | 'prontuarios' | 'avaliacoes' | 'documentos' | 'financeiro'
