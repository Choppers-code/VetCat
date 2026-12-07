package com.vetcat.facturacion.service;

import com.vetcat.catalogo.service.CatalogoFachada.Membrete;
import com.vetcat.facturacion.entity.LineaTicket;
import java.io.ByteArrayOutputStream;
import java.io.IOException;
import java.math.BigDecimal;
import java.math.RoundingMode;
import java.time.LocalDate;
import java.time.format.DateTimeFormatter;
import java.util.List;
import org.openpdf.text.Document;
import org.openpdf.text.Element;
import org.openpdf.text.Font;
import org.openpdf.text.Image;
import org.openpdf.text.PageSize;
import org.openpdf.text.Paragraph;
import org.openpdf.text.pdf.PdfPCell;
import org.openpdf.text.pdf.PdfPTable;
import org.openpdf.text.pdf.PdfWriter;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;

/** Comprobante de venta en PDF (FAC-008, ADR-0012). Se arma en memoria y no se guarda. */
final class ComprobantePdf {

  private static final Logger LOG = LoggerFactory.getLogger(ComprobantePdf.class);
  private static final DateTimeFormatter FECHA = DateTimeFormatter.ofPattern("dd/MM/yyyy");
  private static final java.awt.Color RED = java.awt.Color.RED;
  private static final Font TITULO = new Font(Font.HELVETICA, 14, Font.BOLD);
  private static final Font NEGRITA = new Font(Font.HELVETICA, 10, Font.BOLD);
  private static final Font TEXTO = new Font(Font.HELVETICA, 10);
  private static final Font LEYENDA = new Font(Font.HELVETICA, 8, Font.ITALIC);

  private ComprobantePdf() {}

  static byte[] generar(
      Membrete clinica,
      Long folio,
      LocalDate fecha,
      List<LineaTicket> lineas,
      BigDecimal total,
      BigDecimal recibido,
      BigDecimal cambio,
      boolean cancelado,
      String motivoCancelacion) {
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

    Paragraph titulo = new Paragraph("Comprobante de venta", NEGRITA);
    titulo.setSpacingBefore(16);
    documento.add(titulo);
    documento.add(new Paragraph("Folio: " + (folio == null ? "-" : folio), TEXTO));
    documento.add(new Paragraph("Fecha: " + FECHA.format(fecha), TEXTO));
    if (cancelado) {
      Paragraph marca = new Paragraph("CANCELADO", new Font(Font.HELVETICA, 16, Font.BOLD, RED));
      marca.setSpacingBefore(8);
      documento.add(marca);
      if (motivoCancelacion != null) {
        documento.add(new Paragraph("Motivo: " + motivoCancelacion, TEXTO));
      }
    }

    PdfPTable tabla = new PdfPTable(new float[] {1, 4, 2, 2});
    tabla.setWidthPercentage(100);
    tabla.setSpacingBefore(12);
    encabezado(tabla, "Cant.");
    encabezado(tabla, "Concepto");
    encabezado(tabla, "Precio");
    encabezado(tabla, "Subtotal");
    for (LineaTicket linea : lineas) {
      celda(tabla, String.valueOf(linea.getCantidad()), Element.ALIGN_RIGHT);
      celda(tabla, linea.getNombre(), Element.ALIGN_LEFT);
      celda(tabla, dinero(linea.getPrecioUnitario()), Element.ALIGN_RIGHT);
      celda(tabla, dinero(linea.getSubtotal()), Element.ALIGN_RIGHT);
    }
    documento.add(tabla);

    documento.add(importe("Total: ", total, NEGRITA));
    documento.add(importe("Recibido: ", recibido, TEXTO));
    documento.add(importe("Cambio: ", cambio, TEXTO));

    Paragraph leyenda =
        new Paragraph("Documento interno de venta. No es una factura fiscal.", LEYENDA);
    leyenda.setSpacingBefore(16);
    leyenda.setAlignment(Element.ALIGN_CENTER);
    documento.add(leyenda);

    documento.close();
    return salida.toByteArray();
  }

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

  private static void encabezado(PdfPTable tabla, String texto) {
    PdfPCell celda = new PdfPCell(new Paragraph(texto, NEGRITA));
    celda.setHorizontalAlignment(Element.ALIGN_CENTER);
    celda.setBorderWidthBottom(0.5f);
    tabla.addCell(celda);
  }

  private static void celda(PdfPTable tabla, String texto, int alineacion) {
    PdfPCell celda = new PdfPCell(new Paragraph(texto, TEXTO));
    celda.setHorizontalAlignment(alineacion);
    tabla.addCell(celda);
  }

  private static Paragraph importe(String etiqueta, BigDecimal valor, Font fuente) {
    Paragraph parrafo = new Paragraph(etiqueta + dinero(valor), fuente);
    parrafo.setAlignment(Element.ALIGN_RIGHT);
    return parrafo;
  }

  private static String dinero(BigDecimal valor) {
    return valor == null ? "-" : "$ " + valor.setScale(2, RoundingMode.HALF_UP).toPlainString();
  }
}
