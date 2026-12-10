<?php

require_once __DIR__ . '/compra.php';
require_once __DIR__ . '/productos.php';

const SERVICIO_ALMACEN = 1;
const SERVICIO_ESTADOS_CERRADOS = [5, 6, 7];

function servicio_transaccion(mysqli $db, callable $operacion, bool $bloquear_folios = false): mixed {
    if ($bloquear_folios && !inventario_bloquear_folios($db)) {
        throw new CompraException('El inventario está ocupado. Intenta guardar de nuevo.');
    }
    try {
        $db->begin_transaction();
        try {
            $resultado = $operacion();
            $db->commit();
            return $resultado;
        } catch (Throwable $e) {
            $db->rollback();
            throw $e;
        }
    } finally {
        if ($bloquear_folios) {
            inventario_liberar_folios($db);
        }
    }
}

function servicio_exigir_equipo_adquirido(mysqli $db, int $equipo): void {
    if (equipos_adquiridos($db, null, $equipo, true) === []) {
        throw new CompraException('El equipo debe corresponder a una compra vigente de lámparas LED o punteros láser en la tienda.');
    }
}

// Las funciones de escritura se ejecutan dentro de servicio_transaccion().
function servicio_crear_orden(mysqli $db, int $equipo, int $tipo, string $entrega, string $falla, string $costo, int $autor): int {
    $fecha = DateTimeImmutable::createFromFormat('!Y-m-d', $entrega);
    $hoy = $db->query('SELECT CURRENT_DATE')->fetch_row()[0];
    if ($equipo <= 0 || $tipo <= 0 || $fecha === false || $fecha->format('Y-m-d') !== $entrega || $entrega < $hoy
        || $falla === '' || mb_strlen($falla, 'UTF-8') > 255 || !preg_match('/\A[0-9]{1,8}(?:\.[0-9]{1,2})?\z/', $costo)) {
        throw new CompraException('Revisa el equipo, el servicio, la fecha estimada, la falla y el costo de mano de obra.');
    }
    servicio_exigir_equipo_adquirido($db, $equipo);
    if ($db->execute_query(
        'SELECT ID_TipoServicios FROM tipos_servicio_tecnico WHERE tipos_servicio_tecnico.estatus = 1 AND ID_TipoServicios = ? LOCK IN SHARE MODE', [$tipo]
    )->num_rows !== 1) {
        throw new CompraException('Selecciona un tipo de servicio del catálogo.');
    }
    $db->execute_query(
        'INSERT INTO ordenes_servicio (ID_Equipo, ID_TipoServicios, Fecha_Recepcion, FechaEntrega_Estimada,
            ID_EstatusServicio, FallaReportada, Costo_Mano_Obra, creado_por)
         VALUES (?, ?, NOW(), ?, 1, ?, ?, ?)', [$equipo, $tipo, $entrega, $falla, $costo, $autor]
    );
    return (int) $db->insert_id;
}

function servicio_bloquear_orden(mysqli $db, int $orden): array {
    $fila = $db->execute_query('SELECT ID_EstatusServicio,ID_Equipo FROM ordenes_servicio WHERE ordenes_servicio.estatus = 1 AND ID_OrdenServicio = ? FOR UPDATE',
        [$orden])->fetch_assoc();
    if ($fila === null) {
        throw new CompraException('Esa orden de servicio no existe.');
    }
    servicio_exigir_equipo_adquirido($db, (int) $fila['ID_Equipo']);
    return $fila;
}

function servicio_exigir_orden_abierta(mysqli $db, int $orden): void {
    $fila = servicio_bloquear_orden($db, $orden);
    if (in_array((int) $fila['ID_EstatusServicio'], SERVICIO_ESTADOS_CERRADOS, true)) {
        throw new CompraException('La orden debe estar abierta para registrar técnicos o refacciones.');
    }
}

function servicio_tecnicos_sql(): string {
    return "SELECT e.ID_Empleado, CONCAT_WS(' ', NULLIF(e.Nombres,''),NULLIF(e.App,''),NULLIF(e.Apm,'')) AS tecnico, p.NombrePuesto
            FROM empleados e
            INNER JOIN puestos p ON p.estatus = 1 AND p.ID_Puesto=e.ID_Puesto
            INNER JOIN departamentos d ON d.estatus = 1 AND d.ID_Departamento=p.ID_Departamento
            WHERE e.estatus = 1 AND e.ID_EstatusEntidad=1 AND BINARY d.Nombre_Departamento=BINARY 'Servicio Técnico'
              AND p.NombrePuesto IN ('Técnico mecánico','Técnico electricista','Técnico de telares','Supervisor de servicio')";
}

// Las asignaciones y los consumos usan folios manuales protegidos por el bloqueo de inventario.
function servicio_asignar_tecnico(mysqli $db, int $orden, int $empleado, string $horas, int $autor, bool $acumular = false): int {
    if ($empleado <= 0 || !preg_match('/\A[0-9]{1,3}(?:\.[0-9]{1,2})?\z/', $horas)) {
        throw new CompraException('Selecciona un técnico y captura entre 0 y 999.99 horas.');
    }
    servicio_exigir_orden_abierta($db, $orden);
    if ($db->execute_query(
        servicio_tecnicos_sql() . ' AND e.ID_Empleado = ? LOCK IN SHARE MODE',
        [$empleado]
    )->num_rows !== 1) {
        throw new CompraException('Selecciona un empleado activo del departamento de Servicio Técnico con un puesto habilitado.');
    }
    $asignacion = $db->execute_query(
        'SELECT ID_Asignacion,HorasTrabajadas,estatus FROM tecnicos_asignados WHERE ID_OrdenServicio = ? AND ID_Empleado = ?
         ORDER BY estatus DESC, ID_Asignacion LIMIT 1 FOR UPDATE', [$orden, $empleado]
    )->fetch_assoc();
    if ($asignacion !== null) {
        if ($acumular) {
            $total = compra_centavos($horas) + compra_centavos((string) ($asignacion['HorasTrabajadas'] ?? '0'));
            if ($total > 99999) {
                throw new CompraException('Las horas acumuladas de la asignación superan el límite de 999.99.');
            }
            $horas = compra_decimal($total);
        }
        $db->execute_query(
            'UPDATE tecnicos_asignados SET HorasTrabajadas = ?, modificado_por = ?,
                    estatus = 1, borrado_por = NULL, fecha_borrado = NULL
             WHERE ID_Asignacion = ? AND (estatus = 0 OR NOT (HorasTrabajadas <=> CAST(? AS DECIMAL(5,2))))',
            [$horas, $autor, $asignacion['ID_Asignacion'], $horas]
        );
        return (int) $asignacion['ID_Asignacion'];
    }
    $ultimo = $db->query('SELECT ID_Asignacion FROM tecnicos_asignados ORDER BY ID_Asignacion DESC LIMIT 1 FOR UPDATE')->fetch_row();
    $folio = (int) ($ultimo[0] ?? 0) + 1;
    if ($folio > COMPRA_CANTIDAD_MAXIMA) {
        throw new CompraException('Las asignaciones llegaron a su límite de folios.');
    }
    $db->execute_query(
        'INSERT INTO tecnicos_asignados (ID_Asignacion, ID_OrdenServicio, ID_Empleado, FechaAsignacion, HorasTrabajadas, creado_por)
         VALUES (?, ?, ?, NOW(), ?, ?)', [$folio, $orden, $empleado, $horas, $autor]
    );
    return $folio;
}

function servicio_consumir_refaccion(mysqli $db, int $orden, int $producto, int $cantidad, int $autor): int {
    if ($producto <= 0 || $cantidad <= 0) {
        throw new CompraException('Selecciona una refacción y captura una cantidad entera positiva.');
    }
    servicio_exigir_orden_abierta($db, $orden);
    $pieza = $db->execute_query('SELECT precio FROM productos WHERE productos.estatus = 1 AND ID_Producto = ? LOCK IN SHARE MODE',
        [$producto])->fetch_assoc();
    if ($pieza === null || $pieza['precio'] === null) {
        throw new CompraException('La refacción seleccionada debe tener un precio registrado.');
    }
    $precio = compra_centavos($pieza['precio']);
    if ($precio > 0 && $cantidad > intdiv(COMPRA_IMPORTE_MAXIMO, $precio)) {
        throw new CompraException('El subtotal supera el límite permitido.');
    }
    $inventario = $db->execute_query(
        'SELECT i.ID_Inventario, i.Cantidad_Actual FROM inventario_fisico i
         JOIN almacenes a ON a.ID_Almacen = i.ID_Almacen AND a.estatus = 1
         WHERE i.estatus = 1 AND i.ID_Pieza = ? AND i.ID_Almacen = ? FOR UPDATE',
        [$producto, SERVICIO_ALMACEN]
    )->fetch_assoc();
    $disponible = (int) ($inventario['Cantidad_Actual'] ?? 0);
    if ($disponible < $cantidad) {
        throw new CompraException("Existencias insuficientes en el almacén 1. Disponibles: $disponible.");
    }
    $ultimo_uso = $db->query('SELECT ID_UsoRefaccion FROM refacciones_usadas_servicio ORDER BY ID_UsoRefaccion DESC LIMIT 1 FOR UPDATE')->fetch_row();
    $folio = (int) ($ultimo_uso[0] ?? 0) + 1;
    $ultimo_movimiento = $db->query('SELECT ID_Movimiento FROM historial_movimientos_inventario ORDER BY ID_Movimiento DESC LIMIT 1 FOR UPDATE')->fetch_row();
    $movimiento = (int) ($ultimo_movimiento[0] ?? 0) + 1;
    if (max($folio, $movimiento) > COMPRA_CANTIDAD_MAXIMA) {
        throw new CompraException('Se alcanzó el límite de folios de refacciones o movimientos.');
    }
    $db->execute_query(
        'UPDATE inventario_fisico SET Cantidad_Actual = Cantidad_Actual - ?, modificado_por = ?
         WHERE inventario_fisico.estatus = 1 AND ID_Inventario = ? AND Cantidad_Actual >= ?', [$cantidad, $autor, $inventario['ID_Inventario'], $cantidad]
    );
    if ($db->affected_rows !== 1) {
        throw new CompraException('Las existencias cambiaron. Vuelve a consultar el inventario.');
    }
    $db->execute_query(
        'INSERT INTO refacciones_usadas_servicio (ID_UsoRefaccion, ID_OrdenServicio, ID_Pieza, Cantidad, subtotal, creado_por)
         VALUES (?, ?, ?, ?, ?, ?)', [$folio, $orden, $producto, $cantidad, compra_decimal($precio * $cantidad), $autor]
    );
    $db->execute_query(
        'INSERT INTO historial_movimientos_inventario (ID_Movimiento, ID_Pieza, ID_TipoMovimiento, Cantidad, Fecha_Movimiento, Observaciones, creado_por)
         VALUES (?, ?, 3, ?, NOW(), ?, ?)',
        [$movimiento, $producto, $cantidad, "Servicio #$orden, consumo #$folio, almacén " . SERVICIO_ALMACEN, $autor]
    );
    return $folio;
}

function servicio_cambiar_estatus(mysqli $db, int $orden, int $estatus, int $autor): void {
    $fila = servicio_bloquear_orden($db, $orden);
    if ($db->execute_query('SELECT ID_EstatusServicio FROM estatus_servicio WHERE estatus_servicio.estatus = 1 AND ID_EstatusServicio = ? LOCK IN SHARE MODE',
        [$estatus])->num_rows !== 1) {
        throw new CompraException('Selecciona un estatus de servicio válido.');
    }
    if ((int) $fila['ID_EstatusServicio'] !== $estatus) {
        $db->execute_query('UPDATE ordenes_servicio SET ID_EstatusServicio = ?, modificado_por = ? WHERE ordenes_servicio.estatus = 1 AND ID_OrdenServicio = ?',
            [$estatus, $autor, $orden]);
    }
}

function servicio_ordenes(mysqli $db, ?int $cliente = null): array {
    $sql = 'SELECT o.ID_OrdenServicio, o.ID_EstatusServicio, o.Fecha_Recepcion, o.FechaEntrega_Estimada, o.FallaReportada,
                   o.Costo_Mano_Obra, e.ID_Equipo, e.NumeroSerie, e.RazonSocial_o_Nombre,
                   e.Nombre_Marca, e.Nombre_Modelo, e.anio_Lanzamiento, t.Descripcion AS servicio, s.Descripcion AS estatus
            FROM ordenes_servicio o INNER JOIN (' . equipos_consulta_adquiridos() . ') e ON e.ID_Equipo = o.ID_Equipo
            LEFT JOIN tipos_servicio_tecnico t ON t.estatus = 1 AND t.ID_TipoServicios = o.ID_TipoServicios
            LEFT JOIN estatus_servicio s ON s.estatus = 1 AND s.ID_EstatusServicio = o.ID_EstatusServicio
            WHERE o.estatus = 1';
    $parametros = [EQUIPOS_CATEGORIA, EQUIPOS_MARCA];
    if ($cliente !== null) {
        $sql .= ' AND e.ID_Cliente = ?';
        $parametros[] = $cliente;
    }
    return $db->execute_query($sql . ' ORDER BY o.ID_OrdenServicio DESC', $parametros)->fetch_all(MYSQLI_ASSOC);
}

function servicio_equipo_etiqueta(array $equipo): string {
    $maquina = trim(($equipo['Nombre_Marca'] ?? '') . ' ' . producto_modelo_etiqueta($equipo));
    return implode(' · ', array_filter(['Equipo #' . (int) $equipo['ID_Equipo'], $maquina, $equipo['NumeroSerie'] ?? ''],
        static fn(string $parte): bool => $parte !== ''));
}

function servicio_refacciones_sql(): string {
    return 'SELECT o.ID_OrdenServicio AS folio,e.ID_Equipo AS equipo,e.NumeroSerie AS serie,
                   c.RazonSocial_o_Nombre AS cliente,p.sku,p.nombre,r.Cantidad AS cantidad,r.subtotal,r.creado_por
            FROM refacciones_usadas_servicio r
            INNER JOIN ordenes_servicio o ON o.estatus = 1 AND o.ID_OrdenServicio = r.ID_OrdenServicio
            INNER JOIN equipos_cliente e ON e.estatus = 1 AND e.ID_Equipo = o.ID_Equipo
            INNER JOIN clientes c ON c.estatus = 1 AND c.ID_Cliente = e.ID_Cliente
            INNER JOIN productos p ON p.ID_Producto = r.ID_Pieza
            WHERE r.estatus = 1';
}

function servicio_refacciones_cliente(mysqli $db, int $cliente): array {
    $refacciones = [];
    foreach ($db->execute_query(
        servicio_refacciones_sql() . ' AND e.ID_Cliente = ? ORDER BY r.ID_UsoRefaccion', [$cliente]
    ) as $fila) {
        $refacciones[(int) $fila['folio']][] = $fila;
    }
    return $refacciones;
}

function servicio_asignaciones_sql(): string {
    return "SELECT o.ID_OrdenServicio AS orden,CONCAT_WS(' ',NULLIF(e.Nombres,''),NULLIF(e.App,''),NULLIF(e.Apm,'')) AS tecnico,
                   p.NombrePuesto AS puesto,a.FechaAsignacion AS fecha,a.HorasTrabajadas AS horas
            FROM tecnicos_asignados a
            INNER JOIN ordenes_servicio o ON o.estatus = 1 AND o.ID_OrdenServicio=a.ID_OrdenServicio
            INNER JOIN equipos_cliente q ON q.estatus = 1 AND q.ID_Equipo=o.ID_Equipo
            INNER JOIN empleados e ON e.estatus = 1 AND e.ID_Empleado=a.ID_Empleado
            LEFT JOIN puestos p ON p.estatus = 1 AND p.ID_Puesto=e.ID_Puesto
            WHERE a.estatus = 1";
}

function servicio_agrupar_tecnicos(array $filas): array {
    $asignaciones = [];
    foreach ($filas as $fila) {
        $asignaciones[(int) $fila['orden']][] = $fila;
    }
    return $asignaciones;
}

function servicio_tecnicos_cliente(mysqli $db, int $cliente): array {
    return servicio_agrupar_tecnicos($db->execute_query(
        servicio_asignaciones_sql() . ' AND q.ID_Cliente=? ORDER BY a.ID_Asignacion', [$cliente]
    )->fetch_all(MYSQLI_ASSOC));
}

function servicio_admin_datos(mysqli $db, int $orden): array {
    return [
        'hoy' => $db->query('SELECT CURRENT_DATE')->fetch_row()[0],
        'equipos' => equipos_adquiridos($db),
        'ordenes' => servicio_ordenes($db),
        'tipos' => $db->query('SELECT ID_TipoServicios,Descripcion FROM tipos_servicio_tecnico WHERE tipos_servicio_tecnico.estatus = 1 ORDER BY Descripcion')->fetch_all(MYSQLI_ASSOC),
        'estados' => $db->query('SELECT ID_EstatusServicio,Descripcion FROM estatus_servicio WHERE estatus_servicio.estatus = 1 ORDER BY ID_EstatusServicio')->fetch_all(MYSQLI_ASSOC),
        'tecnicos' => $db->query(servicio_tecnicos_sql() . ' ORDER BY tecnico,e.ID_Empleado')->fetch_all(MYSQLI_ASSOC),
        'stock' => $db->execute_query(
            'SELECT p.ID_Producto,p.nombre,p.sku,p.precio,i.Cantidad_Actual,(p.categoria=?) AS es_taller
             FROM inventario_fisico i JOIN productos p ON p.estatus = 1 AND p.ID_Producto=i.ID_Pieza
             JOIN almacenes a ON a.ID_Almacen=i.ID_Almacen AND a.estatus = 1
             WHERE i.estatus = 1 AND i.ID_Almacen=? AND i.Cantidad_Actual>0 AND p.precio IS NOT NULL
             ORDER BY es_taller DESC,p.nombre,p.ID_Producto', [PRODUCTOS_CATEGORIA_TALLER, SERVICIO_ALMACEN]
        )->fetch_all(MYSQLI_ASSOC),
        'usos' => $orden === 0 ? [] : $db->execute_query(
            'SELECT p.sku,p.nombre,r.Cantidad,r.subtotal FROM refacciones_usadas_servicio r JOIN productos p ON p.ID_Producto=r.ID_Pieza
             WHERE r.estatus = 1 AND r.ID_OrdenServicio=? ORDER BY r.ID_UsoRefaccion', [$orden]
        )->fetch_all(MYSQLI_ASSOC),
    ];
}
