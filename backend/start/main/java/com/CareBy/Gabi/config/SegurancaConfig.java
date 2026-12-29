package com.CareBy.Gabi.config;

import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.security.NoSuchAlgorithmException;
import java.util.Arrays;
import java.util.List;
import org.springframework.beans.factory.annotation.Qualifier;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.context.annotation.Profile;
import org.springframework.http.HttpMethod;
import org.springframework.http.MediaType;
import org.springframework.security.authentication.AuthenticationManager;
import org.springframework.security.authentication.ProviderManager;
import org.springframework.security.authentication.dao.DaoAuthenticationProvider;
import org.springframework.security.config.annotation.web.builders.HttpSecurity;
import org.springframework.security.config.annotation.web.configurers.AbstractHttpConfigurer;
import org.springframework.security.config.http.SessionCreationPolicy;
import org.springframework.security.core.userdetails.User;
import org.springframework.security.core.authority.SimpleGrantedAuthority;
import org.springframework.security.core.userdetails.UserDetailsService;
import org.springframework.security.core.userdetails.UsernameNotFoundException;
import org.springframework.security.crypto.bcrypt.BCryptPasswordEncoder;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.security.web.SecurityFilterChain;
import org.springframework.security.web.context.HttpSessionSecurityContextRepository;
import org.springframework.security.web.csrf.CsrfTokenRequestAttributeHandler;
import org.springframework.security.web.csrf.CsrfTokenRepository;
import org.springframework.security.web.csrf.HttpSessionCsrfTokenRepository;
import org.springframework.web.cors.CorsConfiguration;
import org.springframework.web.cors.CorsConfigurationSource;
import org.springframework.web.cors.UrlBasedCorsConfigurationSource;
import org.springframework.jdbc.core.JdbcTemplate;

/** Segurança de sessão para dev/prod. O modo demo continua isolado. */
@Configuration
@Profile("!demo")
public class SegurancaConfig {
    /**
     * O Spring apaga getPassword() depois do login. Guardamos APENAS um
     * marcador SHA-256 do hash BCrypt para invalidar sessões antigas quando
     * a senha é alterada (sem migrations novas).
     */
    public static final class IdentidadeUsuario extends User {
        private static final long serialVersionUID = 1L;
        private final byte[] marcador;
        public IdentidadeUsuario(String email, String hashBcrypt, boolean ativo) {
            super(email, hashBcrypt, ativo, true, true, true,
                List.of(new SimpleGrantedAuthority("ROLE_PROFISSIONAL")));
            this.marcador = resumir(hashBcrypt);
        }
        boolean senhaNaoAlterada(String hashAtual) {
            return MessageDigest.isEqual(marcador, resumir(hashAtual));
        }
        private static byte[] resumir(String texto) {
            try { return MessageDigest.getInstance("SHA-256").digest(texto.getBytes(StandardCharsets.UTF_8)); }
            catch (NoSuchAlgorithmException e) { throw new IllegalStateException("SHA-256 indisponível", e); }
        }
    }

    @Bean
    PasswordEncoder passwordEncoder() { return new BCryptPasswordEncoder(12); }

    @Bean
    UserDetailsService usuarios(JdbcTemplate jdbc) {
        return email -> jdbc.query("""
            SELECT email, senha_hash, ativo FROM usuarios WHERE LOWER(email) = LOWER(?)
            """, rs -> {
                if (!rs.next()) throw new UsernameNotFoundException("Credenciais inválidas.");
                return new IdentidadeUsuario(rs.getString("email"), rs.getString("senha_hash"),
                    rs.getBoolean("ativo"));
            }, email);
    }

    @Bean
    AuthenticationManager authenticationManager(UserDetailsService usuarios, PasswordEncoder encoder) {
        DaoAuthenticationProvider provider = new DaoAuthenticationProvider(usuarios);
        provider.setPasswordEncoder(encoder);
        return new ProviderManager(provider);
    }

    @Bean
    HttpSessionSecurityContextRepository contextoSessao() {
        return new HttpSessionSecurityContextRepository();
    }

    @Bean
    CsrfTokenRepository repositorioCsrf() {
        // Token mantido no HttpSession, enviado ao React pelo endpoint /api/auth/csrf.
        return new HttpSessionCsrfTokenRepository();
    }

    @Bean
    CorsConfigurationSource origensPermitidas(
        @Value("${CAREBYGABI_ALLOWED_ORIGINS:http://127.0.0.1:5173}") String origens) {
        CorsConfiguration cors = new CorsConfiguration();
        List<String> lista = Arrays.stream(origens.split(","))
            .map(String::trim).filter(s -> !s.isBlank()).toList();
        if (lista.stream().anyMatch(s -> s.contains("*"))) {
            throw new IllegalStateException("Não use curingas em CAREBYGABI_ALLOWED_ORIGINS.");
        }
        cors.setAllowedOrigins(lista);
        cors.setAllowCredentials(true);
        cors.setAllowedMethods(List.of("GET", "POST", "PUT", "PATCH", "DELETE", "OPTIONS"));
        cors.setAllowedHeaders(List.of("Accept", "Content-Type", "X-CSRF-TOKEN"));
        cors.setMaxAge(600L);
        UrlBasedCorsConfigurationSource source = new UrlBasedCorsConfigurationSource();
        source.registerCorsConfiguration("/api/**", cors);
        return source;
    }

    @Bean
    SecurityFilterChain filtroSeguro(HttpSecurity http,
            @Qualifier("origensPermitidas") CorsConfigurationSource cors,
            HttpSessionSecurityContextRepository contexto, CsrfTokenRepository csrf,
            JdbcTemplate jdbc) throws Exception {
        // Uma conta desativada ou cuja senha tenha mudado deixa de ter acesso,
        // inclusive se uma sessão antiga ainda existir na memória.
        http.authorizeHttpRequests(auth -> auth
            .requestMatchers(HttpMethod.GET, "/actuator/health").permitAll()
            .requestMatchers(HttpMethod.OPTIONS, "/api/**").permitAll()
            .requestMatchers("/api/auth/csrf", "/api/auth/login", "/api/auth/logout").permitAll()
            .requestMatchers("/api/**").access((authentication, request) -> {
                var atual = authentication.get();
                if (atual == null || !atual.isAuthenticated()
                        || !(atual.getPrincipal() instanceof IdentidadeUsuario u)) {
                    return new org.springframework.security.authorization.AuthorizationDecision(false);
                }
                boolean valido = jdbc.query("""
                    SELECT senha_hash FROM usuarios WHERE LOWER(email) = LOWER(?) AND ativo = TRUE
                    """, rs -> rs.next() && u.senhaNaoAlterada(rs.getString(1)), u.getUsername());
                return new org.springframework.security.authorization.AuthorizationDecision(valido);
            })
            .anyRequest().denyAll());

        http.cors(c -> c.configurationSource(cors))
            .csrf(c -> c.csrfTokenRepository(csrf)
                .csrfTokenRequestHandler(new CsrfTokenRequestAttributeHandler()))
            .securityContext(c -> c.securityContextRepository(contexto))
            .sessionManagement(s -> s.sessionCreationPolicy(SessionCreationPolicy.IF_REQUIRED))
            .requestCache(AbstractHttpConfigurer::disable)
            .httpBasic(AbstractHttpConfigurer::disable)
            .formLogin(AbstractHttpConfigurer::disable)
            .logout(AbstractHttpConfigurer::disable)
            .exceptionHandling(e -> e
                .authenticationEntryPoint((request, response, error) -> {
                    response.setStatus(401);
                    response.setContentType(MediaType.APPLICATION_JSON_VALUE);
                    response.setCharacterEncoding(StandardCharsets.UTF_8.name());
                    response.getWriter().write("{\"mensagem\":\"Sessão não autenticada.\"}");
                })
                .accessDeniedHandler((request, response, error) -> {
                    response.setStatus(403);
                    response.setContentType(MediaType.APPLICATION_JSON_VALUE);
                    response.setCharacterEncoding(StandardCharsets.UTF_8.name());
                    response.getWriter().write("{\"mensagem\":\"Acesso negado ou sessão expirada.\"}");
                }));
        return http.build();
    }
}
