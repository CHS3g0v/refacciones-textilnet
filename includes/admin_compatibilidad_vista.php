<?php
$compatibilidad_post = ($_POST['compatibilidad_enviada'] ?? '') === '1';
$ids_vinculados = $compatibilidad_post
    ? array_map('compra_entero', is_array($_POST['modelos'] ?? null) ? $_POST['modelos'] : [])
    : array_map('intval', array_column($vinculos, 'ID_ModeloMaquina'));
$tipos_vinculados = array_values(array_filter(array_unique(array_column($vinculos, 'ID_TipoMaquina'))));
$tipo_actual = $compatibilidad_post ? compra_entero($_POST['tipo_maquina'] ?? null) : (int) ($tipos_vinculados[0] ?? 0);
$descripcion_tipo = array_column($tipos_maquinas, 'Descripcion', 'ID_TipoMaquina');
?>
<fieldset class="admin-ancho" id="compatibilidad-maquina">
    <legend>Compatibilidad con Máquina</legend>
    <input type="hidden" name="compatibilidad_enviada" value="1">
    <div class="admin-formulario">
        <div class="grupo-input">
            <label for="tipo-maquina">Tipo de Máquina</label>
            <select id="tipo-maquina" name="tipo_maquina">
                <option value="">Todos los tipos</option>
                <?php foreach ($tipos_maquinas as $tipo): ?>
                    <option value="<?= (int) $tipo['ID_TipoMaquina'] ?>" <?= $tipo_actual === (int) $tipo['ID_TipoMaquina'] ? 'selected' : '' ?>>
                        <?= admin_h($tipo['Descripcion'] ?: 'Tipo #' . $tipo['ID_TipoMaquina']) ?>
                    </option>
                <?php endforeach; ?>
            </select>
        </div>
        <label for="ver-modelos-sin-tipo">
            <input type="checkbox" id="ver-modelos-sin-tipo" name="mostrar_sin_tipo" value="1"
                <?= ($compatibilidad_post ? ($_POST['mostrar_sin_tipo'] ?? '') === '1'
                    : in_array(null, array_column($vinculos, 'ID_TipoMaquina'), true)) ? 'checked' : '' ?>>
            Mostrar modelos sin tipo
        </label>
        <div class="admin-ancho">
            <p>Marca al menos un modelo. Los seleccionados siguen visibles al cambiar el filtro. Para clasificar un modelo sin tipo, márcalo y elige el tipo que le corresponde.</p>
            <ul id="modelos-compatibles">
                <?php foreach ($modelos as $modelo): ?>
                    <?php $id_tipo = (int) $modelo['ID_TipoMaquina']; ?>
                    <li data-tipo="<?= $id_tipo ?>">
                        <label>
                            <input type="checkbox" name="modelos[]" value="<?= (int) $modelo['ID_ModeloMaquina'] ?>"
                                <?= in_array((int) $modelo['ID_ModeloMaquina'], $ids_vinculados, true) ? 'checked' : '' ?>>
                            <?= admin_h(trim(($modelo['Nombre_Marca'] ?? '') . ' ' . producto_modelo_etiqueta($modelo))
                                ?: 'Modelo #' . $modelo['ID_ModeloMaquina']) ?>
                            · <?= admin_h($descripcion_tipo[$id_tipo] ?? 'Sin tipo') ?>
                        </label>
                    </li>
                <?php endforeach; ?>
            </ul>
            <p id="modelos-vacios" hidden>No hay modelos para este filtro.</p>
        </div>
        <h3 class="admin-ancho">Registrar modelo rápido</h3>
        <div class="grupo-input">
            <label for="marca-nueva">Marca por nombre</label>
            <input id="marca-nueva" name="marca_nueva" maxlength="100" value="<?= admin_h(admin_texto($_POST['marca_nueva'] ?? null)) ?>">
        </div>
        <div class="grupo-input">
            <label for="modelo-nuevo">Modelo por nombre</label>
            <input id="modelo-nuevo" name="modelo_nuevo" maxlength="100" value="<?= admin_h(admin_texto($_POST['modelo_nuevo'] ?? null)) ?>">
        </div>
        <div class="grupo-input">
            <label for="anio-lanzamiento">Año de lanzamiento (opcional)</label>
            <input id="anio-lanzamiento" name="anio_lanzamiento" type="number" min="1900" max="<?= (int) date('Y') ?>"
                value="<?= admin_h(admin_texto($_POST['anio_lanzamiento'] ?? null)) ?>">
        </div>
        <p>El modelo rápido se agrega a la selección con el tipo elegido. El año se aplica al modelo rápido o al único modelo marcado.</p>
    </div>
</fieldset>
<script>
    (() => {
        const tipo = document.getElementById('tipo-maquina');
        const sinTipo = document.getElementById('ver-modelos-sin-tipo');
        const lista = document.getElementById('modelos-compatibles');
        const vacios = document.getElementById('modelos-vacios');
        const actualizar = () => {
            let visibles = 0;
            for (const fila of lista.children) {
                const elegida = fila.querySelector('input').checked;
                const coincide = fila.dataset.tipo === '0'
                    ? sinTipo.checked
                    : tipo.value === '' || fila.dataset.tipo === tipo.value;
                fila.hidden = !elegida && !coincide;
                if (!fila.hidden) visibles++;
            }
            vacios.hidden = visibles > 0;
        };
        tipo.addEventListener('change', actualizar);
        sinTipo.addEventListener('change', actualizar);
        lista.addEventListener('change', actualizar);
        actualizar();
    })();
</script>
