package com.CareBy.Gabi.usuarios;

import jakarta.servlet.http.HttpServletRequest;
import jakarta.servlet.http.HttpServletResponse;
import jakarta.servlet.http.HttpSession;
import jakarta.validation.Valid;
import jakarta.validation.constraints.NotBlank;
import java.nio.charset.StandardCharsets;
import java.security.Principal;
import java.time.Instant;
import java.util.Locale;
import java.util.Map;
import java.util.UUID;
import java.util.Collections;
import java.util.LinkedHashMap;
import org.springframework.context.annotation.Profile;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.security.authentication.AuthenticationManager;
import org.springframework.security.authentication.UsernamePasswordAuthenticationToken;
import org.springframework.security.core.Authentication;
import org.springframework.security.core.AuthenticationException;
import org.springframework.security.core.context.SecurityContextHolder;
import org.springframework.security.core.context.SecurityContext;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.security.web.context.HttpSessionSecurityContextRepository;
import org.springframework.security.web.csrf.CsrfToken;
import org.springframework.security.web.csrf.CsrfTokenRepository;
import org.springframework.web.bind.annotation.*;
import org.springframework.web.server.ResponseStatusException;

/** API de login com sessão HTTP, senha BCrypt e CSRF habilitado. */
@RestController
@Profile("!demo")
@RequestMapping("/api/auth")
public class AutenticacaoController {
    public record CredenciaisLogin(@NotBlank String email, @NotBlank String senha) { }
    public record TrocaSenha(@NotBlank String atual, @NotBlank String nova) { }
    public record Perfil(UUID id, String nome, String email) { }
    private record Tentativa(int falhas, Instant bloqueadoAte) { }

    private final JdbcTemplate jdbc;
    private final AuthenticationManager gerenciador;
    private final HttpSessionSecurityContextRepository contextoRepo;
    private final CsrfTokenRepository csrfRepo;
    private final PasswordEncoder encoder;
    // Memória limitada por instância. O Access restringe a audiência da homologação.
    private final Map<String, Tentativa> tentativas = Collections.synchronizedMap(
        new LinkedHashMap<>(128, 0.75f, true) {
            @Override protected boolean removeEldestEntry(Map.Entry<String, Tentativa> item) {
                return size() > 4096;
            }
        });

    public AutenticacaoController(JdbcTemplate jdbc, AuthenticationManager gerenciador,
        HttpSessionSecurityContextRepository contextoRepo, CsrfTokenRepository csrfRepo,
        PasswordEncoder encoder) {
        this.jdbc = jdbc;
        this.gerenciador = gerenciador;
        this.contextoRepo = contextoRepo;
        this.csrfRepo = csrfRepo;
        this.encoder = encoder;
    }

    @GetMapping("/csrf")
    public Map<String,String> csrf(CsrfToken token) {
        return Map.of("token", token.getToken(), "header", token.getHeaderName());
    }

    @PostMapping("/login")
    public Perfil entrar(@Valid @RequestBody CredenciaisLogin entrada,
            HttpServletRequest request, HttpServletResponse response) {
        String email = entrada.email().strip().toLowerCase(Locale.ROOT);
        if (email.length() > 320 || entrada.senha().getBytes(StandardCharsets.UTF_8).length > 72) {
            throw new ResponseStatusException(HttpStatus.UNAUTHORIZED, "Email ou senha inválidos.");
        }
        String chave = email + ":" + request.getRemoteAddr();
        Tentativa anterior = tentativas.get(chave);
        if (anterior != null && anterior.bloqueadoAte() != null
                && Instant.now().isBefore(anterior.bloqueadoAte())) {
            throw new ResponseStatusException(HttpStatus.TOO_MANY_REQUESTS,
                "Muitas tentativas. Tente novamente em 15 minutos.");
        }
        try {
            Authentication autenticado = gerenciador.authenticate(
                UsernamePasswordAuthenticationToken.unauthenticated(email, entrada.senha()));
            tentativas.remove(chave);
            // Impede reutilização de um ID de sessão anterior ao login (session fixation).
            request.getSession(true);
            request.changeSessionId();
            SecurityContext contexto = SecurityContextHolder.createEmptyContext();
            contexto.setAuthentication(autenticado);
            SecurityContextHolder.setContext(contexto);
            contextoRepo.saveContext(contexto, request, response);
            csrfRepo.saveToken(null, request, response); // rotaciona CSRF; frontend obtém novo token
            Perfil perfil = perfil(autenticado.getName());
            auditar(perfil.id(), "LOGIN_SUCESSO");
            return perfil;
        } catch (AuthenticationException ex) {
            tentativas.compute(chave, (k, velho) -> {
                int falhas = velho == null || velho.bloqueadoAte() != null && Instant.now().isAfter(velho.bloqueadoAte())
                    ? 1 : velho.falhas() + 1;
                return new Tentativa(falhas, falhas >= 5 ? Instant.now().plusSeconds(900) : null);
            });
            throw new ResponseStatusException(HttpStatus.UNAUTHORIZED, "Email ou senha inválidos.");
        }
    }

    @GetMapping("/me")
    public Perfil eu(Principal principal) { return perfil(principal.getName()); }

    @PostMapping("/logout")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    public void sair(Principal principal, HttpServletRequest request, HttpServletResponse response) {
        if (principal != null) {
            try { auditar(perfil(principal.getName()).id(), "LOGOUT"); }
            catch (ResponseStatusException ignored) { /* conta removida/desativada: ainda permitir sair */ }
        }
        HttpSession sessao = request.getSession(false);
        if (sessao != null) sessao.invalidate();
        SecurityContextHolder.clearContext();
        csrfRepo.saveToken(null, request, response);
    }

    @PostMapping("/senha")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    public void trocarSenha(Principal principal, @Valid @RequestBody TrocaSenha dados,
            HttpServletRequest request, HttpServletResponse response) {
        var conta = jdbc.query("SELECT id, senha_hash FROM usuarios WHERE LOWER(email) = LOWER(?) AND ativo = TRUE",
            (rs, i) -> Map.entry(rs.getObject(1, UUID.class), rs.getString(2)), principal.getName());
        if (conta.isEmpty() || !encoder.matches(dados.atual(), conta.get(0).getValue())) {
            throw new ResponseStatusException(HttpStatus.UNAUTHORIZED, "Senha atual incorreta.");
        }
        int bytes = dados.nova().getBytes(StandardCharsets.UTF_8).length;
        if (dados.nova().length() < 14 || bytes > 72) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Nova senha: mínimo 14 caracteres e máximo 72 bytes.");
        }
        jdbc.update("UPDATE usuarios SET senha_hash = ?, atualizado_em = NOW() WHERE id = ?",
            encoder.encode(dados.nova()), conta.get(0).getKey());
        auditar(conta.get(0).getKey(), "SENHA_ALTERADA");
        // Cada requisição compara o hash atual com o que a sessão tinha no login.
        // Assim, outras sessões deixam de ser aceitas depois de uma troca de senha.
        HttpSession sessao = request.getSession(false);
        if (sessao != null) sessao.invalidate();
        SecurityContextHolder.clearContext();
        csrfRepo.saveToken(null, request, response);
    }

    private Perfil perfil(String email) {
        return jdbc.query("""
            SELECT id, nome, email FROM usuarios WHERE LOWER(email) = LOWER(?) AND ativo = TRUE
            """, rs -> {
                if (!rs.next()) throw new ResponseStatusException(HttpStatus.UNAUTHORIZED, "Conta indisponível.");
                return new Perfil(rs.getObject(1, UUID.class), rs.getString(2), rs.getString(3));
            }, email);
    }

    private void auditar(UUID id, String acao) {
        jdbc.update("""
            INSERT INTO logs_auditoria (usuario_id, acao, entidade, entidade_id, sucesso)
            VALUES (?, ?, 'USUARIO', ?, TRUE)
            """, id, acao, id);
    }
}
