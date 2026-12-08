package com.vetcat.citas.service;

import com.vetcat.citas.entity.HorarioConsultorio;
import com.vetcat.citas.entity.HorarioVeterinario;
import java.time.LocalDate;
import java.time.ZonedDateTime;
import java.util.List;

final class HorarioAgenda {

  private HorarioAgenda() {}

  static List<HorarioConsultorio> efectivos(List<HorarioConsultorio> horarios, LocalDate fecha) {
    List<HorarioConsultorio> activos =
        horarios.stream().filter(HorarioConsultorio::isActivo).toList();
    List<HorarioConsultorio> excepciones =
        activos.stream().filter(horario -> fecha.equals(horario.getFechaExcepcion())).toList();
    return excepciones.isEmpty()
        ? activos.stream()
            .filter(horario -> horario.getDiaSemana() != null)
            .filter(horario -> horario.getDiaSemana() == fecha.getDayOfWeek().getValue())
            .toList()
        : excepciones;
  }

  static boolean cerrado(List<HorarioConsultorio> horarios) {
    return horarios.stream().anyMatch(HorarioConsultorio::isEsCierre);
  }

  static boolean contiene(
      List<HorarioConsultorio> horarios, ZonedDateTime inicio, ZonedDateTime fin) {
    return inicio.toLocalDate().equals(fin.toLocalDate())
        && horarios.stream()
            .anyMatch(
                horario ->
                    !horario.isEsCierre()
                        && !inicio.toLocalTime().isBefore(horario.getInicio())
                        && !fin.toLocalTime().isAfter(horario.getFin()));
  }

  /** Franjas activas del veterinario para el día; sin excepciones ni cierres (CON-006). */
  static List<HorarioVeterinario> efectivosVeterinario(
      List<HorarioVeterinario> horarios, LocalDate fecha) {
    short dia = (short) fecha.getDayOfWeek().getValue();
    return horarios.stream()
        .filter(HorarioVeterinario::isActivo)
        .filter(horario -> horario.getDiaSemana() != null && horario.getDiaSemana() == dia)
        .toList();
  }

  static boolean contieneVeterinario(
      List<HorarioVeterinario> horarios, ZonedDateTime inicio, ZonedDateTime fin) {
    return inicio.toLocalDate().equals(fin.toLocalDate())
        && horarios.stream()
            .anyMatch(
                horario ->
                    !inicio.toLocalTime().isBefore(horario.getInicio())
                        && !fin.toLocalTime().isAfter(horario.getFin()));
  }
}
