import { useEffect, useState } from 'react'
import type { FormEvent } from 'react'
import { pacientesApi } from '../../../frontend/javascript/paginas/pacientes/ApiPacientes'
import { agendamentosApi } from '../../../frontend/javascript/paginas/agendamentos/ApiAgendamentos'
import { servicosApi } from '../../../frontend/javascript/paginas/servicos/ApiServicos'
import { prontuariosApi } from '../../../frontend/javascript/paginas/prontuarios/ApiProntuarios'
import { authApi, ErroApi, sessaoEncerrada } from '../../../frontend/javascript/paginas/compartilhado/ClienteHttp'
import type { Perfil } from '../../../frontend/javascript/paginas/compartilhado/ClienteHttp'
import type { DadosClinica, Tela } from '../../../frontend/javascript/paginas/compartilhado/Clinica'
import type { Prontuario } from '../../../frontend/javascript/paginas/prontuarios/Modelos'
import { Estrutura } from '../../../frontend/javascript/componentes/Estrutura'
import { Icone } from '../../../frontend/javascript/componentes/Icone'
import { CampoIcone } from '../../../frontend/javascript/componentes/CampoIcone'
import { AeroAtmosfera } from '../../../frontend/javascript/componentes/temas/AeroAtmosfera'
import { LogoGabriela } from '../../../frontend/javascript/componentes/imagens/LogoGabriela'
import { InicioPagina } from '../../../frontend/paginas/Index'
import { PacientesPagina } from '../../../frontend/paginas/pacientes/Pacientes'
import { AgendaPagina } from '../../../frontend/paginas/agendamentos/Agenda'
import { ServicosPagina } from '../../../frontend/paginas/servicos/Servicos'
import { ProntuariosPagina } from '../../../frontend/paginas/prontuarios/Prontuarios'
import { AvaliacoesPagina } from '../../../frontend/paginas/avaliacoes/Avaliacoes'
import { DocumentosPagina } from '../../../frontend/paginas/documentos/Documentos'
import { FinanceiroPagina } from '../../../frontend/paginas/financeiro/Financeiro'

const dadosVazios: DadosClinica = { pacientes: [], servicos: [], agendamentos: [], prontuarios: [] }

async function buscarTudo(): Promise<DadosClinica> {
  const [pacientes, servicos, agendamentos, prontuarios] = await Promise.all([
    pacientesApi.listar(), servicosApi.listar(), agendamentosApi.listar(), prontuariosApi.listar(),
  ])
  return { pacientes, servicos, agendamentos, prontuarios }
}

export default function App() {
  const [perfilAtual, setPerfilAtual] = useState<Perfil | null>(null)
  const [usuarioDigitado, setUsuarioDigitado] = useState('')
  const [senhaDigitada, setSenhaDigitada] = useState('')
  const [tela, setTela] = useState<Tela>('inicio')
  const [dados, setDados] = useState<DadosClinica>(dadosVazios)
  const [ocupado, setOcupado] = useState(false)
  const [erro, setErro] = useState('')
  const [aviso, setAviso] = useState('')
  const [versaoRegistros, setVersaoRegistros] = useState(0)
  const [carregandoSessao, setCarregandoSessao] = useState(true)

  useEffect(() => {
    if (!perfilAtual) return
    function encerrar() {
      setPerfilAtual(null)
      setDados(dadosVazios)
      setTela('inicio')
      setAviso('')
      setErro('A sessão expirou ou o acesso foi recusado. Entre novamente.')
    }
    window.addEventListener(sessaoEncerrada, encerrar)
    return () => window.removeEventListener(sessaoEncerrada, encerrar)
  }, [perfilAtual])

  useEffect(() => {
    let ativo = true
    void (async () => {
      try {
        const perfil = await authApi.verificar()
        const dadosIniciais = await buscarTudo()
        if (ativo) { setPerfilAtual(perfil); setDados(dadosIniciais) }
      } catch (ex) {
        if (ativo && ex instanceof ErroApi && ex.status !== 401) setErro(ex.message)
      } finally {
        if (ativo) setCarregandoSessao(false)
      }
    })()
    return () => { ativo = false }
  }, [])

  async function entrar(evento: FormEvent<HTMLFormElement>) {
    evento.preventDefault()
    setOcupado(true)
    setErro('')
    try {
      const perfil = await authApi.entrar(usuarioDigitado.trim(), senhaDigitada)
      setDados(await buscarTudo())
      setPerfilAtual(perfil)
    } catch (ex) {
      setErro(ex instanceof Error ? ex.message : 'Não foi possível entrar.')
    } finally { setSenhaDigitada(''); setOcupado(false) }
  }

  async function atualizar() {
    if (!perfilAtual) return
    setOcupado(true)
    setErro('')
    try {
      setDados(await buscarTudo())
      setAviso('Informações atualizadas.')
    } catch (ex) {
      setErro(ex instanceof Error ? ex.message : 'Falha ao atualizar dados.')
    } finally { setOcupado(false) }
  }

  async function executar(descricao: string, operacao: () => Promise<unknown>): Promise<boolean> {
    if (!perfilAtual) return false
    setOcupado(true)
    setErro('')
    setAviso('')
    try {
      await operacao()
      setDados(await buscarTudo())
      setVersaoRegistros(v => v + 1)
      setAviso(`${descricao} com sucesso.`)
      return true
    } catch (ex) {
      setErro(ex instanceof Error ? ex.message : 'Não foi possível salvar os dados.')
      return false
    } finally { setOcupado(false) }
  }

  async function abrirProntuario(pacienteId: string): Promise<Prontuario | null> {
    if (!perfilAtual) return null
    let criado: Prontuario | null = null
    const ok = await executar('Prontuário aberto', async () => {
      criado = await prontuariosApi.abrir(pacienteId)
    })
    return ok ? criado : null
  }

  async function sair() {
    try { await authApi.sair() }
    catch (ex) { setErro(ex instanceof Error ? ex.message : 'Não foi possível encerrar a sessão.'); return }
    setPerfilAtual(null)
    setDados(dadosVazios)
    setTela('inicio')
    setSenhaDigitada('')
    setErro('')
    setAviso('')
  }

  if (carregandoSessao) return <div className="login-pagina" role="status" style={{ alignItems: 'center', justifyContent: 'center' }}>Verificando sessão segura...</div>

  if (!perfilAtual) return <div className="login-pagina"><div className="login-esquerda"><AeroAtmosfera variante="entrada"/>
    <div className="logo-login"><div className="marca-simbolo grande"><LogoGabriela className="logo-profissional" /></div><span>CareByGabi</span></div>
    <div className="login-mensagem"><span className="sobretitulo">SEU ESPAÇO DE CUIDADO</span><h1>Uma rotina mais leve começa com organização.</h1>
      <p>Pacientes, consultas e serviços em um só lugar. Uma plataforma para acompanhar o dia a dia clínico.</p></div>
    <div className="rodape-login">CareByGabi · Acesso profissional restrito</div>
  </div><div className="login-direita"><form className="login-cartao" onSubmit={entrar}>
      <span className="login-selo"><Icone nome="escudo" tamanho={17}/> Acesso profissional</span>
      <h2>Bem-vinda de volta</h2><p>{import.meta.env.VITE_AMBIENTE === 'homologacao' ? 'Homologação · Use somente dados fictícios.' : 'Entre com seu e-mail profissional e senha.'}</p>
      {erro && <div className="aviso erro" role="alert"><Icone nome="alerta" tamanho={19}/>{erro}</div>}
      <label>E-mail<CampoIcone icone="usuario"><input type="email" autoComplete="username" placeholder="Seu e-mail profissional" required value={usuarioDigitado} onChange={e => setUsuarioDigitado(e.target.value)}/></CampoIcone></label>
      <label>Senha<CampoIcone icone="cadeado"><input type="password" autoComplete="current-password" placeholder="Sua senha" required value={senhaDigitada} onChange={e => setSenhaDigitada(e.target.value)}/></CampoIcone></label>
      <button className="botao primario login-botao" disabled={ocupado} type="submit">{ocupado ? 'Conectando...' : 'Entrar no consultório'}<Icone nome="seta" tamanho={18}/></button>
      <details className="ajuda-acesso"><summary>Esqueci minha senha</summary>
        <div>Peça ao administrador do CareByGabi uma redefinição por um canal combinado. Nunca envie sua senha atual. Se houve muitas tentativas, aguarde 15 minutos.</div>
      </details>
      <div className="login-nota">O acesso é pessoal. Encerre a sessão ao terminar.</div>
    </form></div></div>

  return <Estrutura tela={tela} mudarTela={setTela} sair={() => void sair()} aoAtualizar={() => void atualizar()} usuario={perfilAtual.email}>
    {erro && <div className="aviso erro" role="alert"><Icone nome="alerta" tamanho={19}/><span>{erro}</span><button onClick={() => setErro('')} aria-label="Dispensar erro"><Icone nome="fechar" tamanho={16}/></button></div>}
    {aviso && <div className="aviso sucesso" role="status"><Icone nome="checar" tamanho={19}/><span>{aviso}</span><button onClick={() => setAviso('')} aria-label="Dispensar confirmação"><Icone nome="fechar" tamanho={16}/></button></div>}
    {tela === 'inicio' && <InicioPagina dados={dados} mudarTela={setTela}/>}
    {tela === 'pacientes' && <PacientesPagina pacientes={dados.pacientes} ocupado={ocupado} aoSalvar={(id, d) =>
      executar(id ? 'Paciente atualizado' : 'Paciente cadastrado', () => id ? pacientesApi.atualizar(id, d) : pacientesApi.criar(d))}/>}
    {tela === 'agenda' && <AgendaPagina agendamentos={dados.agendamentos} pacientes={dados.pacientes} servicos={dados.servicos}
      ocupado={ocupado} irParaPacientes={() => setTela('pacientes')} irParaServicos={() => setTela('servicos')}
      aoSalvar={(id, d) => executar(id ? 'Agendamento atualizado' : 'Consulta agendada', () =>
        id ? agendamentosApi.atualizar(id, d) : agendamentosApi.criar(d))}/>}
    {tela === 'prontuarios' && <ProntuariosPagina
      pacientes={dados.pacientes} prontuarios={dados.prontuarios} versaoRegistros={versaoRegistros}
      ocupado={ocupado} aoAbrir={abrirProntuario}
      aoListarRegistros={prontuariosApi.registros}
      aoSalvarRegistro={(id, dadosRegistro, registroId) => executar(registroId ? 'Rascunho atualizado' : 'Rascunho salvo',
        () => registroId ? prontuariosApi.atualizarRegistro(id, registroId, dadosRegistro)
          : prontuariosApi.criarRegistro(id, dadosRegistro))}
      aoFinalizarRegistro={(id, registroId) => executar('Registro finalizado',
        () => prontuariosApi.finalizarRegistro(id, registroId))}
      aoEncerrar={id => executar('Prontuário encerrado', () => prontuariosApi.encerrar(id))}
    />}
    {tela === 'avaliacoes' && <AvaliacoesPagina pacientes={dados.pacientes}/>}
    {tela === 'documentos' && <DocumentosPagina pacientes={dados.pacientes}/>}
    {tela === 'financeiro' && <FinanceiroPagina pacientes={dados.pacientes} servicos={dados.servicos}/>}
    {tela === 'servicos' && <ServicosPagina servicos={dados.servicos} ocupado={ocupado} aoSalvar={(id, d) =>
      executar(id ? 'Serviço atualizado' : 'Serviço cadastrado', () => id ? servicosApi.atualizar(id, d) : servicosApi.criar(d))}/>}
  </Estrutura>
}
