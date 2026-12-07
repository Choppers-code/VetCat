package com.vetcat.portal.service;

import com.vetcat.catalogo.service.CatalogoFachada.Membrete;
import java.io.ByteArrayOutputStream;
import java.io.IOException;
import java.time.ZonedDateTime;
import java.time.format.DateTimeFormatter;
import org.openpdf.text.Document;
import org.openpdf.text.Font;
import org.openpdf.text.Image;
import org.openpdf.text.PageSize;
import org.openpdf.text.Paragraph;
import org.openpdf.text.pdf.PdfWriter;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;

/** Plantilla del comprobante de cita (AGE-015, ADR-0012). Se arma en memoria y no se guarda. */
final class ComprobanteDeCitaPdf {

  private static final Logger LOG = LoggerFactory.getLogger(ComprobanteDeCitaPdf.class);
  private static final DateTimeFormatter FECHA = DateTimeFormatter.ofPattern("dd/MM/yyyy");
  private static final DateTimeFormatter HORA = DateTimeFormatter.ofPattern("HH:mm");
  private static final Font TITULO = new Font(Font.HELVETICA, 16, Font.BOLD);
  private static final Font NEGRITA = new Font(Font.HELVETICA, 11, Font.BOLD);
  private static final Font TEXTO = new Font(Font.HELVETICA, 11);
  private static final Font MARCA = new Font(Font.HELVETICA, 24, Font.BOLD);

  private ComprobanteDeCitaPdf() {}

  static byte[] generar(
      Membrete clinica,
      String mascota,
      String veterinario,
      String consultorio,
      ZonedDateTime inicio,
      String estado) {
    ByteArrayOutputStream salida = new ByteArrayOutputStream();
    Document documento = new Document(PageSize.A5, 36, 36, 36, 36);
    PdfWriter.getInstance(documento, salida);
    documento.open();

    agregarLogo(documento, clinica.logo());
    documento.add(new Paragraph(clinica.nombre(), TITULO));
    if (clinica.direccion() != null) {
      documento.add(new Paragraph(clinica.direccion(), TEXTO));
    }
    if (clinica.telefono() != null) {
      documento.add(new Paragraph("Teléfono: " + clinica.telefono(), TEXTO));
    }

    Paragraph titulo = new Paragraph("Comprobante de cita", NEGRITA);
    titulo.setSpacingBefore(16);
    documento.add(titulo);
    if ("CANCELADA".equals(estado)) {
      documento.add(new Paragraph("CANCELADA", MARCA));
    }
    documento.add(new Paragraph("Mascota: " + mascota, TEXTO));
    documento.add(new Paragraph("Veterinario: " + veterinario, TEXTO));
    documento.add(new Paragraph("Consultorio: " + consultorio, TEXTO));
    documento.add(new Paragraph("Fecha: " + FECHA.format(inicio), TEXTO));
    documento.add(new Paragraph("Hora: " + HORA.format(inicio), TEXTO));
    documento.add(new Paragraph("Estado: " + nombreDe(estado), TEXTO));

    documento.close();
    return salida.toByteArray();
  }

  private static String nombreDe(String estado) {
    return switch (estado) {
      case "PENDIENTE" -> "Pendiente";
      case "CONFIRMADA" -> "Confirmada";
      case "ATENDIDA" -> "Atendida";
      case "CANCELADA" -> "Cancelada";
      case "NO_ASISTIO" -> "No asistió";
      default -> estado;
    };
  }

  /** Un logo ilegible no debe impedir la descarga: el comprobante sale sin él. */
  private static void agregarLogo(Document documento, byte[] logo) {
    if (logo == null) {
      return;
    }
    try {
      Image imagen = Image.getInstance(logo);
      imagen.scaleToFit(120, 60);
      documento.add(imagen);
    } catch (IOException | RuntimeException e) {
      LOG.warn("No se pudo leer el logo de la clínica; el comprobante se genera sin él", e);
    }
  }
}
