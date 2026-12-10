<?php
require_once __DIR__ . '/includes/sesion.php';
require_once __DIR__ . '/includes/acceso_carrito.php';
carrito_exigir_cliente();

require_once __DIR__ . '/includes/compra.php';

$accion = $_GET['accion'] ?? '';
$autor = (int) $_SESSION['ID_Usuario'];

if ($accion === 'actualizar' && $_SERVER['REQUEST_METHOD'] === 'POST') {
    $csrf = $_SESSION['carrito_csrf'] ?? '';
    $token = $_POST['csrf'] ?? null;
    if ($csrf === '' || !is_string($token) || !hash_equals($csrf, $token)) {
        $_SESSION['carrito_error'] = 'Recarga el carrito antes de continuar al pago.';
    } elseif (!empty($_SESSION['carrito'])) {
        $cantidades = $_POST['cantidad'] ?? [];
        $nuevo_carrito = $_SESSION['carrito'];
        foreach ($nuevo_carrito as $id => &$item) {
            $cantidad = compra_entero(is_array($cantidades) ? ($cantidades[$id] ?? null) : null);
            if ($cantidad === 0) {
                $_SESSION['carrito_error'] = 'Escribe una cantidad entera válida para cada producto.';
                header('Location: carrito.php', true, 303);
                exit;
            }
            $item['creado_por'] ??= $autor;
            if ((int) $item['cantidad'] !== $cantidad) {
                $item['cantidad'] = $cantidad;
                $item['modificado_por'] = $autor;
            }
        }
        unset($item);
        $_SESSION['carrito'] = $nuevo_carrito;
        header('Location: checkout.php', true, 303);
        exit;
    }
    header('Location: carrito.php', true, 303);
    exit;
}

if ($accion === 'agregar' && $_SERVER['REQUEST_METHOD'] === 'POST') {
    $id = compra_entero($_POST['ID_Producto'] ?? $_POST[strtolower('ID_Producto')] ?? null);
    $cantidad = compra_entero($_POST['cantidad'] ?? null);
    if ($id === 0 || $cantidad === 0) {
        $_SESSION['carrito_error'] = 'Selecciona un producto y una cantidad válidos.';
        header('Location: carrito.php', true, 303);
        exit;
    }

    require_once __DIR__ . '/config/conexion.php';
    $producto = $conexion->execute_query(
        'SELECT nombre, sku, precio, imagen FROM productos WHERE productos.estatus = 1 AND ID_Producto = ? AND categoria <> ?',
        [$id, PRODUCTOS_CATEGORIA_TALLER]
    )->fetch_assoc();
    if ($producto === null) {
        $_SESSION['carrito_error'] = 'El producto ya no está disponible.';
        header('Location: carrito.php', true, 303);
        exit;
    }

    $item_anterior = $_SESSION['carrito'][$id] ?? null;
    $_SESSION['carrito'][$id] = array(
        'nombre' => $producto['nombre'],
        'sku' => $producto['sku'],
        'precio' => $producto['precio'],
        'imagen' => $producto['imagen'],
        'cantidad' => $cantidad,
        'creado_por' => $item_anterior['creado_por'] ?? $autor,
        'modificado_por' => $item_anterior === null ? null : $autor
    );

    header("Location: carrito.php");
    exit();
}

if ($accion === 'eliminar') {
    $id = compra_entero($_GET['id'] ?? null);
    unset($_SESSION['carrito'][$id]);
    header("Location: carrito.php");
    exit();
}
