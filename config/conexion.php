<?php

if (PHP_SAPI !== 'cli' && session_status() === PHP_SESSION_NONE) {
    require_once __DIR__ . '/../includes/sesion.php';
}

$servidor = "localhost";
$usuario = "root";
$password = "";
$base_datos = "refacciones_textilnet";
$motor_sesion = $_SESSION['motor_activo'] ?? null;
$motor_entorno = getenv('TEXTILNET_MOTOR');
$motores_validos = ['mysql', 'sqlsrv'];
$motor_activo = in_array($motor_sesion, $motores_validos, true)
    ? $motor_sesion
    : (in_array($motor_entorno, $motores_validos, true) ? $motor_entorno : 'mysql');
$base_sqlserver = getenv('TEXTILNET_SQL_DATABASE') ?: 'RefaccionesTextilNet';
/** @var mysqli $conexion_mysql */
$conexion_mysql = null;

if ($motor_activo !== 'sqlsrv' || empty($solo_consultas_portables)) {
    $conexion_mysql = new mysqli($servidor, $usuario, $password, $base_datos);
    $conexion_mysql->set_charset("utf8mb4");
}

// Se conservan estos alias porque otras páginas usan $conexion.
$conexion_mysqli = $conexion_mysql;
$conexion = $conexion_mysql;

function auditoria_primer_administrador(mysqli $conexion): int {
    $fila = $conexion->query(
        'SELECT ID_Usuario FROM usuarios WHERE usuarios.estatus = 1 AND ID_Rol = 1 ORDER BY ID_Usuario ASC LIMIT 1'
    )->fetch_row();
    if ($fila === null) {
        throw new RuntimeException('No hay una cuenta administrativa para registrar la autoría automática.');
    }
    return (int) $fila[0];
}

function sqlserver_conexion() {
    global $base_sqlserver;
    static $conexion_sqlsrv = null;
    if ($conexion_sqlsrv !== null) {
        return $conexion_sqlsrv;
    }
    if (!function_exists('sqlsrv_connect')) {
        throw new RuntimeException('La extensión sqlsrv no está habilitada en este PHP.');
    }
    $opciones = [
        'Database' => $base_sqlserver, 'CharacterSet' => 'UTF-8', 'ReturnDatesAsStrings' => true,
        'LoginTimeout' => 5, 'Encrypt' => true,
        'TrustServerCertificate' => true,
    ];
    $usuario_sql = getenv('TEXTILNET_SQL_USER');
    if ($usuario_sql !== false && $usuario_sql !== '') {
        $opciones['UID'] = $usuario_sql;
        $opciones['PWD'] = getenv('TEXTILNET_SQL_PASSWORD') ?: '';
    }
    $servidor_sql = getenv('TEXTILNET_SQL_SERVER') ?: 'localhost\\SQLEXPRESS';
    $conexion_sqlsrv = sqlsrv_connect($servidor_sql, $opciones) ?: null;
    if ($conexion_sqlsrv === null) {
        throw sqlserver_error('No se pudo conectar a SQL Server');
    }
    return $conexion_sqlsrv;
}

function sqlserver_error(string $contexto): RuntimeException {
    $error = sqlsrv_errors(SQLSRV_ERR_ERRORS)[0] ?? [];
    return new RuntimeException($contexto . ': ' . ($error['message'] ?? 'Error del controlador'));
}

function sqlserver_verificar_baja_logica($conexion): void {
    static $verificada = false;
    if ($verificada) {
        return;
    }
    $stmt = sqlsrv_query($conexion, "SELECT COUNT(*) FROM sys.columns c
        JOIN sys.tables t ON t.object_id = c.object_id
        WHERE t.schema_id = SCHEMA_ID('dbo') AND c.name IN ('estatus','borrado_por','fecha_borrado')");
    if ($stmt === false) {
        throw sqlserver_error('No se pudo comprobar la copia de SQL Server');
    }
    $fila = sqlsrv_fetch_array($stmt, SQLSRV_FETCH_NUMERIC);
    sqlsrv_free_stmt($stmt);
    if ((int) ($fila[0] ?? 0) !== 162) {
        throw new RuntimeException('La copia de SQL Server necesita el esquema de baja lógica de las 54 tablas.');
    }
    $verificada = true;
}

function sqlserver_consulta_compatible($conexion, string $sql): string {
    static $esquema_anterior = null;
    if ($esquema_anterior === null) {
        $consulta = sqlsrv_query($conexion, "SELECT CASE WHEN COL_LENGTH('dbo.usuarios','ID_Cliente') IS NULL THEN 1 ELSE 0 END");
        if ($consulta === false) {
            throw sqlserver_error('No se pudo identificar el esquema de la copia');
        }
        $fila = sqlsrv_fetch_array($consulta, SQLSRV_FETCH_NUMERIC);
        sqlsrv_free_stmt($consulta);
        $esquema_anterior = (int) ($fila[0] ?? 0) === 1;
    }
    if (!$esquema_anterior) {
        return $sql;
    }
    // Lecturas portables en la copia de SQL Server anterior a la normalización de nombres.
    $tabla_facturas = str_contains($sql, 'FROM facturas t');
    return strtr($sql, [
        '.ID_Bitacora' => '.' . strtolower('ID_Bitacora'),
        '.ID_Usuario' => '.' . strtolower('ID_Usuario'),
        '.ID_Cliente' => '.id' . 'Cliente',
        '.ID_Pedido' => $tabla_facturas ? '.Id' . 'Pedido' : '.' . strtolower('ID_Pedido'),
        '.ID_Factura' => '.Id' . 'Factura',
        '.ID_Equipo' => '.Id' . 'Equipo',
        '.ID_OrdenServicio' => '.Id' . 'OrdenServicio',
        '.ID_Asignacion' => '.Id' . 'Asignacion',
        '.ID_Empleado' => '.Id' . 'Empleado',
        '.ID_Puesto' => '.Id' . 'Puesto',
        '.ID_UsoRefaccion' => '.Id' . 'UsoRefaccion',
        '.ID_Pieza' => '.Id' . 'Pieza',
        '.ID_Producto' => '.' . strtolower('ID_Producto'),
        'refacciones_usadas_servicio' => 'refacciones' . 'usadas_servicio',
        'ordenes_servicio' => 'ordenes' . 'servicio',
        'equipos_cliente' => 'equipos' . 'cliente',
        'tecnicos_asignados' => 'tecnicos' . 'asignados',
    ]);
}

// Consultas de lectura que comparten forma de resultado. Los flujos transaccionales conservan mysqli.
function consulta_portable(string $sql_mysql, array $parametros = [], ?string $sql_sqlsrv = null): array {
    global $motor_activo, $conexion_mysql;
    if ($motor_activo === 'mysql') {
        return $conexion_mysql->execute_query($sql_mysql, $parametros)->fetch_all(MYSQLI_ASSOC);
    }
    if ($motor_activo !== 'sqlsrv') {
        throw new RuntimeException('Configura el motor activo como mysql o sqlsrv.');
    }

    $destino = sqlserver_conexion();
    sqlserver_verificar_baja_logica($destino);
    $stmt = sqlsrv_query($destino, $sql_sqlsrv ?? sqlserver_consulta_compatible($destino, $sql_mysql), $parametros);
    if ($stmt === false) {
        throw sqlserver_error('No se pudo ejecutar la consulta en SQL Server');
    }
    try {
        $filas = [];
        while (($fila = sqlsrv_fetch_array($stmt, SQLSRV_FETCH_ASSOC)) !== null) {
            if ($fila === false) {
                throw sqlserver_error('No se pudo leer el resultado en SQL Server');
            }
            $filas[] = $fila;
        }
        return $filas;
    } finally {
        sqlsrv_free_stmt($stmt);
    }
}

function ejecutar_en_ambos($sql_mysql, $sql_sqlsrv = null) {
    global $conexion_mysql;

    $res_mysql = $conexion_mysql->query($sql_mysql);

    if (function_exists('sqlsrv_connect')) {
        try {
            $destino = sqlserver_conexion();
        } catch (RuntimeException $error) {
            error_log($error->getMessage());
            return $res_mysql;
        }
        sqlsrv_query($destino, $sql_sqlsrv ?? $sql_mysql);
    }

    return $res_mysql;
}
