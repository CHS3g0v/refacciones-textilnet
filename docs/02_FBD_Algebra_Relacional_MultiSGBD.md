# Capítulo V. Implementación en dos SGBD y anexos técnicos

## 5.1 Entornos y evidencia de implementación

El corte del 8 de diciembre de 2026 contiene **54 tablas, 612 columnas, 54 PK, 230 FK y 54 triggers de auditoría** en MariaDB y SQL Server. Las **768 filas** coincidieron por clave y valores, incluidas las dadas de baja. MariaDB es la base operativa y SQL Server Express es el destino para lecturas portables. La comprobación se describe en [Diseño y diccionario](01_FBD_Diseno_Diccionario_Normalizacion.md).

## 5.2 Comparativa técnica

| Aspecto | MariaDB 10.4.32 | SQL Server Express 17.0.1000.7 |
| --- | --- | --- |
| Identidad | `INT(11) AUTO_INCREMENT` o folio manual, según el esquema. | `INT IDENTITY(1,1)` para claves generadas. `IDENTITY_INSERT` copia los IDs y `DBCC CHECKIDENT` preserva el siguiente valor cuando procede. |
| Baja lógica | `estatus TINYINT(1) NOT NULL DEFAULT 1`. | `estatus BIT NOT NULL DEFAULT 1`. El exportador valida el dominio 0/1. |
| Autoría | `creado_por`, `modificado_por` y `borrado_por` usan `INT(11)` y referencian a `usuarios.ID_Usuario`. | Usa `INT` y conserva las tres FK. |
| Fechas y horas | `DATETIME`, `DATE` y `TIME`. `fecha_creacion` usa `CURRENT_TIMESTAMP()`. | `DATETIME2(0)`, `DATE` y `TIME(0)`. El valor predeterminado de creación usa `SYSDATETIME()`. |
| Texto | `VARCHAR` y `TEXT` con `utf8mb4`. | `NVARCHAR(n)` y `NVARCHAR(MAX)` con `Latin1_General_100_CI_AI_SC`. |
| Decimales | `DECIMAL(p,s)` para importes, tasas y horas. | Misma precisión y escala. |
| Unicidad nullable | El índice único permite múltiples filas con un componente nulo. | Índice único filtrado cuando hace falta reproducir esta semántica. |
| Referencias | `ON UPDATE CASCADE` en FK de autor de alta y modificación. En las demás se aplican `RESTRICT` o `SET NULL` según su definición. | `NO ACTION` traduce `RESTRICT` y evita cascadas múltiples en las FK de auditoría. Las FK se agregan con `WITH CHECK` al final de la carga. |
| Disparadores | `BEFORE UPDATE` por fila con `OLD` y `NEW`. | `AFTER UPDATE` por operación con `inserted` y `deleted`. Conserva autoría original, fecha de creación y reglas de baja. |
| Límite ordenado | `ORDER BY … LIMIT 5`. | `TOP (5)` con `ORDER BY`. |

## 5.3 Consultas de negocio en álgebra relacional y SQL

### Convenciones

En las expresiones siguientes, cada relación representa su conjunto de filas activas. C04 conserva la identificación histórica del producto aunque después se haya dado de baja.

`σ` selecciona filas, `π` proyecta atributos, `ρ` renombra atributos, `⋈` representa una reunión natural cuando no tiene subíndice y una reunión condicional cuando tiene predicado explícito. `⟕` denota reunión externa izquierda, `γ` agrupa y agrega, `∪` une conjuntos compatibles, `−` expresa diferencia o resta según el contexto, y `τ` ordena. `TOP₅` se usa como operador adicional de límite después del orden. En las proyecciones de la consulta C02, el renombrado deja como atributos comunes solo las claves de reunión. Los operadores de orden pertenecen al álgebra extendida y las pruebas de agregación reproducen el tratamiento SQL de `NULL`. Cuando se indica «SQL común», el mismo texto se ejecutó en ambos motores.

### C01 Catálogo de refacciones de costura industrial

**Enunciado de negocio.** Listar referencia, descripción comercial y precio de los productos de la categoría de refacciones para máquinas de coser industriales.

**Álgebra relacional.**

`π_{ID_Producto, sku, nombre, precio}(σ_{categoria = 'Refacciones máquinas de coser industriales'}(productos))`

**SQL común.**

```sql
SELECT ID_Producto, sku, nombre, precio
FROM productos
WHERE productos.estatus = 1 AND categoria = N'Refacciones máquinas de coser industriales'
ORDER BY nombre, ID_Producto;
```

### C02 Compatibilidad por marca y modelo

**Enunciado de negocio.** Identificar las piezas asociadas a un modelo que tiene marca vinculada. Cada fila corresponde a una pareja pieza–modelo.

**Álgebra relacional.**

`P = ρ_{ID_Pieza←ID_Producto}(π_{ID_Producto, sku, nombre}(productos)). C = π_{ID_Pieza, ID_ModeloMaquina}(compatibilidad_pieza_modelo). M = π_{ID_ModeloMaquina, ID_MarcaMaquina, Nombre_Modelo}(modelos_maquina). B = π_{ID_MarcaMaquina, Nombre_Marca}(marcas_maquinas).`

`π_{ID_Pieza, ID_ModeloMaquina, sku, nombre, Nombre_Marca, Nombre_Modelo}(P ⋈ C ⋈ M ⋈ B)`

**SQL común.**

```sql
SELECT p.ID_Producto, m.ID_ModeloMaquina, p.sku, p.nombre, b.Nombre_Marca, m.Nombre_Modelo
FROM productos p
INNER JOIN compatibilidad_pieza_modelo c ON c.estatus = 1 AND c.ID_Pieza = p.ID_Producto
INNER JOIN modelos_maquina m ON m.estatus = 1 AND m.ID_ModeloMaquina = c.ID_ModeloMaquina
INNER JOIN marcas_maquinas b ON b.estatus = 1 AND b.ID_MarcaMaquina = m.ID_MarcaMaquina
WHERE p.estatus = 1
ORDER BY p.ID_Producto, b.Nombre_Marca, m.Nombre_Modelo, m.ID_ModeloMaquina;
```

### C03 Reposición de existencias por almacén

**Enunciado de negocio.** Localizar existencias por debajo del mínimo configurado. Mostrar el faltante por registro de inventario; cuando la cantidad o el mínimo es nulo, no se puede evaluar la regla.

**Álgebra relacional.**

`I = σ_{Cantidad_Actual < Stock_Minimo}(inventario_fisico).`

`π_{ID_Inventario, Nombre_Almacen, sku, nombre, Cantidad_Actual, Stock_Minimo, (Stock_Minimo − Cantidad_Actual)→faltante}((I ⋈_{I.ID_Pieza = p.ID_Producto} productos p) ⋈_{I.ID_Almacen = a.ID_Almacen} almacenes a)`

**SQL común.**

```sql
SELECT i.ID_Inventario, a.Nombre_Almacen, p.sku, p.nombre, i.Cantidad_Actual, i.Stock_Minimo,
       i.Stock_Minimo - i.Cantidad_Actual AS faltante
FROM inventario_fisico i
INNER JOIN productos p ON p.estatus = 1 AND p.ID_Producto = i.ID_Pieza
INNER JOIN almacenes a ON a.estatus = 1 AND a.ID_Almacen = i.ID_Almacen
WHERE i.estatus = 1 AND i.Cantidad_Actual < i.Stock_Minimo
ORDER BY faltante DESC, i.ID_Inventario;
```

### C04 Cinco productos con mayor volumen vendido

**Enunciado de negocio.** Sumar unidades por producto de pedidos pagados, enviados o entregados (estados 2, 3 y 4). Mostrar hasta cinco productos con al menos cinco unidades. Los empates se ordenan por ID.

**Álgebra relacional.**

`D = detalle_pedidos d ⋈_{d.ID_Pedido = o.ID_Pedido} σ_{ID_EstatusPedido ∈ {2,3,4}}(pedidos o). V = γ_{ID_Producto; SUM(cantidad)→unidades}(D).`

`TOP₅(τ_{unidades DESC, ID_Producto ASC}(π_{ID_Producto, sku, nombre, unidades}(σ_{unidades ≥ 5}(V) ⋈ π_{ID_Producto, sku, nombre}(productos))))`

**SQL para MySQL / MariaDB.**

```sql
SELECT p.ID_Producto, p.sku, p.nombre, SUM(d.cantidad) AS unidades
FROM detalle_pedidos d
INNER JOIN pedidos o ON o.ID_Pedido = d.ID_Pedido
INNER JOIN productos p ON p.ID_Producto = d.ID_Producto
WHERE o.estatus = 1 AND d.estatus = 1 AND o.ID_EstatusPedido IN (2, 3, 4)
GROUP BY p.ID_Producto, p.sku, p.nombre
HAVING SUM(d.cantidad) >= 5
ORDER BY unidades DESC, p.ID_Producto ASC
LIMIT 5;
```

**T-SQL para SQL Server.**

```sql
SELECT TOP (5) p.ID_Producto, p.sku, p.nombre, SUM(d.cantidad) AS unidades
FROM detalle_pedidos d
INNER JOIN pedidos o ON o.ID_Pedido = d.ID_Pedido
INNER JOIN productos p ON p.ID_Producto = d.ID_Producto
WHERE o.estatus = 1 AND d.estatus = 1 AND o.ID_EstatusPedido IN (2, 3, 4)
GROUP BY p.ID_Producto, p.sku, p.nombre
HAVING SUM(d.cantidad) >= 5
ORDER BY unidades DESC, p.ID_Producto ASC;
```

### C05 Pedidos sin factura vinculada

**Enunciado de negocio.** Encontrar pedidos para los que no existe una factura del mismo cliente. Un resultado identifica un caso de control, porque el checkout vigente genera factura interna aun sin domicilio fiscal.

**Álgebra relacional.**

`O = π_{ID_Pedido, ID_Cliente}(pedidos). F = π_{ID_Pedido, ID_Cliente}(σ_{ID_Pedido IS NOT NULL}(facturas)).`

`π_{ID_Pedido, ID_Cliente, fecha, total}((O − F) ⋈ π_{ID_Pedido, ID_Cliente, fecha, total}(pedidos))`

**SQL común.**

```sql
SELECT o.ID_Pedido, o.ID_Cliente, o.fecha, o.total
FROM pedidos o
WHERE o.estatus = 1 AND NOT EXISTS (
    SELECT 1
    FROM facturas f
    WHERE f.estatus = 1 AND f.ID_Pedido = o.ID_Pedido AND f.ID_Cliente = o.ID_Cliente
)
ORDER BY o.ID_Pedido;
```

### C06 Clientes con alguna dirección registrada

**Enunciado de negocio.** Identificar clientes que tienen al menos una dirección registrada, de envío o de facturación. El resultado es un cliente por fila aunque tenga ambos tipos de dirección.

**Álgebra relacional.**

`E = π_{ID_Cliente}(σ_{ID_Cliente IS NOT NULL}(direcciones_envio)). F = π_{ID_Cliente}(σ_{ID_Cliente IS NOT NULL}(direcciones_facturacion)).`

`π_{ID_Cliente, RazonSocial_o_Nombre}((E ∪ F) ⋈ π_{ID_Cliente, RazonSocial_o_Nombre}(clientes))`

**SQL común.**

```sql
SELECT c.ID_Cliente, c.RazonSocial_o_Nombre
FROM clientes c
INNER JOIN (
    SELECT ID_Cliente FROM direcciones_envio WHERE estatus = 1 AND ID_Cliente IS NOT NULL
    UNION
    SELECT ID_Cliente FROM direcciones_facturacion WHERE estatus = 1 AND ID_Cliente IS NOT NULL
) d ON d.ID_Cliente = c.ID_Cliente
WHERE c.estatus = 1
ORDER BY c.ID_Cliente;
```

### C07 Cobros por método de pago

**Enunciado de negocio.** Resumir los registros de pago con método identificado. Distinguir los asociados a una factura y los que tienen ID_Factura nulo. SUM omite importes nulos como corresponde a SQL.

**Álgebra relacional.**

`P = pagos_cliente p ⋈_{p.ID_MetodoPago = m.ID_MetodoPago} metodos_pago m.`

`γ_{m.ID_MetodoPago, m.Descripcion; COUNT(*)→pagos, SUM(p.Monto_Pagado)→importe, COUNT(p.ID_Factura)→con_factura, (COUNT(*) − COUNT(p.ID_Factura))→sin_factura}(P)`

**SQL común.**

```sql
SELECT m.ID_MetodoPago, m.Descripcion, COUNT(*) AS pagos, SUM(p.Monto_Pagado) AS importe,
       COUNT(p.ID_Factura) AS con_factura, COUNT(*) - COUNT(p.ID_Factura) AS sin_factura
FROM pagos_cliente p
INNER JOIN metodos_pago m ON m.estatus = 1 AND m.ID_MetodoPago = p.ID_MetodoPago
WHERE p.estatus = 1
GROUP BY m.ID_MetodoPago, m.Descripcion
ORDER BY m.ID_MetodoPago;
```

### C08 Guías pendientes de entrega por paquetería

**Enunciado de negocio.** Dar seguimiento a guías de pedidos en preparación, tránsito o reparto (IDs 1, 2 y 3). Conservar la guía en el resultado aunque le falte paquetería.

**Álgebra relacional.**

`G = σ_{ID_EstatusEnvio ∈ {1,2,3}}(guias_envio). J = (G ⋈_{G.ID_Pedido = o.ID_Pedido ∧ G.ID_Cliente = o.ID_Cliente} pedidos o) ⋈_{G.ID_EstatusEnvio = e.ID_EstatusEnvio} estatus_envio e.`

`π_{G.ID_Guia, o.ID_Pedido, G.ID_Cliente, p.Nombre_Empresa, e.Descripcion, G.FechaEntrega_Estimada}(J ⟕_{G.ID_Paqueteria = p.ID_Paqueteria} paqueterias p)`

**SQL común.**

```sql
SELECT g.ID_Guia, o.ID_Pedido, g.ID_Cliente, p.Nombre_Empresa, e.Descripcion,
       g.FechaEntrega_Estimada
FROM guias_envio g
INNER JOIN pedidos o ON o.estatus = 1 AND o.ID_Pedido = g.ID_Pedido AND o.ID_Cliente = g.ID_Cliente
INNER JOIN estatus_envio e ON e.estatus = 1 AND e.ID_EstatusEnvio = g.ID_EstatusEnvio
LEFT JOIN paqueterias p ON p.estatus = 1 AND p.ID_Paqueteria = g.ID_Paqueteria
WHERE g.estatus = 1 AND g.ID_EstatusEnvio IN (1, 2, 3)
ORDER BY g.ID_Guia;
```

### C09 Clientes con compras recurrentes

**Enunciado de negocio.** Contar pedidos pagados, enviados o entregados por cliente y sumar el total registrado de los clientes con al menos dos pedidos de esos estados.

**Álgebra relacional.**

`V = σ_{ID_EstatusPedido ∈ {2,3,4}}(pedidos). R = γ_{ID_Cliente; COUNT(*)→pedidos_validos, SUM(total)→importe_total}(V).`

`π_{ID_Cliente, RazonSocial_o_Nombre, pedidos_validos, importe_total}(σ_{pedidos_validos ≥ 2}(R) ⋈ π_{ID_Cliente, RazonSocial_o_Nombre}(clientes))`

**SQL común.**

```sql
SELECT c.ID_Cliente, c.RazonSocial_o_Nombre, COUNT(*) AS pedidos_validos, SUM(o.total) AS importe_total
FROM clientes c
INNER JOIN pedidos o ON o.ID_Cliente = c.ID_Cliente
WHERE c.estatus = 1 AND o.estatus = 1 AND o.ID_EstatusPedido IN (2, 3, 4)
GROUP BY c.ID_Cliente, c.RazonSocial_o_Nombre
HAVING COUNT(*) >= 2
ORDER BY importe_total DESC, c.ID_Cliente;
```

### C10 Cuentas por pagar vencidas a una fecha de corte

**Enunciado de negocio.** Listar las cuentas de proveedores con saldo positivo y vencimiento anterior al 8 de diciembre de 2026. Se muestra la moneda de origen de la orden. La aplicación registra por separado el saldo de la cuenta en MXN.

**Álgebra relacional.**

`C = σ_{Saldo_Pendiente > 0 ∧ Fecha_Vencimiento < DATE(2026-12-08)}(cuentas_por_pagar). J = (C ⋈_{C.ID_Proveedor = p.ID_Proveedor} proveedores p) ⟕_{C.ID_Orden = o.ID_Orden} ordenes_compra o.`

`π_{C.ID_CuentaPagar, p.Razon_Social, C.Fecha_Vencimiento, C.Saldo_Pendiente, m.Nombre_Moneda}(J ⟕_{o.ID_Moneda = m.ID_Moneda} monedas m)`

**SQL común.**

```sql
SELECT c.ID_CuentaPagar, p.Razon_Social, c.Fecha_Vencimiento, c.Saldo_Pendiente, m.Nombre_Moneda
FROM cuentas_por_pagar c
INNER JOIN proveedores p ON p.estatus = 1 AND p.ID_Proveedor = c.ID_Proveedor
LEFT JOIN ordenes_compra o ON o.estatus = 1 AND o.ID_Orden = c.ID_Orden
LEFT JOIN monedas m ON m.estatus = 1 AND m.ID_Moneda = o.ID_Moneda
WHERE c.estatus = 1 AND c.Saldo_Pendiente > 0 AND c.Fecha_Vencimiento < CAST('2026-12-08' AS DATE)
ORDER BY c.Fecha_Vencimiento, c.ID_CuentaPagar;
```

### Resultados observados

Las diez consultas se ejecutaron en ambos motores en el corte del **8 de diciembre de 2026**. C04 empleó la variante propia de cada dialecto. Se compararon las filas devueltas y los valores resultaron equivalentes en las diez consultas.

| Consulta | C01 | C02 | C03 | C04 | C05 | C06 | C07 | C08 | C09 | C10 |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Filas por motor | 6 | 41 | 9 | 1 | 0 | 2 | 2 | 2 | 1 | 8 |

## Anexo A. Scripts de creación, carga y triggers

El respaldo lógico de MariaDB reúne estructura, datos y triggers. El archivo T-SQL se produce con `sincronizar_sqlserver.php`. Este último declara la base esperada, adquiere un bloqueo de importación y crea las tablas con restricciones e índices. Después inserta **todas** las filas, valida las FK, crea los triggers y confirma la carga. Los respaldos completos contienen datos de prueba y hashes de acceso. Se almacenan fuera del directorio web.

## Anexo C. Instalación y demostración del Hot Swap

### C.1 Aplicación y base operativa

1. Ubicar el proyecto en `C:\xampp\htdocs\proyecto_refacciones`, iniciar Apache y el servicio MySQL de XAMPP, y comprobar el acceso a `http://localhost/proyecto_refacciones/`.
2. Para una instalación limpia, importar el respaldo MariaDB completo con phpMyAdmin o la consola en un destino dedicado. Comprobar el nombre `refacciones_textilnet`, las 54 tablas, los 54 triggers y las FK.
3. Confirmar que PHP dispone de `mysqli` y de `sqlsrv` para la demostración de doble motor. `config/conexion.php` establece `mysql` como valor predeterminado.

### C.2 Generación e importación de la réplica

1. En SQLEXPRESS, preparar una base vacía con el nombre configurado para la copia. Puede usarse una nueva base de demostración para conservar una réplica previa.
2. Desde PowerShell, ejecutar el exportador de PHP. En este ejemplo, `Documentos\RespaldosTextilNet` debe existir y el nombre de archivo debe ser nuevo.

   ```powershell
   Set-Location 'C:\xampp\htdocs\proyecto_refacciones'
   $env:TEXTILNET_SQL_DATABASE = 'RefaccionesTextilNet'
   $respaldo = Join-Path ([Environment]::GetFolderPath('MyDocuments')) 'RespaldosTextilNet\TextilNet-corte.sql'
   & 'C:\xampp\php\php.exe' .\sincronizar_sqlserver.php "--export=$respaldo"
   ```

3. Abrir la salida en SSMS, elegir la base vacía declarada y ejecutar el script. Como alternativa, añadir `--aplicar` al comando para que el controlador `sqlsrv` cargue los lotes directamente en ese destino. La instalación del sitio debe recibir el mismo `TEXTILNET_SQL_DATABASE` cuando use un nombre distinto al valor predeterminado.
4. Comparar las tablas, columnas, FK confiables y triggers. Si se generó una baja de prueba, comprobar la misma PK y los valores `estatus`, `borrado_por` y `fecha_borrado` en ambos motores.

#### Actualización de la copia en SQL Server (reimportación limpia)

El importador exige un destino vacío. En una actualización, preparar una segunda base vacía, exportar con su nombre y comprobar la paridad antes de configurarla como réplica del sitio. Así se conserva la copia anterior durante la verificación y se evitan conflictos de objetos. El flujo actual es una reconstrucción por lotes, sin actualización incremental de una base poblada.

### C.3 Demostración de conmutación

1. Iniciar sesión como administrador y abrir **Auditoría y Bitácora**.
2. Seleccionar **SQL Server**. El sistema valida la conexión y el esquema de baja lógica y guarda el motor de lectura en la sesión.
3. Verificar la lectura de la bitácora en la réplica y volver a **MariaDB (MySQL)** con el mismo control. Las transacciones siguen atendidas por MariaDB. Las vistas directas de MariaDB conservan su origen y las lecturas portables siguen la selección del administrador.

### C.4 Diagnóstico de instalación

Si falla la selección, revisar la extensión `sqlsrv`, la disponibilidad de la instancia `localhost\SQLEXPRESS`, el nombre de base y la presencia de los 162 campos de baja. Si hay diferencia de registros, comparar el momento de la última importación con las escrituras recientes en MariaDB. La conmutación de lectura y la sincronización por lotes se ejecutan de manera independiente.
