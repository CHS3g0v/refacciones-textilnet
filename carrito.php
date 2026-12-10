<?php
require_once __DIR__ . '/includes/sesion.php';
require_once __DIR__ . '/includes/acceso_carrito.php';
carrito_exigir_cliente();

require_once __DIR__ . '/includes/compra.php';
$_SESSION['carrito_csrf'] ??= bin2hex(random_bytes(32));
$carrito_error = $_SESSION['carrito_error'] ?? '';
unset($_SESSION['carrito_error']);
if (!empty($_SESSION['carrito'])) {
    require_once __DIR__ . '/config/conexion.php';
    $ids = array_keys($_SESSION['carrito']);
    $marcadores = implode(', ', array_fill(0, count($ids), '?'));
    $activos = $conexion->execute_query(
        "SELECT ID_Producto FROM productos WHERE productos.estatus = 1 AND categoria <> ? AND ID_Producto IN ($marcadores)",
        [PRODUCTOS_CATEGORIA_TALLER, ...$ids]
    )->fetch_all(MYSQLI_ASSOC);
    $carrito_activo = array_intersect_key($_SESSION['carrito'], array_column($activos, 'ID_Producto', 'ID_Producto'));
    if (count($carrito_activo) < count($ids)) {
        $_SESSION['carrito'] = $carrito_activo;
        $carrito_error = 'Se retiraron del carrito los productos que ya no están disponibles.';
    }
}
include 'includes/header.php';
?>

<div class="contenedor-principal fondo-blanco" style="padding: 20px;">
    <h2 class="titulo-seccion" style="color: #0033a0; border-bottom: 2px solid #eee; padding-bottom: 10px; margin-bottom: 25px;">Tu Carrito de Compras</h2>

    <?php if ($carrito_error !== ''): ?>
        <p class="perfil-aviso perfil-error" role="alert"><?= htmlspecialchars($carrito_error, ENT_QUOTES | ENT_SUBSTITUTE, 'UTF-8') ?></p>
    <?php endif; ?>
    <form action="acciones_carrito.php?accion=actualizar" method="post" class="contenido-carrito" style="display: flex; justify-content: space-between; align-items: flex-start; gap: 30px;">
        <input type="hidden" name="csrf" value="<?= htmlspecialchars($_SESSION['carrito_csrf'], ENT_QUOTES | ENT_SUBSTITUTE, 'UTF-8') ?>">

        <table class="tabla-carrito" style="width: 65%; border-collapse: collapse;">
            <thead>
                <tr>
                    <th style="text-align: left; background-color: #f0f0f0; padding: 12px; border-bottom: 2px solid #ccc;">Producto</th>
                    <th style="background-color: #f0f0f0; padding: 12px; border-bottom: 2px solid #ccc; text-align: center;">Precio</th>
                    <th style="background-color: #f0f0f0; padding: 12px; border-bottom: 2px solid #ccc; text-align: center;">Cantidad</th>
                    <th style="background-color: #f0f0f0; padding: 12px; border-bottom: 2px solid #ccc; text-align: center;">Subtotal</th>
                    <th style="background-color: #f0f0f0; padding: 12px; border-bottom: 2px solid #ccc; text-align: center;">Acción</th>
                </tr>
            </thead>
            <tbody id="cuerpo-carrito">

                <?php
                if (isset($_SESSION['carrito']) && count($_SESSION['carrito']) > 0) {

                    foreach ($_SESSION['carrito'] as $ID_Producto => $item) {
                        ?>
                        <tr class="fila-producto" data-precio="<?= htmlspecialchars((string) $item['precio'], ENT_QUOTES | ENT_SUBSTITUTE, 'UTF-8') ?>">
                            <td style="padding: 15px 10px; border-bottom: 1px solid #eee; display: flex; align-items: center; gap: 15px;">
                                <img src="assets/img/<?= htmlspecialchars($item['imagen'], ENT_QUOTES | ENT_SUBSTITUTE, 'UTF-8') ?>" alt="<?= htmlspecialchars($item['nombre'], ENT_QUOTES | ENT_SUBSTITUTE, 'UTF-8') ?>" style="width: 80px; height: 80px; object-fit: contain; border: 1px solid #ddd; border-radius: 5px; background: white;">
                                <div>
                                    <strong style="color: #333;"><?= htmlspecialchars($item['nombre'], ENT_QUOTES | ENT_SUBSTITUTE, 'UTF-8') ?></strong>
                                    <br><small style="color: #666;">Ref: <?= htmlspecialchars($item['sku'] ?? '', ENT_QUOTES | ENT_SUBSTITUTE, 'UTF-8') ?></small>
                                </div>
                            </td>
                            <td style="padding: 15px 10px; border-bottom: 1px solid #eee; text-align: center;">$<?php echo number_format($item['precio'], 2); ?></td>
                            <td style="padding: 15px 10px; border-bottom: 1px solid #eee; text-align: center;">
                                <input type="number" class="input-cantidad" name="cantidad[<?= (int) $ID_Producto ?>]" value="<?= (int) $item['cantidad'] ?>" min="1" max="<?= COMPRA_CANTIDAD_MAXIMA ?>" required style="width: 60px; padding: 8px; text-align: center; border: 1px solid #ccc; border-radius: 4px;">
                            </td>
                            <td style="padding: 15px 10px; border-bottom: 1px solid #eee; text-align: center;"><strong class="precio-fila-texto">$<?php echo number_format($item['precio'] * $item['cantidad'], 2); ?></strong></td>
                            <td style="padding: 15px 10px; border-bottom: 1px solid #eee; text-align: center;">
                                <a href="acciones_carrito.php?accion=eliminar&amp;id=<?= (int) $ID_Producto ?>" title="Eliminar" style="background: none; border: none; color: #dc3545; font-size: 18px; cursor: pointer;"><i class="fa-solid fa-trash"></i></a>
                            </td>
                        </tr>
                        <?php
                    }
                } else {
                }
                ?>

            </tbody>
        </table>

        <div class="resumen-compra" style="width: 30%; background-color: #f9f9f9; padding: 25px; border-radius: 8px; border: 1px solid #ddd; box-shadow: 0 2px 5px rgba(0,0,0,0.05);">
            <h3 style="margin-top: 0; border-bottom: 1px solid #ccc; padding-bottom: 10px; margin-bottom: 20px; color: #333;">Resumen del Pedido</h3>

            <div style="display: flex; justify-content: space-between; margin-bottom: 15px; color: #555;">
                <span>Subtotal:</span>
                <span id="resumen-subtotal">$0.00</span>
            </div>
            <div style="display: flex; justify-content: space-between; margin-bottom: 15px; color: #555;">
                <span>IVA (16%):</span>
                <span id="resumen-iva">$0.00</span>
            </div>
            <div style="display: flex; justify-content: space-between; margin-bottom: 15px; color: #555;">
                <span>Envío estimado:</span>
                <span id="resumen-envio">$0.00</span>
            </div>

            <div style="display: flex; justify-content: space-between; margin-top: 15px; padding-top: 15px; border-top: 2px solid #ccc; font-size: 20px; font-weight: bold; color: #0033a0;">
                <span>Total:</span>
                <span id="resumen-total">$0.00 MXN</span>
            </div>

            <div id="alerta-envio-gratis" style="display: none; margin-top: 15px; font-size: 13px; color: #155724; background-color: #d4edda; padding: 10px; border-radius: 5px; border: 1px solid #c3e6cb;">
                <i class="fa-solid fa-truck-fast"></i> ¡Felicidades! Tienes envío gratis.
            </div>

            <div style="text-align: center; margin-top: 25px;">
                <button id="btn-proceder-pago" type="submit" class="btn-formulario" <?= empty($_SESSION['carrito']) ? 'disabled' : '' ?>>
                    Proceder al Pago
                </button>
                <br>
                <a href="index.php" style="display: inline-block; margin-top: 15px; color: #0033a0; text-decoration: none; font-size: 14px;">Seguir comprando</a>
            </div>
        </div>

    </form>
</div>

<script>
    const txtResumenSubtotal = document.getElementById('resumen-subtotal');
    const txtResumenIva = document.getElementById('resumen-iva');
    const txtResumenEnvio = document.getElementById('resumen-envio');
    const txtResumenTotal = document.getElementById('resumen-total');
    const alertaEnvioGratis = document.getElementById('alerta-envio-gratis');
    const btnProcederPago = document.getElementById('btn-proceder-pago');
    const cuerpoCarrito = document.getElementById('cuerpo-carrito');

    function calcularCarrito() {

        const filas = document.querySelectorAll('.fila-producto');
        let subtotalGlobal = 0;

        if (filas.length === 0) {
            cuerpoCarrito.innerHTML = '<tr><td colspan="5" style="text-align: center; padding: 40px; color: #666; font-size: 18px;">Tu carrito está vacío.</td></tr>';
            actualizarTextosDOM(0, 0, 0, 0);
            alertaEnvioGratis.style.display = 'none';
            btnProcederPago.style.backgroundColor = "#ccc";
            btnProcederPago.style.cursor = "not-allowed";
            btnProcederPago.disabled = true;
            return;
        }

        filas.forEach(fila => {
            const input = fila.querySelector('.input-cantidad');
            const txtSubtotalFila = fila.querySelector('.precio-fila-texto');
            const precioUnitario = Math.round(Number(fila.dataset.precio) * 100);
            const cantidad = input.validity.valid ? Number(input.value) : 0;

            const subtotalFila = precioUnitario * cantidad;
            txtSubtotalFila.innerText = dinero(subtotalFila);
            subtotalGlobal += subtotalFila;
        });

        const envioGratis = subtotalGlobal > <?= COMPRA_UMBRAL_ENVIO_GRATIS ?>;
        const costoEnvio = envioGratis ? 0 : <?= COMPRA_ENVIO ?>;
        const iva = Math.round(subtotalGlobal * <?= COMPRA_IVA ?> / 100);
        alertaEnvioGratis.style.display = envioGratis ? 'block' : 'none';
        actualizarTextosDOM(subtotalGlobal, iva, costoEnvio, subtotalGlobal + iva + costoEnvio);
    }

    function dinero(centavos) {
        return "$" + (centavos / 100).toFixed(2);
    }

    function actualizarTextosDOM(sub, iva, envio, total) {
        txtResumenSubtotal.innerText = dinero(sub);
        txtResumenIva.innerText = dinero(iva);
        txtResumenEnvio.innerText = dinero(envio);
        txtResumenTotal.innerText = dinero(total) + " MXN";
    }

    document.querySelectorAll('.input-cantidad').forEach(input => {
        input.addEventListener('input', calcularCarrito);
    });

    calcularCarrito();
</script>

</body>
</html>
