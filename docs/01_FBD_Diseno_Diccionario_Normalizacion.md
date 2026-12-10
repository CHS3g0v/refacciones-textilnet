# Capítulo III. Diseño y normalización de la base de datos

## 3.1 Alcance y verificación

La aplicación opera sobre `refacciones_textilnet` en MariaDB 10.4.32 de XAMPP. `RefaccionesTextilNet` es su réplica de lectura en SQL Server Express 17.0.1000.7. El corte del **8 de diciembre de 2026** se verificó directamente en ambos motores. Se comparó la estructura y se cotejaron las filas por clave primaria y valor, con equivalencia para las representaciones de fechas, decimales y valores booleanos de los controladores.

| Indicador | MariaDB | SQL Server |
| --- | ---: | ---: |
| Tablas de aplicación | 54 | 54 |
| Columnas totales | 612 | 612 |
| PK | 54 | 54 |
| FK declaradas | 230 | 230 |
| FK de negocio / de auditoría | 68 / 162 | 68 / 162 |
| Campos de auditoría por tabla / en total | 7 / 378 | 7 / 378 |
| Disparadores de actualización | 54 BEFORE | 54 AFTER |
| Filas totales / dadas de baja | 768 / 2 | 768 / 2 |

Se buscó un padre para cada fila con todos los componentes de su FK informados. El diagnóstico de MariaDB devolvió **0 referencias huérfanas**. Las FK de SQL Server estaban habilitadas y confiables. El grafo no dirigido de FK contiene un componente de **54 tablas**, incluso al excluir las referencias de auditoría. Este criterio mide conectividad del esquema. La presencia de una FK anulable permite filas que aún carezcan de ese vínculo.

## 3.2 Arquitectura y nomenclatura del modelo relacional

Las tablas usan `snake_case`. Los nombres estandarizados incluyen `estatus_envio`, `estatus_servicio`, `equipos_cliente`, `ordenes_servicio`, `refacciones_usadas_servicio`, `tecnicos_asignados` y `tipos_servicio_tecnico`. Todas las PK y columnas de las FK **de negocio** usan el prefijo `ID_`, como `ID_Usuario`, `ID_Cliente`, `ID_Producto`, `ID_Pedido` e `ID_OrdenServicio`. Las tres columnas de auditoría con FK conservan su nombre semántico: `creado_por`, `modificado_por` y `borrado_por`. Las tablas pueden usar un nombre distinto al del extremo referenciado, como `compatibilidad_pieza_modelo.ID_Pieza → productos.ID_Producto`.

La consulta a metadatos confirmó que `departamentos` tiene **0 columnas** llamadas `PresupuestoMensual`. Los **26 modelos** registrados referencian un tipo válido en `tipos_maquinas`. El campo `modelos_maquina.ID_TipoMaquina` es anulable en el esquema y el formulario administrativo permite clasificar modelos sin tipo al guardarlos. Hay **6 productos activos** sin vínculos activos con modelos en el corte. El listado los presenta como **Sin asignar** y el guardado de una ficha exige al menos un modelo.

### 3.2.1 Distribución por módulos

| Módulo | Tablas | Total |
| --- | --- | ---: |
| Seguridad y auditoría | `usuarios`, `roles`, `bitacora_acceso`, `estatus_entidad` | 4 |
| Catálogo e inventario | `productos`, `marcas_maquinas`, `modelos_maquina`, `tipos_maquinas`, `compatibilidad_pieza_modelo`, `almacenes`, `inventario_fisico`, `historial_movimientos_inventario`, `tipos_movimiento_inventario` | 9 |
| Ventas y facturación | `clientes`, `tipos_cliente`, `direcciones_envio`, `direcciones_facturacion`, `pedidos`, `detalle_pedidos`, `estatus_pedidos`, `facturas`, `impuestos`, `guias_envio`, `estatus_envio`, `paqueterias`, `pagos_cliente`, `metodos_pago` | 14 |
| Compras y proveedores | `proveedores`, `condiciones_pago`, `monedas`, `tipos_cambio`, `ordenes_compra`, `detalle_orden_compra`, `estatus_orden_compra`, `recepciones_mercancia`, `detalle_recepcion`, `motivos_rechazo`, `cuentas_por_pagar`, `pagos_proveedor`, `estatus_financiero` | 13 |
| Servicio técnico | `equipos_cliente`, `ordenes_servicio`, `tipos_servicio_tecnico`, `estatus_servicio`, `tecnicos_asignados`, `refacciones_usadas_servicio` | 6 |
| Recursos humanos | `departamentos`, `puestos`, `turnos`, `empleados` | 4 |
| Catálogos geográficos | `paises`, `estados`, `municipios`, `colonias` | 4 |

Para el conteo de catálogos planos se consideran los atributos de negocio de cada tabla. Se excluyen los siete campos transversales de auditoría. Hay 15 tablas con solo identificador y nombre o descripción. Tres reciben FK de otras tablas de referencia: `marcas_maquinas` y `tipos_maquinas` clasifican modelos, mientras `departamentos` agrupa puestos. Quedan **12 catálogos planos, 22.22 % de las 54 tablas**. El criterio literal que incluye las tres referencias estructurales da **27.78 %**. La geografía forma una jerarquía de cuatro niveles y se separa del conteo de catálogos planos.

Los 12 catálogos planos son `estatus_entidad`, `estatus_envio`, `estatus_financiero`, `estatus_orden_compra`, `estatus_pedidos`, `estatus_servicio`, `metodos_pago`, `motivos_rechazo`, `paqueterias`, `tipos_cliente`, `tipos_movimiento_inventario` y `tipos_servicio_tecnico`.

### 3.2.2 Trazabilidad operativa e integridad

| Flujo | Cadena principal | Regla verificable |
| --- | --- | --- |
| Abastecimiento | `proveedores` → `ordenes_compra` / `detalle_orden_compra` → `recepciones_mercancia` / `detalle_recepcion` → `inventario_fisico` | La orden conserva moneda e importes. El registro de recepción indica el almacén y la mercancía aceptada incrementa las existencias. Una cantidad rechazada exige un motivo del catálogo. |
| Cuentas de proveedor | `ordenes_compra` → `cuentas_por_pagar` → `pagos_proveedor` | La cuenta queda expresada en MXN con el tipo vigente. El abono se registra en transacción y reduce el saldo. |
| Kardex | `historial_movimientos_inventario` → `productos` y `tipos_movimiento_inventario` | Registra entradas por compra, salidas por venta y salidas por servicio. Las observaciones pueden conservar folios o almacenes como texto. El historial carece de FK directas a los documentos operativos que originan esos movimientos. |
| Venta | `usuarios` / `clientes` → `pedidos` → `detalle_pedidos` | La FK compuesta del encabezado verifica la pareja cuenta–cliente y cada partida identifica el producto y el precio pactado. |
| Facturación y envío | `pedidos` → `facturas` → `pagos_cliente`, y `pedidos` → `guias_envio` | Factura y guía enlazan al mismo cliente del pedido mediante FK compuestas. La guía también verifica el cliente del domicilio de entrega. El checkout genera una factura interna y enlaza el pago de demostración con `ID_Factura`, incluso cuando la dirección de facturación queda en `NULL`. El esquema admite `pagos_cliente.ID_Factura = NULL` y el detalle administrativo contempla registros previos que solo tienen `Comprobante` con referencia `SIM-PED-`. |
| Taller | `equipos_cliente` → `ordenes_servicio` → `refacciones_usadas_servicio` y `tecnicos_asignados` | La aplicación verifica la compra elegible, registra personal de Servicio Técnico y descuenta el inventario al consumir una pieza. El nexo del equipo con el pedido se valida en PHP mediante cliente, partida, referencia y serie generada. |

Los documentos operativos conservan sus partidas si se da de baja un producto. Los reportes históricos pueden seguir recuperando su nombre y SKU. La FK compuesta de factura, guía o pedido conserva el orden de sus columnas y permite omitir la comprobación de la pareja si alguno de sus componentes es `NULL`, de acuerdo con la semántica de ambos gestores.

## 3.3 Justificación de normalización

Una dependencia funcional `X → Y` indica que el valor de `X` determina el de `Y` en toda instancia válida. La 1FN exige valores atómicos para el dominio utilizado. La 2FN elimina dependencias parciales de atributos no primos respecto de una clave candidata compuesta. La 3FN exige que el determinante de cada dependencia no trivial sea superclave o que el atributo determinado sea primo. BCNF exige una superclave como determinante en todos los casos.

| Ejemplo del esquema | 1FN | 2FN | 3FN y BCNF |
| --- | --- | --- | --- |
| Productos, marcas, modelos y compatibilidad | Cada compatibilidad es una fila con una sola pieza y un solo modelo. | El par `(ID_Pieza, ID_ModeloMaquina)` determina `Notas_Compatibilidad`. Los atributos propios de un solo extremo se guardan en su tabla. | `ID_ModeloMaquina` referencia a `ID_MarcaMaquina` y `ID_TipoMaquina`. Las descripciones de marca y tipo se almacenan en sus catálogos. En las tablas de referencia y el vínculo, los determinantes analizados son sus claves. |
| Geografía y domicilios | Cada domicilio es una fila. El C.P. se guarda como un dato textual en `colonias`. | Cada nivel y cada domicilio tiene una PK de un solo atributo, por lo que esa clave carece de subconjuntos propios no vacíos. | Se separan `paises`, `estados`, `municipios` y `colonias` para evitar copiar los nombres de niveles superiores. Las descripciones dependen de la clave de su propio nivel. |
| Encabezado y partidas de pedido | Cada artículo se representa en una fila de `detalle_pedidos`. | El detalle usa `ID_Detalle` y el encabezado usa `ID_Pedido`. Los datos del pedido que se compartirían entre partidas permanecen en el encabezado. | `ID_Pedido` determina los datos del encabezado y `ID_Detalle` los de la partida. `productos` conserva el precio vigente y el detalle conserva el valor histórico de esa operación. |

Las entidades nucleares analizadas satisfacen 3FN y BCNF para las dependencias funcionales identificadas en su diseño. Los subtotales, importes y referencias repetidas que aparecen a continuación se evalúan por separado. La observación de una muestra no permite declarar dependencias adicionales ni certificar todas las relaciones de forma indiscriminada.

### 3.3.1 Desnormalizaciones controladas justificadas

- **Precios e importes históricos.** `detalle_pedidos.precio_unitario` conserva el precio de la venta y puede diferir del catálogo actual. Las cantidades, subtotales y totales se calculan dentro de la transacción para que el documento se pueda consultar después de cambios de precio.
- **Cliente en claves compuestas.** `ID_Cliente` acompaña al ID del documento o domicilio en pedidos, facturas y guías. Estas FK permiten verificar a nivel de datos que ambos extremos pertenecen al mismo cliente.
- **Auditoría por fila.** Los identificadores de autor y los instantes de creación, modificación y baja se guardan con cada fila. Se conserva quién realizó cada acción resumida y se recupera el nombre desde `usuarios`. Las columnas representan el estado de auditoría más reciente y la bitácora de acceso conserva sus propios eventos.

## 3.4 Diccionario de datos completo

Los tipos se muestran en orden **MariaDB / SQL Server**. **PK** significa clave primaria, **FK** clave foránea y **UK** índice o restricción de unicidad. Las FK compuestas se detallan por tuplas al pie de las tablas. «Sin DEFAULT» significa que MariaDB no declara un valor predeterminado explícito. La generación de identidad se anota junto al tipo.

### 3.4.1 Seguridad y auditoría

#### `usuarios`

Cuentas de acceso con rol y, cuando corresponde, vínculo al cliente comercial.

| Columna | Tipo de dato | Nulo | Llave | Valor por defecto (MariaDB) | Descripción |
| --- | --- | --- | --- | --- | --- |
| `ID_Usuario` | `INT(11) AUTO_INCREMENT` / `INT IDENTITY(1,1)` | No | PK · UK `uk_usuario_cliente` | Sin DEFAULT | Identificador de la cuenta. Generación automática. |
| `nombre` | `VARCHAR(100)` / `NVARCHAR(100)` | No | — | Sin DEFAULT | Nombre de la persona que usa la cuenta. |
| `correo` | `VARCHAR(100)` / `NVARCHAR(100)` | No | UK `correo` | Sin DEFAULT | Correo de acceso, obligatorio y único. |
| `password` | `VARCHAR(255)` / `NVARCHAR(255)` | No | — | Sin DEFAULT | Cadena que contiene el hash de la contraseña. La aplicación usa bcrypt. |
| `ID_Rol` | `INT(11)` / `INT` | No | FK `usuarios_ibfk_1` → `roles.ID_Rol` | `2` | Rol de acceso registrado en el servidor. Predeterminado `2`. |
| `ID_Cliente` | `INT(11)` / `INT` | Sí | UK `uk_usuario_cliente` · FK `fk_usuarios_cliente` → `clientes.ID_Cliente` | `NULL` | Cliente comercial asociado. Puede ser nulo cuando la cuenta no pertenece a un cliente. |
| `creado_por` | `INT(11)` / `INT` | No | FK `fk_aud_c_usuarios` → `usuarios.ID_Usuario` | `1` | Identificador del autor del alta, protegido por el disparador de auditoría. |
| `fecha_creacion` | `DATETIME` / `DATETIME2(0)` | No | — | `current_timestamp()` | Fecha y hora de alta, preservada en las actualizaciones. |
| `modificado_por` | `INT(11)` / `INT` | Sí | FK `fk_aud_m_usuarios` → `usuarios.ID_Usuario` | `NULL` | Identificador del usuario que realizó la última modificación registrada. |
| `fecha_modificacion` | `DATETIME` / `DATETIME2(0)` | Sí | — | `NULL` | Fecha y hora de actualización fijada por el trigger. |
| `estatus` | `TINYINT(1)` / `BIT` | No | — | `1` | Vigencia de la fila. 1 indica activo y 0 indica baja lógica. |
| `borrado_por` | `INT(11)` / `INT` | Sí | FK `fk_usuarios_borrado_por` → `usuarios.ID_Usuario` | `NULL` | Identificador del usuario que dio de baja la fila. Se limpia al reactivarla. |
| `fecha_borrado` | `DATETIME` / `DATETIME2(0)` | Sí | — | `NULL` | Fecha de baja lógica. El trigger la completa si falta y la limpia al reactivar. |

- UK `uk_usuario_cliente` · `(ID_Usuario, ID_Cliente)`.

#### `roles`

Perfiles de acceso del sistema.

| Columna | Tipo de dato | Nulo | Llave | Valor por defecto (MariaDB) | Descripción |
| --- | --- | --- | --- | --- | --- |
| `ID_Rol` | `INT(11)` / `INT` | No | PK | Sin DEFAULT | Identificador de rol. La aplicación usa 1 para administrador y 2 para cliente. |
| `rol` | `VARCHAR(50)` / `NVARCHAR(50)` | Sí | — | `NULL` | Nombre corto del rol. |
| `Descripcion` | `VARCHAR(150)` / `NVARCHAR(150)` | Sí | — | `NULL` | Descripción de las funciones de acceso. |
| `creado_por` | `INT(11)` / `INT` | No | FK `fk_aud_c_roles` → `usuarios.ID_Usuario` | `1` | Identificador del autor del alta, protegido por el disparador de auditoría. |
| `fecha_creacion` | `DATETIME` / `DATETIME2(0)` | No | — | `current_timestamp()` | Fecha y hora de alta, preservada en las actualizaciones. |
| `modificado_por` | `INT(11)` / `INT` | Sí | FK `fk_aud_m_roles` → `usuarios.ID_Usuario` | `NULL` | Identificador del usuario que realizó la última modificación registrada. |
| `fecha_modificacion` | `DATETIME` / `DATETIME2(0)` | Sí | — | `NULL` | Fecha y hora de actualización fijada por el trigger. |
| `estatus` | `TINYINT(1)` / `BIT` | No | — | `1` | Vigencia de la fila. 1 indica activo y 0 indica baja lógica. |
| `borrado_por` | `INT(11)` / `INT` | Sí | FK `fk_roles_borrado_por` → `usuarios.ID_Usuario` | `NULL` | Identificador del usuario que dio de baja la fila. Se limpia al reactivarla. |
| `fecha_borrado` | `DATETIME` / `DATETIME2(0)` | Sí | — | `NULL` | Fecha de baja lógica. El trigger la completa si falta y la limpia al reactivar. |

#### `bitacora_acceso`

Intentos de autenticación. Puede conservar un intento sin usuario identificado o después de eliminar su cuenta.

| Columna | Tipo de dato | Nulo | Llave | Valor por defecto (MariaDB) | Descripción |
| --- | --- | --- | --- | --- | --- |
| `ID_Bitacora` | `INT(11) AUTO_INCREMENT` / `INT IDENTITY(1,1)` | No | PK | Sin DEFAULT | Folio del intento. Generación automática. |
| `ID_Usuario` | `INT(11)` / `INT` | Sí | FK `fk_bitacora_usuario` → `usuarios.ID_Usuario` | `NULL` | Cuenta identificada en el intento, cuando se conoce. |
| `correo_intento` | `VARCHAR(150)` / `NVARCHAR(150)` | No | — | Sin DEFAULT | Correo presentado al iniciar sesión. |
| `exito` | `TINYINT(1)` / `SMALLINT` | No | — | `0` | Resultado usado por la aplicación: 1 permitido y 0 denegado. MariaDB admite el intervalo de TINYINT con signo. SQL Server restringe el rango a −128…127. Predeterminado `0`. |
| `ip_origen` | `VARCHAR(45)` / `NVARCHAR(45)` | No | — | Sin DEFAULT | Dirección IP de origen, con espacio para IPv4 o IPv6. |
| `fecha_evento` | `DATETIME` / `DATETIME2(0)` | No | — | `current_timestamp()` | Fecha y hora del intento. Predeterminado `current_timestamp()`. |
| `creado_por` | `INT(11)` / `INT` | No | FK `fk_aud_c_bitacora_acceso` → `usuarios.ID_Usuario` | `1` | Identificador del autor del alta, protegido por el disparador de auditoría. |
| `fecha_creacion` | `DATETIME` / `DATETIME2(0)` | No | — | `current_timestamp()` | Fecha y hora de alta, preservada en las actualizaciones. |
| `modificado_por` | `INT(11)` / `INT` | Sí | FK `fk_aud_m_bitacora_acceso` → `usuarios.ID_Usuario` | `NULL` | Identificador del usuario que realizó la última modificación registrada. |
| `fecha_modificacion` | `DATETIME` / `DATETIME2(0)` | Sí | — | `NULL` | Fecha y hora de actualización fijada por el trigger. |
| `estatus` | `TINYINT(1)` / `BIT` | No | — | `1` | Vigencia de la fila. 1 indica activo y 0 indica baja lógica. |
| `borrado_por` | `INT(11)` / `INT` | Sí | FK `fk_bitacora_acceso_borrado_por` → `usuarios.ID_Usuario` | `NULL` | Identificador del usuario que dio de baja la fila. Se limpia al reactivarla. |
| `fecha_borrado` | `DATETIME` / `DATETIME2(0)` | Sí | — | `NULL` | Fecha de baja lógica. El trigger la completa si falta y la limpia al reactivar. |

#### `estatus_entidad`

Estados de habilitación compartidos entre clientes, proveedores y empleados.

| Columna | Tipo de dato | Nulo | Llave | Valor por defecto (MariaDB) | Descripción |
| --- | --- | --- | --- | --- | --- |
| `ID_EstatusEntidad` | `INT(11) AUTO_INCREMENT` / `INT IDENTITY(1,1)` | No | PK | Sin DEFAULT | Identificador del estado de entidad. Generación automática. |
| `descripcion` | `VARCHAR(50)` / `NVARCHAR(50)` | No | — | Sin DEFAULT | Nombre descriptivo del estado. ID 1 corresponde a Activo. |
| `creado_por` | `INT(11)` / `INT` | No | FK `fk_aud_c_estatus_entidad` → `usuarios.ID_Usuario` | `1` | Identificador del autor del alta, protegido por el disparador de auditoría. |
| `fecha_creacion` | `DATETIME` / `DATETIME2(0)` | No | — | `current_timestamp()` | Fecha y hora de alta, preservada en las actualizaciones. |
| `modificado_por` | `INT(11)` / `INT` | Sí | FK `fk_aud_m_estatus_entidad` → `usuarios.ID_Usuario` | `NULL` | Identificador del usuario que realizó la última modificación registrada. |
| `fecha_modificacion` | `DATETIME` / `DATETIME2(0)` | Sí | — | `NULL` | Fecha y hora de actualización fijada por el trigger. |
| `estatus` | `TINYINT(1)` / `BIT` | No | — | `1` | Vigencia de la fila. 1 indica activo y 0 indica baja lógica. |
| `borrado_por` | `INT(11)` / `INT` | Sí | FK `fk_estatus_entidad_borrado_por` → `usuarios.ID_Usuario` | `NULL` | Identificador del usuario que dio de baja la fila. Se limpia al reactivarla. |
| `fecha_borrado` | `DATETIME` / `DATETIME2(0)` | Sí | — | `NULL` | Fecha de baja lógica. El trigger la completa si falta y la limpia al reactivar. |

### 3.4.2 Catálogo e inventario

#### `productos`

Catálogo de refacciones y otros artículos. La compatibilidad se resuelve con la tabla puente.

| Columna | Tipo de dato | Nulo | Llave | Valor por defecto (MariaDB) | Descripción |
| --- | --- | --- | --- | --- | --- |
| `ID_Producto` | `INT(11) AUTO_INCREMENT` / `INT IDENTITY(1,1)` | No | PK | Sin DEFAULT | Identificador del producto. Generación automática. |
| `sku` | `VARCHAR(50)` / `NVARCHAR(50)` | Sí | UK `sku` | `NULL` | Referencia comercial o SKU. Si existe, es única. |
| `nombre` | `VARCHAR(150)` / `NVARCHAR(150)` | No | — | Sin DEFAULT | Nombre comercial. Los datos antiguos pueden incluir un sufijo de marca mostrado por separado en la aplicación. |
| `precio` | `DECIMAL(10,2)` / `DECIMAL(10,2)` | No | — | Sin DEFAULT | Precio vigente en el catálogo. |
| `categoria` | `VARCHAR(50)` / `NVARCHAR(50)` | No | — | Sin DEFAULT | Categoría comercial almacenada como texto. La clasificación técnica se resuelve por compatibilidad. |
| `descripcion` | `TEXT` / `NVARCHAR(MAX)` | No | — | Sin DEFAULT | Descripción de la pieza. |
| `imagen` | `VARCHAR(100)` / `NVARCHAR(100)` | No | — | Sin DEFAULT | Nombre del archivo de imagen. En el taller puede guardarse vacío. |
| `creado_por` | `INT(11)` / `INT` | No | FK `fk_aud_c_productos` → `usuarios.ID_Usuario` | `1` | Identificador del autor del alta, protegido por el disparador de auditoría. |
| `fecha_creacion` | `DATETIME` / `DATETIME2(0)` | No | — | `current_timestamp()` | Fecha y hora de alta, preservada en las actualizaciones. |
| `modificado_por` | `INT(11)` / `INT` | Sí | FK `fk_aud_m_productos` → `usuarios.ID_Usuario` | `NULL` | Identificador del usuario que realizó la última modificación registrada. |
| `fecha_modificacion` | `DATETIME` / `DATETIME2(0)` | Sí | — | `NULL` | Fecha y hora de actualización fijada por el trigger. |
| `estatus` | `TINYINT(1)` / `BIT` | No | — | `1` | Vigencia de la fila. 1 indica activo y 0 indica baja lógica. |
| `borrado_por` | `INT(11)` / `INT` | Sí | FK `fk_productos_borrado_por` → `usuarios.ID_Usuario` | `NULL` | Identificador del usuario que dio de baja la fila. Se limpia al reactivarla. |
| `fecha_borrado` | `DATETIME` / `DATETIME2(0)` | Sí | — | `NULL` | Fecha de baja lógica. El trigger la completa si falta y la limpia al reactivar. |

#### `marcas_maquinas`

Marcas de maquinaria usadas en compatibilidad y equipos del cliente.

| Columna | Tipo de dato | Nulo | Llave | Valor por defecto (MariaDB) | Descripción |
| --- | --- | --- | --- | --- | --- |
| `ID_MarcaMaquina` | `INT(11)` / `INT` | No | PK | Sin DEFAULT | Identificador de marca asignado manualmente. |
| `Nombre_Marca` | `VARCHAR(100)` / `NVARCHAR(100)` | Sí | — | `NULL` | Nombre de la marca. La BD no impone unicidad por nombre. |
| `creado_por` | `INT(11)` / `INT` | No | FK `fk_aud_c_marcas_maquinas` → `usuarios.ID_Usuario` | `1` | Identificador del autor del alta, protegido por el disparador de auditoría. |
| `fecha_creacion` | `DATETIME` / `DATETIME2(0)` | No | — | `current_timestamp()` | Fecha y hora de alta, preservada en las actualizaciones. |
| `modificado_por` | `INT(11)` / `INT` | Sí | FK `fk_aud_m_marcas_maquinas` → `usuarios.ID_Usuario` | `NULL` | Identificador del usuario que realizó la última modificación registrada. |
| `fecha_modificacion` | `DATETIME` / `DATETIME2(0)` | Sí | — | `NULL` | Fecha y hora de actualización fijada por el trigger. |
| `estatus` | `TINYINT(1)` / `BIT` | No | — | `1` | Vigencia de la fila. 1 indica activo y 0 indica baja lógica. |
| `borrado_por` | `INT(11)` / `INT` | Sí | FK `fk_marcas_maquinas_borrado_por` → `usuarios.ID_Usuario` | `NULL` | Identificador del usuario que dio de baja la fila. Se limpia al reactivarla. |
| `fecha_borrado` | `DATETIME` / `DATETIME2(0)` | Sí | — | `NULL` | Fecha de baja lógica. El trigger la completa si falta y la limpia al reactivar. |

#### `modelos_maquina`

Modelos de maquinaria organizados por marca y tipo.

| Columna | Tipo de dato | Nulo | Llave | Valor por defecto (MariaDB) | Descripción |
| --- | --- | --- | --- | --- | --- |
| `ID_ModeloMaquina` | `INT(11)` / `INT` | No | PK | Sin DEFAULT | Identificador de modelo asignado manualmente. |
| `ID_MarcaMaquina` | `INT(11)` / `INT` | Sí | FK `modelos_maquina_ibfk_1` → `marcas_maquinas.ID_MarcaMaquina` | `NULL` | Marca fabricante del modelo. |
| `ID_TipoMaquina` | `INT(11)` / `INT` | Sí | FK `modelos_maquina_ibfk_2` → `tipos_maquinas.ID_TipoMaquina` | `NULL` | Tipo de máquina. Los 26 modelos del corte tienen una referencia válida y la definición admite NULL. |
| `Nombre_Modelo` | `VARCHAR(100)` / `NVARCHAR(100)` | Sí | — | `NULL` | Nombre comercial del modelo. No hay UQ por marca y nombre. |
| `anio_Lanzamiento` | `INT(11)` / `INT` | Sí | — | `NULL` | Año de introducción del modelo. |
| `creado_por` | `INT(11)` / `INT` | No | FK `fk_aud_c_modelos_maquina` → `usuarios.ID_Usuario` | `1` | Identificador del autor del alta, protegido por el disparador de auditoría. |
| `fecha_creacion` | `DATETIME` / `DATETIME2(0)` | No | — | `current_timestamp()` | Fecha y hora de alta, preservada en las actualizaciones. |
| `modificado_por` | `INT(11)` / `INT` | Sí | FK `fk_aud_m_modelos_maquina` → `usuarios.ID_Usuario` | `NULL` | Identificador del usuario que realizó la última modificación registrada. |
| `fecha_modificacion` | `DATETIME` / `DATETIME2(0)` | Sí | — | `NULL` | Fecha y hora de actualización fijada por el trigger. |
| `estatus` | `TINYINT(1)` / `BIT` | No | — | `1` | Vigencia de la fila. 1 indica activo y 0 indica baja lógica. |
| `borrado_por` | `INT(11)` / `INT` | Sí | FK `fk_modelos_maquina_borrado_por` → `usuarios.ID_Usuario` | `NULL` | Identificador del usuario que dio de baja la fila. Se limpia al reactivarla. |
| `fecha_borrado` | `DATETIME` / `DATETIME2(0)` | Sí | — | `NULL` | Fecha de baja lógica. El trigger la completa si falta y la limpia al reactivar. |

#### `tipos_maquinas`

Clasificación de maquinaria usada por los modelos.

| Columna | Tipo de dato | Nulo | Llave | Valor por defecto (MariaDB) | Descripción |
| --- | --- | --- | --- | --- | --- |
| `ID_TipoMaquina` | `INT(11)` / `INT` | No | PK | Sin DEFAULT | Identificador del tipo de máquina. |
| `Descripcion` | `VARCHAR(100)` / `NVARCHAR(100)` | Sí | — | `NULL` | Nombre descriptivo de la clase de máquina. |
| `creado_por` | `INT(11)` / `INT` | No | FK `fk_aud_c_tipos_maquinas` → `usuarios.ID_Usuario` | `1` | Identificador del autor del alta, protegido por el disparador de auditoría. |
| `fecha_creacion` | `DATETIME` / `DATETIME2(0)` | No | — | `current_timestamp()` | Fecha y hora de alta, preservada en las actualizaciones. |
| `modificado_por` | `INT(11)` / `INT` | Sí | FK `fk_aud_m_tipos_maquinas` → `usuarios.ID_Usuario` | `NULL` | Identificador del usuario que realizó la última modificación registrada. |
| `fecha_modificacion` | `DATETIME` / `DATETIME2(0)` | Sí | — | `NULL` | Fecha y hora de actualización fijada por el trigger. |
| `estatus` | `TINYINT(1)` / `BIT` | No | — | `1` | Vigencia de la fila. 1 indica activo y 0 indica baja lógica. |
| `borrado_por` | `INT(11)` / `INT` | Sí | FK `fk_tipos_maquinas_borrado_por` → `usuarios.ID_Usuario` | `NULL` | Identificador del usuario que dio de baja la fila. Se limpia al reactivarla. |
| `fecha_borrado` | `DATETIME` / `DATETIME2(0)` | Sí | — | `NULL` | Fecha de baja lógica. El trigger la completa si falta y la limpia al reactivar. |

#### `compatibilidad_pieza_modelo`

Relación muchos a muchos entre productos y modelos de máquina.

| Columna | Tipo de dato | Nulo | Llave | Valor por defecto (MariaDB) | Descripción |
| --- | --- | --- | --- | --- | --- |
| `ID_Pieza` | `INT(11)` / `INT` | No | PK compuesta · FK `compatibilidad_pieza_modelo_ibfk_1` → `productos.ID_Producto` | Sin DEFAULT | Producto que puede utilizarse en el modelo. |
| `ID_ModeloMaquina` | `INT(11)` / `INT` | No | PK compuesta · FK `compatibilidad_pieza_modelo_ibfk_2` → `modelos_maquina.ID_ModeloMaquina` | Sin DEFAULT | Modelo con el que es compatible el producto. |
| `Notas_Compatibilidad` | `VARCHAR(200)` / `NVARCHAR(200)` | Sí | — | `NULL` | Observaciones específicas sobre la combinación de producto y modelo. |
| `creado_por` | `INT(11)` / `INT` | No | FK `fk_aud_c_compatibilidad_pieza_modelo` → `usuarios.ID_Usuario` | `1` | Identificador del autor del alta, protegido por el disparador de auditoría. |
| `fecha_creacion` | `DATETIME` / `DATETIME2(0)` | No | — | `current_timestamp()` | Fecha y hora de alta, preservada en las actualizaciones. |
| `modificado_por` | `INT(11)` / `INT` | Sí | FK `fk_aud_m_compatibilidad_pieza_modelo` → `usuarios.ID_Usuario` | `NULL` | Identificador del usuario que realizó la última modificación registrada. |
| `fecha_modificacion` | `DATETIME` / `DATETIME2(0)` | Sí | — | `NULL` | Fecha y hora de actualización fijada por el trigger. |
| `estatus` | `TINYINT(1)` / `BIT` | No | — | `1` | Vigencia de la fila. 1 indica activo y 0 indica baja lógica. |
| `borrado_por` | `INT(11)` / `INT` | Sí | FK `fk_compatibilidad_pieza_modelo_borrado_por` → `usuarios.ID_Usuario` | `NULL` | Identificador del usuario que dio de baja la fila. Se limpia al reactivarla. |
| `fecha_borrado` | `DATETIME` / `DATETIME2(0)` | Sí | — | `NULL` | Fecha de baja lógica. El trigger la completa si falta y la limpia al reactivar. |

#### `almacenes`

Ubicaciones físicas que concentran existencias y reciben mercancía.

| Columna | Tipo de dato | Nulo | Llave | Valor por defecto (MariaDB) | Descripción |
| --- | --- | --- | --- | --- | --- |
| `ID_Almacen` | `INT(11)` / `INT` | No | PK | Sin DEFAULT | Identificador del almacén. |
| `Nombre_Almacen` | `VARCHAR(100)` / `NVARCHAR(100)` | Sí | — | `NULL` | Nombre operativo del almacén. |
| `ID_Municipio` | `INT(11)` / `INT` | Sí | FK `almacenes_ibfk_1` → `municipios.ID_Municipio` | `NULL` | Municipio donde se ubica. |
| `creado_por` | `INT(11)` / `INT` | No | FK `fk_aud_c_almacenes` → `usuarios.ID_Usuario` | `1` | Identificador del autor del alta, protegido por el disparador de auditoría. |
| `fecha_creacion` | `DATETIME` / `DATETIME2(0)` | No | — | `current_timestamp()` | Fecha y hora de alta, preservada en las actualizaciones. |
| `modificado_por` | `INT(11)` / `INT` | Sí | FK `fk_aud_m_almacenes` → `usuarios.ID_Usuario` | `NULL` | Identificador del usuario que realizó la última modificación registrada. |
| `fecha_modificacion` | `DATETIME` / `DATETIME2(0)` | Sí | — | `NULL` | Fecha y hora de actualización fijada por el trigger. |
| `estatus` | `TINYINT(1)` / `BIT` | No | — | `1` | Vigencia de la fila. 1 indica activo y 0 indica baja lógica. |
| `borrado_por` | `INT(11)` / `INT` | Sí | FK `fk_almacenes_borrado_por` → `usuarios.ID_Usuario` | `NULL` | Identificador del usuario que dio de baja la fila. Se limpia al reactivarla. |
| `fecha_borrado` | `DATETIME` / `DATETIME2(0)` | Sí | — | `NULL` | Fecha de baja lógica. El trigger la completa si falta y la limpia al reactivar. |

#### `inventario_fisico`

Existencia y umbrales de control de piezas por almacén.

| Columna | Tipo de dato | Nulo | Llave | Valor por defecto (MariaDB) | Descripción |
| --- | --- | --- | --- | --- | --- |
| `ID_Inventario` | `INT(11)` / `INT` | No | PK | Sin DEFAULT | Identificador de inventario asignado manualmente. |
| `ID_Pieza` | `INT(11)` / `INT` | Sí | UK `uk_pieza_almacen` · FK `inventario_fisico_ibfk_1` → `productos.ID_Producto` | `NULL` | Producto almacenado. |
| `ID_Almacen` | `INT(11)` / `INT` | Sí | UK `uk_pieza_almacen` · FK `inventario_fisico_ibfk_2` → `almacenes.ID_Almacen` | `NULL` | Almacén que contiene el producto. |
| `Cantidad_Actual` | `INT(11)` / `INT` | Sí | — | `NULL` | Unidades disponibles. No pueden ser negativas cuando la comparación es evaluable. Aplica `chk_inv_stock`. |
| `Stock_Minimo` | `INT(11)` / `INT` | Sí | — | `NULL` | Umbral mínimo de referencia para abastecer. Aplica `chk_inv_stock`. |
| `Stock_Maximo` | `INT(11)` / `INT` | Sí | — | `NULL` | Umbral máximo de referencia. El CHECK exige que sea al menos el mínimo cuando ambos están informados. Aplica `chk_inv_stock`. |
| `creado_por` | `INT(11)` / `INT` | No | FK `fk_aud_c_inventario_fisico` → `usuarios.ID_Usuario` | `1` | Identificador del autor del alta, protegido por el disparador de auditoría. |
| `fecha_creacion` | `DATETIME` / `DATETIME2(0)` | No | — | `current_timestamp()` | Fecha y hora de alta, preservada en las actualizaciones. |
| `modificado_por` | `INT(11)` / `INT` | Sí | FK `fk_aud_m_inventario_fisico` → `usuarios.ID_Usuario` | `NULL` | Identificador del usuario que realizó la última modificación registrada. |
| `fecha_modificacion` | `DATETIME` / `DATETIME2(0)` | Sí | — | `NULL` | Fecha y hora de actualización fijada por el trigger. |
| `estatus` | `TINYINT(1)` / `BIT` | No | — | `1` | Vigencia de la fila. 1 indica activo y 0 indica baja lógica. |
| `borrado_por` | `INT(11)` / `INT` | Sí | FK `fk_inventario_fisico_borrado_por` → `usuarios.ID_Usuario` | `NULL` | Identificador del usuario que dio de baja la fila. Se limpia al reactivarla. |
| `fecha_borrado` | `DATETIME` / `DATETIME2(0)` | Sí | — | `NULL` | Fecha de baja lógica. El trigger la completa si falta y la limpia al reactivar. |

- UK `uk_pieza_almacen` · `(ID_Pieza, ID_Almacen)`.
- CHECK `chk_inv_stock` · `Stock_Minimo <= Stock_Maximo and Cantidad_Actual >= 0`.

#### `historial_movimientos_inventario`

Bitácora de entradas, salidas y otros movimientos sobre piezas.

| Columna | Tipo de dato | Nulo | Llave | Valor por defecto (MariaDB) | Descripción |
| --- | --- | --- | --- | --- | --- |
| `ID_Movimiento` | `INT(11)` / `INT` | No | PK | Sin DEFAULT | Folio de movimiento asignado manualmente. |
| `ID_Pieza` | `INT(11)` / `INT` | Sí | FK `historial_movimientos_inventario_ibfk_1` → `productos.ID_Producto` | `NULL` | Pieza cuya existencia se movió. |
| `ID_TipoMovimiento` | `INT(11)` / `INT` | Sí | FK `historial_movimientos_inventario_ibfk_2` → `tipos_movimiento_inventario.ID_TipoMovimiento` | `NULL` | Clasifica la entrada por compra (1), salida por venta (2) o salida por servicio (3). |
| `Cantidad` | `INT(11)` / `INT` | Sí | — | `NULL` | Número de unidades del movimiento. |
| `Fecha_Movimiento` | `DATETIME` / `DATETIME2(0)` | Sí | — | `NULL` | Fecha y hora del movimiento. |
| `Observaciones` | `VARCHAR(255)` / `NVARCHAR(255)` | Sí | — | `NULL` | Detalle del evento. La aplicación puede anotar el pedido o almacén como texto. |
| `creado_por` | `INT(11)` / `INT` | No | FK `fk_aud_c_historial_movimientos_inventario` → `usuarios.ID_Usuario` | `1` | Identificador del autor del alta, protegido por el disparador de auditoría. |
| `fecha_creacion` | `DATETIME` / `DATETIME2(0)` | No | — | `current_timestamp()` | Fecha y hora de alta, preservada en las actualizaciones. |
| `modificado_por` | `INT(11)` / `INT` | Sí | FK `fk_aud_m_historial_movimientos_inventario` → `usuarios.ID_Usuario` | `NULL` | Identificador del usuario que realizó la última modificación registrada. |
| `fecha_modificacion` | `DATETIME` / `DATETIME2(0)` | Sí | — | `NULL` | Fecha y hora de actualización fijada por el trigger. |
| `estatus` | `TINYINT(1)` / `BIT` | No | — | `1` | Vigencia de la fila. 1 indica activo y 0 indica baja lógica. |
| `borrado_por` | `INT(11)` / `INT` | Sí | FK `fk_historial_movimientos_inventario_borrado_por` → `usuarios.ID_Usuario` | `NULL` | Identificador del usuario que dio de baja la fila. Se limpia al reactivarla. |
| `fecha_borrado` | `DATETIME` / `DATETIME2(0)` | Sí | — | `NULL` | Fecha de baja lógica. El trigger la completa si falta y la limpia al reactivar. |

#### `tipos_movimiento_inventario`

Clasificación de los movimientos documentados en inventario.

| Columna | Tipo de dato | Nulo | Llave | Valor por defecto (MariaDB) | Descripción |
| --- | --- | --- | --- | --- | --- |
| `ID_TipoMovimiento` | `INT(11)` / `INT` | No | PK | Sin DEFAULT | Identificador del tipo de movimiento. |
| `Descripcion` | `VARCHAR(50)` / `NVARCHAR(50)` | Sí | — | `NULL` | Descripción del origen o naturaleza del movimiento. |
| `creado_por` | `INT(11)` / `INT` | No | FK `fk_aud_c_tipos_movimiento_inventario` → `usuarios.ID_Usuario` | `1` | Identificador del autor del alta, protegido por el disparador de auditoría. |
| `fecha_creacion` | `DATETIME` / `DATETIME2(0)` | No | — | `current_timestamp()` | Fecha y hora de alta, preservada en las actualizaciones. |
| `modificado_por` | `INT(11)` / `INT` | Sí | FK `fk_aud_m_tipos_movimiento_inventario` → `usuarios.ID_Usuario` | `NULL` | Identificador del usuario que realizó la última modificación registrada. |
| `fecha_modificacion` | `DATETIME` / `DATETIME2(0)` | Sí | — | `NULL` | Fecha y hora de actualización fijada por el trigger. |
| `estatus` | `TINYINT(1)` / `BIT` | No | — | `1` | Vigencia de la fila. 1 indica activo y 0 indica baja lógica. |
| `borrado_por` | `INT(11)` / `INT` | Sí | FK `fk_tipos_movimiento_inventario_borrado_por` → `usuarios.ID_Usuario` | `NULL` | Identificador del usuario que dio de baja la fila. Se limpia al reactivarla. |
| `fecha_borrado` | `DATETIME` / `DATETIME2(0)` | Sí | — | `NULL` | Fecha de baja lógica. El trigger la completa si falta y la limpia al reactivar. |

### 3.4.3 Ventas y facturación

#### `clientes`

Perfil comercial y fiscal utilizado para comprar.

| Columna | Tipo de dato | Nulo | Llave | Valor por defecto (MariaDB) | Descripción |
| --- | --- | --- | --- | --- | --- |
| `ID_Cliente` | `INT(11) AUTO_INCREMENT` / `INT IDENTITY(1,1)` | No | PK | Sin DEFAULT | Identificador del cliente. Generación automática. |
| `RazonSocial_o_Nombre` | `VARCHAR(150)` / `NVARCHAR(150)` | Sí | — | `NULL` | Nombre de persona o razón social. El checkout exige que tenga contenido. |
| `RFC` | `VARCHAR(20)` / `NVARCHAR(20)` | Sí | UK `uk_clientes_rfc` | `NULL` | Registro Federal de Contribuyentes. Es opcional y los valores informados no se repiten. |
| `ID_TipoCliente` | `INT(11)` / `INT` | Sí | FK `clientes_ibfk_1` → `tipos_cliente.ID_TipoCliente` | `NULL` | Clasificación comercial. El checkout exige que esté registrada. |
| `ID_EstatusEntidad` | `INT(11)` / `INT` | Sí | FK `fk_clientes_estatus` → `estatus_entidad.ID_EstatusEntidad` | `NULL` | Estado comercial del cliente. El checkout exige el estado 1 para comprar. |
| `Limite_Credito` | `DECIMAL(12,2)` / `DECIMAL(12,2)` | Sí | — | `NULL` | Límite de crédito asignado. |
| `creado_por` | `INT(11)` / `INT` | No | FK `fk_aud_c_clientes` → `usuarios.ID_Usuario` | `1` | Identificador del autor del alta, protegido por el disparador de auditoría. |
| `fecha_creacion` | `DATETIME` / `DATETIME2(0)` | No | — | `current_timestamp()` | Fecha y hora de alta, preservada en las actualizaciones. |
| `modificado_por` | `INT(11)` / `INT` | Sí | FK `fk_aud_m_clientes` → `usuarios.ID_Usuario` | `NULL` | Identificador del usuario que realizó la última modificación registrada. |
| `fecha_modificacion` | `DATETIME` / `DATETIME2(0)` | Sí | — | `NULL` | Fecha y hora de actualización fijada por el trigger. |
| `estatus` | `TINYINT(1)` / `BIT` | No | — | `1` | Vigencia de la fila. 1 indica activo y 0 indica baja lógica. |
| `borrado_por` | `INT(11)` / `INT` | Sí | FK `fk_clientes_borrado_por` → `usuarios.ID_Usuario` | `NULL` | Identificador del usuario que dio de baja la fila. Se limpia al reactivarla. |
| `fecha_borrado` | `DATETIME` / `DATETIME2(0)` | Sí | — | `NULL` | Fecha de baja lógica. El trigger la completa si falta y la limpia al reactivar. |

#### `tipos_cliente`

Clasificación comercial de clientes.

| Columna | Tipo de dato | Nulo | Llave | Valor por defecto (MariaDB) | Descripción |
| --- | --- | --- | --- | --- | --- |
| `ID_TipoCliente` | `INT(11)` / `INT` | No | PK | Sin DEFAULT | Identificador del tipo de cliente. |
| `Descripcion` | `VARCHAR(50)` / `NVARCHAR(50)` | Sí | — | `NULL` | Descripción de la clasificación. El perfil público ofrece Distribuidor (4) y Particular (5). |
| `creado_por` | `INT(11)` / `INT` | No | FK `fk_aud_c_tipos_cliente` → `usuarios.ID_Usuario` | `1` | Identificador del autor del alta, protegido por el disparador de auditoría. |
| `fecha_creacion` | `DATETIME` / `DATETIME2(0)` | No | — | `current_timestamp()` | Fecha y hora de alta, preservada en las actualizaciones. |
| `modificado_por` | `INT(11)` / `INT` | Sí | FK `fk_aud_m_tipos_cliente` → `usuarios.ID_Usuario` | `NULL` | Identificador del usuario que realizó la última modificación registrada. |
| `fecha_modificacion` | `DATETIME` / `DATETIME2(0)` | Sí | — | `NULL` | Fecha y hora de actualización fijada por el trigger. |
| `estatus` | `TINYINT(1)` / `BIT` | No | — | `1` | Vigencia de la fila. 1 indica activo y 0 indica baja lógica. |
| `borrado_por` | `INT(11)` / `INT` | Sí | FK `fk_tipos_cliente_borrado_por` → `usuarios.ID_Usuario` | `NULL` | Identificador del usuario que dio de baja la fila. Se limpia al reactivarla. |
| `fecha_borrado` | `DATETIME` / `DATETIME2(0)` | Sí | — | `NULL` | Fecha de baja lógica. El trigger la completa si falta y la limpia al reactivar. |

#### `direcciones_envio`

Domicilios de entrega por cliente. El checkout requiere al menos un registro de envío.

| Columna | Tipo de dato | Nulo | Llave | Valor por defecto (MariaDB) | Descripción |
| --- | --- | --- | --- | --- | --- |
| `ID_Direcciones_Envio` | `INT(11) AUTO_INCREMENT` / `INT IDENTITY(1,1)` | No | PK · UK `uk_direnv_cliente` | Sin DEFAULT | Identificador de la dirección de envío. Generación automática. |
| `ID_Cliente` | `INT(11)` / `INT` | Sí | UK `uk_direnv_cliente` · FK `direcciones_envio_ibfk_1` → `clientes.ID_Cliente` | `NULL` | Cliente titular del domicilio. |
| `ID_Colonia` | `INT(11)` / `INT` | Sí | FK `direcciones_envio_ibfk_2` → `colonias.ID_Colonia` | `NULL` | Colonia del domicilio de entrega. |
| `CalleNumero` | `VARCHAR(150)` / `NVARCHAR(150)` | Sí | — | `NULL` | Calle y número de entrega. |
| `Referencias` | `VARCHAR(255)` / `NVARCHAR(255)` | Sí | — | `NULL` | Referencias opcionales para localizar el domicilio. |
| `creado_por` | `INT(11)` / `INT` | No | FK `fk_aud_c_direcciones_envio` → `usuarios.ID_Usuario` | `1` | Identificador del autor del alta, protegido por el disparador de auditoría. |
| `fecha_creacion` | `DATETIME` / `DATETIME2(0)` | No | — | `current_timestamp()` | Fecha y hora de alta, preservada en las actualizaciones. |
| `modificado_por` | `INT(11)` / `INT` | Sí | FK `fk_aud_m_direcciones_envio` → `usuarios.ID_Usuario` | `NULL` | Identificador del usuario que realizó la última modificación registrada. |
| `fecha_modificacion` | `DATETIME` / `DATETIME2(0)` | Sí | — | `NULL` | Fecha y hora de actualización fijada por el trigger. |
| `estatus` | `TINYINT(1)` / `BIT` | No | — | `1` | Vigencia de la fila. 1 indica activo y 0 indica baja lógica. |
| `borrado_por` | `INT(11)` / `INT` | Sí | FK `fk_direcciones_envio_borrado_por` → `usuarios.ID_Usuario` | `NULL` | Identificador del usuario que dio de baja la fila. Se limpia al reactivarla. |
| `fecha_borrado` | `DATETIME` / `DATETIME2(0)` | Sí | — | `NULL` | Fecha de baja lógica. El trigger la completa si falta y la limpia al reactivar. |

- UK `uk_direnv_cliente` · `(ID_Direcciones_Envio, ID_Cliente)`.

#### `direcciones_facturacion`

Domicilios vinculables a una factura cuando el cliente la solicita.

| Columna | Tipo de dato | Nulo | Llave | Valor por defecto (MariaDB) | Descripción |
| --- | --- | --- | --- | --- | --- |
| `ID_Direccion_Facturacion` | `INT(11) AUTO_INCREMENT` / `INT IDENTITY(1,1)` | No | PK · UK `uk_dirfac_cliente` | Sin DEFAULT | Identificador de la dirección fiscal. Generación automática. |
| `ID_Cliente` | `INT(11)` / `INT` | Sí | UK `uk_dirfac_cliente` · FK `direcciones_facturacion_ibfk_1` → `clientes.ID_Cliente` | `NULL` | Cliente titular del domicilio. |
| `ID_Colonia` | `INT(11)` / `INT` | Sí | FK `direcciones_facturacion_ibfk_2` → `colonias.ID_Colonia` | `NULL` | Colonia del domicilio fiscal. |
| `CalleNumero` | `VARCHAR(150)` / `NVARCHAR(150)` | Sí | — | `NULL` | Calle y número de facturación. |
| `creado_por` | `INT(11)` / `INT` | No | FK `fk_aud_c_direcciones_facturacion` → `usuarios.ID_Usuario` | `1` | Identificador del autor del alta, protegido por el disparador de auditoría. |
| `fecha_creacion` | `DATETIME` / `DATETIME2(0)` | No | — | `current_timestamp()` | Fecha y hora de alta, preservada en las actualizaciones. |
| `modificado_por` | `INT(11)` / `INT` | Sí | FK `fk_aud_m_direcciones_facturacion` → `usuarios.ID_Usuario` | `NULL` | Identificador del usuario que realizó la última modificación registrada. |
| `fecha_modificacion` | `DATETIME` / `DATETIME2(0)` | Sí | — | `NULL` | Fecha y hora de actualización fijada por el trigger. |
| `estatus` | `TINYINT(1)` / `BIT` | No | — | `1` | Vigencia de la fila. 1 indica activo y 0 indica baja lógica. |
| `borrado_por` | `INT(11)` / `INT` | Sí | FK `fk_direcciones_facturacion_borrado_por` → `usuarios.ID_Usuario` | `NULL` | Identificador del usuario que dio de baja la fila. Se limpia al reactivarla. |
| `fecha_borrado` | `DATETIME` / `DATETIME2(0)` | Sí | — | `NULL` | Fecha de baja lógica. El trigger la completa si falta y la limpia al reactivar. |

- UK `uk_dirfac_cliente` · `(ID_Direccion_Facturacion, ID_Cliente)`.

#### `pedidos`

Encabezado de venta con usuario, cliente, estado y totales.

| Columna | Tipo de dato | Nulo | Llave | Valor por defecto (MariaDB) | Descripción |
| --- | --- | --- | --- | --- | --- |
| `ID_Pedido` | `INT(11) AUTO_INCREMENT` / `INT IDENTITY(1,1)` | No | PK · UK `uk_pedido_cliente` | Sin DEFAULT | Folio de pedido. Generación automática. |
| `ID_Usuario` | `INT(11)` / `INT` | No | FK `fk_pedidos_usuario_cliente` → `usuarios.ID_Usuario` | Sin DEFAULT | Cuenta que realiza el pedido. El par usuario–cliente se comprueba mediante una FK compuesta. |
| `ID_Cliente` | `INT(11)` / `INT` | No | UK `uk_pedido_cliente` · FK `fk_pedidos_usuario_cliente` → `usuarios.ID_Cliente` · FK `pedidos_ibfk_2` → `clientes.ID_Cliente` | Sin DEFAULT | Cliente asociado al pedido. |
| `total` | `DECIMAL(10,2)` / `DECIMAL(10,2)` | No | — | Sin DEFAULT | Importe total registrado. En el checkout suma mercancía, IVA y envío. |
| `fecha` | `DATETIME` / `DATETIME2(0)` | Sí | — | `current_timestamp()` | Fecha y hora de la operación. Predeterminado `current_timestamp()`. |
| `ID_EstatusPedido` | `INT(11)` / `INT` | No | FK `fk_pedidos_estatus` → `estatus_pedidos.ID_EstatusPedido` | `1` | Estado del pedido. El checkout asigna 2 al registrarlo como pagado. Predeterminado `1`. |
| `cantidad` | `INT(11)` / `INT` | No | — | Sin DEFAULT | Cantidad total de unidades al momento de la compra. |
| `subtotal` | `DECIMAL(10,2)` / `DECIMAL(10,2)` | No | — | Sin DEFAULT | Importe de mercancía antes de IVA y envío. |
| `creado_por` | `INT(11)` / `INT` | No | FK `fk_aud_c_pedidos` → `usuarios.ID_Usuario` | `1` | Identificador del autor del alta, protegido por el disparador de auditoría. |
| `fecha_creacion` | `DATETIME` / `DATETIME2(0)` | No | — | `current_timestamp()` | Fecha y hora de alta, preservada en las actualizaciones. |
| `modificado_por` | `INT(11)` / `INT` | Sí | FK `fk_aud_m_pedidos` → `usuarios.ID_Usuario` | `NULL` | Identificador del usuario que realizó la última modificación registrada. |
| `fecha_modificacion` | `DATETIME` / `DATETIME2(0)` | Sí | — | `NULL` | Fecha y hora de actualización fijada por el trigger. |
| `estatus` | `TINYINT(1)` / `BIT` | No | — | `1` | Vigencia de la fila. 1 indica activo y 0 indica baja lógica. |
| `borrado_por` | `INT(11)` / `INT` | Sí | FK `fk_pedidos_borrado_por` → `usuarios.ID_Usuario` | `NULL` | Identificador del usuario que dio de baja la fila. Se limpia al reactivarla. |
| `fecha_borrado` | `DATETIME` / `DATETIME2(0)` | Sí | — | `NULL` | Fecha de baja lógica. El trigger la completa si falta y la limpia al reactivar. |

- FK compuesta `fk_pedidos_usuario_cliente` · `(ID_Usuario, ID_Cliente)` → `usuarios(ID_Usuario, ID_Cliente)`.
- UK `uk_pedido_cliente` · `(ID_Pedido, ID_Cliente)`.

#### `detalle_pedidos`

Partidas de venta. Conserva el precio de la operación aunque cambie el catálogo.

| Columna | Tipo de dato | Nulo | Llave | Valor por defecto (MariaDB) | Descripción |
| --- | --- | --- | --- | --- | --- |
| `ID_Detalle` | `INT(11) AUTO_INCREMENT` / `INT IDENTITY(1,1)` | No | PK | Sin DEFAULT | Identificador de la partida. Generación automática. |
| `ID_Pedido` | `INT(11)` / `INT` | No | FK `detalle_pedidos_ibfk_1` → `pedidos.ID_Pedido` | Sin DEFAULT | Pedido al que pertenece. |
| `ID_Producto` | `INT(11)` / `INT` | No | FK `detalle_pedidos_ibfk_2` → `productos.ID_Producto` | Sin DEFAULT | Producto incluido. |
| `cantidad` | `INT(11)` / `INT` | No | — | Sin DEFAULT | Unidades pedidas en esa partida. Aplica `chk_detped_cantidad`. |
| `precio_unitario` | `DECIMAL(10,2)` / `DECIMAL(10,2)` | No | — | Sin DEFAULT | Precio unitario aplicado a la partida. |
| `subtotal` | `DECIMAL(10,2)` / `DECIMAL(10,2)` | No | — | Sin DEFAULT | Importe de la partida. La aplicación calcula cantidad por precio. Aplica `chk_detped_subtotal`. |
| `creado_por` | `INT(11)` / `INT` | No | FK `fk_aud_c_detalle_pedidos` → `usuarios.ID_Usuario` | `1` | Identificador del autor del alta, protegido por el disparador de auditoría. |
| `fecha_creacion` | `DATETIME` / `DATETIME2(0)` | No | — | `current_timestamp()` | Fecha y hora de alta, preservada en las actualizaciones. |
| `modificado_por` | `INT(11)` / `INT` | Sí | FK `fk_aud_m_detalle_pedidos` → `usuarios.ID_Usuario` | `NULL` | Identificador del usuario que realizó la última modificación registrada. |
| `fecha_modificacion` | `DATETIME` / `DATETIME2(0)` | Sí | — | `NULL` | Fecha y hora de actualización fijada por el trigger. |
| `estatus` | `TINYINT(1)` / `BIT` | No | — | `1` | Vigencia de la fila. 1 indica activo y 0 indica baja lógica. |
| `borrado_por` | `INT(11)` / `INT` | Sí | FK `fk_detalle_pedidos_borrado_por` → `usuarios.ID_Usuario` | `NULL` | Identificador del usuario que dio de baja la fila. Se limpia al reactivarla. |
| `fecha_borrado` | `DATETIME` / `DATETIME2(0)` | Sí | — | `NULL` | Fecha de baja lógica. El trigger la completa si falta y la limpia al reactivar. |

- CHECK `chk_detped_cantidad` · `cantidad > 0`.
- CHECK `chk_detped_subtotal` · `subtotal >= 0`.

#### `estatus_pedidos`

Estados del ciclo de venta.

| Columna | Tipo de dato | Nulo | Llave | Valor por defecto (MariaDB) | Descripción |
| --- | --- | --- | --- | --- | --- |
| `ID_EstatusPedido` | `INT(11) AUTO_INCREMENT` / `INT IDENTITY(1,1)` | No | PK | Sin DEFAULT | Identificador del estado del pedido. Generación automática. |
| `descripcion` | `VARCHAR(50)` / `NVARCHAR(50)` | No | — | Sin DEFAULT | Descripción del estado. IDs 2, 3 y 4 corresponden a Pagado, Enviado y Entregado. |
| `creado_por` | `INT(11)` / `INT` | No | FK `fk_aud_c_estatus_pedidos` → `usuarios.ID_Usuario` | `1` | Identificador del autor del alta, protegido por el disparador de auditoría. |
| `fecha_creacion` | `DATETIME` / `DATETIME2(0)` | No | — | `current_timestamp()` | Fecha y hora de alta, preservada en las actualizaciones. |
| `modificado_por` | `INT(11)` / `INT` | Sí | FK `fk_aud_m_estatus_pedidos` → `usuarios.ID_Usuario` | `NULL` | Identificador del usuario que realizó la última modificación registrada. |
| `fecha_modificacion` | `DATETIME` / `DATETIME2(0)` | Sí | — | `NULL` | Fecha y hora de actualización fijada por el trigger. |
| `estatus` | `TINYINT(1)` / `BIT` | No | — | `1` | Vigencia de la fila. 1 indica activo y 0 indica baja lógica. |
| `borrado_por` | `INT(11)` / `INT` | Sí | FK `fk_estatus_pedidos_borrado_por` → `usuarios.ID_Usuario` | `NULL` | Identificador del usuario que dio de baja la fila. Se limpia al reactivarla. |
| `fecha_borrado` | `DATETIME` / `DATETIME2(0)` | Sí | — | `NULL` | Fecha de baja lógica. El trigger la completa si falta y la limpia al reactivar. |

#### `facturas`

Facturas opcionales asociadas a pedidos. El impuesto y el domicilio referenciado se registran en el documento.

| Columna | Tipo de dato | Nulo | Llave | Valor por defecto (MariaDB) | Descripción |
| --- | --- | --- | --- | --- | --- |
| `ID_Factura` | `INT(11) AUTO_INCREMENT` / `INT IDENTITY(1,1)` | No | PK | Sin DEFAULT | Folio de factura. Generación automática. |
| `ID_Pedido` | `INT(11)` / `INT` | Sí | UK `uk_factura_pedido` · FK `fk_factura_pedido_cliente` → `pedidos.ID_Pedido` | `NULL` | Pedido asociado. Un pedido informado puede tener como máximo una factura. |
| `ID_Cliente` | `INT(11)` / `INT` | No | FK `fk_factura_dir_cliente` → `direcciones_facturacion.ID_Cliente` · FK `fk_factura_pedido_cliente` → `pedidos.ID_Cliente` | Sin DEFAULT | Cliente de la factura. Las FK compuestas exigen el mismo cliente que en el pedido y en el domicilio fiscal referenciado. |
| `ID_Impuesto` | `INT(11)` / `INT` | Sí | FK `facturas_ibfk_2` → `impuestos.ID_Impuesto` | `NULL` | Impuesto aplicado. Para el checkout actual se usa ID_Impuesto = 1, IVA de 16 %. |
| `Fecha_Facturacion` | `DATETIME` / `DATETIME2(0)` | Sí | — | `NULL` | Fecha y hora de facturación. |
| `ID_Direccion_Facturacion` | `INT(11)` / `INT` | Sí | FK `fk_factura_dir_cliente` → `direcciones_facturacion.ID_Direccion_Facturacion` | `NULL` | Domicilio fiscal del cliente. La compra puede generar la factura interna con este campo en NULL. |
| `SubTotal` | `DECIMAL(12,2)` / `DECIMAL(12,2)` | Sí | — | `NULL` | Subtotal que sirve de base para el documento. |
| `ID_EstatusFinanciero` | `INT(11)` / `INT` | Sí | FK `fk_facturas_estatus` → `estatus_financiero.ID_EstatusFinanciero` | `NULL` | Estado financiero de la factura. El checkout simulado registra el estado 5, Pagada. |
| `creado_por` | `INT(11)` / `INT` | No | FK `fk_aud_c_facturas` → `usuarios.ID_Usuario` | `1` | Identificador del autor del alta, protegido por el disparador de auditoría. |
| `fecha_creacion` | `DATETIME` / `DATETIME2(0)` | No | — | `current_timestamp()` | Fecha y hora de alta, preservada en las actualizaciones. |
| `modificado_por` | `INT(11)` / `INT` | Sí | FK `fk_aud_m_facturas` → `usuarios.ID_Usuario` | `NULL` | Identificador del usuario que realizó la última modificación registrada. |
| `fecha_modificacion` | `DATETIME` / `DATETIME2(0)` | Sí | — | `NULL` | Fecha y hora de actualización fijada por el trigger. |
| `estatus` | `TINYINT(1)` / `BIT` | No | — | `1` | Vigencia de la fila. 1 indica activo y 0 indica baja lógica. |
| `borrado_por` | `INT(11)` / `INT` | Sí | FK `fk_facturas_borrado_por` → `usuarios.ID_Usuario` | `NULL` | Identificador del usuario que dio de baja la fila. Se limpia al reactivarla. |
| `fecha_borrado` | `DATETIME` / `DATETIME2(0)` | Sí | — | `NULL` | Fecha de baja lógica. El trigger la completa si falta y la limpia al reactivar. |

- FK compuesta `fk_factura_dir_cliente` · `(ID_Direccion_Facturacion, ID_Cliente)` → `direcciones_facturacion(ID_Direccion_Facturacion, ID_Cliente)`.
- FK compuesta `fk_factura_pedido_cliente` · `(ID_Pedido, ID_Cliente)` → `pedidos(ID_Pedido, ID_Cliente)`.

#### `impuestos`

Conceptos tributarios y tasas de referencia.

| Columna | Tipo de dato | Nulo | Llave | Valor por defecto (MariaDB) | Descripción |
| --- | --- | --- | --- | --- | --- |
| `ID_Impuesto` | `INT(11)` / `INT` | No | PK | Sin DEFAULT | Identificador del impuesto. |
| `Nombre_Impuesto` | `VARCHAR(50)` / `NVARCHAR(50)` | Sí | — | `NULL` | Nombre del concepto tributario. |
| `Porcentaje` | `DECIMAL(5,2)` / `DECIMAL(5,2)` | Sí | — | `NULL` | Tasa expresada como porcentaje. El ID 1 representa IVA del 16 %. |
| `creado_por` | `INT(11)` / `INT` | No | FK `fk_aud_c_impuestos` → `usuarios.ID_Usuario` | `1` | Identificador del autor del alta, protegido por el disparador de auditoría. |
| `fecha_creacion` | `DATETIME` / `DATETIME2(0)` | No | — | `current_timestamp()` | Fecha y hora de alta, preservada en las actualizaciones. |
| `modificado_por` | `INT(11)` / `INT` | Sí | FK `fk_aud_m_impuestos` → `usuarios.ID_Usuario` | `NULL` | Identificador del usuario que realizó la última modificación registrada. |
| `fecha_modificacion` | `DATETIME` / `DATETIME2(0)` | Sí | — | `NULL` | Fecha y hora de actualización fijada por el trigger. |
| `estatus` | `TINYINT(1)` / `BIT` | No | — | `1` | Vigencia de la fila. 1 indica activo y 0 indica baja lógica. |
| `borrado_por` | `INT(11)` / `INT` | Sí | FK `fk_impuestos_borrado_por` → `usuarios.ID_Usuario` | `NULL` | Identificador del usuario que dio de baja la fila. Se limpia al reactivarla. |
| `fecha_borrado` | `DATETIME` / `DATETIME2(0)` | Sí | — | `NULL` | Fecha de baja lógica. El trigger la completa si falta y la limpia al reactivar. |

#### `guias_envio`

Registro logístico de entrega asociado al pedido y a una dirección de envío.

| Columna | Tipo de dato | Nulo | Llave | Valor por defecto (MariaDB) | Descripción |
| --- | --- | --- | --- | --- | --- |
| `ID_Guia` | `INT(11) AUTO_INCREMENT` / `INT IDENTITY(1,1)` | No | PK | Sin DEFAULT | Folio interno de guía. Generación automática. |
| `ID_Pedido` | `INT(11)` / `INT` | Sí | FK `fk_guia_pedido_cliente` → `pedidos.ID_Pedido` | `NULL` | Pedido asociado. |
| `ID_Cliente` | `INT(11)` / `INT` | No | FK `fk_guia_dir_cliente` → `direcciones_envio.ID_Cliente` · FK `fk_guia_pedido_cliente` → `pedidos.ID_Cliente` | Sin DEFAULT | Cliente de la guía, que debe coincidir con los componentes de las FK compuestas cuando se informa la guía para un pedido o domicilio. |
| `ID_Direcciones_Envio` | `INT(11)` / `INT` | Sí | FK `fk_guia_dir_cliente` → `direcciones_envio.ID_Direcciones_Envio` | `NULL` | Domicilio de entrega. |
| `ID_Paqueteria` | `INT(11)` / `INT` | Sí | FK `guias_envio_ibfk_2` → `paqueterias.ID_Paqueteria` | `NULL` | Empresa de paquetería. |
| `Numero_Rastreo` | `VARCHAR(100)` / `NVARCHAR(100)` | Sí | — | `NULL` | Código de rastreo del transportista si se captura. No equivale al folio interno. |
| `Costo_Envio` | `DECIMAL(10,2)` / `DECIMAL(10,2)` | Sí | — | `NULL` | Costo de envío registrado. |
| `Fecha_Envio` | `DATE` / `DATE` | Sí | — | `NULL` | Fecha efectiva de envío. |
| `FechaEntrega_Estimada` | `DATE` / `DATE` | Sí | — | `NULL` | Fecha prevista de entrega. |
| `ID_EstatusEnvio` | `INT(11)` / `INT` | Sí | FK `guias_envio_ibfk_3` → `estatus_envio.ID_EstatusEnvio` | `NULL` | Estado de envío. |
| `creado_por` | `INT(11)` / `INT` | No | FK `fk_aud_c_guias_envio` → `usuarios.ID_Usuario` | `1` | Identificador del autor del alta, protegido por el disparador de auditoría. |
| `fecha_creacion` | `DATETIME` / `DATETIME2(0)` | No | — | `current_timestamp()` | Fecha y hora de alta, preservada en las actualizaciones. |
| `modificado_por` | `INT(11)` / `INT` | Sí | FK `fk_aud_m_guias_envio` → `usuarios.ID_Usuario` | `NULL` | Identificador del usuario que realizó la última modificación registrada. |
| `fecha_modificacion` | `DATETIME` / `DATETIME2(0)` | Sí | — | `NULL` | Fecha y hora de actualización fijada por el trigger. |
| `estatus` | `TINYINT(1)` / `BIT` | No | — | `1` | Vigencia de la fila. 1 indica activo y 0 indica baja lógica. |
| `borrado_por` | `INT(11)` / `INT` | Sí | FK `fk_guias_envio_borrado_por` → `usuarios.ID_Usuario` | `NULL` | Identificador del usuario que dio de baja la fila. Se limpia al reactivarla. |
| `fecha_borrado` | `DATETIME` / `DATETIME2(0)` | Sí | — | `NULL` | Fecha de baja lógica. El trigger la completa si falta y la limpia al reactivar. |

- FK compuesta `fk_guia_dir_cliente` · `(ID_Direcciones_Envio, ID_Cliente)` → `direcciones_envio(ID_Direcciones_Envio, ID_Cliente)`.
- FK compuesta `fk_guia_pedido_cliente` · `(ID_Pedido, ID_Cliente)` → `pedidos(ID_Pedido, ID_Cliente)`.

#### `estatus_envio`

Estados del seguimiento logístico de guías.

| Columna | Tipo de dato | Nulo | Llave | Valor por defecto (MariaDB) | Descripción |
| --- | --- | --- | --- | --- | --- |
| `ID_EstatusEnvio` | `INT(11)` / `INT` | No | PK | Sin DEFAULT | Identificador del estado de envío. |
| `Descripcion` | `VARCHAR(50)` / `NVARCHAR(50)` | Sí | — | `NULL` | Descripción del estado de envío. |
| `creado_por` | `INT(11)` / `INT` | No | FK `fk_aud_c_estatusenvio` → `usuarios.ID_Usuario` | `1` | Identificador del autor del alta, protegido por el disparador de auditoría. |
| `fecha_creacion` | `DATETIME` / `DATETIME2(0)` | No | — | `current_timestamp()` | Fecha y hora de alta, preservada en las actualizaciones. |
| `modificado_por` | `INT(11)` / `INT` | Sí | FK `fk_aud_m_estatusenvio` → `usuarios.ID_Usuario` | `NULL` | Identificador del usuario que realizó la última modificación registrada. |
| `fecha_modificacion` | `DATETIME` / `DATETIME2(0)` | Sí | — | `NULL` | Fecha y hora de actualización fijada por el trigger. |
| `estatus` | `TINYINT(1)` / `BIT` | No | — | `1` | Vigencia de la fila. 1 indica activo y 0 indica baja lógica. |
| `borrado_por` | `INT(11)` / `INT` | Sí | FK `fk_estatus_envio_borrado_por` → `usuarios.ID_Usuario` | `NULL` | Identificador del usuario que dio de baja la fila. Se limpia al reactivarla. |
| `fecha_borrado` | `DATETIME` / `DATETIME2(0)` | Sí | — | `NULL` | Fecha de baja lógica. El trigger la completa si falta y la limpia al reactivar. |

#### `paqueterias`

Empresas que pueden transportar los pedidos.

| Columna | Tipo de dato | Nulo | Llave | Valor por defecto (MariaDB) | Descripción |
| --- | --- | --- | --- | --- | --- |
| `ID_Paqueteria` | `INT(11)` / `INT` | No | PK | Sin DEFAULT | Identificador de la paquetería. |
| `Nombre_Empresa` | `VARCHAR(100)` / `NVARCHAR(100)` | Sí | — | `NULL` | Nombre comercial de la empresa. |
| `creado_por` | `INT(11)` / `INT` | No | FK `fk_aud_c_paqueterias` → `usuarios.ID_Usuario` | `1` | Identificador del autor del alta, protegido por el disparador de auditoría. |
| `fecha_creacion` | `DATETIME` / `DATETIME2(0)` | No | — | `current_timestamp()` | Fecha y hora de alta, preservada en las actualizaciones. |
| `modificado_por` | `INT(11)` / `INT` | Sí | FK `fk_aud_m_paqueterias` → `usuarios.ID_Usuario` | `NULL` | Identificador del usuario que realizó la última modificación registrada. |
| `fecha_modificacion` | `DATETIME` / `DATETIME2(0)` | Sí | — | `NULL` | Fecha y hora de actualización fijada por el trigger. |
| `estatus` | `TINYINT(1)` / `BIT` | No | — | `1` | Vigencia de la fila. 1 indica activo y 0 indica baja lógica. |
| `borrado_por` | `INT(11)` / `INT` | Sí | FK `fk_paqueterias_borrado_por` → `usuarios.ID_Usuario` | `NULL` | Identificador del usuario que dio de baja la fila. Se limpia al reactivarla. |
| `fecha_borrado` | `DATETIME` / `DATETIME2(0)` | Sí | — | `NULL` | Fecha de baja lógica. El trigger la completa si falta y la limpia al reactivar. |

#### `pagos_cliente`

Cobros de clientes, con vínculo de factura únicamente si se emitió.

| Columna | Tipo de dato | Nulo | Llave | Valor por defecto (MariaDB) | Descripción |
| --- | --- | --- | --- | --- | --- |
| `ID_Pago` | `INT(11) AUTO_INCREMENT` / `INT IDENTITY(1,1)` | No | PK | Sin DEFAULT | Folio del pago. Generación automática. |
| `ID_Factura` | `INT(11)` / `INT` | Sí | FK `pagos_cliente_ibfk_1` → `facturas.ID_Factura` | `NULL` | Factura vinculada al pago. El checkout vigente envía el ID de la factura interna generada. |
| `FechaPago` | `DATETIME` / `DATETIME2(0)` | Sí | — | `NULL` | Fecha y hora del pago. |
| `Monto_Pagado` | `DECIMAL(12,2)` / `DECIMAL(12,2)` | Sí | — | `NULL` | Monto recibido. |
| `ID_MetodoPago` | `INT(11)` / `INT` | Sí | FK `pagos_cliente_ibfk_2` → `metodos_pago.ID_MetodoPago` | `NULL` | Método utilizado. |
| `Comprobante` | `VARCHAR(200)` / `NVARCHAR(200)` | Sí | — | `NULL` | Referencia de comprobante. El checkout genera SIM-PED- seguido del ID del pedido para el pago simulado. |
| `creado_por` | `INT(11)` / `INT` | No | FK `fk_aud_c_pagos_cliente` → `usuarios.ID_Usuario` | `1` | Identificador del autor del alta, protegido por el disparador de auditoría. |
| `fecha_creacion` | `DATETIME` / `DATETIME2(0)` | No | — | `current_timestamp()` | Fecha y hora de alta, preservada en las actualizaciones. |
| `modificado_por` | `INT(11)` / `INT` | Sí | FK `fk_aud_m_pagos_cliente` → `usuarios.ID_Usuario` | `NULL` | Identificador del usuario que realizó la última modificación registrada. |
| `fecha_modificacion` | `DATETIME` / `DATETIME2(0)` | Sí | — | `NULL` | Fecha y hora de actualización fijada por el trigger. |
| `estatus` | `TINYINT(1)` / `BIT` | No | — | `1` | Vigencia de la fila. 1 indica activo y 0 indica baja lógica. |
| `borrado_por` | `INT(11)` / `INT` | Sí | FK `fk_pagos_cliente_borrado_por` → `usuarios.ID_Usuario` | `NULL` | Identificador del usuario que dio de baja la fila. Se limpia al reactivarla. |
| `fecha_borrado` | `DATETIME` / `DATETIME2(0)` | Sí | — | `NULL` | Fecha de baja lógica. El trigger la completa si falta y la limpia al reactivar. |

#### `metodos_pago`

Formas de pago compartidas por cobros de clientes y pagos a proveedores.

| Columna | Tipo de dato | Nulo | Llave | Valor por defecto (MariaDB) | Descripción |
| --- | --- | --- | --- | --- | --- |
| `ID_MetodoPago` | `INT(11)` / `INT` | No | PK | Sin DEFAULT | Identificador del método. |
| `Descripcion` | `VARCHAR(500)` / `NVARCHAR(500)` | Sí | — | `NULL` | Descripción del método de pago. |
| `creado_por` | `INT(11)` / `INT` | No | FK `fk_aud_c_metodos_pago` → `usuarios.ID_Usuario` | `1` | Identificador del autor del alta, protegido por el disparador de auditoría. |
| `fecha_creacion` | `DATETIME` / `DATETIME2(0)` | No | — | `current_timestamp()` | Fecha y hora de alta, preservada en las actualizaciones. |
| `modificado_por` | `INT(11)` / `INT` | Sí | FK `fk_aud_m_metodos_pago` → `usuarios.ID_Usuario` | `NULL` | Identificador del usuario que realizó la última modificación registrada. |
| `fecha_modificacion` | `DATETIME` / `DATETIME2(0)` | Sí | — | `NULL` | Fecha y hora de actualización fijada por el trigger. |
| `estatus` | `TINYINT(1)` / `BIT` | No | — | `1` | Vigencia de la fila. 1 indica activo y 0 indica baja lógica. |
| `borrado_por` | `INT(11)` / `INT` | Sí | FK `fk_metodos_pago_borrado_por` → `usuarios.ID_Usuario` | `NULL` | Identificador del usuario que dio de baja la fila. Se limpia al reactivarla. |
| `fecha_borrado` | `DATETIME` / `DATETIME2(0)` | Sí | — | `NULL` | Fecha de baja lógica. El trigger la completa si falta y la limpia al reactivar. |

### 3.4.4 Compras y proveedores

#### `proveedores`

Empresas que suministran mercancía.

| Columna | Tipo de dato | Nulo | Llave | Valor por defecto (MariaDB) | Descripción |
| --- | --- | --- | --- | --- | --- |
| `ID_Proveedor` | `INT(11) AUTO_INCREMENT` / `INT IDENTITY(1,1)` | No | PK | Sin DEFAULT | Identificador del proveedor. Generación automática. |
| `Razon_Social` | `VARCHAR(150)` / `NVARCHAR(150)` | Sí | — | `NULL` | Razón social del proveedor. |
| `RFC` | `VARCHAR(20)` / `NVARCHAR(20)` | Sí | — | `NULL` | Registro Federal de Contribuyentes del proveedor. No tiene UQ declarada. |
| `ID_Condicion` | `INT(11)` / `INT` | Sí | FK `proveedores_ibfk_1` → `condiciones_pago.ID_Condicion` | `NULL` | Condición de pago acordada. |
| `ID_EstatusEntidad` | `INT(11)` / `INT` | Sí | FK `fk_proveedores_estatus` → `estatus_entidad.ID_EstatusEntidad` | `NULL` | Estado de habilitación del proveedor. Para emitir una orden se exige estado 1. |
| `creado_por` | `INT(11)` / `INT` | No | FK `fk_aud_c_proveedores` → `usuarios.ID_Usuario` | `1` | Identificador del autor del alta, protegido por el disparador de auditoría. |
| `fecha_creacion` | `DATETIME` / `DATETIME2(0)` | No | — | `current_timestamp()` | Fecha y hora de alta, preservada en las actualizaciones. |
| `modificado_por` | `INT(11)` / `INT` | Sí | FK `fk_aud_m_proveedores` → `usuarios.ID_Usuario` | `NULL` | Identificador del usuario que realizó la última modificación registrada. |
| `fecha_modificacion` | `DATETIME` / `DATETIME2(0)` | Sí | — | `NULL` | Fecha y hora de actualización fijada por el trigger. |
| `estatus` | `TINYINT(1)` / `BIT` | No | — | `1` | Vigencia de la fila. 1 indica activo y 0 indica baja lógica. |
| `borrado_por` | `INT(11)` / `INT` | Sí | FK `fk_proveedores_borrado_por` → `usuarios.ID_Usuario` | `NULL` | Identificador del usuario que dio de baja la fila. Se limpia al reactivarla. |
| `fecha_borrado` | `DATETIME` / `DATETIME2(0)` | Sí | — | `NULL` | Fecha de baja lógica. El trigger la completa si falta y la limpia al reactivar. |

#### `condiciones_pago`

Términos comerciales aplicables a proveedores.

| Columna | Tipo de dato | Nulo | Llave | Valor por defecto (MariaDB) | Descripción |
| --- | --- | --- | --- | --- | --- |
| `ID_Condicion` | `INT(11)` / `INT` | No | PK | Sin DEFAULT | Identificador de la condición comercial. |
| `Descripcion` | `VARCHAR(50)` / `NVARCHAR(50)` | Sí | — | `NULL` | Nombre o descripción de las condiciones pactadas. |
| `Dias_Credito` | `INT(11)` / `INT` | Sí | — | `NULL` | Plazo pactado en días para pagar a crédito. |
| `creado_por` | `INT(11)` / `INT` | No | FK `fk_aud_c_condiciones_pago` → `usuarios.ID_Usuario` | `1` | Identificador del autor del alta, protegido por el disparador de auditoría. |
| `fecha_creacion` | `DATETIME` / `DATETIME2(0)` | No | — | `current_timestamp()` | Fecha y hora de alta, preservada en las actualizaciones. |
| `modificado_por` | `INT(11)` / `INT` | Sí | FK `fk_aud_m_condiciones_pago` → `usuarios.ID_Usuario` | `NULL` | Identificador del usuario que realizó la última modificación registrada. |
| `fecha_modificacion` | `DATETIME` / `DATETIME2(0)` | Sí | — | `NULL` | Fecha y hora de actualización fijada por el trigger. |
| `estatus` | `TINYINT(1)` / `BIT` | No | — | `1` | Vigencia de la fila. 1 indica activo y 0 indica baja lógica. |
| `borrado_por` | `INT(11)` / `INT` | Sí | FK `fk_condiciones_pago_borrado_por` → `usuarios.ID_Usuario` | `NULL` | Identificador del usuario que dio de baja la fila. Se limpia al reactivarla. |
| `fecha_borrado` | `DATETIME` / `DATETIME2(0)` | Sí | — | `NULL` | Fecha de baja lógica. El trigger la completa si falta y la limpia al reactivar. |

#### `monedas`

Unidades monetarias usadas en órdenes y tipos de cambio.

| Columna | Tipo de dato | Nulo | Llave | Valor por defecto (MariaDB) | Descripción |
| --- | --- | --- | --- | --- | --- |
| `ID_Moneda` | `INT(11)` / `INT` | No | PK | Sin DEFAULT | Identificador de la moneda. |
| `Nombre_Moneda` | `VARCHAR(50)` / `NVARCHAR(50)` | Sí | — | `NULL` | Nombre de la unidad monetaria. |
| `Simbolo` | `VARCHAR(5)` / `NVARCHAR(5)` | Sí | — | `NULL` | Signo o símbolo de presentación. |
| `creado_por` | `INT(11)` / `INT` | No | FK `fk_aud_c_monedas` → `usuarios.ID_Usuario` | `1` | Identificador del autor del alta, protegido por el disparador de auditoría. |
| `fecha_creacion` | `DATETIME` / `DATETIME2(0)` | No | — | `current_timestamp()` | Fecha y hora de alta, preservada en las actualizaciones. |
| `modificado_por` | `INT(11)` / `INT` | Sí | FK `fk_aud_m_monedas` → `usuarios.ID_Usuario` | `NULL` | Identificador del usuario que realizó la última modificación registrada. |
| `fecha_modificacion` | `DATETIME` / `DATETIME2(0)` | Sí | — | `NULL` | Fecha y hora de actualización fijada por el trigger. |
| `estatus` | `TINYINT(1)` / `BIT` | No | — | `1` | Vigencia de la fila. 1 indica activo y 0 indica baja lógica. |
| `borrado_por` | `INT(11)` / `INT` | Sí | FK `fk_monedas_borrado_por` → `usuarios.ID_Usuario` | `NULL` | Identificador del usuario que dio de baja la fila. Se limpia al reactivarla. |
| `fecha_borrado` | `DATETIME` / `DATETIME2(0)` | Sí | — | `NULL` | Fecha de baja lógica. El trigger la completa si falta y la limpia al reactivar. |

#### `tipos_cambio`

Valores de conversión clasificados por moneda y fecha.

| Columna | Tipo de dato | Nulo | Llave | Valor por defecto (MariaDB) | Descripción |
| --- | --- | --- | --- | --- | --- |
| `ID_TipoCambio` | `INT(11)` / `INT` | No | PK | Sin DEFAULT | Identificador del tipo de cambio. |
| `ID_Moneda` | `INT(11)` / `INT` | Sí | UK `uk_moneda_fecha` · FK `tipos_cambio_ibfk_1` → `monedas.ID_Moneda` | `NULL` | Moneda a la que corresponde la cotización. |
| `Valor_Cambio` | `DECIMAL(10,4)` / `DECIMAL(10,4)` | Sí | — | `NULL` | Factor de conversión almacenado con cuatro decimales. |
| `Fecha_Cambio` | `DATE` / `DATE` | Sí | UK `uk_moneda_fecha` | `NULL` | Fecha de vigencia de la cotización. |
| `creado_por` | `INT(11)` / `INT` | No | FK `fk_aud_c_tipos_cambio` → `usuarios.ID_Usuario` | `1` | Identificador del autor del alta, protegido por el disparador de auditoría. |
| `fecha_creacion` | `DATETIME` / `DATETIME2(0)` | No | — | `current_timestamp()` | Fecha y hora de alta, preservada en las actualizaciones. |
| `modificado_por` | `INT(11)` / `INT` | Sí | FK `fk_aud_m_tipos_cambio` → `usuarios.ID_Usuario` | `NULL` | Identificador del usuario que realizó la última modificación registrada. |
| `fecha_modificacion` | `DATETIME` / `DATETIME2(0)` | Sí | — | `NULL` | Fecha y hora de actualización fijada por el trigger. |
| `estatus` | `TINYINT(1)` / `BIT` | No | — | `1` | Vigencia de la fila. 1 indica activo y 0 indica baja lógica. |
| `borrado_por` | `INT(11)` / `INT` | Sí | FK `fk_tipos_cambio_borrado_por` → `usuarios.ID_Usuario` | `NULL` | Identificador del usuario que dio de baja la fila. Se limpia al reactivarla. |
| `fecha_borrado` | `DATETIME` / `DATETIME2(0)` | Sí | — | `NULL` | Fecha de baja lógica. El trigger la completa si falta y la limpia al reactivar. |

- UK `uk_moneda_fecha` · `(ID_Moneda, Fecha_Cambio)`.

#### `ordenes_compra`

Encabezados de compras de mercancía a proveedores.

| Columna | Tipo de dato | Nulo | Llave | Valor por defecto (MariaDB) | Descripción |
| --- | --- | --- | --- | --- | --- |
| `ID_Orden` | `INT(11) AUTO_INCREMENT` / `INT IDENTITY(1,1)` | No | PK | Sin DEFAULT | Folio de la orden de compra. Generación automática. |
| `ID_Proveedor` | `INT(11)` / `INT` | Sí | FK `ordenes_compra_ibfk_1` → `proveedores.ID_Proveedor` | `NULL` | Proveedor al que se solicita la mercancía. |
| `Fecha_Emision` | `DATE` / `DATE` | Sí | — | `NULL` | Fecha de emisión de la orden. |
| `ID_Moneda` | `INT(11)` / `INT` | Sí | FK `ordenes_compra_ibfk_2` → `monedas.ID_Moneda` | `NULL` | Moneda pactada para la orden. |
| `ID_EstatusOC` | `INT(11)` / `INT` | Sí | FK `fk_oc_estatus` → `estatus_orden_compra.ID_EstatusOC` | `NULL` | Estado de la orden. El módulo crea una orden Pendiente y la marca Recibida al confirmar su recepción. |
| `Total_Orden` | `DECIMAL(12,2)` / `DECIMAL(12,2)` | Sí | — | `NULL` | Importe total registrado de la orden. |
| `creado_por` | `INT(11)` / `INT` | No | FK `fk_aud_c_ordenes_compra` → `usuarios.ID_Usuario` | `1` | Identificador del autor del alta, protegido por el disparador de auditoría. |
| `fecha_creacion` | `DATETIME` / `DATETIME2(0)` | No | — | `current_timestamp()` | Fecha y hora de alta, preservada en las actualizaciones. |
| `modificado_por` | `INT(11)` / `INT` | Sí | FK `fk_aud_m_ordenes_compra` → `usuarios.ID_Usuario` | `NULL` | Identificador del usuario que realizó la última modificación registrada. |
| `fecha_modificacion` | `DATETIME` / `DATETIME2(0)` | Sí | — | `NULL` | Fecha y hora de actualización fijada por el trigger. |
| `estatus` | `TINYINT(1)` / `BIT` | No | — | `1` | Vigencia de la fila. 1 indica activo y 0 indica baja lógica. |
| `borrado_por` | `INT(11)` / `INT` | Sí | FK `fk_ordenes_compra_borrado_por` → `usuarios.ID_Usuario` | `NULL` | Identificador del usuario que dio de baja la fila. Se limpia al reactivarla. |
| `fecha_borrado` | `DATETIME` / `DATETIME2(0)` | Sí | — | `NULL` | Fecha de baja lógica. El trigger la completa si falta y la limpia al reactivar. |

#### `detalle_orden_compra`

Partidas solicitadas de una orden de compra.

| Columna | Tipo de dato | Nulo | Llave | Valor por defecto (MariaDB) | Descripción |
| --- | --- | --- | --- | --- | --- |
| `ID_Orden` | `INT(11)` / `INT` | No | PK compuesta · FK `detalle_orden_compra_ibfk_1` → `ordenes_compra.ID_Orden` | Sin DEFAULT | Folio de la orden que contiene la partida. |
| `ID_Pieza` | `INT(11)` / `INT` | No | PK compuesta · FK `detalle_orden_compra_ibfk_2` → `productos.ID_Producto` | Sin DEFAULT | Pieza solicitada. Solo puede aparecer una vez por orden, por la PK compuesta. |
| `Cantidad_Solicitada` | `INT(11)` / `INT` | Sí | — | `NULL` | Unidades de la pieza solicitadas. |
| `Precio_Unitario` | `DECIMAL(10,2)` / `DECIMAL(10,2)` | Sí | — | `NULL` | Precio unitario pactado en esa orden. |
| `creado_por` | `INT(11)` / `INT` | No | FK `fk_aud_c_detalle_orden_compra` → `usuarios.ID_Usuario` | `1` | Identificador del autor del alta, protegido por el disparador de auditoría. |
| `fecha_creacion` | `DATETIME` / `DATETIME2(0)` | No | — | `current_timestamp()` | Fecha y hora de alta, preservada en las actualizaciones. |
| `modificado_por` | `INT(11)` / `INT` | Sí | FK `fk_aud_m_detalle_orden_compra` → `usuarios.ID_Usuario` | `NULL` | Identificador del usuario que realizó la última modificación registrada. |
| `fecha_modificacion` | `DATETIME` / `DATETIME2(0)` | Sí | — | `NULL` | Fecha y hora de actualización fijada por el trigger. |
| `estatus` | `TINYINT(1)` / `BIT` | No | — | `1` | Vigencia de la fila. 1 indica activo y 0 indica baja lógica. |
| `borrado_por` | `INT(11)` / `INT` | Sí | FK `fk_detalle_orden_compra_borrado_por` → `usuarios.ID_Usuario` | `NULL` | Identificador del usuario que dio de baja la fila. Se limpia al reactivarla. |
| `fecha_borrado` | `DATETIME` / `DATETIME2(0)` | Sí | — | `NULL` | Fecha de baja lógica. El trigger la completa si falta y la limpia al reactivar. |

#### `estatus_orden_compra`

Estados del ciclo de aprovisionamiento.

| Columna | Tipo de dato | Nulo | Llave | Valor por defecto (MariaDB) | Descripción |
| --- | --- | --- | --- | --- | --- |
| `ID_EstatusOC` | `INT(11) AUTO_INCREMENT` / `INT IDENTITY(1,1)` | No | PK | Sin DEFAULT | Identificador del estado de la orden de compra. Generación automática. |
| `descripcion` | `VARCHAR(50)` / `NVARCHAR(50)` | No | — | Sin DEFAULT | Descripción del estado de la orden de compra. |
| `creado_por` | `INT(11)` / `INT` | No | FK `fk_aud_c_estatus_orden_compra` → `usuarios.ID_Usuario` | `1` | Identificador del autor del alta, protegido por el disparador de auditoría. |
| `fecha_creacion` | `DATETIME` / `DATETIME2(0)` | No | — | `current_timestamp()` | Fecha y hora de alta, preservada en las actualizaciones. |
| `modificado_por` | `INT(11)` / `INT` | Sí | FK `fk_aud_m_estatus_orden_compra` → `usuarios.ID_Usuario` | `NULL` | Identificador del usuario que realizó la última modificación registrada. |
| `fecha_modificacion` | `DATETIME` / `DATETIME2(0)` | Sí | — | `NULL` | Fecha y hora de actualización fijada por el trigger. |
| `estatus` | `TINYINT(1)` / `BIT` | No | — | `1` | Vigencia de la fila. 1 indica activo y 0 indica baja lógica. |
| `borrado_por` | `INT(11)` / `INT` | Sí | FK `fk_estatus_orden_compra_borrado_por` → `usuarios.ID_Usuario` | `NULL` | Identificador del usuario que dio de baja la fila. Se limpia al reactivarla. |
| `fecha_borrado` | `DATETIME` / `DATETIME2(0)` | Sí | — | `NULL` | Fecha de baja lógica. El trigger la completa si falta y la limpia al reactivar. |

#### `recepciones_mercancia`

Encabezado de recepción de una compra en almacén.

| Columna | Tipo de dato | Nulo | Llave | Valor por defecto (MariaDB) | Descripción |
| --- | --- | --- | --- | --- | --- |
| `ID_Recepcion` | `INT(11) AUTO_INCREMENT` / `INT IDENTITY(1,1)` | No | PK | Sin DEFAULT | Folio de recepción. Generación automática. |
| `ID_Orden` | `INT(11)` / `INT` | Sí | FK `recepciones_mercancia_ibfk_1` → `ordenes_compra.ID_Orden` | `NULL` | Orden de compra a la que corresponde. |
| `Fecha_Recepcion` | `DATETIME` / `DATETIME2(0)` | Sí | — | `NULL` | Fecha y hora de llegada de la mercancía. |
| `ID_Almacen` | `INT(11)` / `INT` | Sí | FK `recepciones_mercancia_ibfk_2` → `almacenes.ID_Almacen` | `NULL` | Almacén receptor. |
| `Numero_Remision_Proveedor` | `VARCHAR(50)` / `NVARCHAR(50)` | Sí | — | `NULL` | Número de remisión entregado por el proveedor. |
| `creado_por` | `INT(11)` / `INT` | No | FK `fk_aud_c_recepciones_mercancia` → `usuarios.ID_Usuario` | `1` | Identificador del autor del alta, protegido por el disparador de auditoría. |
| `fecha_creacion` | `DATETIME` / `DATETIME2(0)` | No | — | `current_timestamp()` | Fecha y hora de alta, preservada en las actualizaciones. |
| `modificado_por` | `INT(11)` / `INT` | Sí | FK `fk_aud_m_recepciones_mercancia` → `usuarios.ID_Usuario` | `NULL` | Identificador del usuario que realizó la última modificación registrada. |
| `fecha_modificacion` | `DATETIME` / `DATETIME2(0)` | Sí | — | `NULL` | Fecha y hora de actualización fijada por el trigger. |
| `estatus` | `TINYINT(1)` / `BIT` | No | — | `1` | Vigencia de la fila. 1 indica activo y 0 indica baja lógica. |
| `borrado_por` | `INT(11)` / `INT` | Sí | FK `fk_recepciones_mercancia_borrado_por` → `usuarios.ID_Usuario` | `NULL` | Identificador del usuario que dio de baja la fila. Se limpia al reactivarla. |
| `fecha_borrado` | `DATETIME` / `DATETIME2(0)` | Sí | — | `NULL` | Fecha de baja lógica. El trigger la completa si falta y la limpia al reactivar. |

#### `detalle_recepcion`

Partidas desglosadas de una recepción de mercancía.

| Columna | Tipo de dato | Nulo | Llave | Valor por defecto (MariaDB) | Descripción |
| --- | --- | --- | --- | --- | --- |
| `ID_Recepcion` | `INT(11)` / `INT` | No | PK compuesta · FK `detalle_recepcion_ibfk_1` → `recepciones_mercancia.ID_Recepcion` | Sin DEFAULT | Folio de la recepción. |
| `ID_Pieza` | `INT(11)` / `INT` | No | PK compuesta · FK `detalle_recepcion_ibfk_2` → `productos.ID_Producto` | Sin DEFAULT | Pieza recibida. Solo puede aparecer una vez por recepción, por la PK compuesta. |
| `Cantidad_Recibida` | `INT(11)` / `INT` | Sí | — | `NULL` | Unidades recibidas de la pieza. |
| `Cantidad_Rechazada` | `INT(11)` / `INT` | Sí | — | `NULL` | Unidades rechazadas de la recepción. |
| `ID_MotivoRechazo` | `INT(11)` / `INT` | Sí | FK `detalle_recepcion_ibfk_3` → `motivos_rechazo.ID_MotivoRechazo` | `NULL` | Motivo registrado del rechazo. |
| `creado_por` | `INT(11)` / `INT` | No | FK `fk_aud_c_detalle_recepcion` → `usuarios.ID_Usuario` | `1` | Identificador del autor del alta, protegido por el disparador de auditoría. |
| `fecha_creacion` | `DATETIME` / `DATETIME2(0)` | No | — | `current_timestamp()` | Fecha y hora de alta, preservada en las actualizaciones. |
| `modificado_por` | `INT(11)` / `INT` | Sí | FK `fk_aud_m_detalle_recepcion` → `usuarios.ID_Usuario` | `NULL` | Identificador del usuario que realizó la última modificación registrada. |
| `fecha_modificacion` | `DATETIME` / `DATETIME2(0)` | Sí | — | `NULL` | Fecha y hora de actualización fijada por el trigger. |
| `estatus` | `TINYINT(1)` / `BIT` | No | — | `1` | Vigencia de la fila. 1 indica activo y 0 indica baja lógica. |
| `borrado_por` | `INT(11)` / `INT` | Sí | FK `fk_detalle_recepcion_borrado_por` → `usuarios.ID_Usuario` | `NULL` | Identificador del usuario que dio de baja la fila. Se limpia al reactivarla. |
| `fecha_borrado` | `DATETIME` / `DATETIME2(0)` | Sí | — | `NULL` | Fecha de baja lógica. El trigger la completa si falta y la limpia al reactivar. |

#### `motivos_rechazo`

Causas de rechazo que pueden registrarse en recepción.

| Columna | Tipo de dato | Nulo | Llave | Valor por defecto (MariaDB) | Descripción |
| --- | --- | --- | --- | --- | --- |
| `ID_MotivoRechazo` | `INT(11)` / `INT` | No | PK | Sin DEFAULT | Identificador del motivo. |
| `Descripcion` | `VARCHAR(100)` / `NVARCHAR(100)` | Sí | — | `NULL` | Descripción de la causa de rechazo. |
| `creado_por` | `INT(11)` / `INT` | No | FK `fk_aud_c_motivos_rechazo` → `usuarios.ID_Usuario` | `1` | Identificador del autor del alta, protegido por el disparador de auditoría. |
| `fecha_creacion` | `DATETIME` / `DATETIME2(0)` | No | — | `current_timestamp()` | Fecha y hora de alta, preservada en las actualizaciones. |
| `modificado_por` | `INT(11)` / `INT` | Sí | FK `fk_aud_m_motivos_rechazo` → `usuarios.ID_Usuario` | `NULL` | Identificador del usuario que realizó la última modificación registrada. |
| `fecha_modificacion` | `DATETIME` / `DATETIME2(0)` | Sí | — | `NULL` | Fecha y hora de actualización fijada por el trigger. |
| `estatus` | `TINYINT(1)` / `BIT` | No | — | `1` | Vigencia de la fila. 1 indica activo y 0 indica baja lógica. |
| `borrado_por` | `INT(11)` / `INT` | Sí | FK `fk_motivos_rechazo_borrado_por` → `usuarios.ID_Usuario` | `NULL` | Identificador del usuario que dio de baja la fila. Se limpia al reactivarla. |
| `fecha_borrado` | `DATETIME` / `DATETIME2(0)` | Sí | — | `NULL` | Fecha de baja lógica. El trigger la completa si falta y la limpia al reactivar. |

#### `cuentas_por_pagar`

Obligaciones financieras de compras a proveedores.

| Columna | Tipo de dato | Nulo | Llave | Valor por defecto (MariaDB) | Descripción |
| --- | --- | --- | --- | --- | --- |
| `ID_CuentaPagar` | `INT(11) AUTO_INCREMENT` / `INT IDENTITY(1,1)` | No | PK | Sin DEFAULT | Identificador de la obligación. Generación automática. |
| `ID_Proveedor` | `INT(11)` / `INT` | Sí | FK `cuentas_por_pagar_ibfk_1` → `proveedores.ID_Proveedor` | `NULL` | Proveedor acreedor. |
| `ID_Orden` | `INT(11)` / `INT` | Sí | FK `cuentas_por_pagar_ibfk_2` → `ordenes_compra.ID_Orden` | `NULL` | Orden de compra que origina la obligación. |
| `Monto_Total` | `DECIMAL(12,2)` / `DECIMAL(12,2)` | Sí | — | `NULL` | Importe de la obligación. El aplicativo convierte el total de la orden a MXN. |
| `Saldo_Pendiente` | `DECIMAL(12,2)` / `DECIMAL(12,2)` | Sí | — | `NULL` | Saldo de la obligación registrado en MXN por el módulo de compras. |
| `Fecha_Vencimiento` | `DATE` / `DATE` | Sí | — | `NULL` | Fecha límite de pago. |
| `ID_EstatusFinanciero` | `INT(11)` / `INT` | Sí | FK `fk_cxp_estatus` → `estatus_financiero.ID_EstatusFinanciero` | `NULL` | Estado de la obligación. Cuando el saldo llega a cero, el sistema marca la cuenta como Pagada. |
| `creado_por` | `INT(11)` / `INT` | No | FK `fk_aud_c_cuentas_por_pagar` → `usuarios.ID_Usuario` | `1` | Identificador del autor del alta, protegido por el disparador de auditoría. |
| `fecha_creacion` | `DATETIME` / `DATETIME2(0)` | No | — | `current_timestamp()` | Fecha y hora de alta, preservada en las actualizaciones. |
| `modificado_por` | `INT(11)` / `INT` | Sí | FK `fk_aud_m_cuentas_por_pagar` → `usuarios.ID_Usuario` | `NULL` | Identificador del usuario que realizó la última modificación registrada. |
| `fecha_modificacion` | `DATETIME` / `DATETIME2(0)` | Sí | — | `NULL` | Fecha y hora de actualización fijada por el trigger. |
| `estatus` | `TINYINT(1)` / `BIT` | No | — | `1` | Vigencia de la fila. 1 indica activo y 0 indica baja lógica. |
| `borrado_por` | `INT(11)` / `INT` | Sí | FK `fk_cuentas_por_pagar_borrado_por` → `usuarios.ID_Usuario` | `NULL` | Identificador del usuario que dio de baja la fila. Se limpia al reactivarla. |
| `fecha_borrado` | `DATETIME` / `DATETIME2(0)` | Sí | — | `NULL` | Fecha de baja lógica. El trigger la completa si falta y la limpia al reactivar. |

#### `pagos_proveedor`

Abonos o liquidaciones aplicadas a obligaciones de proveedor.

| Columna | Tipo de dato | Nulo | Llave | Valor por defecto (MariaDB) | Descripción |
| --- | --- | --- | --- | --- | --- |
| `ID_Pago` | `INT(11) AUTO_INCREMENT` / `INT IDENTITY(1,1)` | No | PK | Sin DEFAULT | Folio del pago a proveedor. Generación automática. |
| `ID_CuentaPagar` | `INT(11)` / `INT` | Sí | FK `pagos_proveedor_ibfk_1` → `cuentas_por_pagar.ID_CuentaPagar` | `NULL` | Cuenta por pagar a la que se aplica. |
| `Fecha_Pago` | `DATETIME` / `DATETIME2(0)` | Sí | — | `NULL` | Fecha y hora del pago. |
| `Monto_Pagado` | `DECIMAL(12,2)` / `DECIMAL(12,2)` | Sí | — | `NULL` | Importe entregado al proveedor. |
| `ID_MetodoPago` | `INT(11)` / `INT` | Sí | FK `pagos_proveedor_ibfk_2` → `metodos_pago.ID_MetodoPago` | `NULL` | Método utilizado. |
| `Referencia_Pago` | `VARCHAR(100)` / `NVARCHAR(100)` | Sí | — | `NULL` | Referencia textual del pago. |
| `creado_por` | `INT(11)` / `INT` | No | FK `fk_aud_c_pagos_proveedor` → `usuarios.ID_Usuario` | `1` | Identificador del autor del alta, protegido por el disparador de auditoría. |
| `fecha_creacion` | `DATETIME` / `DATETIME2(0)` | No | — | `current_timestamp()` | Fecha y hora de alta, preservada en las actualizaciones. |
| `modificado_por` | `INT(11)` / `INT` | Sí | FK `fk_aud_m_pagos_proveedor` → `usuarios.ID_Usuario` | `NULL` | Identificador del usuario que realizó la última modificación registrada. |
| `fecha_modificacion` | `DATETIME` / `DATETIME2(0)` | Sí | — | `NULL` | Fecha y hora de actualización fijada por el trigger. |
| `estatus` | `TINYINT(1)` / `BIT` | No | — | `1` | Vigencia de la fila. 1 indica activo y 0 indica baja lógica. |
| `borrado_por` | `INT(11)` / `INT` | Sí | FK `fk_pagos_proveedor_borrado_por` → `usuarios.ID_Usuario` | `NULL` | Identificador del usuario que dio de baja la fila. Se limpia al reactivarla. |
| `fecha_borrado` | `DATETIME` / `DATETIME2(0)` | Sí | — | `NULL` | Fecha de baja lógica. El trigger la completa si falta y la limpia al reactivar. |

#### `estatus_financiero`

Estados admitidos en facturas y cuentas por pagar.

| Columna | Tipo de dato | Nulo | Llave | Valor por defecto (MariaDB) | Descripción |
| --- | --- | --- | --- | --- | --- |
| `ID_EstatusFinanciero` | `INT(11) AUTO_INCREMENT` / `INT IDENTITY(1,1)` | No | PK | Sin DEFAULT | Identificador del estado financiero. Generación automática. |
| `descripcion` | `VARCHAR(50)` / `NVARCHAR(50)` | No | — | Sin DEFAULT | Nombre descriptivo del estado. ID 5 corresponde a Pagada. |
| `creado_por` | `INT(11)` / `INT` | No | FK `fk_aud_c_estatus_financiero` → `usuarios.ID_Usuario` | `1` | Identificador del autor del alta, protegido por el disparador de auditoría. |
| `fecha_creacion` | `DATETIME` / `DATETIME2(0)` | No | — | `current_timestamp()` | Fecha y hora de alta, preservada en las actualizaciones. |
| `modificado_por` | `INT(11)` / `INT` | Sí | FK `fk_aud_m_estatus_financiero` → `usuarios.ID_Usuario` | `NULL` | Identificador del usuario que realizó la última modificación registrada. |
| `fecha_modificacion` | `DATETIME` / `DATETIME2(0)` | Sí | — | `NULL` | Fecha y hora de actualización fijada por el trigger. |
| `estatus` | `TINYINT(1)` / `BIT` | No | — | `1` | Vigencia de la fila. 1 indica activo y 0 indica baja lógica. |
| `borrado_por` | `INT(11)` / `INT` | Sí | FK `fk_estatus_financiero_borrado_por` → `usuarios.ID_Usuario` | `NULL` | Identificador del usuario que dio de baja la fila. Se limpia al reactivarla. |
| `fecha_borrado` | `DATETIME` / `DATETIME2(0)` | Sí | — | `NULL` | Fecha de baja lógica. El trigger la completa si falta y la limpia al reactivar. |

### 3.4.5 Servicio técnico

#### `equipos_cliente`

Máquinas registradas para clientes y utilizadas en el proceso de servicio.

| Columna | Tipo de dato | Nulo | Llave | Valor por defecto (MariaDB) | Descripción |
| --- | --- | --- | --- | --- | --- |
| `ID_Equipo` | `INT(11) AUTO_INCREMENT` / `INT IDENTITY(1,1)` | No | PK | Sin DEFAULT | Identificador del equipo. Generación automática. |
| `ID_Cliente` | `INT(11)` / `INT` | Sí | FK `equiposcliente_ibfk_1` → `clientes.ID_Cliente` | `NULL` | Cliente a quien corresponde el equipo. |
| `ID_MarcaMaquina` | `INT(11)` / `INT` | Sí | FK `equiposcliente_ibfk_2` → `marcas_maquinas.ID_MarcaMaquina` | `NULL` | Marca declarada del equipo. Su coherencia con el modelo no se impone mediante una FK compuesta. |
| `ID_ModeloMaquina` | `INT(11)` / `INT` | Sí | FK `equiposcliente_ibfk_3` → `modelos_maquina.ID_ModeloMaquina` | `NULL` | Modelo de la máquina. |
| `NumeroSerie` | `VARCHAR(100)` / `NVARCHAR(100)` | Sí | — | `NULL` | Serie del equipo. El checkout usa el patrón PED-<pedido>-P<producto>-U<unidad> para equipos ópticos. |
| `creado_por` | `INT(11)` / `INT` | No | FK `fk_aud_c_equiposcliente` → `usuarios.ID_Usuario` | `1` | Identificador del autor del alta, protegido por el disparador de auditoría. |
| `fecha_creacion` | `DATETIME` / `DATETIME2(0)` | No | — | `current_timestamp()` | Fecha y hora de alta, preservada en las actualizaciones. |
| `modificado_por` | `INT(11)` / `INT` | Sí | FK `fk_aud_m_equiposcliente` → `usuarios.ID_Usuario` | `NULL` | Identificador del usuario que realizó la última modificación registrada. |
| `fecha_modificacion` | `DATETIME` / `DATETIME2(0)` | Sí | — | `NULL` | Fecha y hora de actualización fijada por el trigger. |
| `estatus` | `TINYINT(1)` / `BIT` | No | — | `1` | Vigencia de la fila. 1 indica activo y 0 indica baja lógica. |
| `borrado_por` | `INT(11)` / `INT` | Sí | FK `fk_equipos_cliente_borrado_por` → `usuarios.ID_Usuario` | `NULL` | Identificador del usuario que dio de baja la fila. Se limpia al reactivarla. |
| `fecha_borrado` | `DATETIME` / `DATETIME2(0)` | Sí | — | `NULL` | Fecha de baja lógica. El trigger la completa si falta y la limpia al reactivar. |

#### `ordenes_servicio`

Órdenes de reparación o mantenimiento de equipos de clientes.

| Columna | Tipo de dato | Nulo | Llave | Valor por defecto (MariaDB) | Descripción |
| --- | --- | --- | --- | --- | --- |
| `ID_OrdenServicio` | `INT(11) AUTO_INCREMENT` / `INT IDENTITY(1,1)` | No | PK | Sin DEFAULT | Folio de la orden de servicio. Generación automática. |
| `ID_Equipo` | `INT(11)` / `INT` | Sí | FK `ordenesservicio_ibfk_1` → `equipos_cliente.ID_Equipo` | `NULL` | Equipo intervenido. |
| `ID_TipoServicios` | `INT(11)` / `INT` | Sí | FK `ordenesservicio_ibfk_2` → `tipos_servicio_tecnico.ID_TipoServicios` | `NULL` | Clase de servicio solicitado. |
| `Fecha_Recepcion` | `DATETIME` / `DATETIME2(0)` | Sí | — | `NULL` | Fecha y hora de recepción del equipo. |
| `FechaEntrega_Estimada` | `DATETIME` / `DATETIME2(0)` | Sí | — | `NULL` | Fecha y hora estimadas de entrega. |
| `ID_EstatusServicio` | `INT(11)` / `INT` | Sí | FK `ordenesservicio_ibfk_3` → `estatus_servicio.ID_EstatusServicio` | `NULL` | Estado de atención de la orden. |
| `FallaReportada` | `VARCHAR(255)` / `NVARCHAR(255)` | Sí | — | `NULL` | Descripción del problema reportado. |
| `Costo_Mano_Obra` | `DECIMAL(10,2)` / `DECIMAL(10,2)` | Sí | — | `NULL` | Costo de la mano de obra. |
| `creado_por` | `INT(11)` / `INT` | No | FK `fk_aud_c_ordenesservicio` → `usuarios.ID_Usuario` | `1` | Identificador del autor del alta, protegido por el disparador de auditoría. |
| `fecha_creacion` | `DATETIME` / `DATETIME2(0)` | No | — | `current_timestamp()` | Fecha y hora de alta, preservada en las actualizaciones. |
| `modificado_por` | `INT(11)` / `INT` | Sí | FK `fk_aud_m_ordenesservicio` → `usuarios.ID_Usuario` | `NULL` | Identificador del usuario que realizó la última modificación registrada. |
| `fecha_modificacion` | `DATETIME` / `DATETIME2(0)` | Sí | — | `NULL` | Fecha y hora de actualización fijada por el trigger. |
| `estatus` | `TINYINT(1)` / `BIT` | No | — | `1` | Vigencia de la fila. 1 indica activo y 0 indica baja lógica. |
| `borrado_por` | `INT(11)` / `INT` | Sí | FK `fk_ordenes_servicio_borrado_por` → `usuarios.ID_Usuario` | `NULL` | Identificador del usuario que dio de baja la fila. Se limpia al reactivarla. |
| `fecha_borrado` | `DATETIME` / `DATETIME2(0)` | Sí | — | `NULL` | Fecha de baja lógica. El trigger la completa si falta y la limpia al reactivar. |

#### `tipos_servicio_tecnico`

Clasificación del trabajo técnico ofrecido.

| Columna | Tipo de dato | Nulo | Llave | Valor por defecto (MariaDB) | Descripción |
| --- | --- | --- | --- | --- | --- |
| `ID_TipoServicios` | `INT(11)` / `INT` | No | PK | Sin DEFAULT | Identificador del tipo de servicio. |
| `Descripcion` | `VARCHAR(100)` / `NVARCHAR(100)` | Sí | — | `NULL` | Descripción del tipo de trabajo. |
| `creado_por` | `INT(11)` / `INT` | No | FK `fk_aud_c_tiposservicio_tecnico` → `usuarios.ID_Usuario` | `1` | Identificador del autor del alta, protegido por el disparador de auditoría. |
| `fecha_creacion` | `DATETIME` / `DATETIME2(0)` | No | — | `current_timestamp()` | Fecha y hora de alta, preservada en las actualizaciones. |
| `modificado_por` | `INT(11)` / `INT` | Sí | FK `fk_aud_m_tiposservicio_tecnico` → `usuarios.ID_Usuario` | `NULL` | Identificador del usuario que realizó la última modificación registrada. |
| `fecha_modificacion` | `DATETIME` / `DATETIME2(0)` | Sí | — | `NULL` | Fecha y hora de actualización fijada por el trigger. |
| `estatus` | `TINYINT(1)` / `BIT` | No | — | `1` | Vigencia de la fila. 1 indica activo y 0 indica baja lógica. |
| `borrado_por` | `INT(11)` / `INT` | Sí | FK `fk_tipos_servicio_tecnico_borrado_por` → `usuarios.ID_Usuario` | `NULL` | Identificador del usuario que dio de baja la fila. Se limpia al reactivarla. |
| `fecha_borrado` | `DATETIME` / `DATETIME2(0)` | Sí | — | `NULL` | Fecha de baja lógica. El trigger la completa si falta y la limpia al reactivar. |

#### `estatus_servicio`

Estados de la orden de servicio técnico.

| Columna | Tipo de dato | Nulo | Llave | Valor por defecto (MariaDB) | Descripción |
| --- | --- | --- | --- | --- | --- |
| `ID_EstatusServicio` | `INT(11)` / `INT` | No | PK | Sin DEFAULT | Identificador del estado de servicio. |
| `Descripcion` | `VARCHAR(50)` / `NVARCHAR(50)` | Sí | — | `NULL` | Descripción del estado de servicio. |
| `creado_por` | `INT(11)` / `INT` | No | FK `fk_aud_c_estatusservicio` → `usuarios.ID_Usuario` | `1` | Identificador del autor del alta, protegido por el disparador de auditoría. |
| `fecha_creacion` | `DATETIME` / `DATETIME2(0)` | No | — | `current_timestamp()` | Fecha y hora de alta, preservada en las actualizaciones. |
| `modificado_por` | `INT(11)` / `INT` | Sí | FK `fk_aud_m_estatusservicio` → `usuarios.ID_Usuario` | `NULL` | Identificador del usuario que realizó la última modificación registrada. |
| `fecha_modificacion` | `DATETIME` / `DATETIME2(0)` | Sí | — | `NULL` | Fecha y hora de actualización fijada por el trigger. |
| `estatus` | `TINYINT(1)` / `BIT` | No | — | `1` | Vigencia de la fila. 1 indica activo y 0 indica baja lógica. |
| `borrado_por` | `INT(11)` / `INT` | Sí | FK `fk_estatus_servicio_borrado_por` → `usuarios.ID_Usuario` | `NULL` | Identificador del usuario que dio de baja la fila. Se limpia al reactivarla. |
| `fecha_borrado` | `DATETIME` / `DATETIME2(0)` | Sí | — | `NULL` | Fecha de baja lógica. El trigger la completa si falta y la limpia al reactivar. |

#### `tecnicos_asignados`

Asociación de personal con órdenes de servicio.

| Columna | Tipo de dato | Nulo | Llave | Valor por defecto (MariaDB) | Descripción |
| --- | --- | --- | --- | --- | --- |
| `ID_Asignacion` | `INT(11)` / `INT` | No | PK | Sin DEFAULT | Identificador de la asignación. |
| `ID_OrdenServicio` | `INT(11)` / `INT` | Sí | FK `tecnicosasignados_ibfk_1` → `ordenes_servicio.ID_OrdenServicio` | `NULL` | Orden de servicio asignada. |
| `ID_Empleado` | `INT(11)` / `INT` | Sí | FK `tecnicosasignados_ibfk_2` → `empleados.ID_Empleado` | `NULL` | Empleado que realizará el trabajo. |
| `FechaAsignacion` | `DATETIME` / `DATETIME2(0)` | Sí | — | `NULL` | Fecha y hora de asignación. |
| `HorasTrabajadas` | `DECIMAL(5,2)` / `DECIMAL(5,2)` | Sí | — | `NULL` | Horas de trabajo registradas. |
| `creado_por` | `INT(11)` / `INT` | No | FK `fk_aud_c_tecnicosasignados` → `usuarios.ID_Usuario` | `1` | Identificador del autor del alta, protegido por el disparador de auditoría. |
| `fecha_creacion` | `DATETIME` / `DATETIME2(0)` | No | — | `current_timestamp()` | Fecha y hora de alta, preservada en las actualizaciones. |
| `modificado_por` | `INT(11)` / `INT` | Sí | FK `fk_aud_m_tecnicosasignados` → `usuarios.ID_Usuario` | `NULL` | Identificador del usuario que realizó la última modificación registrada. |
| `fecha_modificacion` | `DATETIME` / `DATETIME2(0)` | Sí | — | `NULL` | Fecha y hora de actualización fijada por el trigger. |
| `estatus` | `TINYINT(1)` / `BIT` | No | — | `1` | Vigencia de la fila. 1 indica activo y 0 indica baja lógica. |
| `borrado_por` | `INT(11)` / `INT` | Sí | FK `fk_tecnicos_asignados_borrado_por` → `usuarios.ID_Usuario` | `NULL` | Identificador del usuario que dio de baja la fila. Se limpia al reactivarla. |
| `fecha_borrado` | `DATETIME` / `DATETIME2(0)` | Sí | — | `NULL` | Fecha de baja lógica. El trigger la completa si falta y la limpia al reactivar. |

#### `refacciones_usadas_servicio`

Piezas consumidas durante una orden de servicio técnico.

| Columna | Tipo de dato | Nulo | Llave | Valor por defecto (MariaDB) | Descripción |
| --- | --- | --- | --- | --- | --- |
| `ID_UsoRefaccion` | `INT(11)` / `INT` | No | PK | Sin DEFAULT | Identificador del registro de consumo. |
| `ID_OrdenServicio` | `INT(11)` / `INT` | Sí | FK `refaccionesusadas_servicio_ibfk_1` → `ordenes_servicio.ID_OrdenServicio` | `NULL` | Orden de servicio atendida. |
| `ID_Pieza` | `INT(11)` / `INT` | Sí | FK `refaccionesusadas_servicio_ibfk_2` → `productos.ID_Producto` | `NULL` | Pieza utilizada. |
| `Cantidad` | `INT(11)` / `INT` | Sí | — | `NULL` | Número de piezas empleadas. |
| `subtotal` | `DECIMAL(10,2)` / `DECIMAL(10,2)` | Sí | — | `NULL` | Importe registrado por las piezas utilizadas. |
| `creado_por` | `INT(11)` / `INT` | No | FK `fk_aud_c_refaccionesusadas_servicio` → `usuarios.ID_Usuario` | `1` | Identificador del autor del alta, protegido por el disparador de auditoría. |
| `fecha_creacion` | `DATETIME` / `DATETIME2(0)` | No | — | `current_timestamp()` | Fecha y hora de alta, preservada en las actualizaciones. |
| `modificado_por` | `INT(11)` / `INT` | Sí | FK `fk_aud_m_refaccionesusadas_servicio` → `usuarios.ID_Usuario` | `NULL` | Identificador del usuario que realizó la última modificación registrada. |
| `fecha_modificacion` | `DATETIME` / `DATETIME2(0)` | Sí | — | `NULL` | Fecha y hora de actualización fijada por el trigger. |
| `estatus` | `TINYINT(1)` / `BIT` | No | — | `1` | Vigencia de la fila. 1 indica activo y 0 indica baja lógica. |
| `borrado_por` | `INT(11)` / `INT` | Sí | FK `fk_refacciones_usadas_servicio_borrado_por` → `usuarios.ID_Usuario` | `NULL` | Identificador del usuario que dio de baja la fila. Se limpia al reactivarla. |
| `fecha_borrado` | `DATETIME` / `DATETIME2(0)` | Sí | — | `NULL` | Fecha de baja lógica. El trigger la completa si falta y la limpia al reactivar. |

### 3.4.6 Recursos humanos

#### `departamentos`

Unidades organizativas a las que pertenecen los puestos.

| Columna | Tipo de dato | Nulo | Llave | Valor por defecto (MariaDB) | Descripción |
| --- | --- | --- | --- | --- | --- |
| `ID_Departamento` | `INT(11)` / `INT` | No | PK | Sin DEFAULT | Identificador del departamento. |
| `Nombre_Departamento` | `VARCHAR(100)` / `NVARCHAR(100)` | Sí | — | `NULL` | Nombre del departamento. |
| `creado_por` | `INT(11)` / `INT` | No | FK `fk_aud_c_departamentos` → `usuarios.ID_Usuario` | `1` | Identificador del autor del alta, protegido por el disparador de auditoría. |
| `fecha_creacion` | `DATETIME` / `DATETIME2(0)` | No | — | `current_timestamp()` | Fecha y hora de alta, preservada en las actualizaciones. |
| `modificado_por` | `INT(11)` / `INT` | Sí | FK `fk_aud_m_departamentos` → `usuarios.ID_Usuario` | `NULL` | Identificador del usuario que realizó la última modificación registrada. |
| `fecha_modificacion` | `DATETIME` / `DATETIME2(0)` | Sí | — | `NULL` | Fecha y hora de actualización fijada por el trigger. |
| `estatus` | `TINYINT(1)` / `BIT` | No | — | `1` | Vigencia de la fila. 1 indica activo y 0 indica baja lógica. |
| `borrado_por` | `INT(11)` / `INT` | Sí | FK `fk_departamentos_borrado_por` → `usuarios.ID_Usuario` | `NULL` | Identificador del usuario que dio de baja la fila. Se limpia al reactivarla. |
| `fecha_borrado` | `DATETIME` / `DATETIME2(0)` | Sí | — | `NULL` | Fecha de baja lógica. El trigger la completa si falta y la limpia al reactivar. |

#### `puestos`

Puestos de personal asociados a departamentos.

| Columna | Tipo de dato | Nulo | Llave | Valor por defecto (MariaDB) | Descripción |
| --- | --- | --- | --- | --- | --- |
| `ID_Puesto` | `INT(11)` / `INT` | No | PK | Sin DEFAULT | Identificador del puesto. |
| `ID_Departamento` | `INT(11)` / `INT` | Sí | FK `puestos_ibfk_1` → `departamentos.ID_Departamento` | `NULL` | Departamento al que pertenece. |
| `NombrePuesto` | `VARCHAR(100)` / `NVARCHAR(100)` | Sí | — | `NULL` | Nombre del puesto. |
| `SalarioBase` | `DECIMAL(10,2)` / `DECIMAL(10,2)` | Sí | — | `NULL` | Salario base de referencia. |
| `creado_por` | `INT(11)` / `INT` | No | FK `fk_aud_c_puestos` → `usuarios.ID_Usuario` | `1` | Identificador del autor del alta, protegido por el disparador de auditoría. |
| `fecha_creacion` | `DATETIME` / `DATETIME2(0)` | No | — | `current_timestamp()` | Fecha y hora de alta, preservada en las actualizaciones. |
| `modificado_por` | `INT(11)` / `INT` | Sí | FK `fk_aud_m_puestos` → `usuarios.ID_Usuario` | `NULL` | Identificador del usuario que realizó la última modificación registrada. |
| `fecha_modificacion` | `DATETIME` / `DATETIME2(0)` | Sí | — | `NULL` | Fecha y hora de actualización fijada por el trigger. |
| `estatus` | `TINYINT(1)` / `BIT` | No | — | `1` | Vigencia de la fila. 1 indica activo y 0 indica baja lógica. |
| `borrado_por` | `INT(11)` / `INT` | Sí | FK `fk_puestos_borrado_por` → `usuarios.ID_Usuario` | `NULL` | Identificador del usuario que dio de baja la fila. Se limpia al reactivarla. |
| `fecha_borrado` | `DATETIME` / `DATETIME2(0)` | Sí | — | `NULL` | Fecha de baja lógica. El trigger la completa si falta y la limpia al reactivar. |

#### `turnos`

Horarios asignables a empleados.

| Columna | Tipo de dato | Nulo | Llave | Valor por defecto (MariaDB) | Descripción |
| --- | --- | --- | --- | --- | --- |
| `ID_Turno` | `INT(11)` / `INT` | No | PK | Sin DEFAULT | Identificador del turno. |
| `Descripcion` | `VARCHAR(50)` / `NVARCHAR(50)` | Sí | — | `NULL` | Descripción del turno. |
| `Hora_Entrada` | `TIME` / `TIME(0)` | Sí | — | `NULL` | Hora prevista de entrada. |
| `Hora_Salida` | `TIME` / `TIME(0)` | Sí | — | `NULL` | Hora prevista de salida. |
| `creado_por` | `INT(11)` / `INT` | No | FK `fk_aud_c_turnos` → `usuarios.ID_Usuario` | `1` | Identificador del autor del alta, protegido por el disparador de auditoría. |
| `fecha_creacion` | `DATETIME` / `DATETIME2(0)` | No | — | `current_timestamp()` | Fecha y hora de alta, preservada en las actualizaciones. |
| `modificado_por` | `INT(11)` / `INT` | Sí | FK `fk_aud_m_turnos` → `usuarios.ID_Usuario` | `NULL` | Identificador del usuario que realizó la última modificación registrada. |
| `fecha_modificacion` | `DATETIME` / `DATETIME2(0)` | Sí | — | `NULL` | Fecha y hora de actualización fijada por el trigger. |
| `estatus` | `TINYINT(1)` / `BIT` | No | — | `1` | Vigencia de la fila. 1 indica activo y 0 indica baja lógica. |
| `borrado_por` | `INT(11)` / `INT` | Sí | FK `fk_turnos_borrado_por` → `usuarios.ID_Usuario` | `NULL` | Identificador del usuario que dio de baja la fila. Se limpia al reactivarla. |
| `fecha_borrado` | `DATETIME` / `DATETIME2(0)` | Sí | — | `NULL` | Fecha de baja lógica. El trigger la completa si falta y la limpia al reactivar. |

#### `empleados`

Personal de la empresa que puede recibir asignaciones técnicas.

| Columna | Tipo de dato | Nulo | Llave | Valor por defecto (MariaDB) | Descripción |
| --- | --- | --- | --- | --- | --- |
| `ID_Empleado` | `INT(11) AUTO_INCREMENT` / `INT IDENTITY(1,1)` | No | PK | Sin DEFAULT | Identificador del empleado. Generación automática. |
| `Nombres` | `VARCHAR(100)` / `NVARCHAR(100)` | Sí | — | `NULL` | Nombres del empleado. |
| `App` | `VARCHAR(100)` / `NVARCHAR(100)` | Sí | — | `NULL` | Apellido paterno. |
| `Apm` | `VARCHAR(100)` / `NVARCHAR(100)` | Sí | — | `NULL` | Apellido materno. |
| `RFC` | `VARCHAR(20)` / `NVARCHAR(20)` | Sí | — | `NULL` | Registro Federal de Contribuyentes del empleado. |
| `CURP` | `VARCHAR(20)` / `NVARCHAR(20)` | Sí | — | `NULL` | Clave Única de Registro de Población. |
| `NSS` | `VARCHAR(20)` / `NVARCHAR(20)` | Sí | — | `NULL` | Número de Seguridad Social. |
| `ID_Puesto` | `INT(11)` / `INT` | Sí | FK `empleados_ibfk_1` → `puestos.ID_Puesto` | `NULL` | Puesto asignado. |
| `ID_Turno` | `INT(11)` / `INT` | Sí | FK `empleados_ibfk_2` → `turnos.ID_Turno` | `NULL` | Turno asignado. |
| `ID_EstatusEntidad` | `INT(11)` / `INT` | Sí | FK `fk_empleados_estatus` → `estatus_entidad.ID_EstatusEntidad` | `NULL` | Estado de habilitación del empleado. El selector de técnicos exige el estado activo. |
| `Fecha_Ingreso` | `DATE` / `DATE` | Sí | — | `NULL` | Fecha de ingreso. |
| `creado_por` | `INT(11)` / `INT` | No | FK `fk_aud_c_empleados` → `usuarios.ID_Usuario` | `1` | Identificador del autor del alta, protegido por el disparador de auditoría. |
| `fecha_creacion` | `DATETIME` / `DATETIME2(0)` | No | — | `current_timestamp()` | Fecha y hora de alta, preservada en las actualizaciones. |
| `modificado_por` | `INT(11)` / `INT` | Sí | FK `fk_aud_m_empleados` → `usuarios.ID_Usuario` | `NULL` | Identificador del usuario que realizó la última modificación registrada. |
| `fecha_modificacion` | `DATETIME` / `DATETIME2(0)` | Sí | — | `NULL` | Fecha y hora de actualización fijada por el trigger. |
| `estatus` | `TINYINT(1)` / `BIT` | No | — | `1` | Vigencia de la fila. 1 indica activo y 0 indica baja lógica. |
| `borrado_por` | `INT(11)` / `INT` | Sí | FK `fk_empleados_borrado_por` → `usuarios.ID_Usuario` | `NULL` | Identificador del usuario que dio de baja la fila. Se limpia al reactivarla. |
| `fecha_borrado` | `DATETIME` / `DATETIME2(0)` | Sí | — | `NULL` | Fecha de baja lógica. El trigger la completa si falta y la limpia al reactivar. |

### 3.4.7 Catálogos geográficos

#### `paises`

Raíz de la jerarquía geográfica, con código ISO como atributo.

| Columna | Tipo de dato | Nulo | Llave | Valor por defecto (MariaDB) | Descripción |
| --- | --- | --- | --- | --- | --- |
| `ID_Pais` | `INT(11)` / `INT` | No | PK | Sin DEFAULT | Identificador del país. |
| `Nombre_Pais` | `VARCHAR(100)` / `NVARCHAR(100)` | Sí | — | `NULL` | Nombre del país. |
| `Codigo_ISO` | `VARCHAR(10)` / `NVARCHAR(10)` | Sí | — | `NULL` | Código ISO almacenado como texto. El esquema no impone formato ni unicidad. |
| `creado_por` | `INT(11)` / `INT` | No | FK `fk_aud_c_paises` → `usuarios.ID_Usuario` | `1` | Identificador del autor del alta, protegido por el disparador de auditoría. |
| `fecha_creacion` | `DATETIME` / `DATETIME2(0)` | No | — | `current_timestamp()` | Fecha y hora de alta, preservada en las actualizaciones. |
| `modificado_por` | `INT(11)` / `INT` | Sí | FK `fk_aud_m_paises` → `usuarios.ID_Usuario` | `NULL` | Identificador del usuario que realizó la última modificación registrada. |
| `fecha_modificacion` | `DATETIME` / `DATETIME2(0)` | Sí | — | `NULL` | Fecha y hora de actualización fijada por el trigger. |
| `estatus` | `TINYINT(1)` / `BIT` | No | — | `1` | Vigencia de la fila. 1 indica activo y 0 indica baja lógica. |
| `borrado_por` | `INT(11)` / `INT` | Sí | FK `fk_paises_borrado_por` → `usuarios.ID_Usuario` | `NULL` | Identificador del usuario que dio de baja la fila. Se limpia al reactivarla. |
| `fecha_borrado` | `DATETIME` / `DATETIME2(0)` | Sí | — | `NULL` | Fecha de baja lógica. El trigger la completa si falta y la limpia al reactivar. |

#### `estados`

Divisiones geográficas que pertenecen a un país.

| Columna | Tipo de dato | Nulo | Llave | Valor por defecto (MariaDB) | Descripción |
| --- | --- | --- | --- | --- | --- |
| `ID_Estado` | `INT(11)` / `INT` | No | PK | Sin DEFAULT | Identificador del estado. |
| `ID_Pais` | `INT(11)` / `INT` | Sí | FK `estados_ibfk_1` → `paises.ID_Pais` | `NULL` | País al que pertenece. |
| `Nombre_Estado` | `VARCHAR(100)` / `NVARCHAR(100)` | Sí | — | `NULL` | Nombre del estado. |
| `creado_por` | `INT(11)` / `INT` | No | FK `fk_aud_c_estados` → `usuarios.ID_Usuario` | `1` | Identificador del autor del alta, protegido por el disparador de auditoría. |
| `fecha_creacion` | `DATETIME` / `DATETIME2(0)` | No | — | `current_timestamp()` | Fecha y hora de alta, preservada en las actualizaciones. |
| `modificado_por` | `INT(11)` / `INT` | Sí | FK `fk_aud_m_estados` → `usuarios.ID_Usuario` | `NULL` | Identificador del usuario que realizó la última modificación registrada. |
| `fecha_modificacion` | `DATETIME` / `DATETIME2(0)` | Sí | — | `NULL` | Fecha y hora de actualización fijada por el trigger. |
| `estatus` | `TINYINT(1)` / `BIT` | No | — | `1` | Vigencia de la fila. 1 indica activo y 0 indica baja lógica. |
| `borrado_por` | `INT(11)` / `INT` | Sí | FK `fk_estados_borrado_por` → `usuarios.ID_Usuario` | `NULL` | Identificador del usuario que dio de baja la fila. Se limpia al reactivarla. |
| `fecha_borrado` | `DATETIME` / `DATETIME2(0)` | Sí | — | `NULL` | Fecha de baja lógica. El trigger la completa si falta y la limpia al reactivar. |

#### `municipios`

Unidades geográficas que pertenecen a un estado.

| Columna | Tipo de dato | Nulo | Llave | Valor por defecto (MariaDB) | Descripción |
| --- | --- | --- | --- | --- | --- |
| `ID_Municipio` | `INT(11)` / `INT` | No | PK | Sin DEFAULT | Identificador del municipio. |
| `ID_Estado` | `INT(11)` / `INT` | Sí | FK `municipios_ibfk_1` → `estados.ID_Estado` | `NULL` | Estado al que pertenece. |
| `Nombre_municipio` | `VARCHAR(100)` / `NVARCHAR(100)` | Sí | — | `NULL` | Nombre del municipio. |
| `creado_por` | `INT(11)` / `INT` | No | FK `fk_aud_c_municipios` → `usuarios.ID_Usuario` | `1` | Identificador del autor del alta, protegido por el disparador de auditoría. |
| `fecha_creacion` | `DATETIME` / `DATETIME2(0)` | No | — | `current_timestamp()` | Fecha y hora de alta, preservada en las actualizaciones. |
| `modificado_por` | `INT(11)` / `INT` | Sí | FK `fk_aud_m_municipios` → `usuarios.ID_Usuario` | `NULL` | Identificador del usuario que realizó la última modificación registrada. |
| `fecha_modificacion` | `DATETIME` / `DATETIME2(0)` | Sí | — | `NULL` | Fecha y hora de actualización fijada por el trigger. |
| `estatus` | `TINYINT(1)` / `BIT` | No | — | `1` | Vigencia de la fila. 1 indica activo y 0 indica baja lógica. |
| `borrado_por` | `INT(11)` / `INT` | Sí | FK `fk_municipios_borrado_por` → `usuarios.ID_Usuario` | `NULL` | Identificador del usuario que dio de baja la fila. Se limpia al reactivarla. |
| `fecha_borrado` | `DATETIME` / `DATETIME2(0)` | Sí | — | `NULL` | Fecha de baja lógica. El trigger la completa si falta y la limpia al reactivar. |

#### `colonias`

Asentamientos, registrados dentro de la jerarquía geográfica. El código postal se guarda en la misma fila.

| Columna | Tipo de dato | Nulo | Llave | Valor por defecto (MariaDB) | Descripción |
| --- | --- | --- | --- | --- | --- |
| `ID_Colonia` | `INT(11)` / `INT` | No | PK | Sin DEFAULT | Identificador de la colonia. |
| `ID_Municipio` | `INT(11)` / `INT` | Sí | FK `colonias_ibfk_1` → `municipios.ID_Municipio` | `NULL` | Municipio al que pertenece. |
| `Nombre_Colonia` | `VARCHAR(100)` / `NVARCHAR(100)` | Sí | — | `NULL` | Nombre del asentamiento. |
| `Codigo_Postal` | `VARCHAR(10)` / `NVARCHAR(10)` | Sí | — | `NULL` | Código postal como texto para conservar ceros iniciales. No tiene restricción UQ. |
| `creado_por` | `INT(11)` / `INT` | No | FK `fk_aud_c_colonias` → `usuarios.ID_Usuario` | `1` | Identificador del autor del alta, protegido por el disparador de auditoría. |
| `fecha_creacion` | `DATETIME` / `DATETIME2(0)` | No | — | `current_timestamp()` | Fecha y hora de alta, preservada en las actualizaciones. |
| `modificado_por` | `INT(11)` / `INT` | Sí | FK `fk_aud_m_colonias` → `usuarios.ID_Usuario` | `NULL` | Identificador del usuario que realizó la última modificación registrada. |
| `fecha_modificacion` | `DATETIME` / `DATETIME2(0)` | Sí | — | `NULL` | Fecha y hora de actualización fijada por el trigger. |
| `estatus` | `TINYINT(1)` / `BIT` | No | — | `1` | Vigencia de la fila. 1 indica activo y 0 indica baja lógica. |
| `borrado_por` | `INT(11)` / `INT` | Sí | FK `fk_colonias_borrado_por` → `usuarios.ID_Usuario` | `NULL` | Identificador del usuario que dio de baja la fila. Se limpia al reactivarla. |
| `fecha_borrado` | `DATETIME` / `DATETIME2(0)` | Sí | — | `NULL` | Fecha de baja lógica. El trigger la completa si falta y la limpia al reactivar. |

## 3.5 Auditoría integral y baja lógica

| Columna común | Definición en MariaDB | Función |
| --- | --- | --- |
| `creado_por` | `INT(11) NOT NULL DEFAULT 1`, FK a `usuarios(ID_Usuario)` | Identifica al autor del alta. |
| `fecha_creacion` | `DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP()` | Conserva el instante de creación. |
| `modificado_por` | `INT(11) NULL DEFAULT NULL`, FK a `usuarios(ID_Usuario)` | Identifica al autor de la actualización cuando se suministra. |
| `fecha_modificacion` | `DATETIME NULL DEFAULT NULL` | El trigger fija la hora de cada actualización. |
| `estatus` | `TINYINT(1) NOT NULL DEFAULT 1` | `1` es activo y `0` es eliminado lógicamente. |
| `borrado_por` | `INT(11) NULL DEFAULT NULL`, FK a `usuarios(ID_Usuario)` | La aplicación registra el usuario de la sesión que solicita la baja. |
| `fecha_borrado` | `DATETIME NULL DEFAULT NULL` | Fecha y hora de la baja lógica. |

Los **54 triggers `BEFORE UPDATE`** de MariaDB preservan `OLD.creado_por` y `OLD.fecha_creacion`, y fijan `NEW.fecha_modificacion = NOW()`. En la transición `1 → 0`, conservan una fecha proporcionada y usan `NOW()` cuando esta es nula. En la transición `0 → 1`, limpian `borrado_por` y `fecha_borrado`. El disparador no obtiene el autor de PHP. Las acciones de baja envían el ID de sesión en la sentencia preparada.

El objeto real `trg_usuarios_auditoria_bu` tiene una excepción para el autorregistro de clientes. En la primera actualización de una cuenta de rol 2 permite que `creado_por` pase a su propio `ID_Usuario` cuando se enlaza el cliente, la variable `@textilnet_alta_usuario` coincide y el registro de cliente ya tiene esa autoría. La excepción requiere que la cuenta antes tuviera `ID_Cliente` y `fecha_modificacion` nulos y preserva `fecha_creacion`. `registro.php` limpia la variable de conexión antes de confirmar.

Las bajas de productos, vínculos de compatibilidad e inventario asociado comparten una transacción. La eliminación de una relación en el formulario la deja inactiva y volver a seleccionarla reactiva su misma PK. Los listados operativos aplican `alias.estatus = 1`. En relaciones opcionales la condición se coloca en `ON` para conservar las filas padre. Los historiales conservan partidas y folios. La revisión del código PHP encontró **0 sentencias `DELETE FROM`**, por lo que este resultado se refiere a la aplicación.

## 3.6 Sincronización heterogénea

`sincronizar_sqlserver.php` lee un corte consistente de InnoDB y delega la traducción a `includes/exportar_tsql.php`. Primero genera tablas, PK, índices únicos y restricciones de dominio. Después carga las filas de forma explícita, incluidas las inactivas, usando `IDENTITY_INSERT` cuando corresponde. Agrega FK con `WITH CHECK` después de cargar los datos, incluidos los casos de autorreferencia. Al final crea los **54 triggers `AFTER UPDATE`** traducidos para operar sobre conjuntos mediante `inserted` y `deleted`.

La réplica usa `BIT` para `estatus`, `INT` para los autores y `DATETIME2(0)` para los instantes. El exportador exige valores 0 o 1 para el indicador y conserva los nulos permitidos. La réplica conserva las 230 FK con sus columnas y referencias. En MariaDB, las 108 FK de `creado_por` y `modificado_por` usan `ON UPDATE CASCADE`. La traducción usa `NO ACTION` en SQL Server para evitar rutas de cascada múltiples. Las 54 FK de `borrado_por` traducen `RESTRICT` a `NO ACTION`. La copia se actualiza por lotes hacia un destino vacío, validado por nombre. La paridad observada en el corte puede variar con nuevas escrituras en MariaDB hasta la siguiente carga.
