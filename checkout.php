<?php
require_once __DIR__ . '/includes/sesion.php';

if (!isset($_SESSION['ID_Usuario']) || (int) ($_SESSION['ID_Rol'] ?? 0) !== 2) {
    header('Location: login.php');
    exit;
}

require_once __DIR__ . '/includes/compra.php';

$ID_Usuario = (int) $_SESSION['ID_Usuario'];
$id_cliente = (int) ($_SESSION['ID_Cliente'] ?? 0);
$carrito = $_SESSION['carrito'] ?? [];
$comprobante = null;
if ($_SERVER['REQUEST_METHOD'] === 'GET' && ($_GET['confirmado'] ?? null) === '1') {
    $ultimo = $_SESSION['checkout_comprobante'] ?? null;
    if ($ultimo !== null && $ultimo['usuario'] === $ID_Usuario && $ultimo['cliente'] === $id_cliente) {
        $comprobante = $ultimo;
    }
}

if ($comprobante === null && $carrito === []) {
    header('Location: carrito.php');
    exit;
}

function checkout_h($valor): string {
    return htmlspecialchars((string) $valor, ENT_QUOTES | ENT_SUBSTITUTE, 'UTF-8');
}

function checkout_dinero(int $valor): string {
    return '$' . number_format($valor / 100, 2) . ' MXN';
}

function checkout_opciones(mysqli $conexion, int $cliente): array {
    $opciones = ['envio' => [], 'facturacion' => [], 'metodo' => [], 'paqueteria' => []];
    $direcciones = $conexion->execute_query(
        "SELECT d.tipo, d.id, d.CalleNumero, c.Nombre_Colonia, c.Codigo_Postal, m.Nombre_municipio, e.Nombre_Estado
         FROM (
             SELECT 'envio' AS tipo, ID_Direcciones_Envio AS id, CalleNumero, ID_Colonia
             FROM direcciones_envio WHERE direcciones_envio.estatus = 1 AND ID_Cliente = ?
             UNION ALL
             SELECT 'facturacion', ID_Direccion_Facturacion, CalleNumero, ID_Colonia
             FROM direcciones_facturacion WHERE direcciones_facturacion.estatus = 1 AND ID_Cliente = ?
         ) d
         LEFT JOIN colonias c ON c.estatus = 1 AND c.ID_Colonia = d.ID_Colonia
         LEFT JOIN municipios m ON m.estatus = 1 AND m.ID_Municipio = c.ID_Municipio
         LEFT JOIN estados e ON e.estatus = 1 AND e.ID_Estado = m.ID_Estado
         ORDER BY d.CalleNumero, d.id",
        [$cliente, $cliente]
    );
    foreach ($direcciones as $direccion) {
        $partes = array_filter([
            $direccion['CalleNumero'] ?: 'Dirección ' . $direccion['id'],
            $direccion['Nombre_Colonia'], $direccion['Nombre_municipio'], $direccion['Nombre_Estado'],
            $direccion['Codigo_Postal'] ? 'C.P. ' . $direccion['Codigo_Postal'] : null,
        ]);
        $opciones[$direccion['tipo']][(int) $direccion['id']] = implode(', ', $partes);
    }
    foreach ($conexion->query('SELECT ID_MetodoPago, Descripcion FROM metodos_pago WHERE metodos_pago.estatus = 1 ORDER BY Descripcion') as $metodo) {
        $opciones['metodo'][(int) $metodo['ID_MetodoPago']] = $metodo['Descripcion'];
    }
    foreach ($conexion->query('SELECT ID_Paqueteria, Nombre_Empresa FROM paqueterias WHERE paqueterias.estatus = 1 ORDER BY Nombre_Empresa') as $paqueteria) {
        $opciones['paqueteria'][(int) $paqueteria['ID_Paqueteria']] = $paqueteria['Nombre_Empresa'];
    }
    return $opciones;
}

$resumen = null;
$opciones = [];
$selecciones = [];
$error = '';
if ($comprobante === null) {
    $_SESSION['checkout_csrf'] ??= bin2hex(random_bytes(32));
    $csrf = $_SESSION['checkout_csrf'];

    try {
        require_once __DIR__ . '/config/conexion.php';
        if ($id_cliente <= 0 || !compra_cliente_activo($conexion, $ID_Usuario, $id_cliente) || !isset($_SESSION['nombre'])) {
            throw new CompraException('Tu cuenta necesita un perfil de cliente activo para comprar.');
        }
        if (!compra_perfil_listo($conexion, $id_cliente)) {
            $_SESSION['volver_a_checkout'] = true;
            $_SESSION['perfil_aviso_compra'] = true;
            header('Location: perfil.php', true, 303);
            exit;
        }
        unset($_SESSION['volver_a_checkout'], $_SESSION['perfil_aviso_compra']);
        $opciones = checkout_opciones($conexion, $id_cliente);
        $resumen = compra_resumen($conexion, $carrito);

        if ($opciones['metodo'] === [] || $opciones['paqueteria'] === []) {
            throw new CompraException('Faltan métodos de pago o paqueterías en el catálogo.');
        }

        if ($_SERVER['REQUEST_METHOD'] === 'POST') {
            $token = $_POST['csrf'] ?? null;
            if (!is_string($token) || !hash_equals($csrf, $token)) {
                http_response_code(403);
                throw new CompraException('El formulario ya no es válido. Carga de nuevo la página para continuar.');
            }
            foreach ($opciones as $campo => $valores) {
                $enviado = $_POST[$campo] ?? '';
                if ($campo === 'facturacion' && in_array($enviado, ['', '0', 0], true)) {
                    $selecciones[$campo] = null;
                    continue;
                }
                $selecciones[$campo] = compra_entero($enviado);
                if (!array_key_exists($selecciones[$campo], $valores)) {
                    throw new CompraException($campo === 'facturacion'
                        ? 'Elige una dirección de facturación de tu perfil o selecciona Sin domicilio fiscal.'
                        : 'Elige tu dirección de envío, una paquetería y un método de pago.');
                }
            }
            $huella = is_string($_POST['resumen'] ?? null) ? $_POST['resumen'] : '';
            $resultado = compra_registrar(
                $conexion, $carrito, $ID_Usuario, $id_cliente,
                $selecciones['envio'], $selecciones['facturacion'], $selecciones['metodo'], $selecciones['paqueteria'], $huella
            );
            $_SESSION['checkout_comprobante'] = $resultado + ['usuario' => $ID_Usuario, 'cliente' => $id_cliente];
            unset($_SESSION['carrito'], $_SESSION['checkout_csrf']);
            header('Location: checkout.php?confirmado=1', true, 303);
            exit;
        }
    } catch (CompraException $e) {
        $error = $e->getMessage();
    } catch (mysqli_sql_exception $e) {
        error_log('Error en checkout (MySQL ' . $e->getCode() . '): ' . $e->getMessage());
        $error = match ($e->getCode()) {
            1452 => 'Una dirección o un dato del catálogo dejó de estar disponible. Revisa las opciones y vuelve a intentarlo.',
            1205, 1213, 1062 => 'Otro cambio en el inventario interrumpió la compra. Intenta de nuevo.',
            2002, 2003, 2006, 2013 => 'Se interrumpió la conexión con MySQL. Revisa si se generó un pedido antes de confirmar otra vez.',
            default => 'MySQL no pudo guardar la compra. Consulta el registro de errores para conocer el detalle.',
        };
    } catch (Throwable $e) {
        error_log('Error inesperado en checkout: ' . $e->getMessage());
        $error = 'No se pudo completar la compra por un error interno. Vuelve a intentarlo.';
    }
}

require __DIR__ . '/includes/header.php';
?>

<main class="perfil checkout">
    <?php if ($comprobante !== null): ?>
        <section class="tarjeta-formulario checkout-comprobante">
            <h1 class="titulo-formulario">Comprobante de compra</h1>
            <h2 role="status">Compra confirmada</h2>
            <dl class="checkout-importes">
                <div><dt>Número de pedido</dt><dd><?= checkout_h($comprobante['pedido']) ?></dd></div>
                <div><dt>Folio de factura interna</dt><dd><?= checkout_h($comprobante['factura'] ?? 'Sin folio') ?></dd></div>
                <div><dt>Folio de seguimiento interno</dt><dd><?= checkout_h($comprobante['guia']) ?></dd></div>
                <div><dt>Total registrado</dt><dd><?= checkout_dinero($comprobante['total']) ?></dd></div>
            </dl>
            <p>La guía de envío está en preparación.</p>
            <a href="index.php">Seguir comprando</a>
        </section>
    <?php else: ?>
        <h1 class="titulo-formulario">Finalizar compra</h1>
        <?php if ($error !== ''): ?>
            <p class="perfil-aviso perfil-error" role="alert"><?= checkout_h($error) ?></p>
        <?php endif; ?>
        <?php if ($resumen !== null): ?>
            <div class="checkout-dos-columnas">
                <section class="tarjeta-formulario">
                    <h2 class="titulo-formulario">Resumen del pedido</h2>
                    <div class="checkout-tabla-scroll">
                        <table class="checkout-tabla">
                            <thead><tr><th>Producto</th><th>Cantidad</th><th>Precio unitario</th><th>Subtotal</th></tr></thead>
                            <tbody>
                            <?php foreach ($resumen['articulos'] as $articulo): ?>
                                <tr>
                                    <td><?= checkout_h($articulo['nombre']) ?></td>
                                    <td><?= $articulo['cantidad'] ?></td>
                                    <td><?= checkout_dinero($articulo['precio']) ?></td>
                                    <td><?= checkout_dinero($articulo['subtotal']) ?></td>
                                </tr>
                            <?php endforeach; ?>
                            </tbody>
                        </table>
                    </div>
                    <dl class="checkout-importes">
                        <div><dt>Subtotal</dt><dd><?= checkout_dinero($resumen['subtotal']) ?></dd></div>
                        <div><dt>IVA (16%)</dt><dd><?= checkout_dinero($resumen['iva']) ?></dd></div>
                        <div><dt>Envío</dt><dd><?= checkout_dinero($resumen['envio']) ?></dd></div>
                        <div class="checkout-total"><dt>Total</dt><dd><?= checkout_dinero($resumen['total']) ?></dd></div>
                    </dl>
                    <a href="carrito.php">Volver al carrito</a>
                </section>
                <?php if ($opciones['metodo'] !== [] && $opciones['paqueteria'] !== []): ?>
                    <section class="tarjeta-formulario">
                        <h2 class="titulo-formulario">Envío y pago</h2>
                        <form method="post" action="checkout.php">
                            <input name="csrf" type="hidden" value="<?= checkout_h($csrf) ?>">
                            <input name="resumen" type="hidden" value="<?= checkout_h($resumen['huella']) ?>">
                            <?php foreach ([
                                'envio' => 'Dirección de envío',
                                'facturacion' => 'Dirección de facturación (opcional)',
                                'paqueteria' => 'Paquetería',
                                'metodo' => 'Método de pago',
                            ] as $campo => $nombre_campo): ?>
                                <div class="grupo-input">
                                    <label for="checkout-<?= $campo ?>"><?= $nombre_campo ?></label>
                                    <select id="checkout-<?= $campo ?>" name="<?= $campo ?>"<?= $campo === 'facturacion' ? '' : ' required' ?>>
                                        <?php if ($campo === 'facturacion'): ?>
                                            <option value=""<?= !isset($selecciones[$campo]) ? ' selected' : '' ?>>Sin domicilio fiscal</option>
                                        <?php else: ?>
                                            <option value="">Selecciona una opción</option>
                                        <?php endif; ?>
                                        <?php foreach ($opciones[$campo] as $id => $descripcion): ?>
                                            <option value="<?= $id ?>" <?= ($selecciones[$campo] ?? null) === $id ? 'selected' : '' ?>><?= checkout_h($descripcion) ?></option>
                                        <?php endforeach; ?>
                                    </select>
                                </div>
                            <?php endforeach; ?>
                            <p>La compra genera un folio interno de factura. Para incluir tu domicilio fiscal, registra también tu RFC en Mi perfil.</p>
                            <p>Compra de demostración. Aquí no se realiza un cobro real.</p>
                            <button type="submit" class="btn-formulario">Confirmar compra</button>
                        </form>
                    </section>
                <?php endif; ?>
            </div>
        <?php else: ?>
            <a href="carrito.php">Volver al carrito</a>
        <?php endif; ?>
    <?php endif; ?>
</main>
</body>
</html>
