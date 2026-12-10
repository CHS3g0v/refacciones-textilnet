<?php

const ADMIN_COMPRAS_MONEDAS = [1 => 'MXN', 2 => 'USD', 3 => 'EUR'];
const ADMIN_COMPRAS_PENDIENTE = 4;
const ADMIN_COMPRAS_RECIBIDA = 8;
const ADMIN_COMPRAS_PAGADA = 5;
const ADMIN_COMPRAS_VENCIDA = 6;
const ADMIN_COMPRAS_MAX_CENTAVOS = 999999999999;

function admin_compras_centavos($valor): int {
    $importe = admin_texto($valor);
    if (!preg_match('/\A([0-9]{1,10})(?:\.([0-9]{1,2}))?\z/', $importe, $partes)) {
        throw new CompraException('Captura un importe válido con hasta dos decimales.');
    }
    return (int) $partes[1] * 100 + (int) str_pad($partes[2] ?? '', 2, '0');
}

function admin_compras_tarifa(mysqli $db, int $moneda): string {
    $fila = $db->execute_query(
        'SELECT t.Valor_Cambio FROM monedas m
         LEFT JOIN tipos_cambio t ON t.ID_Moneda = m.ID_Moneda AND t.estatus = 1 AND t.Fecha_Cambio <= CURRENT_DATE
         WHERE m.ID_Moneda = ? AND m.estatus = 1 ORDER BY t.Fecha_Cambio DESC LIMIT 1 LOCK IN SHARE MODE',
        [$moneda]
    )->fetch_assoc();
    if ($fila === null) {
        throw new CompraException('La moneda seleccionada ya no está activa.');
    }
    $valor = $fila['Valor_Cambio'] ?? ($moneda === 1 ? '1.0000' : null);
    if ($valor === null || (float) $valor <= 0 || ($moneda === 1 && (float) $valor !== 1.0)) {
        throw new CompraException('Registra un tipo de cambio vigente y válido para la moneda seleccionada.');
    }
    return $valor;
}

function admin_compras_emitir(mysqli $db, array $datos, int $autor): int {
    $proveedor = compra_entero($datos['proveedor'] ?? null);
    $moneda = compra_entero($datos['moneda'] ?? null);
    $captura = $datos['partidas'] ?? null;
    if (!isset(ADMIN_COMPRAS_MONEDAS[$moneda]) || $proveedor === 0 || !is_array($captura)
        || count($captura) < 1 || count($captura) > 100) {
        throw new CompraException('Elige un proveedor, una moneda y entre 1 y 100 partidas.');
    }
    $partidas = [];
    $total = 0;
    foreach ($captura as $fila) {
        $pieza = compra_entero($fila['pieza'] ?? null);
        $cantidad = compra_entero($fila['cantidad'] ?? null);
        $precio = admin_compras_centavos($fila['precio'] ?? null);
        if ($pieza === 0 || $cantidad === 0 || $precio === 0 || $precio > 9999999999 || isset($partidas[$pieza])) {
            throw new CompraException('Captura cantidades y precios positivos y agrega cada refacción una sola vez.');
        }
        if ($cantidad > intdiv(ADMIN_COMPRAS_MAX_CENTAVOS - $total, $precio)) {
            throw new CompraException('El total de la orden supera el límite permitido.');
        }
        $total += $cantidad * $precio;
        $partidas[$pieza] = [$cantidad, compra_decimal($precio)];
    }
    ksort($partidas, SORT_NUMERIC);

    $db->begin_transaction();
    try {
        $condicion = $db->execute_query(
            'SELECT c.Dias_Credito FROM proveedores p JOIN condiciones_pago c ON c.estatus = 1 AND c.ID_Condicion = p.ID_Condicion
             WHERE p.estatus = 1 AND p.ID_Proveedor = ? AND p.ID_EstatusEntidad = 1 LOCK IN SHARE MODE',
            [$proveedor]
        )->fetch_assoc();
        if ($condicion === null || $condicion['Dias_Credito'] === null || (int) $condicion['Dias_Credito'] < 0) {
            throw new CompraException('El proveedor debe estar activo y tener una condición de pago válida.');
        }
        $marcadores = implode(', ', array_fill(0, count($partidas), '?'));
        if ($db->execute_query("SELECT ID_Producto FROM productos WHERE productos.estatus = 1 AND ID_Producto IN ($marcadores) LOCK IN SHARE MODE",
            array_keys($partidas))->num_rows !== count($partidas)) {
            throw new CompraException('Una de las refacciones de la orden ya no existe.');
        }
        $tasa = admin_compras_tarifa($db, $moneda);
        $total_orden = compra_decimal($total);
        $cuenta = $db->execute_query(
            'SELECT ROUND(CAST(? AS DECIMAL(12,2)) * CAST(? AS DECIMAL(10,4)), 2) AS monto,
                    DATE_ADD(CURRENT_DATE, INTERVAL ? DAY) AS vence',
            [$total_orden, $tasa, (int) $condicion['Dias_Credito']]
        )->fetch_assoc();
        $monto = $cuenta['monto'];
        if ($cuenta['vence'] === null || admin_compras_centavos($monto) === 0) {
            throw new CompraException('El total convertido o el vencimiento queda fuera del intervalo permitido.');
        }

        $db->execute_query(
            'INSERT INTO ordenes_compra (ID_Proveedor, Fecha_Emision, ID_Moneda, ID_EstatusOC, Total_Orden, creado_por)
             VALUES (?, CURRENT_DATE, ?, ?, ?, ?)',
            [$proveedor, $moneda, ADMIN_COMPRAS_PENDIENTE, $total_orden, $autor]
        );
        $orden = (int) $db->insert_id;
        foreach ($partidas as $pieza => [$cantidad, $precio]) {
            $db->execute_query(
                'INSERT INTO detalle_orden_compra (ID_Orden, ID_Pieza, Cantidad_Solicitada, Precio_Unitario, creado_por)
                 VALUES (?, ?, ?, ?, ?)',
                [$orden, $pieza, $cantidad, $precio, $autor]
            );
        }
        $db->execute_query(
            'INSERT INTO cuentas_por_pagar (ID_Proveedor, ID_Orden, Monto_Total, Saldo_Pendiente, Fecha_Vencimiento, ID_EstatusFinanciero, creado_por)
             VALUES (?, ?, ?, ?, ?, ?, ?)',
            [$proveedor, $orden, $monto, $monto, $cuenta['vence'], ADMIN_COMPRAS_PENDIENTE, $autor]
        );
        $db->commit();
        return $orden;
    } catch (Throwable $e) {
        $db->rollback();
        throw $e;
    }
}

function admin_compras_recibir(mysqli $db, array $datos, int $autor): int {
    $orden = compra_entero($datos['orden'] ?? null);
    $almacen = compra_entero($datos['almacen'] ?? null);
    $remision = admin_texto($datos['remision'] ?? null);
    $captura = $datos['recepcion'] ?? null;
    if ($orden === 0 || $almacen === 0 || $remision === '' || mb_strlen($remision) > 50 || !is_array($captura)) {
        throw new CompraException('Elige una orden y un almacén y captura una remisión de hasta 50 caracteres.');
    }
    if (!inventario_bloquear_folios($db)) {
        throw new CompraException('El inventario está ocupado. Intenta registrar la recepción de nuevo.');
    }
    try {
        $db->begin_transaction();
        try {
            $estado = $db->execute_query('SELECT ID_EstatusOC FROM ordenes_compra WHERE ordenes_compra.estatus = 1 AND ID_Orden = ? FOR UPDATE',
                [$orden])->fetch_assoc();
            if ((int) ($estado['ID_EstatusOC'] ?? 0) !== ADMIN_COMPRAS_PENDIENTE
                || $db->execute_query('SELECT 1 FROM recepciones_mercancia WHERE recepciones_mercancia.estatus = 1 AND ID_Orden = ? LIMIT 1', [$orden])->num_rows !== 0) {
                throw new CompraException('La orden debe estar pendiente y disponible para recibir.');
            }
            if ($db->execute_query('SELECT 1 FROM almacenes WHERE almacenes.estatus = 1 AND ID_Almacen = ? LOCK IN SHARE MODE', [$almacen])->num_rows !== 1) {
                throw new CompraException('El almacén seleccionado ya no existe.');
            }
            $detalle = $db->execute_query(
                'SELECT ID_Pieza, Cantidad_Solicitada FROM detalle_orden_compra
                 WHERE detalle_orden_compra.estatus = 1 AND ID_Orden = ? ORDER BY ID_Pieza FOR UPDATE',
                [$orden]
            )->fetch_all(MYSQLI_ASSOC);
            if ($detalle === [] || count($captura) !== count($detalle)) {
                throw new CompraException('Captura las cantidades de cada partida de la orden.');
            }
            $lineas = [];
            foreach ($detalle as $fila) {
                $pieza = (int) $fila['ID_Pieza'];
                $datos_pieza = $captura[$pieza] ?? [];
                $solicitada = (int) $fila['Cantidad_Solicitada'];
                $opciones = ['options' => ['min_range' => 0, 'max_range' => $solicitada]];
                $recibida = filter_var($datos_pieza['recibida'] ?? null, FILTER_VALIDATE_INT, $opciones);
                $rechazada = filter_var($datos_pieza['rechazada'] ?? null, FILTER_VALIDATE_INT, $opciones);
                if ($solicitada <= 0 || $recibida === false || $rechazada === false || $recibida + $rechazada !== $solicitada) {
                    throw new CompraException('La cantidad recibida y la rechazada deben sumar lo solicitado en cada partida.');
                }
                $motivo = null;
                if ($rechazada > 0) {
                    $motivo = compra_entero($datos_pieza['motivo'] ?? null);
                    if ($motivo === 0 || $db->execute_query('SELECT 1 FROM motivos_rechazo WHERE motivos_rechazo.estatus = 1 AND ID_MotivoRechazo = ? LOCK IN SHARE MODE',
                        [$motivo])->num_rows !== 1) {
                        throw new CompraException('Elige un motivo de rechazo para cada partida con piezas rechazadas.');
                    }
                }
                $lineas[$pieza] = [$recibida, $rechazada, $motivo];
            }
            $db->execute_query(
                'INSERT INTO recepciones_mercancia (ID_Orden, Fecha_Recepcion, ID_Almacen, Numero_Remision_Proveedor, creado_por)
                 VALUES (?, NOW(), ?, ?, ?)',
                [$orden, $almacen, $remision, $autor]
            );
            $recepcion = (int) $db->insert_id;
            foreach ($lineas as $pieza => [$recibida, $rechazada, $motivo]) {
                $db->execute_query(
                    'INSERT INTO detalle_recepcion (ID_Recepcion, ID_Pieza, Cantidad_Recibida, Cantidad_Rechazada, ID_MotivoRechazo, creado_por)
                     VALUES (?, ?, ?, ?, ?, ?)',
                    [$recepcion, $pieza, $recibida, $rechazada, $motivo, $autor]
                );
                if ($recibida > 0) {
                    admin_sumar_entrada($db, $pieza, $almacen, $recibida,
                        "Orden #$orden, recepción #$recepcion, almacén $almacen. Remisión: $remision", $autor);
                }
            }
            $db->execute_query('UPDATE ordenes_compra SET ID_EstatusOC = ?, modificado_por = ? WHERE ordenes_compra.estatus = 1 AND ID_Orden = ?',
                [ADMIN_COMPRAS_RECIBIDA, $autor, $orden]);
            $db->commit();
            return $recepcion;
        } catch (Throwable $e) {
            $db->rollback();
            throw $e;
        }
    } finally {
        inventario_liberar_folios($db);
    }
}

function admin_compras_guardar_cambio(mysqli $db, array $datos, int $autor): void {
    $moneda = compra_entero($datos['moneda'] ?? null);
    $tasa = admin_texto($datos['valor_cambio'] ?? null);
    if (!isset(ADMIN_COMPRAS_MONEDAS[$moneda]) || !preg_match('/\A[0-9]{1,6}(?:\.[0-9]{1,4})?\z/', $tasa)
        || (float) $tasa <= 0 || ($moneda === 1 && (float) $tasa !== 1.0)) {
        throw new CompraException('Captura una tasa positiva con hasta cuatro decimales. Para MXN la tasa es 1.');
    }
    $bloqueo = 'refacciones_textilnet.admin.tipos_cambio';
    $adquirido = $db->execute_query('SELECT GET_LOCK(?, 5)', [$bloqueo])->fetch_row();
    if ((int) ($adquirido[0] ?? 0) !== 1) {
        throw new CompraException('El catálogo de tipos de cambio está ocupado.');
    }
    try {
        $db->begin_transaction();
        try {
            if ($db->execute_query('SELECT 1 FROM monedas WHERE ID_Moneda = ? AND estatus = 1 LOCK IN SHARE MODE', [$moneda])->num_rows !== 1) {
                throw new CompraException('La moneda seleccionada ya no está activa.');
            }
            $vigente = $db->execute_query(
                'SELECT ID_TipoCambio, estatus FROM tipos_cambio WHERE ID_Moneda = ? AND Fecha_Cambio = CURRENT_DATE FOR UPDATE',
                [$moneda]
            )->fetch_assoc();
            if ($vigente === null) {
                $ultimo = $db->query('SELECT ID_TipoCambio FROM tipos_cambio ORDER BY ID_TipoCambio DESC LIMIT 1 FOR UPDATE')->fetch_row();
                $id = (int) ($ultimo[0] ?? 0) + 1;
                if ($id > COMPRA_CANTIDAD_MAXIMA) {
                    throw new CompraException('El catálogo de tipos de cambio llegó a su límite de folios.');
                }
                $db->execute_query(
                    'INSERT INTO tipos_cambio (ID_TipoCambio, ID_Moneda, Valor_Cambio, Fecha_Cambio, creado_por)
                     VALUES (?, ?, ?, CURRENT_DATE, ?)',
                    [$id, $moneda, $tasa, $autor]
                );
            } elseif ((int) $vigente['estatus'] === 1) {
                $db->execute_query('UPDATE tipos_cambio SET Valor_Cambio = ?, modificado_por = ?
                    WHERE ID_TipoCambio = ? AND estatus = 1 AND NOT (Valor_Cambio <=> CAST(? AS DECIMAL(10,4)))',
                    [$tasa, $autor, $vigente['ID_TipoCambio'], $tasa]);
            } else {
                throw new CompraException('El tipo de cambio registrado para hoy está dado de baja.');
            }
            $db->commit();
        } catch (Throwable $e) {
            $db->rollback();
            throw $e;
        }
    } finally {
        $db->execute_query('SELECT RELEASE_LOCK(?)', [$bloqueo]);
    }
}

function admin_compras_pagar(mysqli $db, array $datos, int $autor): int {
    $cuenta = compra_entero($datos['cuenta'] ?? null);
    $metodo = compra_entero($datos['metodo'] ?? null);
    $monto = admin_compras_centavos($datos['monto'] ?? null);
    $referencia = admin_texto($datos['referencia'] ?? null);
    if ($cuenta === 0 || $metodo === 0 || $monto <= 0 || $referencia === '' || mb_strlen($referencia) > 100) {
        throw new CompraException('Elige una cuenta y un método, y captura un importe positivo y una referencia de hasta 100 caracteres.');
    }
    $db->begin_transaction();
    try {
        $fila = $db->execute_query('SELECT Saldo_Pendiente, ID_EstatusFinanciero FROM cuentas_por_pagar WHERE cuentas_por_pagar.estatus = 1 AND ID_CuentaPagar = ? FOR UPDATE',
            [$cuenta])->fetch_assoc();
        $estado = (int) ($fila['ID_EstatusFinanciero'] ?? 0);
        if ($fila === null || !in_array($estado, [ADMIN_COMPRAS_PENDIENTE, ADMIN_COMPRAS_VENCIDA], true)
            || $fila['Saldo_Pendiente'] === null) {
            throw new CompraException('La cuenta debe estar pendiente o vencida para registrar un pago.');
        }
        $saldo = admin_compras_centavos($fila['Saldo_Pendiente']);
        if ($monto > $saldo) {
            throw new CompraException('El importe del pago excede el saldo pendiente.');
        }
        if ($db->execute_query('SELECT 1 FROM metodos_pago WHERE metodos_pago.estatus = 1 AND ID_MetodoPago = ? LOCK IN SHARE MODE', [$metodo])->num_rows !== 1) {
            throw new CompraException('Elige un método de pago válido.');
        }
        if ($db->execute_query('SELECT 1 FROM pagos_proveedor WHERE ID_CuentaPagar = ? AND Referencia_Pago = ? LIMIT 1',
            [$cuenta, $referencia])->num_rows !== 0) {
            throw new CompraException('La referencia de pago ya está registrada en esta cuenta.');
        }
        $db->execute_query(
            'INSERT INTO pagos_proveedor (ID_CuentaPagar, Fecha_Pago, Monto_Pagado, ID_MetodoPago, Referencia_Pago, creado_por)
             VALUES (?, NOW(), ?, ?, ?, ?)',
            [$cuenta, compra_decimal($monto), $metodo, $referencia, $autor]
        );
        $pago = (int) $db->insert_id;
        $restante = $saldo - $monto;
        $db->execute_query('UPDATE cuentas_por_pagar SET Saldo_Pendiente = ?, ID_EstatusFinanciero = ?, modificado_por = ?
            WHERE cuentas_por_pagar.estatus = 1 AND ID_CuentaPagar = ?',
            [compra_decimal($restante), $restante === 0 ? ADMIN_COMPRAS_PAGADA : $estado, $autor, $cuenta]);
        $db->commit();
        return $pago;
    } catch (Throwable $e) {
        $db->rollback();
        throw $e;
    }
}

function admin_compras_datos(mysqli $db, int $orden, int $cuenta): array {
    $leer = static fn(string $sql): array => $db->query($sql)->fetch_all(MYSQLI_ASSOC);
    $ordenes = $leer('SELECT o.ID_Orden, o.Fecha_Emision, o.Total_Orden, o.ID_Moneda, o.ID_EstatusOC, p.Razon_Social,
        e.descripcion AS estatus, COUNT(r.ID_Recepcion) AS recepciones
        FROM ordenes_compra o LEFT JOIN proveedores p ON p.estatus = 1 AND p.ID_Proveedor = o.ID_Proveedor
        LEFT JOIN estatus_orden_compra e ON e.estatus = 1 AND e.ID_EstatusOC = o.ID_EstatusOC
        LEFT JOIN recepciones_mercancia r ON r.estatus = 1 AND r.ID_Orden = o.ID_Orden WHERE o.estatus = 1
        GROUP BY o.ID_Orden, o.Fecha_Emision, o.Total_Orden, o.ID_Moneda, o.ID_EstatusOC, p.Razon_Social, e.descripcion
        ORDER BY o.ID_Orden DESC');
    $pendientes = array_filter($ordenes, static fn($r) => (int) $r['ID_EstatusOC'] === ADMIN_COMPRAS_PENDIENTE && (int) $r['recepciones'] === 0);
    $recepcion = [];
    foreach ($pendientes as $fila) {
        if ((int) $fila['ID_Orden'] === $orden) {
            $recepcion = $db->execute_query(
                'SELECT d.ID_Pieza, d.Cantidad_Solicitada, p.sku, p.nombre FROM detalle_orden_compra d
                 JOIN productos p ON p.ID_Producto = d.ID_Pieza WHERE d.estatus = 1 AND d.ID_Orden = ? ORDER BY d.ID_Pieza',
                [$orden]
            )->fetch_all(MYSQLI_ASSOC);
            break;
        }
    }
    return [
        'hoy' => $db->query('SELECT CURRENT_DATE')->fetch_row()[0],
        'proveedores' => $leer('SELECT p.ID_Proveedor, p.Razon_Social, c.Descripcion, c.Dias_Credito FROM proveedores p
            JOIN condiciones_pago c ON c.estatus = 1 AND c.ID_Condicion = p.ID_Condicion
            WHERE p.estatus = 1 AND p.ID_EstatusEntidad = 1 AND c.Dias_Credito >= 0 ORDER BY p.Razon_Social, p.ID_Proveedor'),
        'monedas' => $leer('SELECT m.ID_Moneda, m.Nombre_Moneda, tc.Valor_Cambio, tc.Fecha_Cambio FROM monedas m
            LEFT JOIN tipos_cambio tc ON tc.estatus = 1 AND tc.ID_TipoCambio = (
                SELECT t.ID_TipoCambio FROM tipos_cambio t WHERE t.estatus = 1 AND t.ID_Moneda = m.ID_Moneda AND t.Fecha_Cambio <= CURRENT_DATE
                ORDER BY t.Fecha_Cambio DESC LIMIT 1)
            WHERE m.estatus = 1 AND m.ID_Moneda IN (1,2,3) ORDER BY m.ID_Moneda'),
        'productos' => $leer('SELECT ID_Producto,sku,nombre FROM productos WHERE productos.estatus = 1 ORDER BY nombre,ID_Producto'),
        'almacenes' => $leer('SELECT ID_Almacen,Nombre_Almacen FROM almacenes WHERE almacenes.estatus = 1 ORDER BY Nombre_Almacen,ID_Almacen'),
        'motivos' => $leer('SELECT ID_MotivoRechazo,Descripcion FROM motivos_rechazo WHERE motivos_rechazo.estatus = 1 ORDER BY Descripcion,ID_MotivoRechazo'),
        'metodos' => $leer('SELECT ID_MetodoPago,Descripcion FROM metodos_pago WHERE metodos_pago.estatus = 1 ORDER BY Descripcion,ID_MetodoPago'),
        'ordenes' => $ordenes, 'pendientes' => $pendientes, 'recepcion' => $recepcion,
        'cuentas' => $leer('SELECT c.ID_CuentaPagar,c.ID_Orden,c.Monto_Total,c.Saldo_Pendiente,c.Fecha_Vencimiento,c.ID_EstatusFinanciero,
            p.Razon_Social,e.descripcion AS estatus,o.ID_Moneda
            FROM cuentas_por_pagar c LEFT JOIN proveedores p ON p.estatus = 1 AND p.ID_Proveedor = c.ID_Proveedor
            LEFT JOIN estatus_financiero e ON e.estatus = 1 AND e.ID_EstatusFinanciero = c.ID_EstatusFinanciero
            LEFT JOIN ordenes_compra o ON o.estatus = 1 AND o.ID_Orden = c.ID_Orden WHERE c.estatus = 1 ORDER BY c.Fecha_Vencimiento,c.ID_CuentaPagar'),
        'pagos' => $cuenta === 0 ? [] : $db->execute_query(
            'SELECT p.ID_Pago,p.Fecha_Pago,p.Monto_Pagado,m.Descripcion,p.Referencia_Pago FROM pagos_proveedor p
             LEFT JOIN metodos_pago m ON m.estatus = 1 AND m.ID_MetodoPago = p.ID_MetodoPago WHERE p.estatus = 1 AND p.ID_CuentaPagar = ?
             ORDER BY p.Fecha_Pago DESC,p.ID_Pago DESC',
            [$cuenta]
        )->fetch_all(MYSQLI_ASSOC),
    ];
}
