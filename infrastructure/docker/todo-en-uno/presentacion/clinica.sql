-- Historial inventado de UNA clínica, para la entrega local.
-- sembrar-presentacion.ps1 antepone la tabla temporal `cfg` y el search_path:
--   cfg(clinica_id, propietarios, citas_dia, desfase, ventas, domicilio, factor, cliente_correo)
-- Las fechas son relativas al día en que se construye la imagen.
SET timezone = 'America/Mexico_City';

DO $$
DECLARE
  c             record;
  hoy           date := CURRENT_DATE;
  nombres       text[] := ARRAY['Alejandro','Gabriela','Luis','Verónica','Miguel','Daniela','Héctor','Patricia','Ricardo','Mónica','Eduardo','Claudia','Javier','Adriana','Óscar','Natalia','Raúl','Ximena','Sergio','Valeria','Arturo','Regina','Iván','Montserrat','Emilio','Renata','Pablo','Itzel','Gerardo','Camila','Ramiro','Elena'];
  apellidos     text[] := ARRAY['García','Flores','Morales','Vázquez','Reyes','Cruz','Gutiérrez','Chávez','Juárez','Castro','Rojas','Medina','Aguirre','Cabrera','Solís','Campos','Vega','Lara','Fuentes','Carrillo','Ibarra','Peralta','Zamora','Escobedo','Montes','Bravo','Cordero','Palacios','Serrano'];
  calles        text[] := ARRAY['Av. Juárez','Calle Hidalgo','Calle Morelos','Av. Reforma','Calle 5 de Mayo','Av. Universidad','Calle Allende','Privada Los Pinos','Av. Las Torres','Calle Matamoros'];
  nom_perro     text[] := ARRAY['Canela','Max','Rocky','Toby','Luna','Bruno','Kira','Zeus','Nala','Duque','Maya','Simón','Frida','Thor','Lola','Chispa','Coco','Rex','Pelusa','Balto'];
  nom_gato      text[] := ARRAY['Michi','Mimi','Simba','Cleo','Salem','Oreo','Pancha','Félix','Kiwi','Nube','Tigre','Misha'];
  raza_perro    text[] := ARRAY['Mestizo','Labrador','Chihuahua','Pug','Schnauzer','Pastor alemán','Golden retriever','Poodle','Beagle','Husky siberiano'];
  raza_gato     text[] := ARRAY['Doméstico','Siamés','Persa','Angora','Maine coon'];
  motivos       text[] := ARRAY['Revisión general','Vómito y falta de apetito','Comezón y enrojecimiento en la piel','Cojera en pata trasera','Sacudidas de cabeza y mal olor en oído','Control de peso','Desparasitación','Limpieza dental'];
  diagnosticos  text[] := ARRAY['Paciente sano','Gastroenteritis leve','Dermatitis alérgica','Esguince leve','Otitis externa','Sobrepeso moderado','Parasitosis intestinal','Sarro dental grado II'];
  tratamientos  text[] := ARRAY['Continuar con su plan de vacunación y alimentación','Dieta blanda por cinco días e hidratación','Baño medicado dos veces por semana','Reposo y antiinflamatorio','Limpieza de oído y gotas óticas','Ajustar raciones y caminar treinta minutos al día','Antiparasitario oral y repetir en quince días','Profilaxis dental y cepillado en casa'];
  medicamentos  text[] := ARRAY[NULL,'Metoclopramida','Cetirizina','Meloxicam','Gotas óticas con gentamicina',NULL,'Fenbendazol',NULL];
  dosis         text[] := ARRAY[NULL,'0.3 mg por kg','1 mg por kg','0.1 mg por kg','4 gotas en cada oído',NULL,'50 mg por kg',NULL];
  frecuencias   text[] := ARRAY[NULL,'Cada 8 horas','Cada 24 horas','Cada 24 horas','Cada 12 horas',NULL,'Cada 24 horas',NULL];
  duraciones    text[] := ARRAY[NULL,'3 días','10 días','5 días','7 días',NULL,'3 días',NULL];

  admin_uc      bigint; admin_sub uuid;
  recep_sub     uuid;
  cliente_sub   uuid;   cliente_nombre text;
  vets          bigint[]; vet_subs uuid[]; consultorios bigint[] := '{}';
  mascotas      bigint[] := '{}';
  del_cliente   bigint[] := '{}';
  nom_cliente_mascotas text[] := '{}';

  i int; j int; d int; v int; k int; n int;
  prop_id       bigint; masc_id bigint; cons_id bigint; v_cita bigint;
  v_consulta    bigint; v_version bigint; vac record; fecha date; prox date;
  nombre_prop   text; v_especie text; v_raza text; nombre_masc text;
  peso          numeric(6,2); v_estado text; v_tipo text; dir text;
  v_inicio      timestamptz; hora time; m int;
  turno bigint; tk bigint; v_folio bigint := 0; suma numeric(12,2); paga numeric(12,2);
  prod record; serv record; queda int; dia record; aplicada bigint;
BEGIN
  SELECT * INTO c FROM cfg;

  SELECT id, keycloak_id INTO admin_uc, admin_sub FROM catalogo.usuario_clinica
    WHERE clinica_id = c.clinica_id AND rol = 'clinica_admin' ORDER BY id LIMIT 1;
  SELECT keycloak_id INTO recep_sub FROM catalogo.usuario_clinica
    WHERE clinica_id = c.clinica_id AND rol = 'recepcionista' ORDER BY id LIMIT 1;
  SELECT keycloak_id, nombre INTO cliente_sub, cliente_nombre FROM catalogo.usuario_clinica
    WHERE clinica_id = c.clinica_id AND rol = 'cliente' ORDER BY id LIMIT 1;
  SELECT array_agg(id ORDER BY id), array_agg(keycloak_id ORDER BY id) INTO vets, vet_subs
    FROM catalogo.usuario_clinica WHERE clinica_id = c.clinica_id AND rol = 'veterinario';

  -- Consultorios y horarios: todos los días, para que siempre haya franjas.
  FOR i IN 1 .. array_length(vets, 1) + 1 LOOP
    INSERT INTO consultorio (nombre)
      VALUES (CASE WHEN i > array_length(vets, 1) THEN 'Sala de cirugía' ELSE 'Consultorio ' || i END)
      RETURNING id INTO cons_id;
    consultorios := consultorios || cons_id;
    INSERT INTO horario_consultorio (consultorio_id, dia_semana, inicio, fin)
      SELECT cons_id, g, '08:00', '20:00' FROM generate_series(1, 7) g;
  END LOOP;
  FOR i IN 1 .. array_length(vets, 1) LOOP
    INSERT INTO horario_veterinario (veterinario_id, dia_semana, inicio, fin)
      SELECT vets[i], g, '08:00', '20:00' FROM generate_series(1, 7) g;
  END LOOP;

  -- Propietarios y mascotas. El primero es la cuenta de cliente de la clínica.
  FOR i IN 1 .. c.propietarios LOOP
    IF i = 1 THEN
      nombre_prop := cliente_nombre;
    ELSE
      nombre_prop := nombres[1 + (i * 7 + c.desfase) % array_length(nombres, 1)] || ' '
        || apellidos[1 + (i * 5 + c.desfase) % array_length(apellidos, 1)] || ' '
        || apellidos[1 + (i * 11 + c.desfase + 3) % array_length(apellidos, 1)];
    END IF;
    INSERT INTO propietario (nombre, telefono, correo, direccion)
      VALUES (nombre_prop,
              '55 ' || (2000 + c.clinica_id * 1000 + i * 13) || ' ' || (1000 + (i * 379 + c.desfase * 97) % 9000),
              CASE WHEN i = 1 THEN c.cliente_correo ELSE lower(translate(split_part(nombre_prop, ' ', 1) || '.' || split_part(nombre_prop, ' ', 2),
                              'ÁÉÍÓÚÑáéíóúñ', 'AEIOUNaeioun')) || i || '@example.com' END,
              calles[1 + (i + c.desfase) % array_length(calles, 1)] || ' ' || (10 + i * 17 % 480))
      RETURNING id INTO prop_id;

    n := CASE WHEN i = 1 THEN 3 ELSE 1 + (CASE WHEN i % 3 = 0 THEN 1 ELSE 0 END)
                                      + (CASE WHEN i % 7 = 0 THEN 1 ELSE 0 END) END;
    FOR j IN 1 .. n LOOP
      m := i * 3 + j + c.desfase;
      IF (i = 1 AND j = 2) OR (i > 1 AND m % 3 = 0) THEN
        v_especie := 'GATO';
        nombre_masc := nom_gato[1 + m % array_length(nom_gato, 1)];
        v_raza := raza_gato[1 + m % array_length(raza_gato, 1)];
        peso := 3 + (m % 30) / 10.0;
      ELSIF i > 1 AND m % 17 = 0 THEN
        v_especie := 'AVE'; nombre_masc := 'Piolín'; v_raza := 'Canario'; peso := 0.03;
      ELSIF i > 1 AND m % 19 = 0 THEN
        v_especie := 'ROEDOR'; nombre_masc := 'Bolita'; v_raza := 'Hámster sirio'; peso := 0.14;
      ELSE
        v_especie := 'PERRO';
        nombre_masc := nom_perro[1 + m % array_length(nom_perro, 1)];
        v_raza := raza_perro[1 + m % array_length(raza_perro, 1)];
        peso := 4 + (m * 7) % 30 + 0.5;
      END IF;
      INSERT INTO mascota (propietario_id, nombre, especie, raza, sexo, fecha_nacimiento, peso_kg)
        VALUES (prop_id, nombre_masc, v_especie, v_raza,
                CASE WHEN m % 2 = 0 THEN 'HEMBRA' ELSE 'MACHO' END,
                hoy - (240 + (m * 97) % 3400), peso)
        RETURNING id INTO masc_id;
      mascotas := mascotas || masc_id;
      IF i = 1 THEN del_cliente := del_cliente || masc_id; END IF;
    END LOOP;

    IF i = 1 THEN
      INSERT INTO vinculacion_portal (propietario_id, keycloak_id) VALUES (prop_id, cliente_sub);
    END IF;
  END LOOP;

  -- Catálogos de cobro, vacunas e inventario.
  INSERT INTO concepto (nombre, tipo, precio)
  SELECT x.nombre, x.tipo, round(x.precio * c.factor, 0)
  FROM (VALUES
    ('Consulta general', 'SERVICIO', 350), ('Consulta de urgencia', 'SERVICIO', 600),
    ('Baño y corte', 'SERVICIO', 280), ('Desparasitación', 'SERVICIO', 180),
    ('Limpieza dental', 'SERVICIO', 900), ('Vacuna antirrábica', 'SERVICIO', 220),
    ('Vacuna múltiple canina', 'SERVICIO', 380), ('Vacuna triple felina', 'SERVICIO', 360),
    ('Alimento premium para perro 4 kg', 'PRODUCTO', 520), ('Alimento para gato 1.5 kg', 'PRODUCTO', 260),
    ('Pipeta antipulgas', 'PRODUCTO', 190), ('Shampoo medicado', 'PRODUCTO', 210),
    ('Collar isabelino', 'PRODUCTO', 120), ('Correa reforzada', 'PRODUCTO', 180),
    ('Juguete mordedera', 'PRODUCTO', 95), ('Arena sanitaria 5 kg', 'PRODUCTO', 130)
  ) AS x (nombre, tipo, precio);

  INSERT INTO vacuna_catalogo (nombre, especie, intervalo_dias, concepto_id)
  SELECT x.nombre, x.especie, x.dias, (SELECT id FROM concepto WHERE concepto.nombre = x.concepto)
  FROM (VALUES
    ('Antirrábica', 'PERRO', 365, 'Vacuna antirrábica'),
    ('Múltiple canina', 'PERRO', 365, 'Vacuna múltiple canina'),
    ('Bordetella', 'PERRO', 180, NULL),
    ('Antirrábica felina', 'GATO', 365, 'Vacuna antirrábica'),
    ('Triple felina', 'GATO', 365, 'Vacuna triple felina'),
    ('Leucemia felina', 'GATO', 365, NULL)
  ) AS x (nombre, especie, dias, concepto);

  -- Cartillas: unas al día, otras por vencer y otras vencidas.
  FOR i IN 1 .. array_length(mascotas, 1) LOOP
    FOR vac IN SELECT vc.* FROM vacuna_catalogo vc
               JOIN mascota ms ON ms.especie = vc.especie AND ms.id = mascotas[i]
               ORDER BY vc.id LOOP
      CONTINUE WHEN (i + vac.id) % 4 = 0;
      IF (i + vac.id) % 5 = 0 THEN
        fecha := hoy - vac.intervalo_dias + (2 + (i * 3) % 25);
      ELSE
        fecha := hoy - (10 + ((i * 53 + vac.id * 91) % 390))::int;
      END IF;
      prox := fecha + vac.intervalo_dias;
      v := 1 + i % array_length(vets, 1);
      INSERT INTO vacuna_aplicada (mascota_id, vacuna_id, intervalo_dias, fecha_aplicacion,
             proxima_dosis_calculada, proxima_dosis, lote, veterinario_id)
        VALUES (mascotas[i], vac.id, vac.intervalo_dias, fecha, prox, prox,
                'L-' || (2400 + (i * 7 + vac.id) % 600), vets[v])
        RETURNING id INTO aplicada;
      INSERT INTO vacuna_aplicada_version (vacuna_aplicada_id, numero, intervalo_dias, fecha_aplicacion,
             proxima_dosis_calculada, proxima_dosis, proxima_dosis_ajustada, lote, veterinario_id,
             autor_keycloak_id)
        VALUES (aplicada, 1, vac.intervalo_dias, fecha, prox, prox, false,
                'L-' || (2400 + (i * 7 + vac.id) % 600), vets[v], vet_subs[v]);
    END LOOP;
  END LOOP;

  -- Agenda: 45 días atrás y 30 adelante, con consulta en las citas atendidas.
  n := array_length(mascotas, 1);
  FOR d IN -45 .. 30 LOOP
    FOR v IN 1 .. array_length(vets, 1) LOOP
      -- Menos citas cuanto más lejos está la fecha.
      FOR k IN 1 .. (CASE WHEN d > 10 THEN 2 ELSE c.citas_dia - (CASE WHEN (d + 70) % 3 = 0 THEN 1 ELSE 0 END) END) LOOP
        hora := time '09:00' + (k - 1) * interval '90 minutes' + ((d + 70 + v) % 2) * interval '30 minutes';
        v_inicio := (hoy + d + hora) AT TIME ZONE 'America/Mexico_City';
        m := (d + 45) * 7 + v * 13 + k * 5 + c.desfase;
        masc_id := mascotas[1 + m % n];
        IF v = 1 AND k = 2 AND d IN (-38, -21, -9, -2, 1, 6, 15) THEN
          masc_id := del_cliente[1 + abs(d) % array_length(del_cliente, 1)];
        END IF;

        IF d < 0 THEN
          v_estado := CASE WHEN m % 17 = 0 THEN 'NO_ASISTIO' WHEN m % 23 = 0 THEN 'CANCELADA' ELSE 'ATENDIDA' END;
        ELSE
          v_estado := CASE WHEN m % 4 = 0 THEN 'PENDIENTE' ELSE 'CONFIRMADA' END;
        END IF;
        v_tipo := 'CONSULTORIO'; cons_id := consultorios[v]; dir := NULL;
        IF c.domicilio AND m % 11 = 0 THEN
          v_tipo := 'DOMICILIO'; cons_id := NULL;
          SELECT p.direccion INTO dir FROM propietario p JOIN mascota ms ON ms.propietario_id = p.id
            WHERE ms.id = masc_id;
        END IF;

        INSERT INTO cita (mascota_id, veterinario_id, consultorio_id, tipo, direccion, inicio, fin,
               motivo, estado, cancelada_por, motivo_cancelacion, cliente_keycloak_id, creado_en)
          VALUES (masc_id, vets[v], cons_id, v_tipo, dir, v_inicio, v_inicio + interval '30 minutes',
                  motivos[1 + m % 8], v_estado,
                  CASE WHEN v_estado = 'CANCELADA' THEN admin_uc END,
                  CASE WHEN v_estado = 'CANCELADA' THEN 'El propietario avisó que no podía asistir' END,
                  CASE WHEN masc_id = ANY (del_cliente) THEN cliente_sub END,
                  LEAST(v_inicio - interval '5 days', now()))
          RETURNING id INTO v_cita;

        CONTINUE WHEN v_estado <> 'ATENDIDA';
        j := 1 + m % 8;
        SELECT peso_kg INTO peso FROM mascota WHERE id = masc_id;
        INSERT INTO consulta (mascota_id, cita_id, veterinario_keycloak_id, abierta_en)
          VALUES (masc_id, v_cita, vet_subs[v], v_inicio) RETURNING id INTO v_consulta;
        INSERT INTO consulta_version (consulta_id, numero, autor_keycloak_id, creada_en, motivo,
               peso_kg, temperatura_c, anamnesis, exploracion)
          VALUES (v_consulta, 1, vet_subs[v], v_inicio + interval '20 minutes', motivos[j],
                  LEAST(peso, 900), 38.0 + (m % 12) / 10.0,
                  'El propietario refiere: ' || lower(motivos[j]) || '. Come y bebe con normalidad.',
                  'Mucosas rosadas, hidratación adecuada, frecuencia cardiaca y respiratoria normales.')
          RETURNING id INTO v_version;
        INSERT INTO diagnostico (version_id, texto) VALUES (v_version, diagnosticos[j]);
        INSERT INTO tratamiento (version_id, texto) VALUES (v_version, tratamientos[j]);
        IF medicamentos[j] IS NOT NULL THEN
          INSERT INTO receta_medicamento (version_id, orden, nombre, dosis, frecuencia, duracion, indicaciones)
            VALUES (v_version, 1, medicamentos[j], dosis[j], frecuencias[j], duraciones[j],
                    'Administrar junto con el alimento.');
        END IF;
        UPDATE consulta SET estado = 'CERRADA', cerrada_en = v_inicio + interval '30 minutes'
          WHERE id = v_consulta;
      END LOOP;
    END LOOP;
  END LOOP;

  -- Una solicitud de cita y una de cancelación, hechas por el cliente.
  v_inicio := (hoy + 4 + time '17:00') AT TIME ZONE 'America/Mexico_City';
  INSERT INTO cita (mascota_id, veterinario_id, consultorio_id, tipo, inicio, fin, motivo, estado,
         origen, cliente_keycloak_id)
    VALUES (del_cliente[1], vets[1], consultorios[1], 'CONSULTORIO', v_inicio, v_inicio + interval '30 minutes',
            'Quiero una revisión, lo noto decaído', 'PENDIENTE', 'CLIENTE', cliente_sub);
  v_inicio := (hoy + 8 + time '17:30') AT TIME ZONE 'America/Mexico_City';
  INSERT INTO cita (mascota_id, veterinario_id, consultorio_id, tipo, inicio, fin, motivo, estado,
         origen, cliente_keycloak_id)
    VALUES (del_cliente[2], vets[1], consultorios[1], 'CONSULTORIO', v_inicio, v_inicio + interval '30 minutes',
            'Revisión de seguimiento', 'CONFIRMADA', 'CLIENTE', cliente_sub)
    RETURNING id INTO v_cita;
  INSERT INTO solicitud_cancelacion_cita (cita_id, cliente_keycloak_id, motivo)
    VALUES (v_cita, cliente_sub, 'Saldré de viaje ese día');

  INSERT INTO bloqueo_agenda (veterinario_id, inicio, fin, motivo, creado_por)
    VALUES (vets[1], (hoy + 40 + time '09:00') AT TIME ZONE 'America/Mexico_City',
            (hoy + 40 + time '18:00') AT TIME ZONE 'America/Mexico_City',
            'Congreso de medicina veterinaria', admin_uc);

  -- Caja e inventario, solo en los planes que los incluyen.
  IF c.ventas THEN
    FOR prod IN SELECT id, row_number() OVER (ORDER BY id) AS pos FROM concepto WHERE tipo = 'PRODUCTO' ORDER BY id LOOP
      INSERT INTO inventario_producto (concepto_id, unidad, stock_minimo, tiene_caducidad)
        VALUES (prod.id, 'pieza', 5 + (prod.pos % 3)::int * 2, prod.pos <= 4);
      queda := 90 + (prod.pos * 13 + c.desfase)::int % 60;
      INSERT INTO entrada_inventario (concepto_id, fecha_caducidad, cantidad_recibida, restante,
             registrada_por, registrada_en)
        VALUES (prod.id, CASE WHEN prod.pos <= 4 THEN hoy + (prod.pos * 25)::int END, queda, queda,
                admin_sub, (hoy - 50 + time '10:00') AT TIME ZONE 'America/Mexico_City')
        RETURNING id INTO aplicada;
      INSERT INTO movimiento_inventario (concepto_id, entrada_id, tipo, cantidad, saldo,
             autor_keycloak_id, ocurrido_en)
        VALUES (prod.id, aplicada, 'ENTRADA', queda, queda, admin_sub,
                (hoy - 50 + time '10:00') AT TIME ZONE 'America/Mexico_City');
    END LOOP;

    FOR dia IN SELECT DISTINCT (cerrada_en AT TIME ZONE 'America/Mexico_City')::date AS f
               FROM consulta ORDER BY 1 LOOP
      INSERT INTO turno_caja (abierto_en, abierto_por, fondo)
        VALUES ((dia.f + time '08:30') AT TIME ZONE 'America/Mexico_City', recep_sub, 500)
        RETURNING id INTO turno;
      FOR vac IN SELECT cn.id, cn.mascota_id, cn.cerrada_en, ms.propietario_id
                 FROM consulta cn JOIN mascota ms ON ms.id = cn.mascota_id
                 WHERE (cn.cerrada_en AT TIME ZONE 'America/Mexico_City')::date = dia.f
                   AND cn.id % 2 = 0
                 ORDER BY cn.cerrada_en LOOP
        INSERT INTO ticket (propietario_id, mascota_id, consulta_id, creado_en)
          VALUES (vac.propietario_id, vac.mascota_id, vac.id, vac.cerrada_en) RETURNING id INTO tk;
        SELECT id, nombre, precio INTO serv FROM concepto WHERE nombre = 'Consulta general';
        INSERT INTO linea_ticket (ticket_id, concepto_id, nombre, cantidad, precio_unitario, subtotal)
          VALUES (tk, serv.id, serv.nombre, 1, serv.precio, serv.precio);
        suma := serv.precio;
        IF vac.id % 4 = 0 THEN
          SELECT q.id, q.nombre, q.precio INTO prod FROM
            (SELECT id, nombre, precio, row_number() OVER (ORDER BY id) AS pos
             FROM concepto WHERE tipo = 'PRODUCTO') q
            WHERE q.pos = 1 + (vac.id / 4) % 8;
          INSERT INTO linea_ticket (ticket_id, concepto_id, nombre, cantidad, precio_unitario, subtotal)
            VALUES (tk, prod.id, prod.nombre, 1, prod.precio, prod.precio);
          suma := suma + prod.precio;
          UPDATE entrada_inventario SET restante = restante - 1
            WHERE concepto_id = prod.id AND restante > 0 RETURNING id, restante INTO aplicada, queda;
          IF FOUND THEN
            INSERT INTO movimiento_inventario (concepto_id, entrada_id, tipo, cantidad, saldo,
                   autor_keycloak_id, ocurrido_en, referencia)
              VALUES (prod.id, aplicada, 'VENTA', -1, queda, recep_sub, vac.cerrada_en, 'ticket:' || tk);
          END IF;
        END IF;
        v_folio := v_folio + 1;
        paga := ceil(suma / 100) * 100;
        UPDATE ticket SET estado = 'PAGADO', folio = v_folio, total = suma, emitido_en = vac.cerrada_en
          WHERE id = tk;
        INSERT INTO pago (ticket_id, recibido, cambio, turno_id, pagado_en)
          VALUES (tk, paga, paga - suma, turno, vac.cerrada_en);
      END LOOP;
      SELECT 500 + coalesce(sum(t.total), 0) INTO suma
        FROM pago p JOIN ticket t ON t.id = p.ticket_id WHERE p.turno_id = turno;
      UPDATE turno_caja SET cerrado_en = (dia.f + time '19:30') AT TIME ZONE 'America/Mexico_City',
             cerrado_por = recep_sub, esperado = suma, contado = suma, diferencia = 0
        WHERE id = turno;
    END LOOP;

    -- El turno de hoy queda abierto, con un cargo por cobrar.
    INSERT INTO turno_caja (abierto_por, fondo) VALUES (recep_sub, 500);
    INSERT INTO ticket (propietario_id, mascota_id)
      SELECT propietario_id, id FROM mascota WHERE id = del_cliente[1] RETURNING id INTO tk;
    INSERT INTO linea_ticket (ticket_id, concepto_id, nombre, cantidad, precio_unitario, subtotal)
      SELECT tk, id, nombre, 1, precio, precio FROM concepto WHERE nombre = 'Baño y corte';
    UPDATE ticket SET total = (SELECT sum(subtotal) FROM linea_ticket WHERE ticket_id = tk)
      WHERE id = tk;

    -- Dos productos por debajo del mínimo, para que se vea la alerta.
    FOR prod IN SELECT concepto_id AS id, restante, id AS entrada FROM entrada_inventario
                ORDER BY concepto_id DESC LIMIT 2 LOOP
      INSERT INTO movimiento_inventario (concepto_id, entrada_id, tipo, cantidad, saldo,
             autor_keycloak_id, motivo)
        VALUES (prod.id, prod.entrada, 'AJUSTE', 3 - prod.restante, 3, admin_sub, 'Conteo físico del almacén');
      UPDATE entrada_inventario SET restante = 3 WHERE id = prod.entrada;
    END LOOP;
  END IF;

  -- Avisos en la bandeja de cada persona.
  INSERT INTO notificacion (usuario_keycloak_id, tipo, titulo, texto, creada_en)
    SELECT u, 'CITA', 'Cita por confirmar', 'Tienes una cita por confirmar.', now() - interval '2 hours'
    FROM unnest(vet_subs || recep_sub) u;
  INSERT INTO notificacion (usuario_keycloak_id, tipo, titulo, texto, creada_en)
    VALUES
      (vet_subs[1], 'SOLICITUD', 'Solicitud por revisar', 'Tienes una solicitud de cancelación por revisar.', now() - interval '1 hour'),
      (cliente_sub, 'CITA', 'Cita confirmada', 'Tu cita fue confirmada.', now() - interval '1 day'),
      (cliente_sub, 'VACUNA', 'Recordatorio de vacuna', 'Tu mascota tiene una próxima dosis de vacuna pendiente.', now() - interval '3 hours');
END
$$;
