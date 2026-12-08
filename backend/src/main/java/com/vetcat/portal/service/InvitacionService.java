package com.vetcat.portal.service;

import com.vetcat.correo.service.EnviadorDeCorreo;
import com.vetcat.portal.dto.CodigoVinculacionResponse;
import com.vetcat.portal.dto.InvitacionResponse;
import com.vetcat.propietarios.service.PropietarioFachada;
import java.util.UUID;
import org.springframework.beans.factory.annotation.Qualifier;
import org.springframework.stereotype.Service;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.support.TransactionTemplate;

/**
 * Invitación por correo al portal (IDA-007).
 *
 * <p>Reutiliza el código de vinculación de IDA-008, de un solo uso y 2 días de vigencia. Reenviar
 * genera uno nuevo y deja sin efecto el pendiente anterior, igual que el código manual. El código
 * en claro solo viaja en el correo: ni la respuesta ni el log lo contienen.
 */
@Service
public class InvitacionService {

  static final String ASUNTO = "Invitación al portal de VetCat";

  private final VinculacionService vinculacion;
  private final PropietarioFachada propietarios;
  private final EnviadorDeCorreo correo;
  private final TransactionTemplate enClinica;

  public InvitacionService(
      VinculacionService vinculacion,
      PropietarioFachada propietarios,
      EnviadorDeCorreo correo,
      @Qualifier("tenantTransactionManager") PlatformTransactionManager clinica) {
    this.vinculacion = vinculacion;
    this.propietarios = propietarios;
    this.correo = correo;
    this.enClinica = new TransactionTemplate(clinica);
  }

  /**
   * Envía la invitación a una ficha activa de la clínica.
   *
   * @throws PropietarioSinCorreoException si la ficha no tiene correo registrado
   * @throws com.vetcat.correo.service.CorreoNoDisponibleException si el SMTP falta o falla
   */
  public InvitacionResponse invitar(long clinicaId, UUID actor, long propietarioId) {
    PropietarioFachada.ContactoPropietario contacto =
        enClinica.execute(estado -> propietarios.retenerActivoConContacto(propietarioId));
    if (contacto == null || contacto.correo() == null || contacto.correo().isBlank()) {
      throw new PropietarioSinCorreoException();
    }

    CodigoVinculacionResponse codigo = vinculacion.generar(clinicaId, actor, propietarioId);
    correo.enviar(contacto.correo(), ASUNTO, cuerpo(contacto.nombre(), codigo.codigo()));
    return new InvitacionResponse(codigo.expiraEn());
  }

  private static String cuerpo(String nombre, String codigo) {
    return """
        Hola %s:

        La clínica te invita al portal de clientes de VetCat. Abre la app, crea tu
        cuenta con este mismo correo y escribe el código:

        %s

        El código es de un solo uso y caduca en 2 días. Si no esperabas esta
        invitación, ignora este correo.
        """
        .formatted(nombre, codigo);
  }
}
