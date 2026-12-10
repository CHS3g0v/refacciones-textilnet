<?php

const PRODUCTOS_CATEGORIA_TALLER = 'Refacciones para lámparas LED y láser';

function producto_modelo_etiqueta(array $modelo): string {
    $nombre = trim($modelo['Nombre_Modelo'] ?? '');
    $anio = (int) ($modelo['anio_Lanzamiento'] ?? 0);
    return $nombre !== '' && $anio > 0 ? "$nombre ($anio)" : $nombre;
}

function producto_ficha(array $producto, array $vinculos = []): array {
    $nombre = trim($producto['nombre']);
    $respaldo = '';
    while (preg_match('/\s*\(\s*Marca\s*:\s*([^()]*)\)\s*$/iuD', $nombre, $sufijo, PREG_OFFSET_CAPTURE)) {
        if ($respaldo === '') {
            $respaldo = trim($sufijo[1][0]);
        }
        $nombre = rtrim(substr($nombre, 0, $sufijo[0][1]));
    }

    $nombres_unicos = static function (string $campo) use ($vinculos): array {
        $nombres = array_map(static fn($fila) => trim($fila[$campo] ?? ''), $vinculos);
        return array_values(array_unique(array_filter($nombres, static fn($nombre) => $nombre !== '')));
    };
    $marcas = $nombres_unicos('Nombre_Marca');
    $modelos = array_filter(array_map('producto_modelo_etiqueta', $vinculos), static fn($modelo) => $modelo !== '');

    return [
        'nombre_limpio' => $nombre,
        'marca' => $marcas === [] ? $respaldo : implode(', ', $marcas),
        'modelos' => array_values(array_unique($modelos)),
    ];
}

function producto_vinculos(mysqli $db, array $ids): array {
    if ($ids === []) {
        return [];
    }
    $marcadores = implode(', ', array_fill(0, count($ids), '?'));
    $filas = $db->execute_query(
        "SELECT c.ID_Pieza, m.ID_ModeloMaquina, m.ID_TipoMaquina, b.Nombre_Marca, m.Nombre_Modelo, m.anio_Lanzamiento
         FROM compatibilidad_pieza_modelo c
         JOIN modelos_maquina m ON m.estatus = 1 AND m.ID_ModeloMaquina = c.ID_ModeloMaquina
         LEFT JOIN marcas_maquinas b ON b.estatus = 1 AND b.ID_MarcaMaquina = m.ID_MarcaMaquina
         WHERE c.estatus = 1 AND c.ID_Pieza IN ($marcadores)
         ORDER BY b.Nombre_Marca, m.Nombre_Modelo, m.ID_ModeloMaquina",
        $ids
    );
    $por_producto = [];
    foreach ($filas as $fila) {
        $por_producto[(int) $fila['ID_Pieza']][] = $fila;
    }
    return $por_producto;
}

function producto_h($valor): string {
    return htmlspecialchars((string) $valor, ENT_QUOTES | ENT_SUBSTITUTE, 'UTF-8');
}
