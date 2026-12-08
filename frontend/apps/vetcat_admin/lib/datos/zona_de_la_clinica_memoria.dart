/// Fuera de web no hay base de zonas: se usa la del equipo.
Duration desfaseDeZona(String zona, DateTime momento) =>
    momento.toLocal().timeZoneOffset;
