<?php
require_once __DIR__ . '/includes/sesion.php';
if ((int) ($_SESSION['ID_Rol'] ?? 0) !== 1 || !isset($_SESSION['ID_Usuario'], $_SESSION['nombre'])) {
    header('Location: login.php');
    exit;
}

require_once __DIR__ . '/includes/admin_operaciones.php';

function admin_h($valor): string {
    return htmlspecialchars((string) $valor, ENT_QUOTES | ENT_SUBSTITUTE, 'UTF-8');
}

function admin_pedido_mxn($importe): ?string {
    return $importe === null ? null : '$' . number_format((float) $importe, 2) . ' MXN';
}

function admin_tabla(array $titulos, array $filas): void {
    if ($filas === []) {
        echo '<p>No hay registros.</p>';
        return;
    }
    ?>
    <div class="checkout-tabla-scroll">
        <table class="checkout-tabla admin-tabla">
            <thead><tr><?php foreach ($titulos as $titulo): ?><th scope="col"><?= admin_h($titulo) ?></th><?php endforeach; ?></tr></thead>
            <tbody>
            <?php foreach ($filas as $fila): ?>
                <tr><?php foreach ($fila as $valor): ?><td><?= $valor === null ? '—' : admin_h($valor) ?></td><?php endforeach; ?></tr>
            <?php endforeach; ?>
            </tbody>
        </table>
    </div>
    <?php
}

$pestanas = ['productos' => 'Productos', 'inventario' => 'Inventario', 'empleados' => 'Empleados', 'pedidos' => 'Pedidos',
    'compras' => 'Compras y Proveedores', 'servicio' => 'Servicio Técnico', 'auditoria' => 'Auditoría y Bitácora'];
$motores_lectura = ['mysql' => 'MariaDB (MySQL)', 'sqlsrv' => 'SQL Server'];
$pestana = admin_texto($_GET['tab'] ?? null);
if (!isset($pestanas[$pestana])) {
    $pestana = 'productos';
}
$solo_consultas_portables = $pestana === 'auditoria' && $_SERVER['REQUEST_METHOD'] !== 'POST';
$autor = (int) $_SESSION['ID_Usuario'];
$_SESSION['admin_csrf'] ??= bin2hex(random_bytes(32));
$csrf = $_SESSION['admin_csrf'];
$mensaje = $_SESSION['admin_mensaje'] ?? '';
$error = $_SESSION['admin_alerta_motor'] ?? '';
unset($_SESSION['admin_mensaje'], $_SESSION['admin_alerta_motor']);
$datos_listos = false;
$editar = compra_entero($_GET['editar'] ?? null);
$producto = null;
$vinculos = [];
$empleado_id = $pestana === 'empleados' && array_key_exists('editar', $_GET)
    ? admin_empleado_id($_GET['editar']) : null;
$orden_compra = compra_entero($_GET['orden'] ?? null);
$cuenta_compra = compra_entero($_GET['cuenta'] ?? null);
$orden_servicio = compra_entero($_GET['orden'] ?? null);

try {
    require_once __DIR__ . '/config/conexion.php';
    $sql_admin = 'SELECT u.ID_Usuario FROM usuarios u JOIN roles r ON r.ID_Rol = u.ID_Rol AND r.estatus = 1
                  WHERE u.ID_Usuario = ? AND u.ID_Rol = 1 AND u.estatus = 1';
    $administrador = $conexion === null ? consulta_portable($sql_admin, [$autor])
        : $conexion->execute_query($sql_admin, [$autor])->fetch_all(MYSQLI_ASSOC);
    if ($administrador === []) {
        header('Location: logout.php', true, 303);
        exit;
    }
    $cambio_motor = ($_POST['accion'] ?? '') === 'cambiar_motor';
    if ($_SERVER['REQUEST_METHOD'] === 'POST' && $pestana === 'pedidos' && !$cambio_motor) {
        http_response_code(405);
        header('Allow: GET, HEAD');
        $error = 'La pestaña Pedidos es de solo lectura.';
    } elseif ($_SERVER['REQUEST_METHOD'] === 'POST') {
        try {
            $token = $_POST['csrf'] ?? null;
            if (!is_string($token) || !hash_equals($csrf, $token)) {
                http_response_code(403);
                throw new CompraException('Recarga el panel antes de guardar cambios.');
            }
            if ($cambio_motor) {
                $nuevo_motor = $_POST['motor'] ?? null;
                if (!is_string($nuevo_motor) || !isset($motores_lectura[$nuevo_motor])) {
                    http_response_code(400);
                    throw new CompraException('Selecciona un motor de lectura válido.');
                }
                try {
                    if ($nuevo_motor === 'sqlsrv') {
                        sqlserver_verificar_baja_logica(sqlserver_conexion());
                    }
                    $_SESSION['motor_activo'] = $nuevo_motor;
                    $_SESSION['admin_mensaje'] = 'Motor de lectura cambiado en caliente a ' . $motores_lectura[$nuevo_motor] . '.';
                } catch (Throwable $e) {
                    error_log('No se pudo cambiar el motor de lectura: ' . $e->getMessage());
                    $_SESSION['motor_activo'] = 'mysql';
                    $_SESSION['admin_alerta_motor'] = 'SQL Server no está disponible o su copia requiere sincronización. Las lecturas continúan en MariaDB.';
                }
                header('Location: panel_admin.php?tab=' . $pestana, true, 303);
                exit;
            }
            if ($pestana === 'productos') {
                if (($_POST['accion'] ?? '') === 'eliminar_producto') {
                    admin_eliminar_producto($conexion, compra_entero($_POST['ID_Producto'] ?? $_POST[strtolower('ID_Producto')] ?? null), $autor);
                    $_SESSION['admin_mensaje'] = 'Producto dado de baja. Se conservó su historial.';
                    header('Location: panel_admin.php?tab=productos', true, 303);
                    exit;
                }
                $id = admin_guardar_producto($conexion, $_POST, $_FILES['imagen'] ?? [], $autor);
                $_SESSION['admin_mensaje'] = 'Producto guardado.';
                header('Location: panel_admin.php?tab=productos&editar=' . $id, true, 303);
                exit;
            }
            if ($pestana === 'inventario') {
                admin_entrada($conexion, compra_entero($_POST['producto'] ?? null), compra_entero($_POST['almacen'] ?? null),
                    compra_entero($_POST['cantidad'] ?? null), admin_texto($_POST['observaciones'] ?? null), $autor);
                $_SESSION['admin_mensaje'] = 'Entrada de mercancía registrada.';
                header('Location: panel_admin.php?tab=inventario', true, 303);
                exit;
            }
            if ($pestana === 'empleados') {
                $id = admin_guardar_empleado($conexion, $_POST, $empleado_id, $autor);
                $_SESSION['admin_mensaje'] = 'Empleado guardado.';
                header('Location: panel_admin.php?tab=empleados&editar=' . $id, true, 303);
                exit;
            }
            if ($pestana === 'compras') {
                $destino = 'panel_admin.php?tab=compras';
                switch ($_POST['accion'] ?? '') {
                    case 'emitir_orden':
                        $folio_captura = $_POST['folio_captura'] ?? null;
                        if (!is_string($folio_captura) || !isset($_SESSION['admin_folio_compra'])
                            || !hash_equals($_SESSION['admin_folio_compra'], $folio_captura)) {
                            throw new CompraException('Recarga el formulario para emitir una nueva orden.');
                        }
                        $id = admin_compras_emitir($conexion, $_POST, $autor);
                        unset($_SESSION['admin_folio_compra']);
                        $_SESSION['admin_mensaje'] = "Orden #$id emitida y cuenta por pagar registrada.";
                        $destino .= '&orden=' . $id . '#recepcion-compra';
                        break;
                    case 'recibir_orden':
                        $id = admin_compras_recibir($conexion, $_POST, $autor);
                        $_SESSION['admin_mensaje'] = "Recepción #$id registrada e inventario actualizado.";
                        $destino .= '#ordenes-compra';
                        break;
                    case 'guardar_tipo_cambio':
                        admin_compras_guardar_cambio($conexion, $_POST, $autor);
                        $_SESSION['admin_mensaje'] = 'Tipo de cambio del día guardado.';
                        $destino .= '#tipos-cambio';
                        break;
                    case 'pagar_proveedor':
                        $id = admin_compras_pagar($conexion, $_POST, $autor);
                        $_SESSION['admin_mensaje'] = "Pago #$id registrado.";
                        $destino .= '&cuenta=' . compra_entero($_POST['cuenta'] ?? null) . '#pagos-proveedor';
                        break;
                    default:
                        http_response_code(400);
                        throw new CompraException('Selecciona una operación de compras válida.');
                }
                header('Location: ' . $destino, true, 303);
                exit;
            }
            if ($pestana === 'servicio') {
                $folio = $_POST['folio_servicio'] ?? null;
                if (!is_string($folio) || !isset($_SESSION['admin_folio_servicio'])
                    || !hash_equals($_SESSION['admin_folio_servicio'], $folio)) {
                    throw new CompraException('Recarga el formulario de servicio antes de registrar otro cambio.');
                }
                $orden_servicio = compra_entero($_POST['orden'] ?? null);
                $accion_servicio = $_POST['accion'] ?? '';
                switch ($accion_servicio) {
                    case 'crear_servicio':
                        $orden_servicio = servicio_transaccion($conexion, static fn() => servicio_crear_orden(
                            $conexion, compra_entero($_POST['equipo'] ?? null), compra_entero($_POST['tipo_servicio'] ?? null),
                            admin_texto($_POST['entrega'] ?? null), admin_texto($_POST['falla'] ?? null),
                            admin_texto($_POST['mano_obra'] ?? null), $autor
                        ));
                        $confirmacion_servicio = "Orden de servicio #$orden_servicio creada.";
                        break;
                    case 'asignar_tecnico':
                        servicio_transaccion($conexion, static fn() => servicio_asignar_tecnico(
                            $conexion, $orden_servicio, compra_entero($_POST['tecnico'] ?? null),
                            admin_texto($_POST['horas'] ?? null), $autor
                        ), true);
                        $confirmacion_servicio = 'Asignación de técnico guardada.';
                        break;
                    case 'consumir_refaccion':
                        admin_servicio_consumir_refaccion($conexion, $orden_servicio, $_POST, $autor);
                        $confirmacion_servicio = 'Refacción descontada del almacén 1 y horas del técnico registradas.';
                        break;
                    case 'estatus_servicio':
                        servicio_transaccion($conexion, static fn() => servicio_cambiar_estatus(
                            $conexion, $orden_servicio, compra_entero($_POST['estatus_servicio'] ?? null), $autor
                        ));
                        $confirmacion_servicio = 'Estatus de servicio guardado.';
                        break;
                    default:
                        http_response_code(400);
                        throw new CompraException('Selecciona una operación de servicio válida.');
                }
                unset($_SESSION['admin_folio_servicio']);
                $_SESSION['admin_mensaje'] = $confirmacion_servicio;
                header('Location: panel_admin.php?tab=servicio&orden=' . $orden_servicio . '#orden-seleccionada', true, 303);
                exit;
            }
            http_response_code(405);
            $error = 'La auditoría y la bitácora son de solo lectura.';
        } catch (CompraException $e) {
            $error = $e->getMessage();
        } catch (mysqli_sql_exception $e) {
            $error = $e->getCode() === 1062 && $pestana === 'productos'
                ? 'El SKU ya está asociado a otro producto.'
                : 'No se pudo guardar el cambio. Revisa los datos e inténtalo de nuevo.';
            error_log('Error guardando desde administración: ' . $e->getMessage());
        }
    }

    if ($pestana === 'productos') {
        $productos = $conexion->query(
            "SELECT p.ID_Producto,p.sku,p.nombre,p.precio,p.categoria,
                    GROUP_CONCAT(DISTINCT COALESCE(NULLIF(TRIM(t.Descripcion),''),'Sin asignar') ORDER BY t.Descripcion SEPARATOR ', ') AS tipos
             FROM productos p
             LEFT JOIN compatibilidad_pieza_modelo c ON c.estatus = 1 AND c.ID_Pieza=p.ID_Producto
             LEFT JOIN modelos_maquina m ON m.estatus = 1 AND m.ID_ModeloMaquina=c.ID_ModeloMaquina
             LEFT JOIN tipos_maquinas t ON t.estatus = 1 AND t.ID_TipoMaquina=m.ID_TipoMaquina WHERE p.estatus = 1
             GROUP BY p.ID_Producto,p.sku,p.nombre,p.precio,p.categoria
             ORDER BY p.nombre,p.ID_Producto"
        )->fetch_all(MYSQLI_ASSOC);
        $vinculos_productos = producto_vinculos($conexion, array_column($productos, 'ID_Producto'));
        $categorias = $conexion->query("SELECT DISTINCT categoria FROM productos WHERE productos.estatus = 1 AND categoria <> '' ORDER BY categoria")->fetch_all(MYSQLI_ASSOC);
        $tipos_maquinas = $conexion->query(
            'SELECT ID_TipoMaquina,Descripcion FROM tipos_maquinas WHERE tipos_maquinas.estatus = 1 ORDER BY Descripcion,ID_TipoMaquina'
        )->fetch_all(MYSQLI_ASSOC);
        $modelos = $conexion->query(
            'SELECT b.Nombre_Marca,m.ID_ModeloMaquina,m.ID_TipoMaquina,m.Nombre_Modelo,m.anio_Lanzamiento
             FROM modelos_maquina m LEFT JOIN marcas_maquinas b ON b.estatus = 1 AND b.ID_MarcaMaquina=m.ID_MarcaMaquina WHERE m.estatus = 1
             ORDER BY b.Nombre_Marca,m.Nombre_Modelo,m.ID_ModeloMaquina'
        )->fetch_all(MYSQLI_ASSOC);
        $imagenes = admin_archivos_imagen();
        if ($editar > 0) {
            $producto = $conexion->execute_query(
                'SELECT ID_Producto, sku, nombre, precio, categoria, descripcion, imagen FROM productos WHERE productos.estatus = 1 AND ID_Producto = ?', [$editar]
            )->fetch_assoc();
            if ($producto === null) {
                $error = 'El producto seleccionado no existe.';
                $editar = 0;
            } else {
                $vinculos = $vinculos_productos[$editar] ?? [];
            }
        }
    } elseif ($pestana === 'inventario') {
        $productos = $conexion->query('SELECT ID_Producto, nombre FROM productos WHERE productos.estatus = 1 ORDER BY nombre')->fetch_all(MYSQLI_ASSOC);
        $almacenes = $conexion->query('SELECT ID_Almacen, Nombre_Almacen FROM almacenes WHERE almacenes.estatus = 1 ORDER BY Nombre_Almacen')->fetch_all(MYSQLI_ASSOC);
        $existencias = $conexion->query(
            'SELECT p.nombre, a.Nombre_Almacen, i.Cantidad_Actual, i.modificado_por, i.fecha_modificacion
             FROM inventario_fisico i JOIN productos p ON p.estatus = 1 AND p.ID_Producto = i.ID_Pieza
             JOIN almacenes a ON a.estatus = 1 AND a.ID_Almacen = i.ID_Almacen
             WHERE i.estatus = 1 ORDER BY p.nombre, a.Nombre_Almacen'
        )->fetch_all(MYSQLI_ASSOC);
    } elseif ($pestana === 'empleados') {
        $empleados = admin_listar_empleados($conexion);
        $catalogos_empleados = admin_catalogos_empleados($conexion);
        $empleado = $empleado_id === null ? null : (array_column($empleados, null, 'ID_Empleado')[$empleado_id] ?? null);
        if ($empleado_id !== null && $empleado === null && $error === '') {
            $error = 'El empleado seleccionado no existe.';
        }
        $datos_empleado = $empleado ?? [];
        if ($_SERVER['REQUEST_METHOD'] === 'POST' && $error !== '') {
            foreach (['Nombres', 'App', 'Apm', 'RFC', 'CURP', 'NSS', 'Fecha_Ingreso', 'ID_Puesto', 'ID_Turno', 'ID_EstatusEntidad'] as $campo) {
                $datos_empleado[$campo] = admin_texto($_POST[$campo] ?? null);
            }
        }
    } elseif ($pestana === 'compras') {
        $_SESSION['admin_folio_compra'] ??= bin2hex(random_bytes(32));
        $folio_compra = $_SESSION['admin_folio_compra'];
        $compras = admin_compras_datos($conexion, $orden_compra, $cuenta_compra);
    } elseif ($pestana === 'servicio') {
        $_SESSION['admin_folio_servicio'] ??= bin2hex(random_bytes(32));
        $folio_servicio = $_SESSION['admin_folio_servicio'];
        $servicio_admin = servicio_admin_datos($conexion, $orden_servicio);
        try {
            $tecnicos_servicio = admin_servicio_tecnicos();
        } catch (RuntimeException $e) {
            error_log('No se pudieron consultar los técnicos asignados: ' . $e->getMessage());
            $tecnicos_servicio = null;
        }
        try {
            $consumos_servicio = admin_servicio_refacciones();
        } catch (RuntimeException $e) {
            error_log('No se pudieron consultar las refacciones de servicio: ' . $e->getMessage());
            $consumos_servicio = null;
        }
    } elseif ($pestana === 'pedidos') {
        $estatus_pedidos = array_column(admin_estatus_pedidos($conexion), 'descripcion', 'ID_EstatusPedido');
        $filtros_pedidos = array_fill_keys(['folio', 'estatus', 'desde', 'hasta'], '');
        $pedidos = [];
        $pedido = null;
        try {
            foreach ($filtros_pedidos as $campo => &$valor) {
                $entrada = $_GET[$campo] ?? '';
                if (!is_string($entrada)) {
                    throw new CompraException('Revisa los filtros de pedidos.');
                }
                $valor = trim($entrada);
            }
            unset($valor);
            $pedidos = admin_listar_pedidos($conexion, $filtros_pedidos, $estatus_pedidos);
            if (array_key_exists('ver', $_GET)) {
                $folio = admin_pedido_id($_GET['ver']);
                if ($folio === 0) {
                    throw new CompraException('Selecciona un folio válido para ver el pedido.');
                }
                $pedido = admin_detalle_pedido($conexion, $folio);
                if ($pedido === null) {
                    throw new CompraException('El pedido seleccionado no existe.');
                }
            }
        } catch (CompraException $e) {
            if ($error === '') {
                $error = $e->getMessage();
            }
        }
        $url_pedidos = 'panel_admin.php?' . http_build_query(['tab' => 'pedidos'] + array_filter(
            $filtros_pedidos, static fn (string $valor): bool => $valor !== ''
        ));
    } else {
        $secciones_auditoria = [
            'Bitácora de acceso' => [
                ['ID', 'Usuario', 'Correo del intento', 'Resultado', 'IP', 'Fecha'],
                "t.ID_Bitacora, t.ID_Usuario, t.correo_intento,
                    CASE WHEN t.exito = 1 THEN 'Permitido' ELSE 'Denegado' END AS resultado, t.ip_origen, t.fecha_evento",
                'bitacora_acceso', 'ID_Bitacora',
            ],
            'Usuarios' => [['ID', 'Nombre'], 't.ID_Usuario, t.nombre', 'usuarios', 'ID_Usuario'],
            'Pedidos' => [['Pedido', 'Cliente'], 't.ID_Pedido, t.ID_Cliente', 'pedidos', 'ID_Pedido'],
            'Facturas' => [['Factura', 'Pedido', 'Cliente'], 't.ID_Factura, t.ID_Pedido, t.ID_Cliente', 'facturas', 'ID_Factura'],
        ];
        $auditoria = [];
        foreach ($secciones_auditoria as $titulo => [$columnas, $campos, $tabla, $orden]) {
            $auditoria[$titulo] = [
                array_merge($columnas, ['ID creador', 'Nombre del creador', 'Fecha de creación',
                    'ID modificador', 'Nombre del modificador', 'Fecha de modificación', 'Activo', 'ID de baja', 'Fecha de baja']),
                consulta_portable("SELECT $campos,
                    t.creado_por, creador.nombre AS nombre_creador, t.fecha_creacion,
                    t.modificado_por, modificador.nombre AS nombre_modificador, t.fecha_modificacion,
                    t.estatus, t.borrado_por, t.fecha_borrado
                    FROM $tabla t
                    LEFT JOIN usuarios creador ON creador.ID_Usuario = t.creado_por
                    LEFT JOIN usuarios modificador ON modificador.ID_Usuario = t.modificado_por
                    ORDER BY t.$orden DESC"),
            ];
        }
    }
    $datos_listos = true;
} catch (Throwable $e) {
    error_log('Error al cargar el panel: ' . $e->getMessage());
    $error = $pestana === 'auditoria' && ($motor_activo ?? '') === 'sqlsrv'
        ? 'No se pudo consultar SQL Server. Revisa la conexión, la extensión sqlsrv y la base sincronizada.'
        : 'No se pudo cargar el panel. Inténtalo de nuevo.';
}

require __DIR__ . '/includes/header.php';
?>

<main class="perfil admin-panel">
    <h1 class="titulo-formulario">Administración</h1>
    <nav class="admin-pestanas" aria-label="Secciones de administración">
        <?php foreach ($pestanas as $clave => $titulo): ?>
            <a href="panel_admin.php?tab=<?= $clave ?>" <?= $pestana === $clave ? 'aria-current="page"' : '' ?>><?= admin_h($titulo) ?></a>
        <?php endforeach; ?>
    </nav>
    <?php if (isset($motor_activo)): ?>
        <form class="admin-pestanas" method="post" action="panel_admin.php?tab=<?= admin_h($pestana) ?>"
              aria-label="Cambiar motor de lectura" style="align-items: center; margin-bottom: 0;">
            <input type="hidden" name="accion" value="cambiar_motor">
            <input type="hidden" name="csrf" value="<?= admin_h($csrf) ?>">
            <span>Motor de lectura</span>
            <?php foreach ($motores_lectura as $motor => $etiqueta): ?>
                <?php $activo = $motor === $motor_activo; ?>
                <button class="btn-formulario" type="submit" name="motor" value="<?= $motor ?>"
                        aria-pressed="<?= $activo ? 'true' : 'false' ?>"
                        style="width: auto; padding: 8px 12px; border: 1px solid #0033a0;
                               background: <?= $activo ? '#0033a0' : '#fff' ?>; color: <?= $activo ? '#fff' : '#0033a0' ?>;">
                    <?= admin_h($etiqueta) ?>
                </button>
            <?php endforeach; ?>
        </form>
        <p><small>Las lecturas portables usan el motor seleccionado. Las operaciones transaccionales se ejecutan en MariaDB.</small></p>
    <?php endif; ?>
    <?php if ($error !== ''): ?>
        <p class="perfil-aviso perfil-error" role="alert"><?= admin_h($error) ?></p>
    <?php elseif ($mensaje !== ''): ?>
        <p class="perfil-aviso" role="status"><?= admin_h($mensaje) ?></p>
    <?php endif; ?>

    <?php if ($datos_listos && $pestana === 'productos'): ?>
        <section class="tarjeta-formulario admin-seccion">
            <h2 class="titulo-formulario"><?= $producto === null ? 'Agregar producto' : 'Editar producto' ?></h2>
            <form method="post" action="panel_admin.php?tab=productos<?= $editar ? '&amp;editar=' . $editar : '' ?>" enctype="multipart/form-data" class="admin-formulario">
                <input type="hidden" name="csrf" value="<?= admin_h($csrf) ?>">
                <input type="hidden" name="id" value="<?= $editar ?: '' ?>">
                <div class="grupo-input"><label for="nombre">Nombre</label>
                    <input id="nombre" name="nombre" value="<?= admin_h($producto === null ? '' : producto_ficha($producto, $vinculos)['nombre_limpio']) ?>"
                        maxlength="150" required></div>
                <div class="grupo-input"><label for="sku">SKU (opcional)</label>
                    <input id="sku" name="sku" value="<?= admin_h($producto['sku'] ?? '') ?>" maxlength="50"></div>
                <div class="grupo-input"><label for="precio">Precio (MXN)</label>
                    <input id="precio" name="precio" type="number" min="0" max="99999999.99" step="0.01" value="<?= admin_h($producto['precio'] ?? '') ?>" required></div>
                <div class="grupo-input"><label for="categoria">Categoría</label>
                    <select id="categoria" name="categoria" required>
                        <option value="">Selecciona una categoría</option>
                        <?php foreach ($categorias as $fila): $categoria = $fila['categoria']; ?>
                            <option value="<?= admin_h($categoria) ?>" <?= ($producto['categoria'] ?? null) === $categoria ? 'selected' : '' ?>><?= admin_h($categoria) ?></option>
                        <?php endforeach; ?>
                    </select></div>
                <div class="grupo-input admin-ancho"><label for="descripcion">Descripción</label>
                    <textarea id="descripcion" name="descripcion" rows="3" required><?= admin_h($producto['descripcion'] ?? '') ?></textarea></div>
                <div class="grupo-input"><label for="imagen-existente">Imagen de la tienda</label>
                    <select id="imagen-existente" name="imagen_existente">
                        <option value=""><?= $producto === null ? 'Selecciona una imagen o sube una nueva' : 'Conservar imagen actual' ?></option>
                        <?php foreach ($imagenes as $imagen): ?>
                            <option value="<?= admin_h($imagen) ?>"><?= admin_h($imagen) ?></option>
                        <?php endforeach; ?>
                    </select></div>
                <div class="grupo-input"><label for="imagen">Subir imagen nueva (hasta 2 MB)</label>
                    <input id="imagen" name="imagen" type="file" accept="image/jpeg,image/png,image/webp,image/gif"></div>
                <?php require __DIR__ . '/includes/admin_compatibilidad_vista.php'; ?>

                <button class="btn-formulario admin-ancho" type="submit">Guardar producto</button>
                <?php if ($producto !== null): ?><a href="panel_admin.php?tab=productos" style="display: inline-block; margin-top: 15px; color:  #0033a0; text-decoration: none; font-size: 14px;">Agregar otro producto</a>
                    <?php endif; ?>
            </form>
        </section>
        <section class="tarjeta-formulario admin-seccion">
            <h2 class="titulo-formulario">Productos de la tienda</h2>
            <?php if ($productos === []): ?><p>No hay productos registrados.</p><?php else: ?>
                <div class="checkout-tabla-scroll">
                    <table class="checkout-tabla admin-tabla">
                        <thead><tr><th>Producto</th><th>SKU</th><th>Marca</th><th>Precio (MXN)</th><th>Categoría</th>
                            <th>Tipo de Máquina / Compatibilidad</th><th>Acción</th></tr></thead>
                        <tbody>
                        <?php foreach ($productos as $fila): ?>
                            <?php $ficha = producto_ficha($fila, $vinculos_productos[$fila['ID_Producto']] ?? []); ?>
                            <tr><td><?= admin_h($ficha['nombre_limpio']) ?></td><td><?= admin_h($fila['sku']) ?></td>
                                <td><?= admin_h($ficha['marca'] !== '' ? $ficha['marca'] : '—') ?></td>
                                <td><?= admin_h($fila['precio']) ?></td><td><?= admin_h($fila['categoria']) ?></td>
                                <td><?= admin_h($fila['tipos'] ?? 'Sin asignar') ?>
                                    <?php if ($ficha['modelos'] !== []): ?><br><small><?= admin_h(implode(', ', $ficha['modelos'])) ?></small><?php endif; ?>
                                </td>
                                <td>
                                    <div style="display: flex; align-items: center; flex-wrap: wrap; gap: 8px;">
                                        <a href="panel_admin.php?tab=productos&amp;editar=<?= (int) $fila['ID_Producto'] ?>"
                                            style="display: inline-block; color: #0033a0; text-decoration: none; font-size: 14px;">Editar</a>
                                        <form action="panel_admin.php?tab=productos" method="post"
                                            onsubmit="return confirm('¿Seguro que deseas eliminar este producto?');">
                                            <input type="hidden" name="csrf" value="<?= admin_h($csrf) ?>">
                                            <input type="hidden" name="accion" value="eliminar_producto">
                                            <input type="hidden" name="ID_Producto" value="<?= (int) $fila['ID_Producto'] ?>">
                                            <button class="btn-formulario" type="submit"
                                                style="width: auto; padding: 5px 9px; font-size: 13px; background-color: #b42318;">Eliminar</button>
                                        </form>
                                    </div>
                                </td>
                            </tr>
                        <?php endforeach; ?>
                        </tbody>
                    </table>
                </div>
            <?php endif; ?>
        </section>
    <?php elseif ($datos_listos && $pestana === 'inventario'): ?>
        <section class="tarjeta-formulario admin-seccion">
            <h2 class="titulo-formulario">Registrar entrada</h2>
            <form method="post" action="panel_admin.php?tab=inventario" class="admin-formulario">
                <input type="hidden" name="csrf" value="<?= admin_h($csrf) ?>">
                <div class="grupo-input"><label for="producto">Producto</label>
                    <select id="producto" name="producto" required><option value="">Selecciona un producto</option>
                        <?php foreach ($productos as $fila): ?>
                            <option value="<?= (int) $fila['ID_Producto'] ?>"><?= admin_h($fila['nombre']) ?></option>
                        <?php endforeach; ?></select></div>
                <div class="grupo-input"><label for="almacen">Almacén</label>
                    <select id="almacen" name="almacen" required><option value="">Selecciona un almacén</option>
                        <?php foreach ($almacenes as $fila): ?>
                            <option value="<?= (int) $fila['ID_Almacen'] ?>"><?= admin_h($fila['Nombre_Almacen']) ?></option>
                        <?php endforeach; ?></select></div>
                <div class="grupo-input"><label for="cantidad">Cantidad que ingresa</label>
                    <input id="cantidad" name="cantidad" type="number" min="1" max="<?= COMPRA_CANTIDAD_MAXIMA ?>" step="1" required></div>
                <div class="grupo-input"><label for="observaciones">Observaciones (opcional)</label>
                    <input id="observaciones" name="observaciones" maxlength="215"></div>
                <button class="btn-formulario admin-ancho" type="submit">Registrar entrada</button>
            </form>
        </section>
        <section class="tarjeta-formulario admin-seccion">
            <h2 class="titulo-formulario">Existencias por almacén</h2>
            <?php admin_tabla(['Producto', 'Almacén', 'Existencias', 'Modificado por', 'Fecha de modificación'], $existencias); ?>
        </section>
    <?php elseif ($datos_listos && $pestana === 'empleados'): ?>
        <?php if ($empleado_id === null || $empleado !== null): ?>
            <section class="tarjeta-formulario admin-seccion">
                <h2 class="titulo-formulario"><?= $empleado_id === null ? 'Agregar empleado' : 'Editar empleado' ?></h2>
                <form method="post" action="panel_admin.php?tab=empleados<?= $empleado_id === null ? '' : '&amp;editar=' . $empleado_id ?>" class="admin-formulario">
                    <input type="hidden" name="csrf" value="<?= admin_h($csrf) ?>">
                    <?php foreach ([
                        'Nombres' => ['Nombre(s)', 100, true],
                        'App' => ['Apellido paterno', 100, true],
                        'Apm' => ['Apellido materno (opcional)', 100, false],
                        'RFC' => ['RFC', 20, false],
                        'CURP' => ['CURP', 20, false],
                        'NSS' => ['NSS', 20, false],
                    ] as $campo => [$etiqueta, $longitud, $obligatorio]): ?>
                        <div class="grupo-input">
                            <label for="empleado-<?= $campo ?>"><?= admin_h($etiqueta) ?></label>
                            <input type="text" id="empleado-<?= $campo ?>" name="<?= $campo ?>" maxlength="<?= $longitud ?>"
                                value="<?= admin_h($datos_empleado[$campo] ?? '') ?>" <?= $obligatorio ? 'required' : '' ?>>
                        </div>
                    <?php endforeach; ?>
                    <div class="grupo-input">
                        <label for="empleado-Fecha_Ingreso">Fecha de ingreso</label>
                        <input type="date" id="empleado-Fecha_Ingreso" name="Fecha_Ingreso"
                            value="<?= admin_h($datos_empleado['Fecha_Ingreso'] ?? '') ?>">
                    </div>
                    <?php foreach (['ID_Puesto' => 'Puesto', 'ID_Turno' => 'Turno', 'ID_EstatusEntidad' => 'Estatus'] as $campo => $etiqueta): ?>
                        <div class="grupo-input">
                            <label for="empleado-<?= $campo ?>"><?= admin_h($etiqueta) ?></label>
                            <select id="empleado-<?= $campo ?>" name="<?= $campo ?>" required>
                                <option value="">Selecciona una opción</option>
                                <?php foreach ($catalogos_empleados[$campo] as $opcion): ?>
                                    <option value="<?= (int) $opcion['id'] ?>" <?= (string) ($datos_empleado[$campo] ?? '') === (string) $opcion['id'] ? 'selected' : '' ?>>
                                        <?= admin_h($opcion['etiqueta'] !== '' ? $opcion['etiqueta'] : $opcion['id']) ?>
                                    </option>
                                <?php endforeach; ?>
                            </select>
                        </div>
                    <?php endforeach; ?>
                    <button class="btn-formulario admin-ancho" type="submit">Guardar empleado</button>
                    <?php if ($empleado_id !== null): ?>
                        <a href="panel_admin.php?tab=empleados" style="display: inline-block; margin-top: 15px; color: #0033a0; text-decoration: none; font-size: 14px;">Agregar otro empleado</a>
                    <?php endif; ?>
                </form>
            </section>
        <?php else: ?>
            <p><a href="panel_admin.php?tab=empleados">Volver a empleados</a></p>
        <?php endif; ?>
        <section class="tarjeta-formulario admin-seccion">
            <h2 class="titulo-formulario">Empleados registrados</h2>
            <?php if ($empleados === []): ?>
                <p>No hay empleados registrados.</p>
            <?php else: ?>
                <div class="checkout-tabla-scroll">
                    <table class="checkout-tabla admin-tabla">
                        <thead>
                            <tr>
                                <th scope="col">ID</th><th scope="col">Nombre completo</th>
                                <th scope="col">RFC</th><th scope="col">CURP</th><th scope="col">NSS</th>
                                <th scope="col">Puesto y departamento</th><th scope="col">Turno</th>
                                <th scope="col">Fecha de ingreso</th><th scope="col">Estatus</th><th scope="col">Acción</th>
                            </tr>
                        </thead>
                        <tbody>
                            <?php foreach ($empleados as $fila): ?>
                                <tr>
                                    <td><?= (int) $fila['ID_Empleado'] ?></td>
                                    <?php foreach (['nombre_completo', 'RFC', 'CURP', 'NSS', 'puesto', 'turno', 'Fecha_Ingreso', 'estatus'] as $campo): ?>
                                        <td><?= admin_h($fila[$campo] === null || $fila[$campo] === '' ? '—' : $fila[$campo]) ?></td>
                                    <?php endforeach; ?>
                                    <td><a href="panel_admin.php?tab=empleados&amp;editar=<?= (int) $fila['ID_Empleado'] ?>"
                                        style="display: inline-block; margin-top: 15px; color: #0033a0; text-decoration: none; font-size: 14px;">Editar</a></td>
                                </tr>
                            <?php endforeach; ?>
                        </tbody>
                    </table>
                </div>
            <?php endif; ?>
        </section>
    <?php elseif ($datos_listos && $pestana === 'compras'): ?>
        <?php require __DIR__ . '/includes/admin_compras_vista.php'; ?>
    <?php elseif ($datos_listos && $pestana === 'servicio'): ?>
        <?php require __DIR__ . '/includes/admin_servicio_vista.php'; ?>
    <?php elseif ($datos_listos && $pestana === 'pedidos'): ?>
        <?php if ($pedido !== null): ?>
            <p><a class="btn-regresar" href="<?= admin_h($url_pedidos) ?>">Volver a pedidos</a></p>
            <section class="tarjeta-formulario admin-seccion">
                <h2 class="titulo-formulario">Resumen del pedido #<?= (int) $pedido['ID_Pedido'] ?></h2>
                <dl class="checkout-importes">
                    <?php foreach ([
                        'Fecha del pedido' => $pedido['fecha'],
                        'Cliente' => $pedido['cliente'],
                        'RFC' => $pedido['RFC'] ?: 'Sin RFC',
                        'Usuario que compró' => $pedido['comprador'] . ' (' . $pedido['correo'] . ')',
                        'Estatus' => $pedido['estatus'],
                        'Subtotal de productos' => admin_pedido_mxn($pedido['subtotal']),
                        'Total' => admin_pedido_mxn($pedido['total']),
                        'Creado por' => $pedido['creado_por'],
                        'Fecha de creación' => $pedido['fecha_creacion'],
                        'Modificado por' => $pedido['modificado_por'],
                        'Fecha de modificación' => $pedido['fecha_modificacion'],
                    ] as $etiqueta => $valor): ?>
                        <div><dt><?= admin_h($etiqueta) ?></dt><dd><?= admin_h($valor ?? '—') ?></dd></div>
                    <?php endforeach; ?>
                </dl>
            </section>
            <section class="tarjeta-formulario admin-seccion">
                <h2 class="titulo-formulario">Partidas compradas</h2>
                <?php admin_tabla(['SKU', 'Producto', 'Cantidad', 'Precio unitario', 'Subtotal'], array_map(
                    static fn (array $fila): array => [
                        $fila['sku'], producto_ficha($fila)['nombre_limpio'], $fila['cantidad'],
                        admin_pedido_mxn($fila['precio_unitario']), admin_pedido_mxn($fila['subtotal']),
                    ], $pedido['partidas']
                )); ?>
            </section>
            <section class="tarjeta-formulario admin-seccion">
                <h2 class="titulo-formulario">Seguimiento de envío</h2>
                <?php if ($pedido['guias'] === []): ?>
                    <p>Sin guía registrada.</p>
                <?php else: ?>
                    <?php foreach ($pedido['guias'] as $guia): ?>
                        <h3>Guía #<?= (int) $guia['ID_Guia'] ?></h3>
                        <dl class="checkout-importes">
                            <?php foreach ([
                                'Paquetería' => $guia['paqueteria'],
                                'Número de rastreo' => $guia['Numero_Rastreo'] ?: 'Pendiente',
                                'Estatus de envío' => $guia['estatus'],
                                'Costo de envío' => admin_pedido_mxn($guia['Costo_Envio']),
                                'Dirección de entrega' => $guia['direccion'] ?? 'Sin dirección registrada',
                                'Referencias de entrega' => $guia['Referencias'],
                                'Fecha de envío' => $guia['Fecha_Envio'],
                                'Entrega estimada' => $guia['FechaEntrega_Estimada'],
                            ] as $etiqueta => $valor): ?>
                                <div><dt><?= admin_h($etiqueta) ?></dt><dd><?= admin_h($valor ?? '—') ?></dd></div>
                            <?php endforeach; ?>
                        </dl>
                    <?php endforeach; ?>
                <?php endif; ?>
            </section>
            <section class="tarjeta-formulario admin-seccion">
                <h2 class="titulo-formulario">Facturación y pago</h2>
                <?php if ($pedido['ID_Factura'] === null): ?>
                    <p>Sin factura registrada.</p>
                <?php else: ?>
                    <dl class="checkout-importes">
                        <div><dt>Factura</dt><dd>Folio #<?= (int) $pedido['ID_Factura'] ?></dd></div>
                        <div><dt>Fecha de facturación</dt><dd><?= admin_h($pedido['Fecha_Facturacion'] ?? '—') ?></dd></div>
                        <div><dt>Subtotal de factura</dt><dd><?= admin_h(admin_pedido_mxn($pedido['subtotal_factura']) ?? '—') ?></dd></div>
                        <div><dt>Impuesto aplicado</dt><dd><?= admin_h($pedido['impuesto_factura'] ?? '—') ?></dd></div>
                        <div><dt>Total de la compra</dt><dd><?= admin_h(admin_pedido_mxn($pedido['total'])) ?></dd></div>
                        <div><dt>Estatus de factura</dt><dd><?= admin_h($pedido['estatus_factura'] ?? '—') ?></dd></div>
                    </dl>
                <?php endif; ?>
                <?php if ($pedido['pagos'] === []): ?>
                    <p>Sin pago registrado para este pedido.</p>
                <?php else: ?>
                    <?php admin_tabla(['Método de pago', 'Monto pagado', 'Fecha', 'Referencia', 'Tipo'], array_map(
                        static fn (array $pago): array => [
                            $pago['metodo'], admin_pedido_mxn($pago['Monto_Pagado']), $pago['FechaPago'], $pago['Comprobante'],
                            $pedido['ID_Factura'] === null || $pago['Comprobante'] === 'SIM-PED-' . $pedido['ID_Pedido']
                                ? 'Pago de demostración' : 'Pago registrado',
                        ], $pedido['pagos']
                    )); ?>
                <?php endif; ?>
            </section>
        <?php elseif (array_key_exists('ver', $_GET)): ?>
            <p><a class="btn-regresar" href="<?= admin_h($url_pedidos) ?>">Volver a pedidos</a></p>
        <?php endif; ?>

        <section class="tarjeta-formulario admin-seccion">
            <h2 class="titulo-formulario">Pedidos</h2>
            <form method="get" action="panel_admin.php" class="admin-formulario">
                <input type="hidden" name="tab" value="pedidos">
                <div class="grupo-input">
                    <label for="pedido-folio">Folio</label>
                    <input type="number" id="pedido-folio" name="folio" min="1" max="2147483647" step="1"
                        value="<?= admin_h($filtros_pedidos['folio']) ?>">
                </div>
                <div class="grupo-input">
                    <label for="pedido-estatus">Estatus</label>
                    <select id="pedido-estatus" name="estatus">
                        <option value="">Todos los estatus</option>
                        <?php foreach ($estatus_pedidos as $ID_EstatusEntidad => $descripcion): ?>
                            <option value="<?= (int) $ID_EstatusEntidad ?>" <?= $filtros_pedidos['estatus'] === (string) $ID_EstatusEntidad ? 'selected' : '' ?>>
                                <?= admin_h($descripcion) ?>
                            </option>
                        <?php endforeach; ?>
                    </select>
                </div>
                <div class="grupo-input">
                    <label for="pedido-desde">Desde</label>
                    <input type="date" id="pedido-desde" name="desde" value="<?= admin_h($filtros_pedidos['desde']) ?>">
                </div>
                <div class="grupo-input">
                    <label for="pedido-hasta">Hasta</label>
                    <input type="date" id="pedido-hasta" name="hasta" value="<?= admin_h($filtros_pedidos['hasta']) ?>">
                </div>
                <button class="btn-formulario" type="submit">Filtrar pedidos</button>
                <a class="btn-regresar" href="panel_admin.php?tab=pedidos">Limpiar filtros</a>
            </form>
        </section>
        <section class="tarjeta-formulario admin-seccion">
            <h2 class="titulo-formulario">Listado de pedidos</h2>
            <?php if ($pedidos === []): ?>
                <p>No hay pedidos para mostrar con estos filtros.</p>
            <?php else: ?>
                <div class="checkout-tabla-scroll">
                    <table class="checkout-tabla admin-tabla">
                        <thead>
                            <tr>
                                <th scope="col">Folio</th><th scope="col">Fecha</th><th scope="col">Cliente y cuenta</th>
                                <th scope="col">Artículos</th><th scope="col">Total</th><th scope="col">Estatus</th>
                                <th scope="col">Factura</th><th scope="col">Guía</th><th scope="col">Acción</th>
                            </tr>
                        </thead>
                        <tbody>
                            <?php foreach ($pedidos as $fila): ?>
                                <tr>
                                    <td>#<?= (int) $fila['ID_Pedido'] ?></td>
                                    <td><?= admin_h($fila['fecha'] ?? '—') ?></td>
                                    <td><?= admin_h($fila['cliente'] ?? '—') ?><br><small><?= admin_h($fila['correo']) ?></small></td>
                                    <td><?= (int) $fila['cantidad'] ?></td>
                                    <td><?= admin_h(admin_pedido_mxn($fila['total'])) ?></td>
                                    <td>
                                        <?php $color_estatus = match ($fila['estatus']) {
                                            'Pendiente' => ' background: #fff3cd; color: #664d03;',
                                            'Cancelado' => ' background: #f8d7da; color: #721c24;',
                                            default => '',
                                        }; ?>
                                        <span class="perfil-aviso" style="display: inline-block; padding: 4px 8px; margin: 0;<?= $color_estatus ?>"><?= admin_h($fila['estatus']) ?></span>
                                    </td>
                                    <td><?= $fila['ID_Factura'] === null ? 'Sin factura' : 'Folio #' . (int) $fila['ID_Factura'] ?></td>
                                    <td>
                                        <?= $fila['ID_Guia'] === null ? 'Sin guía' : 'Guía #' . (int) $fila['ID_Guia'] ?>
                                        <?php if ((int) $fila['total_guias'] > 1): ?>
                                            (+<?= (int) $fila['total_guias'] - 1 ?>)
                                        <?php endif; ?>
                                    </td>
                                    <td><a href="<?= admin_h($url_pedidos . '&ver=' . (int) $fila['ID_Pedido']) ?>"
                                        style="display: inline-block; color: #0033a0; text-decoration: none; font-size: 14px;">Ver detalle</a></td>
                                </tr>
                            <?php endforeach; ?>
                        </tbody>
                    </table>
                </div>
            <?php endif; ?>
        </section>
    <?php elseif ($datos_listos): ?>
        <?php foreach ($auditoria as $titulo => [$columnas, $filas]): ?>
            <section class="tarjeta-formulario admin-seccion">
                <h2 class="titulo-formulario"><?= admin_h($titulo) ?></h2>
                <?php admin_tabla($columnas, $filas); ?>
            </section>
        <?php endforeach; ?>
    <?php endif; ?>
</main>
</body>
</html>
