import type { Prontuario, RegistroClinico, RegistroFormulario } from './Modelos'
import { requisitar } from '../compartilhado/ClienteHttp'

export const prontuariosApi = {
  listar: () => requisitar<Prontuario[]>('/prontuarios'),
  abrir: (pacienteId: string) => requisitar<Prontuario>('/prontuarios',
    { method: 'POST', body: JSON.stringify({ pacienteId }) }),
  registros: (id: string) => requisitar<RegistroClinico[]>(`/prontuarios/${id}/registros`),
  criarRegistro: (id: string, dados: RegistroFormulario) => requisitar<RegistroClinico>(
    `/prontuarios/${id}/registros`, { method: 'POST', body: JSON.stringify(dados) }),
  atualizarRegistro: (id: string, registroId: string, dados: RegistroFormulario) =>
    requisitar<RegistroClinico>(`/prontuarios/${id}/registros/${registroId}`,
      { method: 'PUT', body: JSON.stringify(dados) }),
  finalizarRegistro: (id: string, registroId: string) =>
    requisitar<RegistroClinico>(`/prontuarios/${id}/registros/${registroId}/finalizar`, { method: 'POST' }),
  encerrar: (id: string) => requisitar<Prontuario>(
    `/prontuarios/${id}/encerrar`, { method: 'POST' }),
}
