<?php
include 'includes/header.php';
require_once __DIR__ . '/config/conexion.php';
require_once __DIR__ . '/includes/productos.php';

$productos = $conexion->execute_query(
    'SELECT ID_Producto, nombre, sku, precio, imagen FROM productos WHERE productos.estatus = 1 AND categoria <> ? LIMIT 4',
    [PRODUCTOS_CATEGORIA_TALLER]
)->fetch_all(MYSQLI_ASSOC);
$vinculos = producto_vinculos($conexion, array_column($productos, 'ID_Producto'));
?>

<div class="contenedor-principal fondo-blanco">

    <div style="background-color: #fff; padding: 40px; border-bottom: 4px solid #fdd835; margin-bottom: 30px;">
        <h1 style="color: #000; font-size: 2.5rem; margin-bottom: 20px;">¡Bienvenidos a Refacciones TextilNet!</h1>
        <p style="color: #444; font-size: 1.1rem; margin-bottom: 15px; line-height: 1.6;">
            Somos los pioneros en brindar soluciones integrales para tus necesidades de costura, bordado, serigrafía, sublimación textil e impresión 3D.
        </p>
        <p style="color: #444; font-size: 1.1rem; margin-bottom: 15px; line-height: 1.6;">
            Nuestra pasión por la calidad y la innovación nos ha consolidado como líderes en la industria.
        </p>
        <p style="color: #444; font-size: 1.1rem; line-height: 1.6;">
            Te invitamos a visitar nuestra matriz o con nuestros Distribuidores Autorizados. Si prefieres la comodidad de las compras en línea, ¡nuestra tienda virtual está a tu disposición las 24/7 con envíos a todo México!
        </p>
    </div>

    <h2 class="titulo-catalogo">Productos Destacados</h2>

    <main class="grid-productos">
        <?php foreach ($productos as $producto): ?>
            <?php $ficha = producto_ficha($producto, $vinculos[$producto['ID_Producto']] ?? []); ?>
            <div class="producto-card">
                <div class="producto-imagen">
                    <img src="assets/img/<?= rawurlencode($producto['imagen']) ?>" alt="<?= producto_h($ficha['nombre_limpio']) ?>" style="width: 100%; height: 220px; object-fit: contain; padding: 15px;">
                </div>
                <div class="producto-info">
                    <h3><?= producto_h($ficha['nombre_limpio']) ?></h3>
                    <?php require __DIR__ . '/includes/producto_datos.php'; ?>
                    <h4 class="precio">$<?php echo number_format($producto['precio'], 2); ?> MXN</h4>
                    <a href="detalle_producto.php?id=<?= (int) $producto['ID_Producto'] ?>" class="btn-pagar btn-block">Ver Detalles</a>
                </div>
            </div>
        <?php endforeach; ?>
    </main>

</div>

</body>

</html>
