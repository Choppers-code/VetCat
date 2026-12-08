package com.vetcat.portal.dto;

import java.time.Instant;

/** Resultado de la invitación: cuándo caduca el código enviado. Nunca incluye el código. */
public record InvitacionResponse(Instant expiraEn) {}
