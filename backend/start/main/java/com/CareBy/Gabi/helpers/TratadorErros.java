package com.CareBy.Gabi.helpers;

import jakarta.validation.ConstraintViolationException;
import java.util.LinkedHashMap;
import java.util.Map;
import org.springframework.dao.DataIntegrityViolationException;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.http.converter.HttpMessageNotReadableException;
import org.springframework.web.bind.MethodArgumentNotValidException;
import org.springframework.web.bind.annotation.ExceptionHandler;
import org.springframework.web.bind.annotation.RestControllerAdvice;
import org.springframework.web.server.ResponseStatusException;

@RestControllerAdvice
public class TratadorErros {
    // Mantenha o status da autenticação sem um segundo despacho para /error.
    @ExceptionHandler(ResponseStatusException.class)
    public ResponseEntity<ErroApi> status(ResponseStatusException ex) {
        String mensagem = switch (ex.getStatusCode().value()) {
            case 401 -> "Credenciais inválidas ou sessão encerrada.";
            case 429 -> "Muitas tentativas. Tente novamente em 15 minutos.";
            case 400 -> "Verifique os dados informados.";
            default -> "Não foi possível concluir a operação.";
        };
        return ResponseEntity.status(ex.getStatusCode()).body(ErroApi.de(mensagem, Map.of()));
    }

    @ExceptionHandler(ExcecaoNegocio.class)
    public ResponseEntity<ErroApi> negocio(ExcecaoNegocio ex) {
        return ResponseEntity.status(ex.getStatus()).body(ErroApi.de(ex.getMessage(), Map.of()));
    }

    @ExceptionHandler(MethodArgumentNotValidException.class)
    public ResponseEntity<ErroApi> validacao(MethodArgumentNotValidException ex) {
        Map<String, String> erros = new LinkedHashMap<>();
        ex.getBindingResult().getFieldErrors().forEach(e ->
            erros.putIfAbsent(e.getField(), e.getDefaultMessage() == null ? "Valor inválido" : e.getDefaultMessage()));
        return ResponseEntity.badRequest().body(ErroApi.de("Verifique os campos informados.", erros));
    }

    @ExceptionHandler({HttpMessageNotReadableException.class, ConstraintViolationException.class})
    public ResponseEntity<ErroApi> corpoInvalido(Exception ex) {
        return ResponseEntity.badRequest().body(ErroApi.de("Requisição inválida. Verifique datas e campos.", Map.of()));
    }

    @ExceptionHandler(DataIntegrityViolationException.class)
    public ResponseEntity<ErroApi> conflitoIntegridade(DataIntegrityViolationException ex) {
        return ResponseEntity.status(HttpStatus.CONFLICT)
            .body(ErroApi.de("Conflito de dados: horário ocupado ou registro vinculado.", Map.of()));
    }
}
