package com.CareBy.Gabi;

import static org.junit.jupiter.api.Assertions.*;
import com.CareBy.Gabi.usuarios.LimiteAcesso;
import com.CareBy.Gabi.usuarios.SessoesAtivas;
import java.util.UUID;
import java.util.stream.IntStream;
import org.junit.jupiter.api.Test;
import org.springframework.mock.web.MockHttpSession;

class AcessoTests {
    @Test void limitePorContaMesmoComOrigensDiferentes() {
        var limite = new LimiteAcesso();
        assertEquals(5L, IntStream.range(0, 12).parallel().filter(i ->
            limite.reservar("teste", "origem"+i) == LimiteAcesso.Resultado.LIVRE).count());
        assertEquals(LimiteAcesso.Resultado.BLOQUEADO, limite.reservar("teste", "outra"));
    }

    @Test void limitaOrigemComContasVariadas() {
        var limite = new LimiteAcesso();
        for (int i = 0; i < 25; i++)
            assertEquals(LimiteAcesso.Resultado.LIVRE, limite.reservar("teste"+i, "origem"));
        assertEquals(LimiteAcesso.Resultado.BLOQUEOU, limite.reservar("mais", "origem"));
        assertEquals(LimiteAcesso.Resultado.LIVRE, limite.reservar("mais", "outra"));
    }

    @Test void revogacaoRespeitaTitularESessaoAtual() {
        var registro = new SessoesAtivas();
        var dona = UUID.randomUUID();
        var outra = UUID.randomUUID();
        var atual = new MockHttpSession();
        var segundo = new MockHttpSession();
        var terceiro = new MockHttpSession();
        registro.registrar(dona, atual, null);
        registro.registrar(dona, segundo, "Android");
        registro.registrar(outra, terceiro, "Windows");
        var alheia = registro.listar(outra, terceiro).getFirst();
        assertEquals(0, registro.revogar(dona, atual, alheia.id()));
        assertEquals(1, registro.revogar(dona, atual, null));
        assertTrue(segundo.isInvalid());
        assertFalse(terceiro.isInvalid());
        assertTrue(registro.listar(dona, atual).getFirst().atual());
        atual.invalidate();
        assertEquals(0, registro.listar(dona, terceiro).size());
    }
}
