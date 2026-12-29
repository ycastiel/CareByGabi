package com.CareBy.Gabi.usuarios;

import java.util.LinkedHashMap;
import java.util.Map;
import java.util.concurrent.TimeUnit;
import org.springframework.stereotype.Component;

/** Uma instância. Reserva a tentativa antes do BCrypt, inclusive para requisições simultâneas. */
@Component
public class LimiteAcesso {
    private static final long JANELA = TimeUnit.MINUTES.toMillis(15);
    private static final int MAXIMO = 4096;
    private static final class Contagem {
        final long inicio = System.currentTimeMillis();
        int total;
        long bloqueio;
        boolean avisado;
    }
    private final Map<String, Contagem> chaves = new LinkedHashMap<>(128, .75f, true) {
        @Override protected boolean removeEldestEntry(Map.Entry<String, Contagem> item) {
            return size() > MAXIMO;
        }
    };
    public enum Resultado { LIVRE, BLOQUEOU, BLOQUEADO }
    private Contagem obter(String chave, long agora) {
        Contagem c = chaves.get(chave);
        if (c == null || (agora >= c.bloqueio && agora - c.inicio >= JANELA)) {
            c = new Contagem();
            chaves.put(chave, c);
        }
        return c;
    }
    private Resultado negar(Contagem c) {
        if (c.avisado) return Resultado.BLOQUEADO;
        c.avisado = true;
        return Resultado.BLOQUEOU;
    }
    public synchronized Resultado reservar(String email, String origem) {
        long agora = System.currentTimeMillis();
        Contagem ip = obter("ip:" + origem, agora);
        if (ip.total >= 25) return negar(ip);
        Contagem conta = obter("u:" + email, agora);
        if (conta.total >= 5) return negar(conta);
        if (++conta.total == 5) conta.bloqueio = agora + JANELA;
        if (++ip.total == 25) ip.bloqueio = agora + JANELA;
        return Resultado.LIVRE;
    }
    public synchronized void sucesso(String email, String origem) {
        chaves.remove("u:" + email);
        Contagem ip = chaves.get("ip:" + origem);
        if (ip != null && ip.total > 0) {
            ip.total--;
            ip.bloqueio = 0;
        }
    }
}
