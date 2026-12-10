<?php

require_once __DIR__ . '/compra.php';
require_once __DIR__ . '/productos.php';
require_once __DIR__ . '/admin_compras.php';
require_once __DIR__ . '/servicio.php';

function admin_servicio_refacciones(): array {
    return consulta_portable(servicio_refacciones_sql() . ' ORDER BY o.ID_OrdenServicio DESC,r.ID_UsoRefaccion DESC');
}

function admin_servicio_tecnicos(): array {
    return servicio_agrupar_tecnicos(consulta_portable(servicio_asignaciones_sql() . ' ORDER BY a.ID_Asignacion'));
}

function admin_servicio_consumir_refaccion(mysqli $db, int $orden, array $datos, int $autor): void {
    $empleado = compra_entero($datos['ID_Empleado'] ?? null);
    $horas = $datos['HorasTrabajadas'] ?? '';
    if (!is_string($horas)) {
        throw new CompraException('Captura las horas trabajadas como un número.');
    }
    $horas = trim($horas);
    servicio_transaccion($db, static function () use ($db, $orden, $datos, $autor, $empleado, $horas): void {
        servicio_asignar_tecnico($db, $orden, $empleado, $horas === '' ? '1.50' : $horas, $autor, true);
        servicio_consumir_refaccion($db, $orden, compra_entero($datos['pieza'] ?? null),
            compra_entero($datos['cantidad'] ?? null), $autor);
    }, true);
}

function admin_texto($valor): string {
    return is_string($valor) && mb_check_encoding($valor, 'UTF-8') ? trim($valor) : '';
}

function admin_archivos_imagen(): array {
    $imagenes = [];
    foreach (scandir(__DIR__ . '/../assets/img') ?: [] as $nombre) {
        if (preg_match('/\.(?:jpe?g|png|webp|gif)$/iD', $nombre) && is_file(__DIR__ . '/../assets/img/' . $nombre)) {
            $imagenes[$nombre] = $nombre;
        }
    }
    return $imagenes;
}

function admin_subir_imagen(array $archivo): ?string {
    if (($archivo['error'] ?? UPLOAD_ERR_NO_FILE) === UPLOAD_ERR_NO_FILE) {
        return null;
    }
    if ($archivo['error'] !== UPLOAD_ERR_OK || $archivo['size'] > 2 * 1024 * 1024 || !is_uploaded_file($archivo['tmp_name'])) {
        throw new CompraException('Selecciona una imagen válida de hasta 2 MB.');
    }
    $medidas = @getimagesize($archivo['tmp_name']);
    $tipo = $medidas[2] ?? 0;
    $extension = [IMAGETYPE_JPEG => 'jpg', IMAGETYPE_PNG => 'png', IMAGETYPE_WEBP => 'webp', IMAGETYPE_GIF => 'gif'][$tipo] ?? null;
    if ($extension === null) {
        throw new CompraException('La imagen debe ser JPG, PNG, WebP o GIF.');
    }
    $nombre = 'producto-' . bin2hex(random_bytes(16)) . '.' . $extension;
    if (!move_uploaded_file($archivo['tmp_name'], __DIR__ . '/../assets/img/' . $nombre)) {
        throw new CompraException('No se pudo guardar la imagen en la carpeta de la tienda.');
    }
    return $nombre;
}

function admin_actualizar_anio_modelo(mysqli $db, int $modelo, int $anio, int $autor): void {
    $db->execute_query(
        'UPDATE modelos_maquina SET anio_Lanzamiento = ?, modificado_por = ?
         WHERE modelos_maquina.estatus = 1 AND ID_ModeloMaquina = ? AND NOT (anio_Lanzamiento <=> ?)',
        [$anio, $autor, $modelo, $anio]
    );
}

// Se llama dentro de la transacción y con el bloqueo del catálogo adquirido.
function admin_modelo_por_nombre(mysqli $db, string $marca, string $modelo, int $tipo, ?int $anio, int $autor): int {
    $id_marca = $db->execute_query(
        'SELECT ID_MarcaMaquina FROM marcas_maquinas WHERE marcas_maquinas.estatus = 1 AND TRIM(Nombre_Marca) = ? ORDER BY ID_MarcaMaquina LIMIT 1 FOR UPDATE',
        [$marca]
    )->fetch_row();
    if ($id_marca !== null) {
        $marca_id = (int) $id_marca[0];
    } else {
        $ultima = $db->query('SELECT ID_MarcaMaquina FROM marcas_maquinas ORDER BY ID_MarcaMaquina DESC LIMIT 1 FOR UPDATE')->fetch_row();
        $marca_id = (int) ($ultima[0] ?? 0) + 1;
        if ($marca_id > COMPRA_CANTIDAD_MAXIMA) {
            throw new CompraException('El catálogo de marcas llegó a su límite de folios.');
        }
        $db->execute_query('INSERT INTO marcas_maquinas (ID_MarcaMaquina, Nombre_Marca, creado_por) VALUES (?, ?, ?)', [$marca_id, $marca, $autor]);
    }

    $id_modelo = $db->execute_query(
        'SELECT ID_ModeloMaquina,ID_TipoMaquina FROM modelos_maquina WHERE modelos_maquina.estatus = 1 AND ID_MarcaMaquina = ? AND TRIM(Nombre_Modelo) = ?
         ORDER BY ID_ModeloMaquina LIMIT 1 FOR UPDATE',
        [$marca_id, $modelo]
    )->fetch_assoc();
    if ($id_modelo !== null) {
        $modelo_id = (int) $id_modelo['ID_ModeloMaquina'];
        if ($id_modelo['ID_TipoMaquina'] === null) {
            admin_clasificar_modelo($db, $modelo_id, $tipo, $autor);
        } elseif ((int) $id_modelo['ID_TipoMaquina'] !== $tipo) {
            throw new CompraException('Ese modelo de la marca ya está clasificado en otro tipo. Márcalo en la lista para vincularlo.');
        }
        if ($anio !== null) {
            admin_actualizar_anio_modelo($db, $modelo_id, $anio, $autor);
        }
        return $modelo_id;
    }

    $ultimo = $db->query('SELECT ID_ModeloMaquina FROM modelos_maquina ORDER BY ID_ModeloMaquina DESC LIMIT 1 FOR UPDATE')->fetch_row();
    $modelo_id = (int) ($ultimo[0] ?? 0) + 1;
    if ($modelo_id > COMPRA_CANTIDAD_MAXIMA) {
        throw new CompraException('El catálogo de modelos llegó a su límite de folios.');
    }
    $db->execute_query(
        'INSERT INTO modelos_maquina (ID_ModeloMaquina, ID_MarcaMaquina, ID_TipoMaquina, Nombre_Modelo, anio_Lanzamiento, creado_por)
         VALUES (?, ?, ?, ?, ?, ?)',
        [$modelo_id, $marca_id, $tipo, $modelo, $anio, $autor]
    );
    return $modelo_id;
}

function admin_clasificar_modelo(mysqli $db, int $modelo, int $tipo, int $autor): void {
    if ($tipo === 0) {
        throw new CompraException('Elige el tipo de máquina para clasificar los modelos sin tipo.');
    }
    $db->execute_query(
        'UPDATE modelos_maquina SET ID_TipoMaquina = ?, modificado_por = ?
         WHERE modelos_maquina.estatus = 1 AND ID_ModeloMaquina = ? AND ID_TipoMaquina IS NULL', [$tipo, $autor, $modelo]
    );
}

function admin_modelos_seleccionados(mysqli $db, array $ids, int $tipo, int $autor): array {
    if ($ids === []) {
        return [];
    }
    sort($ids, SORT_NUMERIC);
    $marcadores = implode(',', array_fill(0, count($ids), '?'));
    $filas = $db->execute_query(
        "SELECT ID_ModeloMaquina,ID_TipoMaquina,ID_MarcaMaquina FROM modelos_maquina
         WHERE modelos_maquina.estatus = 1 AND ID_ModeloMaquina IN ($marcadores) ORDER BY ID_ModeloMaquina FOR UPDATE", $ids
    )->fetch_all(MYSQLI_ASSOC);
    if (count($filas) !== count($ids)) {
        throw new CompraException('Uno de los modelos seleccionados ya no existe.');
    }
    foreach ($filas as $fila) {
        if ($fila['ID_TipoMaquina'] === null) {
            admin_clasificar_modelo($db, (int) $fila['ID_ModeloMaquina'], $tipo, $autor);
        }
    }
    return $filas;
}

function admin_sincronizar_compatibilidad(mysqli $db, int $producto, array $modelos, int $autor): void {
    $actuales = array_column($db->execute_query(
        'SELECT ID_ModeloMaquina, estatus FROM compatibilidad_pieza_modelo WHERE ID_Pieza = ? FOR UPDATE', [$producto]
    )->fetch_all(MYSQLI_ASSOC), 'estatus', 'ID_ModeloMaquina');
    foreach ($actuales as $modelo => $estatus) {
        $seleccionado = in_array($modelo, $modelos, true);
        if (!$seleccionado && (int) $estatus === 1) {
            $db->execute_query(
                'UPDATE compatibilidad_pieza_modelo SET estatus = 0, borrado_por = ?, fecha_borrado = NOW(), modificado_por = ?
                 WHERE ID_Pieza = ? AND ID_ModeloMaquina = ? AND estatus = 1', [$autor, $autor, $producto, $modelo]
            );
        } elseif ($seleccionado && (int) $estatus === 0) {
            $db->execute_query(
                'UPDATE compatibilidad_pieza_modelo SET estatus = 1, borrado_por = NULL, fecha_borrado = NULL, modificado_por = ?
                 WHERE ID_Pieza = ? AND ID_ModeloMaquina = ? AND estatus = 0', [$autor, $producto, $modelo]
            );
        }
    }
    foreach (array_diff($modelos, array_keys($actuales)) as $modelo) {
        $db->execute_query(
            'INSERT INTO compatibilidad_pieza_modelo (ID_Pieza,ID_ModeloMaquina,creado_por) VALUES (?,?,?)',
            [$producto, $modelo, $autor]
        );
    }
}

function admin_guardar_producto(mysqli $db, array $datos, array $archivo, int $autor): int {
    $id = compra_entero($datos['id'] ?? null);
    if ($id === 0 && ($datos['id'] ?? '') !== '') {
        throw new CompraException('El producto seleccionado no es válido.');
    }
    $ficha_nombre = producto_ficha(['nombre' => admin_texto($datos['nombre'] ?? null)]);
    $nombre = $ficha_nombre['nombre_limpio'];
    $sku = admin_texto($datos['sku'] ?? null);
    $precio = admin_texto($datos['precio'] ?? null);
    $descripcion = admin_texto($datos['descripcion'] ?? null);
    $categoria = admin_texto($datos['categoria'] ?? null);
    $tipo = compra_entero($datos['tipo_maquina'] ?? null);
    $captura = $datos['modelos'] ?? [];
    if (($datos['compatibilidad_enviada'] ?? '') !== '1' || !is_array($captura)) {
        throw new CompraException('Recarga el formulario y selecciona los modelos compatibles.');
    }
    $modelos = [];
    foreach ($captura as $valor) {
        $modelo = compra_entero($valor);
        if ($modelo === 0) {
            throw new CompraException('La selección de modelos contiene un valor inválido.');
        }
        $modelos[$modelo] = $modelo;
    }
    $modelos = array_values($modelos);
    $marca_nueva = admin_texto($datos['marca_nueva'] ?? null);
    $modelo_nuevo = admin_texto($datos['modelo_nuevo'] ?? null);
    $modelo_por_nombre = $marca_nueva !== '' || $modelo_nuevo !== '';
    $anio_capturado = admin_texto($datos['anio_lanzamiento'] ?? null);
    $anio = $anio_capturado === '' ? null : compra_entero($anio_capturado);
    $imagen = admin_texto($datos['imagen_existente'] ?? null);
    if ($nombre === '' || mb_strlen($nombre) > 150 || mb_strlen($sku) > 50 || $descripcion === '' || strlen($descripcion) > 65535) {
        throw new CompraException('Revisa el nombre, el SKU y la descripción del producto.');
    }
    if (!preg_match('/^\d{1,8}(?:\.\d{1,2})?$/D', $precio)) {
        throw new CompraException('Ingresa un precio válido con hasta dos decimales.');
    }
    if ($categoria === '' || $db->execute_query(
        'SELECT 1 FROM productos WHERE productos.estatus = 1 AND BINARY categoria = ? LIMIT 1', [$categoria]
    )->num_rows === 0) {
        throw new CompraException('Elige una categoría del catálogo.');
    }
    if ($modelo_por_nombre && ($marca_nueva === '' || $modelo_nuevo === '' || mb_strlen($marca_nueva) > 100 || mb_strlen($modelo_nuevo) > 100)) {
        throw new CompraException('Completa la marca y el modelo con hasta 100 caracteres cada uno.');
    }
    if ($modelos === [] && !$modelo_por_nombre) {
        throw new CompraException('Selecciona al menos un modelo compatible o registra uno nuevo.');
    }
    if ($modelo_por_nombre && $tipo === 0) {
        throw new CompraException('Elige el tipo de máquina para registrar el modelo rápido.');
    }
    if ($anio !== null && ($anio < 1900 || $anio > (int) date('Y') || (!$modelo_por_nombre && count($modelos) !== 1))) {
        throw new CompraException('Para guardar el año, captura un modelo rápido o marca un solo modelo y usa un año entre 1900 y el actual.');
    }
    if ($imagen !== '' && !isset(admin_archivos_imagen()[$imagen])) {
        throw new CompraException('La imagen elegida ya no está disponible.');
    }

    $imagen_subida = null;
    $transaccion = false;
    $bloqueo = 'refacciones_textilnet.admin.catalogo_maquinas';
    if ($modelo_por_nombre) {
        // Los nombres no tienen índice UNIQUE y las claves de los catálogos son manuales.
        $adquirido = $db->execute_query('SELECT GET_LOCK(?, 5)', [$bloqueo])->fetch_row();
        if ((int) ($adquirido[0] ?? 0) !== 1) {
            throw new CompraException('El catálogo de marcas y modelos está ocupado. Intenta guardar de nuevo.');
        }
    }
    try {
        $db->begin_transaction();
        $transaccion = true;
        $anterior = null;
        if ($id > 0) {
            $anterior = $db->execute_query('SELECT nombre, imagen FROM productos WHERE productos.estatus = 1 AND ID_Producto = ? FOR UPDATE', [$id])->fetch_assoc();
            if ($anterior === null) {
                throw new CompraException('Ese producto ya no existe.');
            }
        }
        if (($datos['tipo_maquina'] ?? '') !== '' && $db->execute_query(
            'SELECT 1 FROM tipos_maquinas WHERE tipos_maquinas.estatus = 1 AND ID_TipoMaquina = ? LOCK IN SHARE MODE', [$tipo]
        )->num_rows !== 1) {
            throw new CompraException('Elige un tipo de máquina válido del catálogo.');
        }
        $filas_modelo = admin_modelos_seleccionados($db, $modelos, $tipo, $autor);
        if ($modelo_por_nombre) {
            $modelos[] = admin_modelo_por_nombre($db, $marca_nueva, $modelo_nuevo, $tipo, $anio, $autor);
            $modelos = array_values(array_unique($modelos));
        } elseif ($anio !== null) {
            admin_actualizar_anio_modelo($db, $modelos[0], $anio, $autor);
        }

        $ficha_anterior = $anterior === null ? null : producto_ficha($anterior);
        $marca_anterior = $ficha_anterior['marca'] ?? '';
        $marca_capturada = $ficha_nombre['marca'];
        $nombre_guardado = $nombre;
        if (!$modelo_por_nombre && !array_filter(array_column($filas_modelo, 'ID_MarcaMaquina'))
            && ($marca_anterior !== '' || $marca_capturada !== '')) {
            if ($marca_anterior === '' || $nombre !== $ficha_anterior['nombre_limpio']
                || ($marca_capturada !== '' && $marca_capturada !== $marca_anterior)) {
                throw new CompraException('Vincula una marca y un modelo en los campos de compatibilidad para conservar la marca.');
            }
            // Conserva el dato antiguo al editar otros campos, hasta que la marca tenga un vínculo.
            $nombre_guardado = $anterior['nombre'];
        }

        $imagen_subida = admin_subir_imagen($archivo);
        $imagen_final = $imagen_subida ?? ($imagen !== '' ? $imagen : ($anterior['imagen'] ?? ''));
        if ($imagen_final === '' && $categoria !== PRODUCTOS_CATEGORIA_TALLER) {
            throw new CompraException('Selecciona o sube una imagen para el producto.');
        }
        $sku = $sku === '' ? null : $sku;
        if ($id > 0) {
            $db->execute_query(
                'UPDATE productos SET nombre = ?, sku = ?, precio = ?, descripcion = ?, categoria = ?, imagen = ?, modificado_por = ?
                 WHERE productos.estatus = 1 AND ID_Producto = ?',
                [$nombre_guardado, $sku, $precio, $descripcion, $categoria, $imagen_final, $autor, $id]
            );
        } else {
            $db->execute_query(
                'INSERT INTO productos (nombre, sku, precio, descripcion, categoria, imagen, creado_por) VALUES (?, ?, ?, ?, ?, ?, ?)',
                [$nombre_guardado, $sku, $precio, $descripcion, $categoria, $imagen_final, $autor]
            );
            $id = (int) $db->insert_id;
        }
        admin_sincronizar_compatibilidad($db, $id, $modelos, $autor);
        $db->commit();
        return $id;
    } catch (Throwable $e) {
        if ($transaccion) {
            $db->rollback();
        }
        if ($imagen_subida !== null) {
            unlink(__DIR__ . '/../assets/img/' . $imagen_subida);
        }
        throw $e;
    } finally {
        if ($modelo_por_nombre) {
            try {
                $db->execute_query('SELECT RELEASE_LOCK(?)', [$bloqueo]);
            } catch (mysqli_sql_exception $e) {
                error_log('No se pudo liberar el bloqueo del catálogo de máquinas: MySQL ' . $e->getCode());
            }
        }
    }
}

function admin_eliminar_producto(mysqli $db, int $ID_Producto, int $autor): void {
    if ($ID_Producto < 1) {
        throw new CompraException('Selecciona un producto válido para eliminar.');
    }
    $db->begin_transaction();
    try {
        $db->execute_query(
            'UPDATE productos SET estatus = 0, borrado_por = ?, fecha_borrado = NOW(), modificado_por = ?
             WHERE ID_Producto = ? AND estatus = 1', [$autor, $autor, $ID_Producto]
        );
        if ($db->affected_rows !== 1) {
            throw new CompraException('El producto seleccionado ya no está activo.');
        }
        $db->execute_query(
            'UPDATE compatibilidad_pieza_modelo SET estatus = 0, borrado_por = ?, fecha_borrado = NOW(), modificado_por = ?
             WHERE ID_Pieza = ? AND estatus = 1', [$autor, $autor, $ID_Producto]
        );
        $db->execute_query(
            'UPDATE inventario_fisico SET estatus = 0, borrado_por = ?, fecha_borrado = NOW(), modificado_por = ?
             WHERE ID_Pieza = ? AND estatus = 1', [$autor, $autor, $ID_Producto]
        );
        $db->commit();
    } catch (Throwable $e) {
        $db->rollback();
        throw $e;
    }
}

// Usar dentro de una transacción y con el bloqueo de folios de inventario adquirido.
function admin_sumar_entrada(mysqli $db, int $producto, int $almacen, int $cantidad, string $observaciones, int $autor): void {
    if ($db->execute_query('SELECT 1 FROM productos WHERE ID_Producto = ? AND estatus = 1 LOCK IN SHARE MODE', [$producto])->num_rows !== 1
        || $db->execute_query('SELECT 1 FROM almacenes WHERE ID_Almacen = ? AND estatus = 1 LOCK IN SHARE MODE', [$almacen])->num_rows !== 1) {
        throw new CompraException('El producto o el almacén ya no está activo.');
    }
    $fila = $db->execute_query(
        'SELECT ID_Inventario, Cantidad_Actual, estatus FROM inventario_fisico WHERE ID_Pieza = ? AND ID_Almacen = ? FOR UPDATE',
        [$producto, $almacen]
    )->fetch_assoc();
    if ($fila !== null && (int) $fila['estatus'] !== 1) {
        throw new CompraException('El inventario de ese producto en el almacén está dado de baja.');
    }
    $nuevo_total = (int) ($fila['Cantidad_Actual'] ?? 0) + $cantidad;
    if ($nuevo_total > COMPRA_CANTIDAD_MAXIMA) {
        throw new CompraException('La entrada supera el límite de existencias del almacén.');
    }

    if ($fila === null) {
        $ultimo = $db->query('SELECT ID_Inventario FROM inventario_fisico ORDER BY ID_Inventario DESC LIMIT 1 FOR UPDATE')->fetch_row();
        $id = (int) ($ultimo[0] ?? 0) + 1;
        if ($id > COMPRA_CANTIDAD_MAXIMA) {
            throw new CompraException('El inventario llegó a su límite de folios.');
        }
        $db->execute_query(
            'INSERT INTO inventario_fisico (ID_Inventario, ID_Pieza, ID_Almacen, Cantidad_Actual, creado_por)
             VALUES (?, ?, ?, ?, ?)', [$id, $producto, $almacen, $nuevo_total, $autor]
        );
    } else {
        $db->execute_query('UPDATE inventario_fisico SET Cantidad_Actual = ?, modificado_por = ? WHERE inventario_fisico.estatus = 1 AND ID_Inventario = ?',
            [$nuevo_total, $autor, $fila['ID_Inventario']]);
    }
    $ultimo = $db->query(
        'SELECT ID_Movimiento FROM historial_movimientos_inventario ORDER BY ID_Movimiento DESC LIMIT 1 FOR UPDATE'
    )->fetch_row();
    $movimiento = (int) ($ultimo[0] ?? 0) + 1;
    if ($movimiento > COMPRA_CANTIDAD_MAXIMA) {
        throw new CompraException('El historial llegó a su límite de folios.');
    }
    $db->execute_query(
        'INSERT INTO historial_movimientos_inventario (ID_Movimiento, ID_Pieza, ID_TipoMovimiento, Cantidad, Fecha_Movimiento, Observaciones, creado_por)
         VALUES (?, ?, 1, ?, NOW(), ?, ?)', [$movimiento, $producto, $cantidad, $observaciones, $autor]
    );
}

function admin_entrada(mysqli $db, int $producto, int $almacen, int $cantidad, string $notas, int $autor): void {
    if ($producto === 0 || $almacen === 0 || $cantidad === 0) {
        throw new CompraException('Elige un producto y un almacén, e ingresa una cantidad entera positiva.');
    }
    $observaciones = 'Entrada en almacén ' . $almacen . ($notas === '' ? '' : '. ' . $notas);
    if (mb_strlen($observaciones) > 255) {
        throw new CompraException('Reduce la longitud de las observaciones.');
    }
    if (!inventario_bloquear_folios($db)) {
        throw new CompraException('El inventario está ocupado. Intenta registrar la entrada de nuevo.');
    }
    try {
        $db->begin_transaction();
        try {
            admin_sumar_entrada($db, $producto, $almacen, $cantidad, $observaciones, $autor);
            $db->commit();
        } catch (Throwable $e) {
            $db->rollback();
            throw $e;
        }
    } finally {
        inventario_liberar_folios($db);
    }
}


function admin_empleado_id($valor): int {
    return filter_var($valor, FILTER_VALIDATE_INT, [
        'options' => ['min_range' => 1, 'max_range' => 2147483647],
    ]) ?: 0;
}

function admin_catalogos_empleados(mysqli $db): array {
    return [
        'ID_Puesto' => $db->query(
            "SELECT p.ID_Puesto AS id, CONCAT_WS(' — ', p.NombrePuesto, d.Nombre_Departamento) AS etiqueta
             FROM puestos p LEFT JOIN departamentos d ON d.estatus = 1 AND d.ID_Departamento = p.ID_Departamento WHERE p.estatus = 1
             ORDER BY p.NombrePuesto, d.Nombre_Departamento, p.ID_Puesto"
        )->fetch_all(MYSQLI_ASSOC),
        'ID_Turno' => $db->query(
            "SELECT ID_Turno AS id, CONCAT_WS(' · ', Descripcion,
                 NULLIF(CONCAT_WS(' - ', Hora_Entrada, Hora_Salida), '')) AS etiqueta
             FROM turnos WHERE turnos.estatus = 1 ORDER BY Hora_Entrada, ID_Turno"
        )->fetch_all(MYSQLI_ASSOC),
        'ID_EstatusEntidad' => $db->query(
            'SELECT ID_EstatusEntidad AS id, descripcion AS etiqueta
             FROM estatus_entidad WHERE estatus_entidad.estatus = 1 ORDER BY ID_EstatusEntidad'
        )->fetch_all(MYSQLI_ASSOC),
    ];
}

function admin_listar_empleados(mysqli $db): array {
    return $db->query(
        "SELECT e.ID_Empleado, e.Nombres, e.App, e.Apm, e.RFC, e.CURP, e.NSS, e.Fecha_Ingreso,
                e.ID_Puesto, e.ID_Turno, e.ID_EstatusEntidad,
                CONCAT_WS(' ', e.Nombres, e.App, e.Apm) AS nombre_completo,
                CONCAT_WS(' — ', p.NombrePuesto, d.Nombre_Departamento) AS puesto,
                CONCAT_WS(' · ', t.Descripcion,
                    NULLIF(CONCAT_WS(' - ', t.Hora_Entrada, t.Hora_Salida), '')) AS turno,
                s.descripcion AS estatus
         FROM empleados e
         LEFT JOIN puestos p ON p.estatus = 1 AND p.ID_Puesto = e.ID_Puesto
         LEFT JOIN departamentos d ON d.estatus = 1 AND d.ID_Departamento = p.ID_Departamento
         LEFT JOIN turnos t ON t.estatus = 1 AND t.ID_Turno = e.ID_Turno
         LEFT JOIN estatus_entidad s ON s.estatus = 1 AND s.ID_EstatusEntidad = e.ID_EstatusEntidad WHERE e.estatus = 1
         ORDER BY e.ID_Empleado ASC"
    )->fetch_all(MYSQLI_ASSOC);
}

function admin_guardar_empleado(mysqli $db, array $datos, ?int $id, int $autor): int {
    if ($id === 0) {
        throw new CompraException('Selecciona un empleado válido para editar.');
    }
    $nombres = admin_texto($datos['Nombres'] ?? null);
    $app = admin_texto($datos['App'] ?? null);
    $apm = admin_texto($datos['Apm'] ?? null);
    $rfc = admin_texto($datos['RFC'] ?? null);
    $curp = admin_texto($datos['CURP'] ?? null);
    $nss = admin_texto($datos['NSS'] ?? null);
    $fecha = admin_texto($datos['Fecha_Ingreso'] ?? null);

    if ($nombres === '' || $app === '') {
        throw new CompraException('Captura los nombres y el apellido paterno.');
    }
    if (max(mb_strlen($nombres), mb_strlen($app), mb_strlen($apm)) > 100 ||
        max(mb_strlen($rfc), mb_strlen($curp), mb_strlen($nss)) > 20) {
        throw new CompraException('Revisa la longitud de los nombres, apellidos y datos de identificación.');
    }
    if ($fecha !== '') {
        $fecha_valida = DateTimeImmutable::createFromFormat('!Y-m-d', $fecha);
        if (!$fecha_valida || $fecha_valida->format('Y-m-d') !== $fecha || $fecha < '1000-01-01' || strlen($fecha) !== 10) {
            throw new CompraException('Captura una fecha de ingreso válida.');
        }
    }

    $puesto = admin_empleado_id($datos['ID_Puesto'] ?? null);
    $turno = admin_empleado_id($datos['ID_Turno'] ?? null);
    $estatus = admin_empleado_id($datos['ID_EstatusEntidad'] ?? null);
    if (!$puesto || !$turno || !$estatus || !$db->execute_query(
        'SELECT 1 FROM puestos p CROSS JOIN turnos t CROSS JOIN estatus_entidad e
         WHERE p.estatus = 1 AND t.estatus = 1 AND e.estatus = 1
           AND p.ID_Puesto = ? AND t.ID_Turno = ? AND e.ID_EstatusEntidad = ?',
        [$puesto, $turno, $estatus]
    )->fetch_row()) {
        throw new CompraException('Selecciona un puesto, turno y estatus válidos.');
    }

    $valores = [$nombres, $app, $apm === '' ? null : $apm, $rfc === '' ? null : $rfc,
        $curp === '' ? null : $curp, $nss === '' ? null : $nss, $puesto, $turno, $estatus,
        $fecha === '' ? null : $fecha, $autor];
    if ($id === null) {
        $insertar = $db->prepare(
            'INSERT INTO empleados (Nombres, App, Apm, RFC, CURP, NSS, ID_Puesto, ID_Turno, ID_EstatusEntidad, Fecha_Ingreso, creado_por)
             VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)'
        );
        $insertar->bind_param('ssssssiiisi', ...$valores);
        $insertar->execute();
        return $db->insert_id;
    }

    $actualizar = $db->prepare(
        'UPDATE empleados SET Nombres = ?, App = ?, Apm = ?, RFC = ?, CURP = ?, NSS = ?,
         ID_Puesto = ?, ID_Turno = ?, ID_EstatusEntidad = ?, Fecha_Ingreso = ?, modificado_por = ? WHERE empleados.estatus = 1 AND ID_Empleado = ?'
    );
    $valores[] = $id;
    $actualizar->bind_param('ssssssiiisii', ...$valores);
    $actualizar->execute();
    if ($actualizar->affected_rows === 0 && !$db->execute_query(
        'SELECT 1 FROM empleados WHERE empleados.estatus = 1 AND ID_Empleado = ?', [$id]
    )->fetch_row()) {
        throw new CompraException('El empleado seleccionado no existe.');
    }
    return $id;
}


function admin_estatus_pedidos(mysqli $db): array {
    return $db->execute_query(
        'SELECT ID_EstatusPedido, descripcion FROM estatus_pedidos WHERE estatus_pedidos.estatus = 1 ORDER BY ID_EstatusPedido'
    )->fetch_all(MYSQLI_ASSOC);
}

function admin_pedido_id($valor): int {
    return filter_var($valor, FILTER_VALIDATE_INT, [
        'options' => ['min_range' => 1, 'max_range' => 2147483647],
    ]) ?: 0;
}

function admin_listar_pedidos(mysqli $db, array $filtros, array $estatus): array {
    $condiciones = [];
    $parametros = [];
    foreach (['folio' => 'p.ID_Pedido', 'estatus' => 'p.ID_EstatusPedido'] as $campo => $columna) {
        if ($filtros[$campo] === '') {
            continue;
        }
        $id = admin_pedido_id($filtros[$campo]);
        if ($id === 0 || ($campo === 'estatus' && !isset($estatus[$id]))) {
            throw new CompraException($campo === 'folio' ? 'Captura un folio válido.' : 'Selecciona un estatus válido.');
        }
        $condiciones[] = $columna . ' = ?';
        $parametros[] = $id;
    }

    foreach (['desde' => '00:00:00', 'hasta' => '23:59:59'] as $campo => $hora) {
        $fecha = $filtros[$campo];
        if ($fecha === '') {
            continue;
        }
        if (!preg_match('/^([0-9]{4})-([0-9]{2})-([0-9]{2})$/D', $fecha, $partes) ||
            (int) $partes[1] < 1000 || !checkdate((int) $partes[2], (int) $partes[3], (int) $partes[1])) {
            throw new CompraException('Captura fechas válidas para el filtro.');
        }
        $condiciones[] = $campo === 'desde' ? 'p.fecha >= ?' : 'p.fecha <= ?';
        $parametros[] = $fecha . ' ' . $hora;
    }
    if ($filtros['desde'] !== '' && $filtros['hasta'] !== '' && $filtros['desde'] > $filtros['hasta']) {
        throw new CompraException('La fecha inicial debe ser anterior o igual a la fecha final.');
    }

    $sql = 'SELECT p.ID_Pedido, p.fecha, c.RazonSocial_o_Nombre AS cliente, u.correo, p.cantidad, p.total,
                   ep.descripcion AS estatus, f.ID_Factura, g.ID_Guia, g.total_guias
            FROM pedidos p
            INNER JOIN clientes c ON c.estatus = 1 AND c.ID_Cliente = p.ID_Cliente
            INNER JOIN usuarios u ON u.estatus = 1 AND u.ID_Usuario = p.ID_Usuario AND u.ID_Cliente = p.ID_Cliente
            INNER JOIN estatus_pedidos ep ON ep.estatus = 1 AND ep.ID_EstatusPedido = p.ID_EstatusPedido
            LEFT JOIN facturas f ON f.estatus = 1 AND f.ID_Pedido = p.ID_Pedido AND f.ID_Cliente = p.ID_Cliente
            LEFT JOIN (
                SELECT ID_Pedido, ID_Cliente, MIN(ID_Guia) AS ID_Guia, COUNT(*) AS total_guias
                FROM guias_envio WHERE guias_envio.estatus = 1 AND ID_Pedido IS NOT NULL GROUP BY ID_Pedido, ID_Cliente
            ) g ON g.ID_Pedido = p.ID_Pedido AND g.ID_Cliente = p.ID_Cliente
            WHERE p.estatus = 1';
    if ($condiciones !== []) {
        $sql .= ' AND ' . implode(' AND ', $condiciones);
    }
    return $db->execute_query($sql . ' ORDER BY p.ID_Pedido DESC', $parametros)->fetch_all(MYSQLI_ASSOC);
}

function admin_detalle_pedido(mysqli $db, int $id): ?array {
    $pedido = $db->execute_query(
        'SELECT p.ID_Pedido, p.fecha, c.RazonSocial_o_Nombre AS cliente, c.RFC,
                u.nombre AS comprador, u.correo, ep.descripcion AS estatus, p.subtotal, p.total,
                p.creado_por, p.fecha_creacion, p.modificado_por, p.fecha_modificacion,
                f.ID_Factura, f.Fecha_Facturacion, f.SubTotal AS subtotal_factura, ef.descripcion AS estatus_factura,
                i.Nombre_Impuesto AS impuesto_factura
         FROM pedidos p
         INNER JOIN clientes c ON c.estatus = 1 AND c.ID_Cliente = p.ID_Cliente
         INNER JOIN usuarios u ON u.estatus = 1 AND u.ID_Usuario = p.ID_Usuario AND u.ID_Cliente = p.ID_Cliente
         INNER JOIN estatus_pedidos ep ON ep.estatus = 1 AND ep.ID_EstatusPedido = p.ID_EstatusPedido
         LEFT JOIN facturas f ON f.estatus = 1 AND f.ID_Pedido = p.ID_Pedido AND f.ID_Cliente = p.ID_Cliente
         LEFT JOIN impuestos i ON i.estatus = 1 AND i.ID_Impuesto = f.ID_Impuesto
         LEFT JOIN estatus_financiero ef ON ef.estatus = 1 AND ef.ID_EstatusFinanciero = f.ID_EstatusFinanciero
         WHERE p.estatus = 1 AND p.ID_Pedido = ?',
        [$id]
    )->fetch_assoc();
    if ($pedido === null) {
        return null;
    }

    $pedido['partidas'] = $db->execute_query(
        'SELECT pr.sku, pr.nombre, d.cantidad, d.precio_unitario, d.subtotal
         FROM detalle_pedidos d INNER JOIN productos pr ON pr.ID_Producto = d.ID_Producto
         WHERE d.estatus = 1 AND d.ID_Pedido = ? ORDER BY d.ID_Detalle',
        [$id]
    )->fetch_all(MYSQLI_ASSOC);
    $pedido['guias'] = $db->execute_query(
        "SELECT g.ID_Guia, pa.Nombre_Empresa AS paqueteria, g.Numero_Rastreo,
                ee.Descripcion AS estatus, g.Costo_Envio, g.Fecha_Envio, g.FechaEntrega_Estimada,
                NULLIF(CONCAT_WS(', ', NULLIF(d.CalleNumero, ''), NULLIF(cl.Nombre_Colonia, ''),
                    CONCAT('C.P. ', NULLIF(cl.Codigo_Postal, '')), m.Nombre_municipio,
                    es.Nombre_Estado, pais.Nombre_Pais), '') AS direccion,
                d.Referencias
         FROM pedidos p
         INNER JOIN guias_envio g ON g.estatus = 1 AND g.ID_Pedido = p.ID_Pedido AND g.ID_Cliente = p.ID_Cliente
         LEFT JOIN paqueterias pa ON pa.estatus = 1 AND pa.ID_Paqueteria = g.ID_Paqueteria
         LEFT JOIN estatus_envio ee ON ee.estatus = 1 AND ee.ID_EstatusEnvio = g.ID_EstatusEnvio
         LEFT JOIN direcciones_envio d ON d.ID_Direcciones_Envio = g.ID_Direcciones_Envio AND d.ID_Cliente = g.ID_Cliente
         LEFT JOIN colonias cl ON cl.estatus = 1 AND cl.ID_Colonia = d.ID_Colonia
         LEFT JOIN municipios m ON m.estatus = 1 AND m.ID_Municipio = cl.ID_Municipio
         LEFT JOIN estados es ON es.estatus = 1 AND es.ID_Estado = m.ID_Estado
         LEFT JOIN paises pais ON pais.estatus = 1 AND pais.ID_Pais = es.ID_Pais
         WHERE p.estatus = 1 AND p.ID_Pedido = ? ORDER BY g.ID_Guia",
        [$id]
    )->fetch_all(MYSQLI_ASSOC);
    if ($pedido['ID_Factura'] !== null) {
        $pedido['pagos'] = $db->execute_query(
            'SELECT mp.Descripcion AS metodo, pg.Monto_Pagado, pg.FechaPago, pg.Comprobante
             FROM pagos_cliente pg LEFT JOIN metodos_pago mp ON mp.estatus = 1 AND mp.ID_MetodoPago = pg.ID_MetodoPago
             WHERE pg.estatus = 1 AND pg.ID_Factura = ? ORDER BY pg.FechaPago, pg.ID_Pago',
            [$pedido['ID_Factura']]
        )->fetch_all(MYSQLI_ASSOC);
    } else {
        $pedido['pagos'] = $db->execute_query(
            "SELECT mp.Descripcion AS metodo, pg.Monto_Pagado, pg.FechaPago, pg.Comprobante
             FROM pedidos p
             INNER JOIN pagos_cliente pg ON pg.estatus = 1 AND pg.Comprobante = CONCAT('SIM-PED-', p.ID_Pedido) AND pg.ID_Factura IS NULL
             LEFT JOIN metodos_pago mp ON mp.estatus = 1 AND mp.ID_MetodoPago = pg.ID_MetodoPago
             WHERE p.estatus = 1 AND p.ID_Pedido = ? ORDER BY pg.FechaPago, pg.ID_Pago",
            [$id]
        )->fetch_all(MYSQLI_ASSOC);
    }
    return $pedido;
}
