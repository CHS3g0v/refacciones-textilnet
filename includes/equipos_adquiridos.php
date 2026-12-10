<?php

const EQUIPOS_CATEGORIA = 'Lámparas LED y punteros láser';
const EQUIPOS_MARCA = 'KEQIDS';

function equipos_compra_vigente(mysqli $db, int $cliente): bool {
    return $db->execute_query(
        'SELECT 1 FROM pedidos p
         INNER JOIN detalle_pedidos d ON d.estatus = 1 AND d.ID_Pedido = p.ID_Pedido
         INNER JOIN productos pr ON pr.ID_Producto = d.ID_Producto
         WHERE p.estatus = 1 AND p.ID_Cliente = ? AND p.ID_EstatusPedido <> 5 AND d.cantidad > 0 AND BINARY pr.categoria = BINARY ?
         LIMIT 1', [$cliente, EQUIPOS_CATEGORIA]
    )->num_rows === 1;
}

function equipos_consulta_adquiridos(): string {
    return "SELECT DISTINCT e.ID_Equipo,e.ID_Cliente,e.NumeroSerie,b.Nombre_Marca,m.Nombre_Modelo,m.anio_Lanzamiento,
                   c.RazonSocial_o_Nombre,p.ID_Pedido,pr.nombre AS ProductoAdquirido
            FROM equipos_cliente e
            INNER JOIN clientes c ON c.estatus = 1 AND c.ID_Cliente = e.ID_Cliente
            INNER JOIN modelos_maquina m ON m.estatus = 1 AND m.ID_ModeloMaquina = e.ID_ModeloMaquina AND m.ID_MarcaMaquina = e.ID_MarcaMaquina
            INNER JOIN marcas_maquinas b ON b.estatus = 1 AND b.ID_MarcaMaquina = e.ID_MarcaMaquina
            INNER JOIN pedidos p ON p.estatus = 1 AND p.ID_Cliente = e.ID_Cliente AND p.ID_Usuario = e.creado_por AND p.ID_EstatusPedido <> 5
            INNER JOIN detalle_pedidos d ON d.estatus = 1 AND d.ID_Pedido = p.ID_Pedido
            INNER JOIN productos pr ON pr.ID_Producto = d.ID_Producto AND BINARY pr.sku = BINARY m.Nombre_Modelo
            WHERE e.estatus = 1 AND BINARY pr.categoria = BINARY ? AND BINARY b.Nombre_Marca = BINARY ?
              AND BINARY e.NumeroSerie = BINARY CONCAT('PED-',p.ID_Pedido,'-P',pr.ID_Producto,'-U',SUBSTRING_INDEX(e.NumeroSerie,'-U',-1))
              AND CASE WHEN SUBSTRING_INDEX(e.NumeroSerie,'-U',-1) REGEXP '^[1-9][0-9]{0,9}$'
                   THEN CAST(SUBSTRING_INDEX(e.NumeroSerie,'-U',-1) AS UNSIGNED) BETWEEN 1 AND d.cantidad ELSE 0 END";
}

function equipos_adquiridos(mysqli $db, ?int $cliente = null, ?int $equipo = null, bool $bloquear = false): array {
    $sql = equipos_consulta_adquiridos();
    $parametros = [EQUIPOS_CATEGORIA, EQUIPOS_MARCA];
    if ($cliente !== null) {
        $sql .= ' AND e.ID_Cliente = ?';
        $parametros[] = $cliente;
    }
    if ($equipo !== null) {
        $sql .= ' AND e.ID_Equipo = ?';
        $parametros[] = $equipo;
    }
    $sql .= ' ORDER BY c.RazonSocial_o_Nombre,e.ID_Equipo';
    if ($bloquear) {
        $sql .= ' LOCK IN SHARE MODE';
    }
    return $db->execute_query($sql, $parametros)->fetch_all(MYSQLI_ASSOC);
}

// Se ejecuta dentro de la transacción del pedido con el bloqueo de folios de inventario.
function equipos_registrar_compra(mysqli $db, int $pedido): int {
    $partidas = $db->execute_query(
        'SELECT p.ID_Cliente,p.ID_Usuario,pr.ID_Producto,pr.sku,SUM(d.cantidad) AS cantidad
         FROM pedidos p INNER JOIN detalle_pedidos d ON d.estatus = 1 AND d.ID_Pedido = p.ID_Pedido
         INNER JOIN productos pr ON pr.estatus = 1 AND pr.ID_Producto = d.ID_Producto
         WHERE p.estatus = 1 AND p.ID_Pedido = ? AND p.ID_EstatusPedido <> 5 AND d.cantidad > 0 AND BINARY pr.categoria = BINARY ?
         GROUP BY p.ID_Cliente,p.ID_Usuario,pr.ID_Producto,pr.sku ORDER BY pr.ID_Producto',
        [$pedido, EQUIPOS_CATEGORIA]
    )->fetch_all(MYSQLI_ASSOC);
    $altas = 0;
    foreach ($partidas as $partida) {
        $modelos = $db->execute_query(
            'SELECT m.ID_ModeloMaquina,m.ID_MarcaMaquina FROM modelos_maquina m
             INNER JOIN marcas_maquinas b ON b.estatus = 1 AND b.ID_MarcaMaquina = m.ID_MarcaMaquina
             WHERE m.estatus = 1 AND BINARY m.Nombre_Modelo = BINARY ? AND BINARY b.Nombre_Marca = BINARY ?
             AND m.ID_TipoMaquina IS NOT NULL LOCK IN SHARE MODE',
            [$partida['sku'], EQUIPOS_MARCA]
        )->fetch_all(MYSQLI_ASSOC);
        if (count($modelos) !== 1) {
            throw new CompraException('Falta un modelo KEQIDS único para la refacción adquirida: ' . ($partida['sku'] ?? 'sin SKU') . '.');
        }
        $modelo = $modelos[0];
        $cliente = (int) $partida['ID_Cliente'];
        $autor = (int) $partida['ID_Usuario'];
        $prefijo = 'PED-' . $pedido . '-P' . (int) $partida['ID_Producto'] . '-U';
        $existentes = $db->execute_query(
            'SELECT NumeroSerie,ID_MarcaMaquina,ID_ModeloMaquina,creado_por FROM equipos_cliente
             WHERE ID_Cliente = ? AND BINARY NumeroSerie LIKE BINARY ? FOR UPDATE', [$cliente, $prefijo . '%']
        )->fetch_all(MYSQLI_ASSOC);
        $series = [];
        foreach ($existentes as $equipo) {
            if (isset($series[$equipo['NumeroSerie']]) || $equipo['ID_MarcaMaquina'] !== $modelo['ID_MarcaMaquina']
                || $equipo['ID_ModeloMaquina'] !== $modelo['ID_ModeloMaquina'] || (int) $equipo['creado_por'] !== $autor) {
                throw new CompraException('Los equipos vinculados al pedido tienen un registro duplicado o inconsistente.');
            }
            $series[$equipo['NumeroSerie']] = true;
        }
        for ($unidad = 1; $unidad <= (int) $partida['cantidad']; $unidad++) {
            $serie = $prefijo . $unidad;
            if (isset($series[$serie])) {
                continue;
            }
            $db->execute_query(
                'INSERT INTO equipos_cliente (ID_Cliente, ID_MarcaMaquina, ID_ModeloMaquina, NumeroSerie, creado_por)
                 VALUES (?, ?, ?, ?, ?)', [$cliente, $modelo['ID_MarcaMaquina'], $modelo['ID_ModeloMaquina'], $serie, $autor]
            );
            $altas++;
        }
    }
    return $altas;
}
