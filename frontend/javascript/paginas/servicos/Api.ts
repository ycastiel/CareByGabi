import type {
  Agendamento, AgendamentoFormulario, Credenciais, Paciente, PacienteFormulario,
  Servico, ServicoFormulario, Prontuario, RegistroClinico, RegistroFormulario,
} from '../pacientes/Modelos'
import { requisitar, ErroApi } from '../compartilhado/ClienteHttp'
export { ErroApi }
function requisicao<T>(_c: Credenciais, rota: string, opcoes: RequestInit = {}): Promise<T> {
  return requisitar<T>(rota, opcoes)
}
const json = (valor: unknown) => JSON.stringify(valor)
export const api = {
  pacientes: {
    listar: (c: Credenciais) => requisicao<Paciente[]>(c, '/pacientes'),
    criar: (c: Credenciais, dados: PacienteFormulario) => requisicao<Paciente>(c, '/pacientes', { method: 'POST', body: json(dados) }),
    atualizar: (c: Credenciais, id: string, dados: PacienteFormulario) => requisicao<Paciente>(c, `/pacientes/${id}`, { method: 'PUT', body: json(dados) }),
  },
  servicos: {
    listar: (c: Credenciais) => requisicao<Servico[]>(c, '/servicos'),
    criar: (c: Credenciais, dados: ServicoFormulario) => requisicao<Servico>(c, '/servicos', { method: 'POST', body: json(dados) }),
    atualizar: (c: Credenciais, id: string, dados: ServicoFormulario) => requisicao<Servico>(c, `/servicos/${id}`, { method: 'PUT', body: json(dados) }),
  },
  agendamentos: {
    listar: (c: Credenciais) => requisicao<Agendamento[]>(c, '/agendamentos'),
    criar: (c: Credenciais, dados: AgendamentoFormulario) => requisicao<Agendamento>(c, '/agendamentos', { method: 'POST', body: json(dados) }),
    atualizar: (c: Credenciais, id: string, dados: AgendamentoFormulario) => requisicao<Agendamento>(c, `/agendamentos/${id}`, { method: 'PUT', body: json(dados) }),
  },
  prontuarios: {
    listar: (c: Credenciais) => requisicao<Prontuario[]>(c, '/prontuarios'),
    abrir: (c: Credenciais, pacienteId: string) => requisicao<Prontuario>(c, '/prontuarios',
      { method: 'POST', body: json({ pacienteId }) }),
    registros: (c: Credenciais, id: string) => requisicao<RegistroClinico[]>(c, `/prontuarios/${id}/registros`),
    criarRegistro: (c: Credenciais, id: string, dados: RegistroFormulario) => requisicao<RegistroClinico>(c,
      `/prontuarios/${id}/registros`, { method: 'POST', body: json(dados) }),
    atualizarRegistro: (c: Credenciais, id: string, registroId: string, dados: RegistroFormulario) =>
      requisicao<RegistroClinico>(c, `/prontuarios/${id}/registros/${registroId}`,
        { method: 'PUT', body: json(dados) }),
    finalizarRegistro: (c: Credenciais, id: string, registroId: string) =>
      requisicao<RegistroClinico>(c, `/prontuarios/${id}/registros/${registroId}/finalizar`, { method: 'POST' }),
    encerrar: (c: Credenciais, id: string) => requisicao<Prontuario>(c,
      `/prontuarios/${id}/encerrar`, { method: 'POST' }),
  },
}
