package com.CareBy.Gabi.usuarios;

import jakarta.servlet.http.HttpSession;
import jakarta.servlet.http.HttpSessionBindingEvent;
import jakarta.servlet.http.HttpSessionBindingListener;
import java.time.Instant;
import java.util.Comparator;
import java.util.List;
import java.util.Locale;
import java.util.UUID;
import java.util.concurrent.ConcurrentHashMap;
import org.springframework.stereotype.Component;

/** Mesmo ciclo de vida da sessão do Tomcat. O identificador público nunca é o cookie. */
@Component
public class SessoesAtivas {
    private static final String ATRIBUTO = SessoesAtivas.class.getName();
    private final ConcurrentHashMap<UUID, Vinculo> registros = new ConcurrentHashMap<>();
    public record Resumo(UUID id, String dispositivo, Instant inicio, Instant atividade, boolean atual) {}

    private final class Vinculo implements HttpSessionBindingListener {
        final UUID id = UUID.randomUUID();
        final UUID usuario;
        final HttpSession sessao;
        final String dispositivo;
        final Instant inicio = Instant.now();
        Vinculo(UUID usuario, HttpSession sessao, String dispositivo) {
            this.usuario = usuario;
            this.sessao = sessao;
            this.dispositivo = dispositivo;
        }
        @Override public void valueBound(HttpSessionBindingEvent event) { registros.put(id, this); }
        @Override public void valueUnbound(HttpSessionBindingEvent event) { registros.remove(id, this); }
        void encerrar() {
            try { sessao.invalidate(); }
            catch (IllegalStateException expirada) { registros.remove(id, this); }
        }
    }

    public void registrar(UUID usuario, HttpSession sessao, String agente) {
        String ua = agente == null ? "" : agente.toLowerCase(Locale.ROOT);
        String sistema = ua.contains("android") ? "Android" : ua.contains("iphone") ? "iPhone"
            : ua.contains("ipad") ? "iPad" : ua.contains("windows") ? "Windows"
            : ua.contains("macintosh") ? "Mac" : ua.contains("linux") ? "Linux" : "Outro dispositivo";
        String navegador = ua.contains("edg/") ? "Edge" : ua.contains("firefox/") ? "Firefox"
            : ua.contains("chrome/") || ua.contains("crios/") ? "Chrome"
            : ua.contains("safari/") ? "Safari" : "Navegador";
        sessao.setAttribute(ATRIBUTO, new Vinculo(usuario, sessao, navegador + " · " + sistema));
    }

    public List<Resumo> listar(UUID usuario, HttpSession atual) {
        var lista = new java.util.ArrayList<Resumo>();
        Object aqui = atual.getAttribute(ATRIBUTO);
        for (Vinculo v : registros.values()) {
            if (!v.usuario.equals(usuario)) continue;
            try {
                Instant ultimo = Instant.ofEpochMilli(v.sessao.getLastAccessedTime());
                lista.add(new Resumo(v.id, v.dispositivo, v.inicio, ultimo.isBefore(v.inicio) ? v.inicio : ultimo, v == aqui));
            } catch (IllegalStateException expirada) { registros.remove(v.id, v); }
        }
        lista.sort(Comparator.comparing(Resumo::atual).thenComparing(Resumo::atividade).reversed());
        return lista;
    }

    public int revogar(UUID usuario, HttpSession atual, UUID alvo) {
        Object aqui = atual.getAttribute(ATRIBUTO);
        int total = 0;
        for (Vinculo v : registros.values()) {
            if (!v.usuario.equals(usuario) || v == aqui || (alvo != null && !v.id.equals(alvo))) continue;
            v.encerrar();
            total++;
        }
        return total;
    }
}
