<?php
require_once __DIR__ . '/includes/sesion.php';

if ((int) ($_SESSION['ID_Rol'] ?? 0) !== 2 || !isset($_SESSION['ID_Usuario'], $_SESSION['nombre'])) {
    header('Location: login.php');
    exit;
}

require_once __DIR__ . '/includes/compra.php';
require_once __DIR__ . '/includes/servicio.php';

function perfil_h($valor): string {
    return htmlspecialchars((string) $valor, ENT_QUOTES | ENT_SUBSTITUTE, 'UTF-8');
}

function perfil_texto_post(string $campo): string {
    $valor = $_POST[$campo] ?? '';
    return is_string($valor) && mb_check_encoding($valor, 'UTF-8') ? trim($valor) : '';
}

function perfil_eliminar_direccion(mysqli $db, string $tipo, int $id_direccion, int $id_cliente, int $autor): void {
    $mensaje_historial = 'No se puede eliminar este domicilio porque ya está asociado a un envío o factura registrada.';
    [$sql_historial, $sql_borrar] = match ($tipo) {
        'envio' => [
            'SELECT EXISTS (
                SELECT 1 FROM guias_envio g
                WHERE g.ID_Direcciones_Envio = d.ID_Direcciones_Envio AND g.ID_Cliente = d.ID_Cliente
             ) FROM direcciones_envio d WHERE d.estatus = 1 AND d.ID_Direcciones_Envio = ? AND d.ID_Cliente = ?',
            'UPDATE direcciones_envio SET estatus = 0, borrado_por = ?, fecha_borrado = NOW(), modificado_por = ?
             WHERE ID_Direcciones_Envio = ? AND ID_Cliente = ? AND estatus = 1
               AND NOT EXISTS (SELECT 1 FROM guias_envio g WHERE g.ID_Direcciones_Envio = ? AND g.ID_Cliente = ?)',
        ],
        'facturacion' => [
            'SELECT EXISTS (
                SELECT 1 FROM facturas f
                WHERE f.ID_Direccion_Facturacion = d.ID_Direccion_Facturacion AND f.ID_Cliente = d.ID_Cliente
             ) FROM direcciones_facturacion d WHERE d.estatus = 1 AND d.ID_Direccion_Facturacion = ? AND d.ID_Cliente = ?',
            'UPDATE direcciones_facturacion SET estatus = 0, borrado_por = ?, fecha_borrado = NOW(), modificado_por = ?
             WHERE ID_Direccion_Facturacion = ? AND ID_Cliente = ? AND estatus = 1
               AND NOT EXISTS (SELECT 1 FROM facturas f WHERE f.ID_Direccion_Facturacion = ? AND f.ID_Cliente = ?)',
        ],
    };

    $consulta = $db->prepare($sql_historial);
    $consulta->bind_param('ii', $id_direccion, $id_cliente);
    $consulta->execute();
    $historial = $consulta->get_result()->fetch_row();
    if ($historial === null) {
        throw new CompraException('No se encontró el domicilio para tu cuenta.');
    }
    if ((int) $historial[0] === 1) {
        throw new CompraException($mensaje_historial);
    }

    $db->execute_query($sql_borrar, [$autor, $autor, $id_direccion, $id_cliente, $id_direccion, $id_cliente]);
    if ($db->affected_rows !== 1) {
        throw new CompraException('El domicilio ya no está disponible para darlo de baja.');
    }
}

$id_cliente = (int) ($_SESSION['ID_Cliente'] ?? 0);
$autor = (int) $_SESSION['ID_Usuario'];
$mensaje = $_SESSION['perfil_confirmacion'] ?? '';
unset($_SESSION['perfil_confirmacion']);
$aviso_compra = $_SESSION['perfil_aviso_compra'] ?? false;
$volver_a_checkout = ($_SESSION['volver_a_checkout'] ?? false) === true;
if (!$volver_a_checkout) {
    unset($_SESSION['perfil_aviso_compra']);
}
$error = '';
$cliente = null;
$tipos = [];
$colonias = [];
$catalogo_direcciones = [];
$direcciones = ['envio' => [], 'facturacion' => []];
$direccion_capturada = [];
$pedidos = [];
$equipos = $servicios = $refacciones_servicio = $tecnicos_servicio = [];
$compra_elegible = false;
$_SESSION['perfil_csrf'] ??= bin2hex(random_bytes(32));
$csrf = $_SESSION['perfil_csrf'];

try {
    if ($id_cliente > 0) {
        require_once __DIR__ . '/config/conexion.php';
        if (!compra_cliente_activo($conexion, $autor, $id_cliente)) {
            header('Location: logout.php', true, 303);
            exit;
        }

        $consulta = $conexion->prepare(
            'SELECT RazonSocial_o_Nombre, RFC, ID_TipoCliente FROM clientes WHERE clientes.estatus = 1 AND ID_Cliente = ?'
        );
        $consulta->execute([$id_cliente]);
        $cliente = $consulta->get_result()->fetch_assoc();
        $consulta->close();
    }

    if ($cliente === null) {
        $error = 'Tu cuenta no tiene un perfil de cliente asociado.';
    } else {
        $resultado = $conexion->query(
            'SELECT ID_TipoCliente, Descripcion FROM tipos_cliente WHERE tipos_cliente.estatus = 1 ORDER BY ID_TipoCliente ASC'
        );
        foreach ($resultado as $tipo) {
            $id_tipo = (int) $tipo['ID_TipoCliente'];
            $tipos[$id_tipo] = $tipo['Descripcion'] ?? 'Tipo #' . $id_tipo;
        }

        $resultado = $conexion->query(
            'SELECT c.ID_Colonia, c.Nombre_Colonia, c.Codigo_Postal, m.Nombre_municipio,
                    e.Nombre_Estado, p.Nombre_Pais
             FROM colonias c
             LEFT JOIN municipios m ON m.estatus = 1 AND m.ID_Municipio = c.ID_Municipio
             LEFT JOIN estados e ON e.estatus = 1 AND e.ID_Estado = m.ID_Estado
             LEFT JOIN paises p ON p.estatus = 1 AND p.ID_Pais = e.ID_Pais WHERE c.estatus = 1
             ORDER BY p.Nombre_Pais, e.Nombre_Estado, m.Nombre_municipio, c.Nombre_Colonia, c.Codigo_Postal'
        );
        foreach ($resultado as $colonia) {
            $partes = [
                $colonia['Nombre_Colonia'] ?: 'Colonia ' . $colonia['ID_Colonia'],
                $colonia['Nombre_municipio'],
                $colonia['Nombre_Estado'],
                $colonia['Nombre_Pais'],
                $colonia['Codigo_Postal'] !== null && $colonia['Codigo_Postal'] !== ''
                    ? 'C.P. ' . $colonia['Codigo_Postal'] : null,
            ];
            $colonias[(int) $colonia['ID_Colonia']] = implode(', ', array_filter($partes));
            $catalogo_direcciones[] = [
                'id' => (int) $colonia['ID_Colonia'],
                'pais' => $colonia['Nombre_Pais'] ?: 'País sin registrar',
                'estado' => $colonia['Nombre_Estado'] ?: 'Estado sin registrar',
                'municipio' => $colonia['Nombre_municipio'] ?: 'Municipio sin registrar',
                'colonia' => $partes[0],
                'cp' => $colonia['Codigo_Postal'],
            ];
        }

        if ($_SERVER['REQUEST_METHOD'] === 'POST') {
            $accion = perfil_texto_post('accion');
            $confirmacion = '';

            if (!hash_equals($csrf, perfil_texto_post('csrf'))) {
                http_response_code(403);
                $error = 'El formulario ya no es válido. Recarga la página e inténtalo de nuevo.';
            } elseif ($accion === 'fiscales') {
                $razon = perfil_texto_post('razon_social');
                $rfc = mb_strtoupper(perfil_texto_post('rfc'), 'UTF-8');
                $tipo = filter_var(perfil_texto_post('tipo_cliente'), FILTER_VALIDATE_INT);
                $cliente['RazonSocial_o_Nombre'] = $razon;
                $cliente['RFC'] = $rfc;
                $tipo_valido = $tipo !== false && isset($tipos[$tipo]);
                if ($tipo_valido) {
                    $cliente['ID_TipoCliente'] = $tipo;
                }

                if ($razon === '' || mb_strlen($razon, 'UTF-8') > 150 || mb_strlen($rfc, 'UTF-8') > 20 || !$tipo_valido) {
                    $error = 'Revisa el nombre o razón social, el RFC y el tipo de cliente.';
                } else {
                    try {
                        $consulta = $conexion->prepare(
                            'UPDATE clientes SET RazonSocial_o_Nombre = ?, RFC = ?, ID_TipoCliente = ?, modificado_por = ?
                             WHERE clientes.estatus = 1 AND ID_Cliente = ?'
                        );
                        $consulta->execute([$razon, $rfc === '' ? null : $rfc, $tipo, $autor, $id_cliente]);
                        $consulta->close();
                        $confirmacion = 'Datos fiscales guardados.';
                    } catch (mysqli_sql_exception $e) {
                        if ($e->getCode() !== 1062) {
                            throw $e;
                        }
                        $error = 'Ese RFC ya está registrado.';
                    }
                }
            } elseif (in_array($accion, ['eliminar_envio', 'eliminar_facturacion'], true)) {
                try {
                    $id_direccion = compra_entero($_POST['id_direccion'] ?? null);
                    if ($id_direccion === 0) {
                        throw new CompraException('Selecciona un domicilio válido para eliminar.');
                    }
                    $tipo_direccion = $accion === 'eliminar_envio' ? 'envio' : 'facturacion';
                    perfil_eliminar_direccion($conexion, $tipo_direccion, $id_direccion, $id_cliente, $autor);
                    $confirmacion = 'Domicilio eliminado.';
                } catch (CompraException $e) {
                    $error = $e->getMessage();
                }
            } elseif (isset($direcciones[$accion])) {
                $calle = perfil_texto_post('calle_numero');
                $colonia = filter_var(perfil_texto_post('colonia'), FILTER_VALIDATE_INT);
                $referencias = $accion === 'envio' ? perfil_texto_post('referencias') : '';
                $direccion_capturada[$accion] = [
                    'calle' => $calle,
                    'colonia' => $colonia,
                    'referencias' => $referencias,
                ];

                if ($calle === '' || mb_strlen($calle, 'UTF-8') > 150 || $colonia === false || !isset($colonias[$colonia])) {
                    $error = 'Revisa la calle y número y selecciona una colonia del catálogo.';
                } elseif (mb_strlen($referencias, 'UTF-8') > 255) {
                    $error = 'Las referencias pueden tener hasta 255 caracteres.';
                } else {
                    if ($accion === 'envio') {
                        $consulta = $conexion->prepare(
                            'INSERT INTO direcciones_envio (ID_Cliente, ID_Colonia, CalleNumero, Referencias, creado_por)
                             VALUES (?, ?, ?, ?, ?)'
                        );
                        $consulta->execute([$id_cliente, $colonia, $calle, $referencias === '' ? null : $referencias, $autor]);
                    } else {
                        $consulta = $conexion->prepare(
                            'INSERT INTO direcciones_facturacion (ID_Cliente, ID_Colonia, CalleNumero, creado_por) VALUES (?, ?, ?, ?)'
                        );
                        $consulta->execute([$id_cliente, $colonia, $calle, $autor]);
                    }
                    $consulta->close();
                    $confirmacion = 'Dirección guardada.';
                }
            } else {
                http_response_code(400);
                $error = 'El formulario enviado no es válido.';
            }

            if ($confirmacion !== '') {
                if ($volver_a_checkout && in_array($accion, ['fiscales', 'envio'], true)
                    && compra_perfil_listo($conexion, $id_cliente)) {
                    unset($_SESSION['volver_a_checkout'], $_SESSION['perfil_aviso_compra']);
                    header('Location: checkout.php', true, 303);
                    exit;
                }
                $_SESSION['perfil_confirmacion'] = $confirmacion;
                header('Location: perfil.php', true, 303);
                exit;
            }
        }

        $consulta = $conexion->prepare(
            "SELECT 'envio' AS tipo, ID_Direcciones_Envio AS id_direccion, ID_Colonia, CalleNumero, Referencias
             FROM direcciones_envio WHERE direcciones_envio.estatus = 1 AND ID_Cliente = ?
             UNION ALL
             SELECT 'facturacion', ID_Direccion_Facturacion, ID_Colonia, CalleNumero, NULL
             FROM direcciones_facturacion WHERE direcciones_facturacion.estatus = 1 AND ID_Cliente = ?
             ORDER BY id_direccion DESC"
        );
        $consulta->execute([$id_cliente, $id_cliente]);
        foreach ($consulta->get_result() as $direccion) {
            $direcciones[$direccion['tipo']][] = $direccion;
        }
        $consulta->close();

        $pedidos = $conexion->execute_query(
            'SELECT p.ID_Pedido, p.fecha, p.total, f.ID_Factura, i.Nombre_Impuesto
             FROM pedidos p
             LEFT JOIN facturas f ON f.estatus = 1 AND f.ID_Pedido = p.ID_Pedido AND f.ID_Cliente = p.ID_Cliente
             LEFT JOIN impuestos i ON i.estatus = 1 AND i.ID_Impuesto = f.ID_Impuesto
             WHERE p.estatus = 1 AND p.ID_Cliente = ? AND p.ID_Usuario = ?
             ORDER BY p.ID_Pedido DESC',
            [$id_cliente, $autor]
        )->fetch_all(MYSQLI_ASSOC);
        $compra_elegible = equipos_compra_vigente($conexion, $id_cliente);
        if ($compra_elegible) {
            $equipos = equipos_adquiridos($conexion, $id_cliente);
            $servicios = servicio_ordenes($conexion, $id_cliente);
            $tecnicos_servicio = servicio_tecnicos_cliente($conexion, $id_cliente);
            $refacciones_servicio = servicio_refacciones_cliente($conexion, $id_cliente);
        }
    }
} catch (mysqli_sql_exception $e) {
    error_log(sprintf('Error en perfil de cliente (MySQL %d, %s:%d)', $e->getCode(), basename($e->getFile()), $e->getLine()));
    http_response_code(500);
    $error = 'No se pudo completar la solicitud. Inténtalo de nuevo.';
    $cliente = null;
}

require __DIR__ . '/includes/header.php';
?>

<style>
    .perfil.perfil-pagina {
        max-width: 1320px;
    }

    .perfil-cuadricula {
        display: grid;
        grid-template-columns: repeat(auto-fit, minmax(320px, 1fr));
        gap: 20px;
        align-items: start;
    }

    .perfil-pagina select:disabled,
    .perfil-pagina .btn-formulario:disabled {
        opacity: 0.65;
        cursor: not-allowed;
    }

    @media (max-width: 359px) {
        .perfil-cuadricula {
            grid-template-columns: minmax(0, 1fr);
        }
    }
</style>

<main class="perfil perfil-pagina">
    <h1 class="titulo-formulario">Mi perfil</h1>
    <?php if ($aviso_compra): ?>
        <p class="perfil-aviso perfil-error" role="alert">Para continuar con tu compra, guarda tu nombre o razón social y tu tipo de cliente, y registra una dirección de envío. El RFC y la dirección de facturación son opcionales.</p>
        <p><a href="checkout.php">Volver a finalizar compra</a></p>
    <?php endif; ?>
    <?php if ($error !== ''): ?>
        <p class="perfil-aviso perfil-error" role="alert"><?= perfil_h($error) ?></p>
    <?php elseif ($mensaje !== ''): ?>
        <p class="perfil-aviso" role="status"><?= perfil_h($mensaje) ?></p>
    <?php endif; ?>

    <?php if ($cliente !== null): ?>
        <?php $tipo_actual = (int) $cliente['ID_TipoCliente']; ?>
        <div class="perfil-cuadricula">
            <section class="tarjeta-formulario" id="datos-fiscales">
                <h2 class="titulo-formulario">Datos fiscales</h2>
                <form action="perfil.php" method="post">
                    <input type="hidden" name="csrf" value="<?= perfil_h($csrf) ?>">
                    <input type="hidden" name="accion" value="fiscales">
                    <div class="grupo-input">
                        <label for="razon-social">Nombre o razón social</label>
                        <input id="razon-social" name="razon_social" maxlength="150" value="<?= perfil_h($cliente['RazonSocial_o_Nombre']) ?>" required>
                    </div>
                    <div class="grupo-input">
                        <label for="rfc">RFC (opcional)</label>
                        <input id="rfc" name="rfc" maxlength="20" value="<?= perfil_h($cliente['RFC']) ?>">
                    </div>
                    <div class="grupo-input">
                        <label for="tipo-cliente">Tipo de cliente</label>
                        <select id="tipo-cliente" name="tipo_cliente" required>
                            <?php if (!isset($tipos[$tipo_actual])): ?>
                                <option value="" disabled selected>Elige un tipo</option>
                            <?php endif; ?>
                            <?php foreach ($tipos as $id_tipo => $descripcion): ?>
                                <option value="<?= $id_tipo ?>" <?= $tipo_actual === $id_tipo ? 'selected' : '' ?>><?= perfil_h($descripcion) ?></option>
                            <?php endforeach; ?>
                        </select>
                    </div>
                    <button class="btn-formulario" type="submit">Guardar datos fiscales</button>
                </form>
            </section>

            <?php foreach (['envio' => 'envío', 'facturacion' => 'facturación'] as $tipo_direccion => $titulo): ?>
                <?php $capturada = $direccion_capturada[$tipo_direccion] ?? []; ?>
                <section class="tarjeta-formulario" id="direcciones-<?= $tipo_direccion ?>">
                    <h2 class="titulo-formulario">Direcciones de <?= $titulo ?></h2>
                    <?php if ($direcciones[$tipo_direccion] === []): ?>
                        <p>No tienes direcciones de <?= $titulo ?> registradas.</p>
                    <?php else: ?>
                        <ul class="perfil-lista">
                            <?php foreach ($direcciones[$tipo_direccion] as $direccion): ?>
                                <li>
                                    <strong><?= perfil_h($direccion['CalleNumero'] ?? 'Sin calle registrada') ?></strong>
                                    <?php if (isset($colonias[$direccion['ID_Colonia']])): ?>
                                        <span><?= perfil_h($colonias[$direccion['ID_Colonia']]) ?></span>
                                    <?php endif; ?>
                                    <?php if ($direccion['Referencias'] !== null && $direccion['Referencias'] !== ''): ?>
                                        <span>Referencias: <?= perfil_h($direccion['Referencias']) ?></span>
                                    <?php endif; ?>
                                    <form action="perfil.php" method="post"
                                        onsubmit="return confirm('¿Seguro que deseas eliminar este domicilio?');">
                                        <input type="hidden" name="csrf" value="<?= perfil_h($csrf) ?>">
                                        <input type="hidden" name="accion" value="eliminar_<?= $tipo_direccion ?>">
                                        <input type="hidden" name="id_direccion" value="<?= (int) $direccion['id_direccion'] ?>">
                                        <button class="btn-formulario" type="submit"
                                            style="width: auto; padding: 5px 9px; font-size: 13px; background-color: #b42318;">Eliminar</button>
                                    </form>
                                </li>
                            <?php endforeach; ?>
                        </ul>
                    <?php endif; ?>

                    <h3>Nueva dirección de <?= $titulo ?></h3>
                    <?php if ($colonias === []): ?>
                        <p>El catálogo aún no tiene colonias disponibles.</p>
                    <?php else: ?>
                        <form action="perfil.php" method="post" data-formulario-direccion>
                            <input type="hidden" name="csrf" value="<?= perfil_h($csrf) ?>">
                            <input type="hidden" name="accion" value="<?= $tipo_direccion ?>">
                            <div class="grupo-input">
                                <label for="calle-<?= $tipo_direccion ?>">Calle y número</label>
                                <input id="calle-<?= $tipo_direccion ?>" name="calle_numero" maxlength="150" value="<?= perfil_h($capturada['calle'] ?? '') ?>" required>
                            </div>
                            <div data-filtros-direccion hidden>
                                <?php foreach (['pais' => 'País', 'estado' => 'Estado', 'municipio' => 'Municipio'] as $nivel => $etiqueta): ?>
                                    <div class="grupo-input">
                                        <label for="<?= $nivel ?>-<?= $tipo_direccion ?>"><?= $etiqueta ?></label>
                                        <select id="<?= $nivel ?>-<?= $tipo_direccion ?>" data-filtro="<?= $nivel ?>" disabled></select>
                                    </div>
                                <?php endforeach; ?>
                            </div>
                            <div class="grupo-input">
                                <label for="colonia-<?= $tipo_direccion ?>" data-etiqueta-colonia>Colonia, municipio, estado y país</label>
                                <select id="colonia-<?= $tipo_direccion ?>" name="colonia" required>
                                    <option value="">Selecciona una colonia</option>
                                    <?php foreach ($colonias as $ID_Colonia => $ubicacion): ?>
                                        <option value="<?= $ID_Colonia ?>" <?= ($capturada['colonia'] ?? null) === $ID_Colonia ? 'selected' : '' ?>><?= perfil_h($ubicacion) ?></option>
                                    <?php endforeach; ?>
                                </select>
                            </div>
                            <?php if ($tipo_direccion === 'envio'): ?>
                                <div class="grupo-input">
                                    <label for="referencias">Referencias (opcional)</label>
                                    <input id="referencias" name="referencias" maxlength="255" value="<?= perfil_h($capturada['referencias'] ?? '') ?>">
                                </div>
                            <?php endif; ?>
                            <button class="btn-formulario" type="submit">Agregar dirección de <?= $titulo ?></button>
                        </form>
                    <?php endif; ?>
                </section>
            <?php endforeach; ?>
        </div>
        <section class="tarjeta-formulario admin-seccion" id="historial-pedidos" style="margin-top: 20px;">
            <h2 class="titulo-formulario">Historial de pedidos</h2>
            <?php if ($pedidos === []): ?>
                <p>Aún no tienes pedidos registrados.</p>
            <?php else: ?>
                <div class="checkout-tabla-scroll">
                    <table class="checkout-tabla">
                        <thead>
                            <tr><th>Pedido</th><th>Fecha</th><th>Factura interna</th><th>Impuesto aplicado</th><th>Total</th></tr>
                        </thead>
                        <tbody>
                        <?php foreach ($pedidos as $pedido): ?>
                            <tr>
                                <td>#<?= (int) $pedido['ID_Pedido'] ?></td>
                                <td><?= perfil_h($pedido['fecha']) ?></td>
                                <td><?= $pedido['ID_Factura'] === null ? 'Sin factura' : '#' . (int) $pedido['ID_Factura'] ?></td>
                                <td><?= perfil_h($pedido['Nombre_Impuesto'] ?? '—') ?></td>
                                <td>$<?= number_format((float) $pedido['total'], 2) ?> MXN</td>
                            </tr>
                        <?php endforeach; ?>
                        </tbody>
                    </table>
                </div>
            <?php endif; ?>
        </section>
        <?php require __DIR__ . '/includes/perfil_equipos.php'; ?>
    <?php endif; ?>
</main>
<?php if ($cliente !== null && $catalogo_direcciones !== []): ?>
    <script id="perfil-catalogo-direcciones" type="application/json"><?= json_encode(
        $catalogo_direcciones, JSON_HEX_TAG | JSON_INVALID_UTF8_SUBSTITUTE
    ) ?></script>
    <script>
        (() => {
            const catalogo = JSON.parse(document.getElementById('perfil-catalogo-direcciones').textContent);
            const niveles = [
                ['pais', 'Selecciona un país'],
                ['estado', 'Selecciona un estado'],
                ['municipio', 'Selecciona un municipio'],
            ];

            function llenar(select, indicacion, opciones) {
                select.replaceChildren(new Option(indicacion, ''));
                for (const [valor, texto] of opciones) {
                    select.add(new Option(texto, valor));
                }
                select.disabled = opciones.length === 0;
            }

            for (const formulario of document.querySelectorAll('[data-formulario-direccion]')) {
                const filtros = niveles.map(([campo]) => formulario.querySelector('[data-filtro="' + campo + '"]'));
                const colonia = formulario.elements.colonia;
                const boton = formulario.querySelector('button[type="submit"]');
                const previa = catalogo.find(ubicacion => String(ubicacion.id) === colonia.value);

                function actualizar(desde, inicial = null) {
                    let coincidencias = catalogo;
                    niveles.forEach(([campo, indicacion], indice) => {
                        const select = filtros[indice];
                        if (indice >= desde) {
                            const nombres = [...new Set(coincidencias.map(ubicacion => ubicacion[campo]))];
                            llenar(select, indicacion, nombres.map(nombre => [nombre, nombre]));
                            if (inicial) {
                                select.value = inicial[campo];
                            }
                        }
                        coincidencias = select.value === '' ? []
                            : coincidencias.filter(ubicacion => ubicacion[campo] === select.value);
                    });

                    llenar(colonia, 'Selecciona una colonia', coincidencias.map(ubicacion => [
                        ubicacion.id, ubicacion.colonia + (ubicacion.cp ? ' · C.P. ' + ubicacion.cp : ''),
                    ]));
                    if (inicial) {
                        colonia.value = String(inicial.id);
                    }
                    boton.disabled = colonia.value === '';
                }

                filtros.forEach((select, indice) => {
                    select.addEventListener('change', () => actualizar(indice + 1));
                });
                colonia.addEventListener('change', () => { boton.disabled = colonia.value === ''; });
                actualizar(0, previa);
                formulario.querySelector('[data-etiqueta-colonia]').textContent = 'Colonia con C.P.';
                formulario.querySelector('[data-filtros-direccion]').hidden = false;
            }
        })();
    </script>
<?php endif; ?>
</body>
</html>
