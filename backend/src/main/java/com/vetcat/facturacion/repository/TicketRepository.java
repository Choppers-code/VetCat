package com.vetcat.facturacion.repository;

import com.vetcat.facturacion.entity.Ticket;
import jakarta.persistence.LockModeType;
import java.math.BigDecimal;
import java.time.Instant;
import java.util.List;
import java.util.Optional;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Lock;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

/** Tickets de la clínica (FAC-002 a FAC-008). */
public interface TicketRepository extends JpaRepository<Ticket, Long> {

  @Lock(LockModeType.PESSIMISTIC_WRITE)
  @Query("select t from Ticket t where t.id = :id")
  Optional<Ticket> findForUpdateById(@Param("id") Long id);

  /** Folio más alto de la clínica; el siguiente se calcula con la transacción bloqueada. */
  @Query("select max(t.folio) from Ticket t")
  Long ultimoFolio();

  /** Serializa el cálculo del folio entre cobros simultáneos. */
  @Query(value = "select pg_advisory_xact_lock(:clave)", nativeQuery = true)
  void bloquearFolio(@Param("clave") long clave);

  /**
   * Borradores pendientes de cobro, filtrables por propietario y mascota (FAC-002 y VAC-006). Un
   * borrador sin líneas no se lista: no se puede cobrar.
   */
  @Query(
      """
      select t from Ticket t
      where t.estado = 'BORRADOR'
        and exists (select 1 from LineaTicket l where l.ticketId = t.id)
        and (:propietarioId = -1 or t.propietarioId = :propietarioId)
        and (:mascotaId = -1 or t.mascotaId = :mascotaId)
      order by t.creadoEn asc, t.id asc
      """)
  List<Ticket> borradoresPendientes(
      @Param("propietarioId") Long propietarioId, @Param("mascotaId") Long mascotaId);

  /** Listado por fecha, folio, estado o propietario (FAC-008). */
  @Query(
      """
      select t from Ticket t
      where t.creadoEn >= :desde and t.creadoEn < :hasta
        and (:folio = -1 or t.folio = :folio)
        and (:estado = '' or t.estado = :estado)
        and (:propietarioId = -1 or t.propietarioId = :propietarioId)
      order by t.creadoEn desc, t.id desc
      """)
  List<Ticket> buscar(
      @Param("desde") Instant desde,
      @Param("hasta") Instant hasta,
      @Param("folio") Long folio,
      @Param("estado") String estado,
      @Param("propietarioId") Long propietarioId);

  /** Total del periodo filtrado, sin contar cancelados (FAC-008). */
  @Query(
      """
      select coalesce(sum(t.total), 0) from Ticket t
      where t.creadoEn >= :desde and t.creadoEn < :hasta
        and (:folio = -1 or t.folio = :folio)
        and (:estado = '' or t.estado = :estado)
        and (:propietarioId = -1 or t.propietarioId = :propietarioId)
        and t.estado in ('EMITIDO', 'PAGADO')
      """)
  BigDecimal total(
      @Param("desde") Instant desde,
      @Param("hasta") Instant hasta,
      @Param("folio") Long folio,
      @Param("estado") String estado,
      @Param("propietarioId") Long propietarioId);

  /** Ventas pagadas por día en la zona de la clínica (REP-002). */
  @Query(
      value =
          """
          select (t.emitido_en at time zone :zona)::date as dia,
                 count(*) as tickets,
                 coalesce(sum(t.total), 0) as total
          from ticket t
          where t.estado = 'PAGADO'
            and t.emitido_en >= :inicio
            and t.emitido_en < :fin
          group by dia
          order by dia
          """,
      nativeQuery = true)
  List<Object[]> ventasPorDia(
      @Param("inicio") Instant inicio, @Param("fin") Instant fin, @Param("zona") String zona);

  /** Productos vendidos en el rango, de más a menos vendidos; solo tickets pagados (REP-004). */
  @Query(
      value =
          """
          select lt.concepto_id, c.nombre, sum(lt.cantidad) as vendidos
          from linea_ticket lt
          join ticket t on t.id = lt.ticket_id
          join concepto c on c.id = lt.concepto_id
          where t.estado = 'PAGADO'
            and t.emitido_en >= :inicio
            and t.emitido_en < :fin
            and c.tipo = 'PRODUCTO'
          group by lt.concepto_id, c.nombre
          order by vendidos desc, lt.concepto_id
          """,
      nativeQuery = true)
  List<Object[]> productosVendidos(@Param("inicio") Instant inicio, @Param("fin") Instant fin);
}
