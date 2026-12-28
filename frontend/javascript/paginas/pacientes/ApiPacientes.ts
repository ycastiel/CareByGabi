import type { Paciente, PacienteFormulario } from './Modelos'
import { requisitar } from '../compartilhado/ClienteHttp'

export const pacientesApi = {
  listar: () => requisitar<Paciente[]>('/pacientes'),
  criar: (dados: PacienteFormulario) => requisitar<Paciente>('/pacientes', { method: 'POST', body: JSON.stringify(dados) }),
  atualizar: (id: string, dados: PacienteFormulario) => requisitar<Paciente>(`/pacientes/${id}`, { method: 'PUT', body: JSON.stringify(dados) }),
}
