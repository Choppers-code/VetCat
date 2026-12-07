package com.vetcat.expediente.service;

import com.vetcat.catalogo.service.CatalogoFachada.Membrete;
import com.vetcat.expediente.repository.ContenidoRepository.Medicamento;
import java.io.ByteArrayOutputStream;
import java.io.IOException;
import java.time.LocalDate;
import java.time.format.DateTimeFormatter;
import java.util.List;
import org.openpdf.text.Document;
import org.openpdf.text.Element;
import org.openpdf.text.Font;
import org.openpdf.text.Image;
import org.openpdf.text.PageSize;
import org.openpdf.text.Paragraph;
import org.openpdf.text.pdf.PdfWriter;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;

/** Plantilla de la receta (EXP-009, ADR-0012). Se arma en memoria y no se guarda. */
final class RecetaPdf {

  private static final Logger LOG = LoggerFactory.getLogger(RecetaPdf.class);
  private static final DateTimeFormatter FECHA = DateTimeFormatter.ofPattern("dd/MM/yyyy");
  private static final Font TITULO = new Font(Font.HELVETICA, 16, Font.BOLD);
  private static final Font NEGRITA = new Font(Font.HELVETICA, 11, Font.BOLD);
  private static final Font TEXTO = new Font(Font.HELVETICA, 11);
  private static final Font LEYENDA = new Font(Font.HELVETICA, 9, Font.ITALIC);

  private RecetaPdf() {}

  static byte[] generar(
      Membrete clinica,
      String mascota,
      LocalDate fecha,
      List<Medicamento> medicamentos,
      String veterinario) {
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

    Paragraph datos = new Paragraph("Receta", NEGRITA);
    datos.setSpacingBefore(16);
    documento.add(datos);
    documento.add(new Paragraph("Mascota: " + mascota, TEXTO));
    documento.add(new Paragraph("Fecha: " + FECHA.format(fecha), TEXTO));

    int numero = 1;
    for (Medicamento m : medicamentos) {
      Paragraph nombre = new Paragraph(numero++ + ". " + m.getNombre(), NEGRITA);
      nombre.setSpacingBefore(10);
      documento.add(nombre);
      documento.add(
          new Paragraph(
              "Dosis: %s. Frecuencia: %s. Duración: %s."
                  .formatted(m.getDosis(), m.getFrecuencia(), m.getDuracion()),
              TEXTO));
      if (m.getIndicaciones() != null) {
        documento.add(new Paragraph("Indicaciones: " + m.getIndicaciones(), TEXTO));
      }
    }

    Paragraph firma =
        new Paragraph(
            veterinario == null
                ? "Veterinario (nombre y firma): ______________________"
                : "Veterinario: " + veterinario + "    Firma: ______________________",
            TEXTO);
    firma.setSpacingBefore(40);
    documento.add(firma);
    Paragraph leyenda =
        new Paragraph("Documento informativo, sin validez legal como receta.", LEYENDA);
    leyenda.setSpacingBefore(16);
    leyenda.setAlignment(Element.ALIGN_CENTER);
    documento.add(leyenda);

    documento.close();
    return salida.toByteArray();
  }

  /** Un logo ilegible no debe impedir la descarga: la receta sale sin él. */
  private static void agregarLogo(Document documento, byte[] logo) {
    if (logo == null) {
      return;
    }
    try {
      Image imagen = Image.getInstance(logo);
      imagen.scaleToFit(120, 60);
      documento.add(imagen);
    } catch (IOException | RuntimeException e) {
      LOG.warn("No se pudo leer el logo de la clínica; la receta se genera sin él", e);
    }
  }
}
