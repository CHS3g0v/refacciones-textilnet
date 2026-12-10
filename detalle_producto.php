<?php
require_once __DIR__ . '/config/conexion.php';
require_once __DIR__ . '/includes/productos.php';

$ID_Producto = filter_var($_GET['id'] ?? null, FILTER_VALIDATE_INT);
$producto = $ID_Producto > 0
    ? $conexion->execute_query(
        'SELECT ID_Producto, nombre, sku, precio, categoria, descripcion, imagen FROM productos WHERE productos.estatus = 1 AND ID_Producto = ? AND categoria <> ?',
        [$ID_Producto, PRODUCTOS_CATEGORIA_TALLER]
    )->fetch_assoc()
    : null;
if ($producto === null) {
    http_response_code(404);
} else {
    $vinculos = producto_vinculos($conexion, [$ID_Producto]);
    $ficha = producto_ficha($producto, $vinculos[$ID_Producto] ?? []);
}
include 'includes/header.php';
?>

<div class="contenedor-principal fondo-blanco">

    <a href="index.php" class="btn-regresar">
        <i class="fa-solid fa-arrow-left"></i> Volver al Catálogo
    </a>

    <?php if ($producto === null): ?>
        <p>Producto no encontrado.</p>
    <?php else: ?>
        <div class="detalle-producto-container">

            <div class="detalle-imagen-caja">
                <img src="assets/img/<?= rawurlencode($producto['imagen']) ?>" alt="<?= producto_h($ficha['nombre_limpio']) ?>" style="width: 400px; height: auto; object-fit: contain;">
            </div>

            <div class="detalle-info-caja">
                <p class="categoria">Categoría: <?= producto_h($producto['categoria']) ?></p>
                <h2><?= producto_h($ficha['nombre_limpio']) ?></h2>
                <?php require __DIR__ . '/includes/producto_datos.php'; ?>

                <h3 class="precio">$<?php echo number_format($producto['precio'], 2); ?> MXN</h3>

                <div class="descripcion-producto">
                    <p class="descripcion"><?= producto_h($producto['descripcion']) ?></p>

                </div>

                <form action="acciones_carrito.php?accion=agregar" method="POST" class="caja-comprar">
                    <div class="selector-cantidad">
                        <label for="cantidad">Cantidad:</label>
                        <input type="number" id="cantidad" name="cantidad" value="1" min="1" class="input-cantidad">
                    </div>
                    <input type="hidden" name="ID_Producto" value="<?= $ID_Producto ?>">

                    <button type="submit" class="btn-agregar-carrito">
                        <i class="fa-solid fa-cart-plus"></i> Agregar al Carrito
                    </button>
                </form>

            </div>
        </div>
    <?php endif; ?>

</div>

</body>
</html>
