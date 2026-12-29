package com.CareBy.Gabi.usuarios;

import java.nio.charset.StandardCharsets;
import java.util.Locale;
import java.util.UUID;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.boot.ApplicationArguments;
import org.springframework.boot.ApplicationRunner;
import org.springframework.context.annotation.Profile;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.stereotype.Component;

/** Cria a PRIMEIRA profissional apenas uma vez. Depois, remova os segredos de bootstrap. */
@Component
@Profile("!demo")
public class BootstrapUsuario implements ApplicationRunner {
    private final JdbcTemplate jdbc;
    private final PasswordEncoder encoder;
    @Value("${CAREBYGABI_BOOTSTRAP_NOME:}") private String nome;
    @Value("${CAREBYGABI_BOOTSTRAP_EMAIL:}") private String email;
    @Value("${CAREBYGABI_BOOTSTRAP_PASSWORD:}") private String senha;

    public BootstrapUsuario(JdbcTemplate jdbc, PasswordEncoder encoder) {
        this.jdbc = jdbc;
        this.encoder = encoder;
    }

    @Override public void run(ApplicationArguments args) {
        Integer quantidade = jdbc.queryForObject("SELECT COUNT(*) FROM usuarios WHERE ativo = TRUE", Integer.class);
        if (quantidade != null && quantidade > 0) return;
        if (nome.isBlank() || email.isBlank() || senha.isBlank()) {
            throw new IllegalStateException("Primeiro acesso: configure CAREBYGABI_BOOTSTRAP_NOME, EMAIL e PASSWORD.");
        }
        if (nome.length() > 180 || !email.contains("@") || email.length() > 320) {
            throw new IllegalStateException("Nome ou email inicial inválido.");
        }
        int bytes = senha.getBytes(StandardCharsets.UTF_8).length;
        if (senha.length() < 14 || bytes > 72) {
            throw new IllegalStateException("A senha inicial precisa de 14+ caracteres e até 72 bytes para BCrypt.");
        }
        String normalizado = email.strip().toLowerCase(Locale.ROOT);
        jdbc.update("""
            INSERT INTO usuarios (id, nome, email, senha_hash, ativo)
            VALUES (?, ?, ?, ?, TRUE)
            """, UUID.randomUUID(), nome.strip(), normalizado, encoder.encode(senha));
        // Não imprimir senha ou hash em logs.
    }
}
