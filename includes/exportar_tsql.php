<?php

function sinc_ident(string $nombre): string {
    if ($nombre === '' || mb_strlen($nombre) > 128 || str_contains($nombre, "\0")) {
        throw new RuntimeException('Identificador no admitido por SQL Server.');
    }
    return '[' . str_replace(']', ']]', $nombre) . ']';
}

function sinc_texto(string $valor): string {
    if (preg_match('/[\x00-\x1F]|\$\(/', $valor)) {
        return 'CONVERT(nvarchar(max), 0x' . bin2hex(mb_convert_encoding($valor, 'UTF-16LE', 'UTF-8')) . ')';
    }
    return "N'" . str_replace("'", "''", $valor) . "'";
}

function sinc_ident_mysql(string $nombre): string {
    return chr(96) . str_replace(chr(96), chr(96) . chr(96), $nombre) . chr(96);
}

function sinc_valor($valor, array $columna): string {
    if ($valor === null) {
        return 'NULL';
    }
    $v = (string) $valor;
    if ($columna['COLUMN_NAME'] === 'estatus' && strtolower($columna['COLUMN_TYPE']) === 'tinyint(1)') {
        return match ($v) {
            '0', '1' => $v,
            default => throw new RuntimeException('Estatus de baja lógica fuera del dominio 0/1.'),
        };
    }
    return match ($columna['DATA_TYPE']) {
        'int', 'tinyint', 'decimal' => preg_match('/^-?\d+(?:\.\d+)?$/D', $v)
            ? $v : throw new RuntimeException('Valor numérico inválido en ' . $columna['COLUMN_NAME']),
        'datetime' => "CONVERT(datetime2(0), " . sinc_texto(str_replace(' ', 'T', $v)) . ', 126)',
        'date' => 'CONVERT(date, ' . sinc_texto($v) . ', 23)',
        'time' => preg_match('/^(?:[01]\d|2[0-3]):[0-5]\d:[0-5]\d$/D', $v)
            ? 'CONVERT(time(0), ' . sinc_texto($v) . ', 108)' : throw new RuntimeException('Hora fuera del rango de SQL Server.'),
        default => sinc_texto($v),
    };
}

function sinc_columna(array $c): string {
    $es_baja = $c['COLUMN_NAME'] === 'estatus' && strtolower($c['COLUMN_TYPE']) === 'tinyint(1)';
    $tipo = match ($c['DATA_TYPE']) {
        'int' => 'int',
        'tinyint' => $es_baja ? 'bit' : 'smallint',
        'decimal' => 'decimal(' . (int) $c['NUMERIC_PRECISION'] . ',' . (int) $c['NUMERIC_SCALE'] . ')',
        'varchar' => 'nvarchar(' . (int) $c['CHARACTER_MAXIMUM_LENGTH'] . ') COLLATE Latin1_General_100_CI_AI_SC',
        'text' => 'nvarchar(max) COLLATE Latin1_General_100_CI_AI_SC',
        'datetime' => 'datetime2(0)',
        'date' => 'date',
        'time' => 'time(0)',
        default => throw new RuntimeException('Tipo MySQL sin equivalencia configurada: ' . $c['COLUMN_TYPE']),
    };
    if (str_contains($c['COLUMN_TYPE'], 'unsigned')) {
        throw new RuntimeException('Se encontró una columna unsigned sin equivalencia configurada.');
    }
    $extra = strtolower($c['EXTRA']);
    if (!in_array($extra, ['', 'auto_increment', 'on update current_timestamp()'], true)) {
        throw new RuntimeException('Atributo de columna sin equivalencia configurada: ' . $extra);
    }
    $nombre = sinc_ident($c['COLUMN_NAME']);
    $sql = $nombre . ' ' . $tipo;
    if ($extra === 'auto_increment') {
        $sql .= ' IDENTITY(1,1)';
    }
    $sql .= $c['IS_NULLABLE'] === 'YES' ? ' NULL' : ' NOT NULL';
    $valor = $c['COLUMN_DEFAULT'];
    if ($valor !== null && strtoupper($valor) !== 'NULL') {
        if (strtolower($valor) === 'current_timestamp()') {
            $sql .= ' DEFAULT SYSDATETIME()';
        } elseif (preg_match("/^'(.*)'$/sD", $valor, $citado)) {
            $sql .= ' DEFAULT ' . sinc_texto(str_replace("''", "'", $citado[1]));
        } elseif (preg_match('/^-?\d+(?:\.\d+)?$/D', $valor)) {
            $sql .= ' DEFAULT ' . $valor;
        } else {
            throw new RuntimeException('Valor predeterminado sin equivalencia para ' . $c['COLUMN_NAME']);
        }
    }
    if ($c['DATA_TYPE'] === 'tinyint' && !$es_baja) {
        $sql .= ' CHECK (' . $nombre . ' BETWEEN -128 AND 127)';
    }
    return $sql;
}

function sinc_columnas(array $nombres): string {
    return implode(', ', array_map('sinc_ident', $nombres));
}

function sinc_accion(string $accion): string {
    return match ($accion) {
        'RESTRICT', 'NO ACTION' => 'NO ACTION',
        'CASCADE', 'SET NULL', 'SET DEFAULT' => $accion,
        default => throw new RuntimeException('Acción referencial sin equivalencia: ' . $accion),
    };
}

function sinc_esquema_y_datos(mysqli $db, string $base): array {
    $tablas = [];
    $consulta = static fn(string $sql) => $db->query($sql)->fetch_all(MYSQLI_ASSOC);
    foreach ($consulta("SELECT TABLE_NAME, ENGINE, AUTO_INCREMENT FROM information_schema.TABLES
                       WHERE TABLE_SCHEMA = DATABASE() AND TABLE_TYPE = 'BASE TABLE' ORDER BY TABLE_NAME") as $r) {
        if ($r['ENGINE'] !== 'InnoDB') {
            throw new RuntimeException('La exportación consistente requiere InnoDB: ' . $r['TABLE_NAME']);
        }
        $tablas[$r['TABLE_NAME']] = ['auto' => (int) $r['AUTO_INCREMENT'], 'columnas' => [], 'indices' => [], 'checks' => []];
    }
    if ($tablas === []) {
        throw new RuntimeException('La base de origen no tiene tablas.');
    }
    foreach ($consulta('SELECT TABLE_NAME,COLUMN_NAME,DATA_TYPE,COLUMN_TYPE,IS_NULLABLE,COLUMN_DEFAULT,EXTRA,
                         CHARACTER_MAXIMUM_LENGTH,NUMERIC_PRECISION,NUMERIC_SCALE
                         FROM information_schema.COLUMNS WHERE TABLE_SCHEMA = DATABASE() ORDER BY TABLE_NAME, ORDINAL_POSITION') as $r) {
        if (isset($tablas[$r['TABLE_NAME']])) {
            $tablas[$r['TABLE_NAME']]['columnas'][$r['COLUMN_NAME']] = $r;
        }
    }
    foreach ($consulta('SELECT TABLE_NAME, INDEX_NAME, NON_UNIQUE, COLUMN_NAME, COLLATION, SUB_PART, INDEX_TYPE
                         FROM information_schema.STATISTICS WHERE TABLE_SCHEMA = DATABASE() ORDER BY TABLE_NAME, INDEX_NAME, SEQ_IN_INDEX') as $r) {
        if ($r['COLUMN_NAME'] === null || $r['SUB_PART'] !== null || $r['INDEX_TYPE'] !== 'BTREE') {
            throw new RuntimeException('Índice sin equivalencia: ' . $r['INDEX_NAME']);
        }
        $k = &$tablas[$r['TABLE_NAME']]['indices'][$r['INDEX_NAME']];
        $k['unico'] = (int) $r['NON_UNIQUE'] === 0;
        $k['columnas'][$r['COLUMN_NAME']] = $r['COLLATION'] === 'D' ? ' DESC' : '';
        unset($k);
    }
    foreach ($consulta('SELECT TABLE_NAME, CONSTRAINT_NAME, CHECK_CLAUSE FROM information_schema.CHECK_CONSTRAINTS
                         WHERE CONSTRAINT_SCHEMA = DATABASE()') as $r) {
        $expresion = preg_replace_callback('/\x60([^\x60]+)\x60/', static fn($m) => sinc_ident($m[1]), $r['CHECK_CLAUSE']);
        $tablas[$r['TABLE_NAME']]['checks'][] = 'CONSTRAINT ' . sinc_ident($r['CONSTRAINT_NAME']) . ' CHECK (' . $expresion . ')';
    }

    $foraneas = [];
    foreach ($consulta('SELECT k.TABLE_NAME,k.CONSTRAINT_NAME,k.COLUMN_NAME,k.REFERENCED_TABLE_NAME,k.REFERENCED_COLUMN_NAME,
                          r.UNIQUE_CONSTRAINT_NAME,r.UPDATE_RULE,r.DELETE_RULE
                         FROM information_schema.KEY_COLUMN_USAGE k
                         JOIN information_schema.REFERENTIAL_CONSTRAINTS r ON r.CONSTRAINT_SCHEMA=k.CONSTRAINT_SCHEMA
                           AND r.TABLE_NAME=k.TABLE_NAME AND r.CONSTRAINT_NAME=k.CONSTRAINT_NAME
                         WHERE k.TABLE_SCHEMA=DATABASE() AND k.REFERENCED_TABLE_NAME IS NOT NULL
                         ORDER BY k.TABLE_NAME,k.CONSTRAINT_NAME,k.ORDINAL_POSITION') as $r) {
        $fk = &$foraneas[$r['TABLE_NAME']][$r['CONSTRAINT_NAME']];
        $fk['padre'] = $r['REFERENCED_TABLE_NAME'];
        $fk['indice'] = $r['UNIQUE_CONSTRAINT_NAME'];
        $fk['update'] = sinc_accion($r['UPDATE_RULE']);
        $fk['delete'] = sinc_accion($r['DELETE_RULE']);
        $fk['columnas'][] = $r['COLUMN_NAME'];
        $fk['referencias'][] = $r['REFERENCED_COLUMN_NAME'];
        unset($fk);
    }

    $lotes = [
        'SET NOCOUNT ON; SET ANSI_NULLS ON; SET ANSI_PADDING ON; SET ANSI_WARNINGS ON; SET ARITHABORT ON;
         SET CONCAT_NULL_YIELDS_NULL ON; SET QUOTED_IDENTIFIER ON; SET NUMERIC_ROUNDABORT OFF;',
        'IF DB_NAME() <> ' . sinc_texto($base) . " THROW 51000, 'Selecciona la base de destino configurada para TextilNet.', 1;",
        "DECLARE @resultado int;
         EXEC @resultado = sys.sp_getapplock @Resource = N'TextilNet.Importacion', @LockMode = 'Exclusive',
              @LockOwner = 'Transaction', @LockTimeout = 5000;
         IF @resultado < 0 THROW 51001, 'Ya hay una importacion en curso.', 1;
         IF EXISTS (SELECT 1 FROM sys.tables WHERE is_ms_shipped = 0)
             THROW 51002, 'La base de destino debe estar vacia. No se sobreescriben datos.', 1;",
    ];
    $filtrados = [];

    foreach ($tablas as $tabla => $meta) {
        $nombre = '[dbo].' . sinc_ident($tabla);
        $pk = array_keys($meta['indices']['PRIMARY']['columnas'] ?? []);
        if ($pk === []) {
            throw new RuntimeException('Tabla sin clave primaria en el origen: ' . $tabla);
        }
        $def = array_map('sinc_columna', array_values($meta['columnas']));
        $def[] = 'PRIMARY KEY (' . sinc_columnas($pk) . ')';
        $lotes[] = 'CREATE TABLE ' . $nombre . " (\n    " . implode(",\n    ", array_merge($def, $meta['checks'])) . "\n);";
        foreach ($meta['indices'] as $indice => $info) {
            if ($indice === 'PRIMARY') {
                continue;
            }
            $columnas = array_keys($info['columnas']);
            $partes = [];
            $nulas = [];
            foreach ($info['columnas'] as $c => $direccion) {
                $partes[] = sinc_ident($c) . $direccion;
                if ($meta['columnas'][$c]['IS_NULLABLE'] === 'YES') {
                    $nulas[] = sinc_ident($c) . ' IS NOT NULL';
                }
            }
            $filtro = '';
            // Un índice que ya contiene toda la PK no puede colisionar, tenga NULL o no.
            if ($info['unico'] && $nulas !== [] && array_diff($pk, $columnas) !== []) {
                $filtrados[$tabla][$indice] = true;
                $filtro = ' WHERE ' . implode(' AND ', $nulas);
            }
            $lotes[] = 'CREATE ' . ($info['unico'] ? 'UNIQUE ' : '') . 'INDEX ' . sinc_ident($indice)
                     . ' ON ' . $nombre . ' (' . implode(', ', $partes) . ')' . $filtro . ';';
        }
    }

    $total = 0;
    foreach ($tablas as $tabla => $meta) {
        $nombre = '[dbo].' . sinc_ident($tabla);
        $columnas = array_keys($meta['columnas']);
        $seleccion = implode(', ', array_map('sinc_ident_mysql', $columnas));
        // La réplica conserva también las filas dadas de baja y sus autores.
        $filas = $db->query('SELECT ' . $seleccion . ' FROM ' . sinc_ident_mysql($tabla));
        $n = $filas->num_rows;
        $total += $n;
        $identity = null;
        foreach ($meta['columnas'] as $c => $def) {
            if ($def['EXTRA'] === 'auto_increment') {
                $identity = $c;
            }
        }
        if ($n > 0 && $identity !== null) {
            $lotes[] = "SET IDENTITY_INSERT {$nombre} ON;";
        }
        $insert = 'INSERT INTO ' . $nombre . ' (' . sinc_columnas($columnas) . ") VALUES\n";
        $tuplas = [];
        $max_id = 0;
        foreach ($filas as $fila) {
            if ($identity !== null) {
                $max_id = max($max_id, (int) $fila[$identity]);
            }
            if ($tabla === 'usuarios' && password_get_info($fila['password'] ?? '')['algoName'] === 'unknown') {
                throw new RuntimeException('Hay contraseñas sin hash en MySQL. Migra esas contraseñas antes de exportar.');
            }
            $valores = [];
            foreach ($meta['columnas'] as $c => $def) {
                $valores[] = sinc_valor($fila[$c], $def);
            }
            $tuplas[] = '    (' . implode(', ', $valores) . ')';
            if (count($tuplas) === 100) {
                $lotes[] = $insert . implode(",\n", $tuplas) . ';';
                $tuplas = [];
            }
        }
        if ($tuplas !== []) {
            $lotes[] = $insert . implode(",\n", $tuplas) . ';';
        }
        if ($identity !== null && $n > 0) {
            $lotes[] = "SET IDENTITY_INSERT {$nombre} OFF;";
        }
        if ($identity !== null && $meta['auto'] > $max_id + 1) {
            $valor = $meta['auto'] - ($n > 0 ? 1 : 0);
            $lotes[] = 'DBCC CHECKIDENT (' . sinc_texto($nombre) . ', RESEED, ' . $valor . ') WITH NO_INFOMSGS;';
        }
    }

    foreach ($foraneas as $tabla => $llaves) {
        foreach ($llaves as $n => $fk) {
            // Dos FK al mismo usuario crean rutas múltiples de cascada en SQL Server.
            if ($fk['padre'] === 'usuarios' && $fk['referencias'] === ['ID_Usuario']
                && in_array($fk['columnas'], [['creado_por'], ['modificado_por'], ['borrado_por']], true)) {
                $fk['update'] = 'NO ACTION';
            }
            if (isset($filtrados[$fk['padre']][$fk['indice']])) {
                throw new RuntimeException('Una llave foránea apunta a un índice único nulo que SQL Server no admite como destino.');
            }
            $lotes[] = 'ALTER TABLE [dbo].' . sinc_ident($tabla) . ' WITH CHECK ADD CONSTRAINT ' . sinc_ident($n)
                     . ' FOREIGN KEY (' . sinc_columnas($fk['columnas']) . ') REFERENCES [dbo].' . sinc_ident($fk['padre'])
                     . ' (' . sinc_columnas($fk['referencias']) . ') ON DELETE ' . $fk['delete'] . ' ON UPDATE ' . $fk['update'] . ';';
        }
    }

    foreach ($consulta('SELECT TRIGGER_NAME,EVENT_OBJECT_TABLE,ACTION_TIMING,EVENT_MANIPULATION,ACTION_STATEMENT
                         FROM information_schema.TRIGGERS WHERE TRIGGER_SCHEMA=DATABASE() ORDER BY TRIGGER_NAME') as $r) {
        $normalizar = static fn(string $cuerpo): string => str_replace(
            ['now()', 'current_timestamp()'], 'current_timestamp', preg_replace('/\s+/', '', strtolower($cuerpo))
        );
        $cuerpo = $normalizar($r['ACTION_STATEMENT']);
        $canonico = $normalizar('BEGIN
            SET NEW.creado_por = OLD.creado_por;
            SET NEW.fecha_creacion = OLD.fecha_creacion;
            SET NEW.fecha_modificacion = NOW();
        END');
        $alta_mysql = $normalizar('BEGIN
            IF NOT (
                @textilnet_alta_usuario <=> OLD.ID_Usuario
                AND OLD.ID_Rol = 2 AND NEW.ID_Rol = 2
                AND OLD.ID_Cliente IS NULL AND NEW.ID_Cliente IS NOT NULL
                AND OLD.fecha_modificacion IS NULL
                AND NEW.ID_Usuario = OLD.ID_Usuario
                AND OLD.creado_por <> OLD.ID_Usuario AND NEW.creado_por = OLD.ID_Usuario
                AND EXISTS (SELECT 1 FROM clientes WHERE ID_Cliente = NEW.ID_Cliente AND creado_por = OLD.ID_Usuario)
            ) THEN
                SET NEW.creado_por = OLD.creado_por;
            END IF;
            SET NEW.fecha_creacion = OLD.fecha_creacion;
            SET NEW.fecha_modificacion = NOW();
        END');
        $inicio_baja = $normalizar('BEGIN
            IF NEW.estatus = 0 AND OLD.estatus = 1 THEN
                SET NEW.fecha_borrado = IFNULL(NEW.fecha_borrado, NOW());
            ELSEIF NEW.estatus = 1 AND OLD.estatus = 0 THEN
                SET NEW.borrado_por = NULL;
                SET NEW.fecha_borrado = NULL;
            END IF;');
        $fin_baja = ';end';
        $con_baja = $cuerpo === $inicio_baja . $canonico . $fin_baja
                 || $cuerpo === $inicio_baja . $alta_mysql . $fin_baja;
        if ($con_baja) {
            $cuerpo = substr($cuerpo, strlen($inicio_baja), -strlen($fin_baja));
        }
        $tabla = $r['EVENT_OBJECT_TABLE'];
        $alta_usuario = $tabla === 'usuarios' && $cuerpo === $alta_mysql;
        if ($r['ACTION_TIMING'] !== 'BEFORE' || $r['EVENT_MANIPULATION'] !== 'UPDATE' || (!$alta_usuario && $cuerpo !== $canonico)) {
            throw new RuntimeException('Trigger MySQL sin equivalencia automática: ' . $r['TRIGGER_NAME']);
        }
        $creador = $alta_usuario
            ? "CASE WHEN TRY_CONVERT(int, SESSION_CONTEXT(N'textilnet_alta_usuario')) = d.[ID_Usuario]
                AND d.[ID_Rol] = 2 AND i.[ID_Rol] = 2 AND d.[ID_Cliente] IS NULL AND i.[ID_Cliente] IS NOT NULL
                AND d.[fecha_modificacion] IS NULL AND i.[ID_Usuario] = d.[ID_Usuario]
                AND d.[creado_por] <> d.[ID_Usuario] AND i.[creado_por] = d.[ID_Usuario]
                AND EXISTS (SELECT 1 FROM [dbo].[clientes] AS c WHERE c.[ID_Cliente] = i.[ID_Cliente] AND c.[creado_por] = d.[ID_Usuario])
                THEN i.[creado_por] ELSE d.[creado_por] END"
            : 'd.[creado_por]';
        $pk = array_keys($tablas[$tabla]['indices']['PRIMARY']['columnas']);
        $pk_lista = sinc_columnas($pk);
        $juntar = static fn($a, $b) => implode(' AND ', array_map(
            static fn($c) => $a . '.' . sinc_ident($c) . ' = ' . $b . '.' . sinc_ident($c), $pk
        ));
        $objeto = '[dbo].' . sinc_ident($r['TRIGGER_NAME']);
        $tabla_sql = '[dbo].' . sinc_ident($tabla);
        $columnas_baja = $con_baja ? ",
        [borrado_por] = CASE WHEN d.[estatus] = 0 AND i.[estatus] = 1 THEN NULL ELSE i.[borrado_por] END,
        [fecha_borrado] = CASE
            WHEN d.[estatus] = 1 AND i.[estatus] = 0 THEN COALESCE(i.[fecha_borrado], SYSDATETIME())
            WHEN d.[estatus] = 0 AND i.[estatus] = 1 THEN NULL
            ELSE i.[fecha_borrado] END" : '';
        $variable = '@trigger_' . count($lotes);
        $lotes[] = 'DECLARE ' . $variable . ' nvarchar(max) = ' . sinc_texto(
            'CREATE TRIGGER ' . $objeto . ' ON ' . $tabla_sql . " AFTER UPDATE AS
BEGIN
    IF ROWCOUNT_BIG() = 0 RETURN;
    SET NOCOUNT ON;
    IF TRIGGER_NESTLEVEL(OBJECT_ID(" . sinc_texto($objeto) . "), 'AFTER', 'DML') > 1 RETURN;
    IF EXISTS (SELECT {$pk_lista} FROM inserted EXCEPT SELECT {$pk_lista} FROM deleted)
        THROW 51003, 'No se puede cambiar la clave de un registro auditado.', 1;
    UPDATE t SET [creado_por] = {$creador}, [fecha_creacion] = d.[fecha_creacion], [fecha_modificacion] = SYSDATETIME(){$columnas_baja}
    FROM {$tabla_sql} AS t
    JOIN inserted AS i ON " . $juntar('t', 'i') . '
    JOIN deleted AS d ON ' . $juntar('i', 'd') . ";
END;"
        ) . '; EXEC sys.sp_executesql ' . $variable . ';';
    }

    return [$lotes, count($tablas), $total];
}
