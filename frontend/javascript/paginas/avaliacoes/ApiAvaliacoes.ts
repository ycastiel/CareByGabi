import { requisitar } from '../compartilhado/ClienteHttp'
import type { Avaliacao, AvaliacaoFormulario } from './Modelos'

export const avaliacoesApi = {
  listar: () => requisitar<Avaliacao[]>('/avaliacoes'),
  criar: (dados: AvaliacaoFormulario) => requisitar<Avaliacao>('/avaliacoes',
    { method: 'POST', body: JSON.stringify(dados) }),
  editar: (id: string, dados: AvaliacaoFormulario) => requisitar<Avaliacao>(
    `/avaliacoes/${id}`, { method: 'PUT', body: JSON.stringify(dados) }),
  revisar: (id: string) => requisitar<Avaliacao>(`/avaliacoes/${id}/revisar`, { method: 'POST' }),
}
