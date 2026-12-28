package com.CareBy.Gabi.prontuarios;

import java.util.List;
import java.util.UUID;
import org.springframework.context.annotation.Profile;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.security.core.Authentication;
import org.springframework.security.core.context.SecurityContextHolder;
import org.springframework.stereotype.Component;
import org.springframework.web.server.ResponseStatusException;

/** Obtém a identidade profissional autenticada, sem IDs fictícios. */
@Component
@Profile("!demo")
public class AutorAtual implements AutorRegistro {
    private final JdbcTemplate jdbc;
    public AutorAtual(JdbcTemplate jdbc) { this.jdbc = jdbc; }
    @Override public UUID idAtual() {
        Authentication auth = SecurityContextHolder.getContext().getAuthentication();
        if (auth == null || !auth.isAuthenticated()) {
            throw new ResponseStatusException(HttpStatus.UNAUTHORIZED, "Autenticação necessária.");
        }
        List<UUID> ids = jdbc.query("SELECT id FROM usuarios WHERE LOWER(email) = LOWER(?) AND ativo = TRUE",
            (rs, i) -> rs.getObject(1, UUID.class), auth.getName());
        if (ids.isEmpty()) throw new ResponseStatusException(HttpStatus.UNAUTHORIZED, "Conta indisponível.");
        return ids.get(0);
    }
}
