<?php
require_once __DIR__ . '/includes/sesion.php';
require_once 'config/conexion.php';

function registrar_intento(mysqli $conexion, ?int $ID_Usuario, string $correo, int $exito): void {
    $correo_intento = mb_substr($correo, 0, 150, 'UTF-8');
    $ip_origen = substr($_SERVER['REMOTE_ADDR'] ?? '0.0.0.0', 0, 45);
    $consulta = $conexion->prepare('INSERT INTO bitacora_acceso (ID_Usuario, correo_intento, exito, ip_origen, creado_por) VALUES (?, ?, ?, ?, ?)');
    $autor = $exito === 1 && $ID_Usuario !== null ? $ID_Usuario : auditoria_primer_administrador($conexion);
    $consulta->bind_param('isisi', $ID_Usuario, $correo_intento, $exito, $ip_origen, $autor);
    $consulta->execute();
    $consulta->close();
}

$error = '';

if ($_SERVER['REQUEST_METHOD'] === 'POST') {
    $usuario_anterior = $_SESSION['ID_Usuario'] ?? null;
    unset($_SESSION['ID_Usuario'], $_SESSION['nombre'], $_SESSION['ID_Rol'], $_SESSION['ID_Cliente']);
    $correo = is_string($_POST['correo'] ?? null) ? trim($_POST['correo']) : '';
    $password = is_string($_POST['password'] ?? null) ? $_POST['password'] : '';
    $id_usuario_intento = null;
    $acceso_valido = false;
    $usuario = null;

    try {
        $consulta = $conexion->prepare(
            'SELECT u.ID_Usuario, u.nombre, u.correo, u.password, u.ID_Rol, u.ID_Cliente
             FROM usuarios u JOIN roles r ON r.ID_Rol = u.ID_Rol AND r.estatus = 1
             WHERE u.estatus = 1 AND u.correo = ? LIMIT 1'
        );
        $consulta->bind_param('s', $correo);
        $consulta->execute();
        $usuario = $consulta->get_result()->fetch_assoc();
        $consulta->close();

        if ($usuario !== null) {
            $id_usuario_intento = (int) $usuario['ID_Usuario'];
            $rol = (int) $usuario['ID_Rol'];
            $acceso_valido = in_array($rol, [1, 2], true) && password_verify($password, $usuario['password']);

            if ($acceso_valido && $usuario['ID_Cliente'] !== null) {
                $id_cliente = (int) $usuario['ID_Cliente'];
                $consulta_cliente = $conexion->prepare('SELECT ID_EstatusEntidad FROM clientes WHERE clientes.estatus = 1 AND ID_Cliente = ? LIMIT 1');
                $consulta_cliente->bind_param('i', $id_cliente);
                $consulta_cliente->execute();
                $cliente = $consulta_cliente->get_result()->fetch_assoc();
                $consulta_cliente->close();
                $acceso_valido = $cliente !== null && (int) $cliente['ID_EstatusEntidad'] === 1;
            }
        }

        if ($acceso_valido) {
            if (!session_regenerate_id(true)) {
                throw new RuntimeException('No se pudo regenerar la sesión');
            }
            if ($usuario_anterior !== $id_usuario_intento) {
                unset(
                    $_SESSION['carrito'], $_SESSION['carrito_csrf'], $_SESSION['carrito_error'],
                    $_SESSION['checkout_csrf'], $_SESSION['checkout_comprobante'],
                    $_SESSION['volver_a_checkout'], $_SESSION['perfil_aviso_compra']
                );
            }
            $_SESSION['ID_Usuario'] = $id_usuario_intento;
            $_SESSION['nombre'] = $usuario['nombre'];
            $_SESSION['ID_Rol'] = $rol;
            $_SESSION['ID_Cliente'] = $usuario['ID_Cliente'] === null ? null : (int) $usuario['ID_Cliente'];
            registrar_intento($conexion, $id_usuario_intento, $correo, 1);
            header('Location: ' . ($rol === 1 ? 'panel_admin.php' : 'index.php'));
            exit();
        }

        registrar_intento($conexion, $id_usuario_intento, $correo, 0);
    } catch (Throwable $e) {
        unset($_SESSION['ID_Usuario'], $_SESSION['nombre'], $_SESSION['ID_Rol'], $_SESSION['ID_Cliente']);
        error_log('Error de acceso: ' . $e->getMessage());
        try {
            registrar_intento($conexion, $id_usuario_intento, $correo, 0);
        } catch (Throwable $bitacora_error) {
            error_log('Error de bitácora: ' . $bitacora_error->getMessage());
        }
    }
    $error = 'Acceso denegado';
}

include 'includes/header.php';
?>

<div class="contenedor-principal fondo-blanco" style="display: flex; justify-content: center; align-items: center; min-height: 65vh; padding: 40px 20px;">

    <div class="tarjeta-formulario">
        <h2 class="titulo-formulario">Iniciar Sesión</h2>
        <p class="subtitulo-formulario">Bienvenido de vuelta a Refacciones TextilNet</p>

        <?php if ($error != ""): ?>
            <div style="background-color: #f8d7da; color: #721c24; padding: 10px; border-radius: 5px; margin-bottom: 15px; text-align: center;">
                <?php echo $error; ?>
            </div>
        <?php endif; ?>

        <form action="" method="POST">

            <div class="grupo-input">
                <label for="correo">Correo Electrónico</label>
                <div class="input-con-icono">
                    <i class="fa-solid fa-envelope"></i>
                    <input type="email" id="correo" name="correo" required>
                </div>
            </div>

            <div class="grupo-input">
                <label for="password">Contraseña</label>
                <div class="input-con-icono">
                    <i class="fa-solid fa-lock"></i>
                    <input type="password" id="password" name="password" required>
                </div>
            </div>

            <div class="opciones-formulario">
                <label>
                    <input type="checkbox" name="recordar"> Recordarme
                </label>
            </div>

            <button type="submit" class="btn-formulario">Ingresar</button>
        </form>

        <div class="pie-formulario">
            ¿No tienes una cuenta? <a href="registro.php">Regístrate aquí</a>
        </div>
    </div>
</div>
</body>
</html>
