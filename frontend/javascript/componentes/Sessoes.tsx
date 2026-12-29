import { useEffect, useState } from 'react'
import { Modal } from './Modal'
import { Icone } from './Icone'
import { requisitar } from '../paginas/compartilhado/ClienteHttp'
import '../../css/componentes/Sessoes.css'

type Acesso = { id: string; inicio: string; atividade: string; dispositivo: string; atual: boolean }
const hora = new Intl.DateTimeFormat('pt-BR', { dateStyle: 'short', timeStyle: 'short' })
const listar = () => requisitar<Acesso[]>('/auth/sessoes')

export function Sessoes({ fechar }: { fechar: () => void }) {
  const [itens, definir] = useState<Acesso[] | null>(null)
  const [pendente, aguardar] = useState(false)
  const [mensagem, informar] = useState('')
  useEffect(() => {
    let ativo = true
    void listar().then(dados => { if (ativo) definir(dados) })
      .catch(() => { if (ativo) informar('Não foi possível consultar as sessões. Feche e tente novamente.') })
    return () => { ativo = false }
  }, [])

  async function encerrar(id?: string) {
    aguardar(true)
    informar('')
    try {
      await requisitar<void>('/auth/sessoes' + (id ? '/' + id : ''), { method: 'DELETE' })
      definir(await listar())
      informar(id ? 'Sessão encerrada.' : 'Outras sessões encerradas.')
    } catch {
      informar('A lista pode ter mudado. Feche e abra novamente para conferir.')
    } finally { aguardar(false) }
  }

  return <Modal titulo="Sessões ativas" fechar={fechar}>
    <div className="sessoes">
      <p>Você pode encerrar o acesso em outros navegadores sem sair daqui. Os horários seguem este dispositivo.</p>
      {!itens && !mensagem && <span role="status">Buscando sessões…</span>}
      {itens?.map(item => <article key={item.id}>
        <Icone nome="escudo" tamanho={22} />
        <div><strong>{item.atual ? 'Esta sessão' : item.dispositivo}</strong>
          {item.atual && <small>{item.dispositivo}</small>}
          <small>Início em {hora.format(new Date(item.inicio))}</small>
          <small>Última atividade em {hora.format(new Date(item.atividade))}</small>
        </div>
        {!item.atual && <button className="botao" disabled={pendente} onClick={() => void encerrar(item.id)}>Encerrar</button>}
      </article>)}
      {itens?.length === 1 && <p>Somente este navegador está conectado.</p>}
      {itens && itens.length > 1 && <button className="botao primario" disabled={pendente} onClick={() => void encerrar()}>Encerrar outras sessões</button>}
      <span role="status">{mensagem}</span>
    </div>
  </Modal>
}
