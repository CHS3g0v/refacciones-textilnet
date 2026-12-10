<?php
include 'includes/header.php';
require_once __DIR__ . '/config/conexion.php';
require_once __DIR__ . '/includes/productos.php';

$categoria = is_string($_GET['cat'] ?? null) ? $_GET['cat'] : null;
$categoria_actual = $categoria ?? 'Todos los productos';
$consulta = 'SELECT ID_Producto, nombre, sku, precio, imagen FROM productos WHERE productos.estatus = 1 AND categoria <> ?';
$resultado = $categoria === null ? $conexion->execute_query($consulta, [PRODUCTOS_CATEGORIA_TALLER])
    : $conexion->execute_query($consulta . ' AND categoria = ?', [PRODUCTOS_CATEGORIA_TALLER, $categoria]);
$productos = $resultado->fetch_all(MYSQLI_ASSOC);
$vinculos = producto_vinculos($conexion, array_column($productos, 'ID_Producto'));
?>

<div class="contenedor-principal">

    <h2 style="color: #0033a0; margin-bottom: 20px; font-size: 2rem;">
        Categoría: <?= producto_h($categoria_actual) ?>
    </h2>

    <main class="grid-productos">
        <?php foreach ($productos as $producto): ?>
            <?php $ficha = producto_ficha($producto, $vinculos[$producto['ID_Producto']] ?? []); ?>
            <div class="producto-card">
                <div class="producto-imagen">
                    <img src="assets/img/<?= rawurlencode($producto['imagen']) ?>" alt="<?= producto_h($ficha['nombre_limpio']) ?>" style="width: 100%; height: 220px; object-fit: contain; padding: 15px;">
                </div>
                <div class="producto-info">
                    <h3 style="font-size: 1.1rem; margin-bottom: 10px;"><?= producto_h($ficha['nombre_limpio']) ?></h3>
                    <?php require __DIR__ . '/includes/producto_datos.php'; ?>
                    <h4 class="precio" style="color: #d32f2f; font-size: 1.3rem; margin-bottom: 15px;">$<?php echo number_format($producto['precio'], 2); ?> MXN</h4>
                    <a href="detalle_producto.php?id=<?= (int) $producto['ID_Producto'] ?>" class="btn-pagar" style="display: block; text-align: center;">Ver Detalles</a>
                </div>
            </div>
        <?php endforeach; ?>
        <?php if ($productos === []): ?>
            <p>No hay productos disponibles en esta categoría por el momento.</p>
        <?php endif; ?>
    </main>
</div>

</body>
</html>
