import type { Agendamento, AgendamentoFormulario } from './Modelos'
import { requisitar } from '../compartilhado/ClienteHttp'

export const agendamentosApi = {
  listar: () => requisitar<Agendamento[]>('/agendamentos'),
  criar: (dados: AgendamentoFormulario) => requisitar<Agendamento>('/agendamentos', { method: 'POST', body: JSON.stringify(dados) }),
  atualizar: (id: string, dados: AgendamentoFormulario) => requisitar<Agendamento>(`/agendamentos/${id}`, { method: 'PUT', body: JSON.stringify(dados) }),
}
