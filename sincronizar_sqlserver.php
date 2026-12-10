<?php
if (PHP_SAPI !== 'cli') {
    http_response_code(403);
    exit('Acceso denegado');
}

require_once __DIR__ . '/includes/exportar_tsql.php';

function sincronizar_archivo(string $ruta, array $lotes): string {
    $carpeta = realpath(dirname($ruta));
    if ($carpeta === false || strtolower(pathinfo($ruta, PATHINFO_EXTENSION)) !== 'sql') {
        throw new RuntimeException('Indica un archivo .sql en una carpeta existente.');
    }
    $raiz_web = str_replace('\\', '/', realpath(dirname(__DIR__)));
    $directorio = str_replace('\\', '/', $carpeta);
    if (strcasecmp($directorio, $raiz_web) === 0 || stripos($directorio . '/', $raiz_web . '/') === 0) {
        throw new RuntimeException('Guarda el SQL fuera del sitio web. Contiene datos de la base y hashes de acceso.');
    }
    $ruta = $carpeta . DIRECTORY_SEPARATOR . basename($ruta);
    $archivo = @fopen($ruta, 'xb');
    if ($archivo === false) {
        throw new RuntimeException('No se pudo crear el archivo SQL. Usa una ruta nueva con permiso de escritura.');
    }

    $partes = [
        "\xEF\xBB\xBF-- Refacciones TextilNet. Selecciona en SSMS la base vacía configurada.\n",
        "-- Incluye registros activos y dados de baja con su auditoría.\n",
        "-- Incluye datos y hashes de acceso. Mantén este archivo fuera del sitio web y del repositorio.\n",
        "SET XACT_ABORT ON;\nBEGIN TRY\nBEGIN TRANSACTION;\n",
        ...$lotes,
        "COMMIT TRANSACTION;\nEND TRY\nBEGIN CATCH\n    IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;\n    THROW;\nEND CATCH;\n",
    ];
    try {
        foreach ($partes as $parte) {
            $texto = $parte . "\n";
            if (fwrite($archivo, $texto) !== strlen($texto)) {
                throw new RuntimeException('No se pudo terminar de escribir el archivo SQL.');
            }
        }
    } catch (Throwable $e) {
        fclose($archivo);
        unlink($ruta);
        throw $e;
    }
    fclose($archivo);
    return $ruta;
}

function sincronizar_aplicar(array $lotes): void {
    $sqlserver = sqlserver_conexion();
    if (!sqlsrv_begin_transaction($sqlserver)) {
        throw sqlserver_error('No se pudo abrir la transacción en SQL Server');
    }
    try {
        foreach ($lotes as $lote) {
            $stmt = sqlsrv_query($sqlserver, $lote);
            if ($stmt === false) {
                throw sqlserver_error('Falló la importación en SQL Server');
            }
            try {
                do {
                    $resultado = sqlsrv_next_result($stmt);
                    if ($resultado === false) {
                        throw sqlserver_error('Falló la importación en SQL Server');
                    }
                } while ($resultado === true);
            } finally {
                sqlsrv_free_stmt($stmt);
            }
        }
        if (!sqlsrv_commit($sqlserver)) {
            throw sqlserver_error('No se pudo confirmar la importación');
        }
    } catch (Throwable $e) {
        sqlsrv_rollback($sqlserver);
        throw $e;
    }
}

$opciones = getopt('', ['export:', 'aplicar', 'help'], $indice);
if (isset($opciones['help']) || $indice !== $argc) {
    echo "Uso: php sincronizar_sqlserver.php [--export=\"ruta.sql\"] [--aplicar]\n";
    echo "--aplicar usa sqlsrv y requiere una base SQL Server existente y vacía.\n";
    echo "El respaldo incluye las filas activas e inactivas y los datos de auditoría de baja.\n";
    echo "Configuración: TEXTILNET_SQL_SERVER, TEXTILNET_SQL_DATABASE, TEXTILNET_SQL_TRUST_CERT.\n";
    exit(isset($opciones['help']) ? 0 : 2);
}

try {
    require_once __DIR__ . '/config/conexion.php';
    if (in_array(strtolower($base_sqlserver), ['master', 'model', 'msdb', 'tempdb'], true)) {
        throw new RuntimeException('Indica una base de destino de TextilNet.');
    }
    $conexion_mysql->begin_transaction(MYSQLI_TRANS_START_READ_ONLY | MYSQLI_TRANS_START_WITH_CONSISTENT_SNAPSHOT);
    try {
        [$lotes, $tablas, $filas] = sinc_esquema_y_datos($conexion_mysql, $base_sqlserver);
        $conexion_mysql->commit();
    } catch (Throwable $e) {
        $conexion_mysql->rollback();
        throw $e;
    }
    $ruta = $opciones['export'] ?? sys_get_temp_dir() . DIRECTORY_SEPARATOR
        . 'TextilNet-' . date('Ymd-His') . '-' . bin2hex(random_bytes(4)) . '.sql';
    if (!is_string($ruta)) {
        throw new RuntimeException('Indica una sola ruta de exportación.');
    }
    $ruta = sincronizar_archivo($ruta, $lotes);
    echo "Exportadas {$tablas} tablas con {$filas} registros.\n";
    echo "Base de destino: {$base_sqlserver}\nArchivo T-SQL: {$ruta}\n";
    if (isset($opciones['aplicar'])) {
        sincronizar_aplicar($lotes);
        echo "Sincronización completada en SQL Server.\n";
    }
} catch (Throwable $e) {
    fwrite(STDERR, $e->getMessage() . "\n");
    exit(1);
}
