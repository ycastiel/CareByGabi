import { Sessoes } from './Sessoes'
import { useState } from 'react'
import type { ReactNode } from 'react'
import type { Tela } from '../paginas/compartilhado/Clinica'
import { Icone } from './Icone'
import { LogoGabriela } from './imagens/LogoGabriela'

const producao = import.meta.env.VITE_AMBIENTE === 'producao'
const ambiente = producao ? 'Produção' : import.meta.env.VITE_AMBIENTE === 'homologacao' ? 'Homologação' : 'Demonstração'
type IconeNome = Parameters<typeof Icone>[0]['nome']
const navegacao: { tela?: Tela; nome: string; icone: IconeNome }[] = [
  { tela: 'inicio', nome: 'Visão geral', icone: 'inicio' },
  { tela: 'pacientes', nome: 'Pacientes', icone: 'pacientes' },
  { tela: 'agenda', nome: 'Agenda clínica', icone: 'agenda' },
  { tela: 'prontuarios', nome: 'Prontuários', icone: 'prontuarios' },
  { tela: 'avaliacoes', nome: 'Avaliações', icone: 'avaliacoes' },
  { nome: 'Atendimento IA', icone: 'ia' },
  { tela: 'financeiro', nome: 'Financeiro', icone: 'financeiro' },
  { tela: 'servicos', nome: 'Serviços e valores', icone: 'servicos' },
  { tela: 'documentos', nome: 'Documentos e anexos', icone: 'documentos' },
]

export function Estrutura({ tela, mudarTela, sair, aoAtualizar, usuario, children }: {
  tela: Tela; mudarTela: (tela: Tela) => void; sair: () => void
  aoAtualizar: () => void; usuario: string; children: ReactNode
}) {
  const [acessos, abrirAcessos] = useState(false)
  const [menuAberto, setMenuAberto] = useState(false)
  const titulos: Record<Tela, string> = {
    inicio: 'Visão geral', pacientes: 'Pacientes', agenda: 'Agenda clínica',
    servicos: 'Serviços e valores', prontuarios: 'Prontuários', avaliacoes: 'Avaliações', documentos: 'Documentos e anexos', financeiro: 'Financeiro',
  }
  return <div className="app-shell">
    <aside className={`sidebar ${menuAberto ? 'sidebar-aberta' : ''}`}>
      <div className="identidade">
        <div className="marca-simbolo"><LogoGabriela className="logo-profissional" /></div>
        <div className="marca-texto"><strong>Gabriela Souza</strong><small>Psicologia & cuidado</small></div>
        <button className="botao-iconico fechar-menu" onClick={() => setMenuAberto(false)} aria-label="Fechar menu"><Icone nome="fechar" /></button>
      </div>
      <div className="navegacao-titulo">ÁREA DE TRABALHO</div>
      <nav aria-label="Navegação principal" className="navegacao">
        {navegacao.map(item => <button key={item.nome} type="button"
          className={`item-navegacao ${tela === item.tela ? 'selecionado' : ''} ${!item.tela ? 'pendente' : ''}`}
          disabled={!item.tela} title={!item.tela ? 'Módulo em desenvolvimento' : undefined}
          onClick={() => { if (item.tela) { mudarTela(item.tela); setMenuAberto(false) } }}>
          <Icone nome={item.icone} tamanho={19} /><span>{item.nome}</span>
          {!item.tela && <span className="em-breve">em breve</span>}
        </button>)}
        <button type="button" className="item-navegacao" onClick={() => { setMenuAberto(false); abrirAcessos(true) }}>
          <Icone nome="escudo" tamanho={19} /><span>Sessões ativas</span>
        </button>
      </nav>
      <div className="sidebar-rodape"><div className="rodape-icon"><Icone nome="escudo" /></div>
        {producao ? <p><b>Acesso profissional</b><span>Encerre a sessão ao terminar.</span></p>
          : <p><b>Ambiente de testes</b><span>Dados persistentes. Use apenas registros fictícios.</span></p>}
      </div>
    </aside>
    {menuAberto && <button type="button" className="menu-sombra" aria-label="Fechar navegação" onClick={() => setMenuAberto(false)} />}
    <section className="area-principal">
      <header className="barra-superior">
        <div className="breadcrumb"><button className="botao-iconico abrir-menu" onClick={() => setMenuAberto(true)} aria-label="Abrir menu"><Icone nome="menu" /></button>
          <span>Consultório</span><b>/</b><strong>{titulos[tela]}</strong></div>
        <div className="acoes-superiores"><span className="indicador-local"><span /> {ambiente}</span>
          <button className="botao-iconico" type="button" title="Atualizar dados" aria-label="Atualizar dados" onClick={aoAtualizar}><Icone nome="atualizar" tamanho={18} /></button>
          <div className="usuario"><div className="avatar">{usuario.slice(0, 1).toUpperCase()}</div><span>{usuario}</span></div>
          <button className="botao-iconico" type="button" title="Encerrar sessão" aria-label="Encerrar sessão" onClick={sair}><Icone nome="sair" tamanho={18} /></button>
        </div>
      </header>
      <main className="conteudo-principal">{import.meta.env.VITE_AMBIENTE === 'homologacao' && <p className="aviso" role="note">Homologação · Use somente dados fictícios.</p>}{children}</main>
    </section>
    {acessos && <Sessoes fechar={() => abrirAcessos(false)} />}
  </div>
}
