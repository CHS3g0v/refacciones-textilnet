# Capítulo I. Requisitos y casos de uso de Refacciones TextilNet

## 1.1 Descripción general y alcance

Refacciones TextilNet integra en una interfaz web la consulta de piezas para maquinaria industrial, la venta a clientes, el abastecimiento y la atención de equipos ópticos. El visitante consulta el catálogo y busca por referencia o nombre. El cliente administra su perfil, domicilios, carrito, pedidos y equipos elegibles. El administrador mantiene el catálogo y el inventario, gestiona compras y órdenes de servicio, y consulta pedidos, empleados y auditoría.

| Actor | Identificación | Interacciones principales |
| --- | --- | --- |
| Visitante | Navegador sin sesión autenticada. | Consulta catálogo, ficha y compatibilidades. Puede registrar una cuenta o iniciar sesión. El intento de usar el carrito lo redirige al registro. |
| Cliente | Cuenta activa de `usuarios` con `ID_Rol = 2` y perfil activo de `clientes`. | Administra domicilios y datos fiscales, agrega artículos al carrito, compra y consulta sus folios, equipos y órdenes. |
| Administrador | Cuenta activa de `usuarios` con `ID_Rol = 1`. | Gestiona productos, compatibilidad, inventario, compras, empleados y servicio. Consulta pedidos y auditoría. Elige el motor de las lecturas portables del panel. |
| Operador de despliegue | Usuario autorizado de la consola y de SQL Server. | Genera y aplica la copia consistente necesaria para utilizar la réplica de lectura. |

El alcance de ventas es un prototipo académico con cobro de demostración, factura interna y folio de seguimiento interno. Un checkout exitoso escribe los documentos de la operación en MariaDB. El registro de esos documentos modela la trazabilidad comercial y es independiente de una pasarela bancaria, de timbrado fiscal o de rastreo externo de paquetería.

## 1.2 Requisitos funcionales

| ID | Actor | Requisito verificable | Implementación |
| --- | --- | --- | --- |
| RF-01 | Visitante | Registrar una cuenta de cliente con nombres, apellido paterno, correo, contraseña y un tipo activo. El apellido materno y el RFC son opcionales. | `registro.php`, `tipos_cliente`, `usuarios`, `clientes` |
| RF-02 | Visitante | Autenticar con contraseña y rol en el servidor. Redirigir al panel o al inicio según el rol. | `login.php`, `roles`, `usuarios` |
| RF-03 | Visitante | Consultar destacados, categorías y coincidencias parciales por SKU o nombre. | `index.php`, `catalogo.php`, `busqueda.php` |
| RF-04 | Visitante | Consultar la referencia, marca y modelos compatibles de una pieza activa. | `detalle_producto.php`, `includes/productos.php` |
| RF-05 | Cliente | Agregar, modificar cantidades y retirar artículos de un carrito en sesión. | `carrito.php`, `acciones_carrito.php` |
| RF-06 | Cliente | Editar sus datos fiscales y administrar domicilios propios usando selectores geográficos en cascada. | `perfil.php`, `direcciones_envio`, `direcciones_facturacion` |
| RF-07 | Cliente | Confirmar un pedido con productos disponibles, dirección de envío propia, paquetería y medio de pago activos. | `checkout.php`, `includes/compra.php` |
| RF-08 | Cliente | Calcular IVA de 16 % con el impuesto del catálogo, emitir factura interna y guardar el pago de demostración y la guía. | `impuestos`, `facturas`, `pagos_cliente`, `guias_envio` |
| RF-09 | Administrador | Crear o editar piezas, seleccionar varios modelos, clasificarlos por tipo y registrar modelos nuevos con marca y tipo. | `panel_admin.php?tab=productos`, `includes/admin_compatibilidad_vista.php`, `includes/admin_operaciones.php` |
| RF-10 | Administrador | Dar de baja una refacción y sus vínculos e inventario activos, conservando las partidas históricas. | `productos`, `compatibilidad_pieza_modelo`, `inventario_fisico` |
| RF-11 | Administrador | Registrar entradas manuales de inventario e identificar el historial por pieza y tipo de movimiento. | `panel_admin.php?tab=inventario`, `historial_movimientos_inventario` |
| RF-12 | Administrador | Consultar bitácora de acceso, autoría de creación y datos de modificación o baja. | `panel_admin.php?tab=auditoria`, `bitacora_acceso` |
| RF-13 | Administrador | Consultar pedidos por folio, estatus o fecha y ver partidas, guías, facturas y pagos. | `panel_admin.php?tab=pedidos&ver=ID` |
| RF-14 | Administrador | Registrar y editar empleados con puesto, turno y estatus. | `panel_admin.php?tab=empleados` |
| RF-15 | Administrador | Emitir órdenes de compra en MXN, USD o EUR, registrar recepciones con rechazos y abonar a proveedores. | `panel_admin.php?tab=compras`, `includes/admin_compras.php` |
| RF-16 | Cliente, Administrador | Asociar automáticamente los equipos ópticos adquiridos y gestionar órdenes, técnicos y consumo de refacciones. | `perfil.php`, `panel_admin.php?tab=servicio`, `includes/servicio.php`, `includes/equipos_adquiridos.php` |
| RF-17 | Administrador, operador | Elegir el motor de lectura de la sesión y preparar la copia completa mediante sincronización por lotes. | `panel_admin.php`, `consulta_portable()`, `sincronizar_sqlserver.php` |

## 1.3 Requisitos no funcionales

| ID | Requisito | Comprobación |
| --- | --- | --- |
| RNF-01 | Guardar contraseñas mediante hash bcrypt y verificar con `password_verify()`. | Verificar funciones de registro y login con una cuenta de demostración. |
| RNF-02 | Proteger sesiones y roles del lado servidor. | Comprobar renovación del ID de sesión y redirección del usuario sin rol autorizado. |
| RNF-03 | Registrar intentos de autenticación y evitar mensajes diferenciados de fallo. | Un intento fallido muestra `Acceso denegado` y queda en bitácora. |
| RNF-04 | Proteger los formularios de escritura del panel, perfil y checkout con tokens CSRF y usar parámetros en consultas con entradas de usuario. | Revisar validación de token, `prepare()`, `execute_query()` o `sqlsrv_query()` con parámetros. |
| RNF-05 | Confirmar toda la operación o revertirla ante un error. | Verificar transacciones InnoDB y bloqueos de inventario al procesar una compra o un consumo de taller. |
| RNF-06 | Conservar integridad, autoría e historial de filas dadas de baja. | Verificar las 230 FK y los siete campos de auditoría en cada una de las 54 tablas. |
| RNF-07 | Mantener la portabilidad de las lecturas delimitadas en el panel. | Cambiar el motor en una sesión administrativa y comparar la consulta de auditoría sobre la réplica sincronizada. |
| RNF-08 | Mantener una interfaz navegable utilizando HTML, CSS y JavaScript. | Revisar navegación por teclado, formularios y vistas en tamaños de pantalla de laptop y móvil. |

## 1.4 Especificación expandida y guía de evidencias

### CU-01 Registro, autenticación y bitácora

| Campo | Especificación |
| --- | --- |
| Actor | Visitante que se registra o inicia sesión como cliente o administrador. |
| Precondiciones | Base operativa accesible, catálogo de tipos activo para el alta y navegador con sesión PHP disponible. |
| Flujo principal | Captura identidad y elige tipo de cliente. PHP crea y enlaza cuenta y perfil en una transacción. El usuario inicia sesión en `login.php`. El servidor valida contraseña, rol y el estado aplicable del cliente, regenera el ID de sesión y registra el intento permitido. |
| Flujos alternos o excepciones | Correo repetido o datos inválidos impiden el alta. Credenciales inválidas o cuenta dada de baja producen `Acceso denegado` y una entrada con `exito = 0`. |
| Postcondiciones | Los nuevos clientes tienen rol 2 y autoría propia. El administrador accede al panel y el cliente vuelve al inicio. |
| Trazabilidad | RF-01, RF-02, RF-12, RNF-01 a RNF-04. `registro.php`, `login.php`, `tipos_cliente`, `usuarios`, `clientes`, `bitacora_acceso`. |

[INSERTAR CAPTURA: formulario de `registro.php` con el selector Tipo de cliente, seguido de `panel_admin.php?tab=auditoria` con un intento permitido y uno denegado. En phpMyAdmin o SSMS mostrar `usuarios.ID_Usuario`, `ID_Rol`, `ID_Cliente`, `creado_por` y `bitacora_acceso.ID_Bitacora`, `ID_Usuario`, `exito`, `fecha_evento`. Omitir hashes, correos e IP de la captura.]

### CU-02 Gestión de productos, compatibilidad y borrado lógico

| Campo | Especificación |
| --- | --- |
| Actor | Administrador. |
| Precondiciones | Sesión administrativa activa, formulario con CSRF y catálogos de tipos y modelos disponibles. |
| Flujo principal | Abre Productos, captura la ficha, filtra por tipo y selecciona modelos. Puede asignar tipo a un modelo que carece de él o registrar uno por marca y nombre. Al editar, vuelve a cargar los vínculos seleccionados. Al elegir Eliminar, la solicitud POST actualiza `estatus = 0`, `borrado_por = ?`, `fecha_borrado = NOW()` y `modificado_por = ?`. |
| Flujos alternos o excepciones | Se rechazan una ficha sin modelo, un tipo inválido o un token incorrecto. Desmarcar un modelo da de baja su vínculo y volverlo a marcar reactiva esa fila. Ante un error se revierte la transacción. |
| Postcondiciones | El producto dado de baja desaparece del catálogo y de la oferta de stock. Su fila, sus movimientos anteriores y sus partidas históricas permanecen consultables. |
| Trazabilidad | RF-03, RF-04, RF-09, RF-10, RF-13, RNF-04 a RNF-06. `panel_admin.php`, `includes/admin_operaciones.php`, `productos`, `tipos_maquinas`, `modelos_maquina`, `compatibilidad_pieza_modelo`. |

[INSERTAR CAPTURA: `panel_admin.php?tab=productos&editar=ID` con el filtro Tipo de Máquina y dos modelos seleccionados, más el listado posterior a dar de baja una pieza de prueba. En phpMyAdmin o SSMS mostrar `productos.ID_Producto`, `sku`, `estatus = 0`, `borrado_por`, `fecha_borrado` y las filas de `compatibilidad_pieza_modelo` e `inventario_fisico` por `ID_Pieza`.]

### CU-03 Compra, impuestos y facturación

| Campo | Especificación |
| --- | --- |
| Actor | Cliente autenticado. |
| Precondiciones | Carrito con piezas activas, un perfil fiscal básico, domicilio de envío propio, método de pago y paquetería activos. |
| Flujo principal | Revisa el carrito y selecciona domicilio de envío, paquetería y método de pago. El domicilio fiscal es opcional. PHP aplica el IVA del 16 % y verifica `impuestos.ID_Impuesto = 1`. Al confirmar, bloquea el stock y descuenta existencias, crea pedido y partidas, emite factura interna, enlaza el pago simulado y registra la guía. Para una compra óptica elegible también crea los equipos adquiridos. |
| Flujos alternos o excepciones | Sin domicilio fiscal, la factura interna conserva la dirección nula. Con domicilio fiscal se exige un RFC válido. Un producto dado de baja, un precio cambiado o stock insuficiente impide confirmar la operación. |
| Postcondiciones | Pedido, factura, pago, guía y movimientos quedan confirmados juntos. El comprobante muestra folios internos y el carrito queda vacío. La interfaz utiliza IVA fijo, sin selector de régimen fiscal. |
| Trazabilidad | RF-05 a RF-08, RF-16, RNF-04 a RNF-06. `carrito.php`, `checkout.php`, `includes/compra.php`, `pedidos`, `detalle_pedidos`, `facturas`, `pagos_cliente`, `guias_envio`, `equipos_cliente`. |

[INSERTAR CAPTURA: resumen de `checkout.php` con el IVA de 16 % y `checkout.php?confirmado=1` con los tres folios. En phpMyAdmin o SSMS mostrar el mismo `ID_Pedido` en `pedidos`, `facturas` y `guias_envio`, el `ID_Factura` en `pagos_cliente` y el movimiento de inventario del pedido. Si la pieza fue óptica, incluir el número de serie generado en `equipos_cliente`.]

### CU-04 Compras a proveedores y multimoneda

| Campo | Especificación |
| --- | --- |
| Actor | Administrador. |
| Precondiciones | Proveedor con condición de pago, moneda activa, piezas y almacén activos. USD y EUR requieren tipo de cambio vigente. |
| Flujo principal | Emite una orden con cantidades y precios. El total de la orden conserva la moneda elegida. El sistema calcula la cuenta por pagar en MXN y su vencimiento según la condición de pago. En la recepción captura remisión, almacén, cantidades aceptadas y rechazadas. Registra entradas solo para las aceptadas. Puede abonar la cuenta con un método y una referencia. |
| Flujos alternos o excepciones | La operación rechaza una moneda sin tasa aplicable, un rechazo sin motivo o un abono superior al saldo. Para cada partida la cantidad aceptada más la rechazada debe igualar lo solicitado. Una orden con recepción activa queda excluida de una segunda recepción. |
| Postcondiciones | Se conservan la orden, recepción, partidas, cuenta y abonos. Si el saldo llega a cero, la cuenta se marca pagada. |
| Trazabilidad | RF-11, RF-15, RNF-04 a RNF-06. `panel_admin.php?tab=compras`, `includes/admin_compras.php`, `ordenes_compra`, `tipos_cambio`, `detalle_recepcion`, `motivos_rechazo`, `cuentas_por_pagar`, `pagos_proveedor`. |

[INSERTAR CAPTURA: pestaña Compras y Proveedores con una orden en USD o EUR, recepción con motivo de rechazo y el saldo de la cuenta. En phpMyAdmin o SSMS mostrar `ordenes_compra.ID_Orden`, `ID_Moneda`, `Total_Orden`, el tipo aplicado en `tipos_cambio` y las filas relacionadas de `detalle_recepcion`, `cuentas_por_pagar` y `pagos_proveedor`.]

### CU-05 Servicio técnico para equipos adquiridos

| Campo | Especificación |
| --- | --- |
| Actor | Cliente titular del equipo y administrador. |
| Precondiciones | Equipo adquirido en la tienda, compra activa y no cancelada en la categoría `Lámparas LED y punteros láser`, con modelo KEQIDS asociado y serie de la partida. Personal de taller activo. |
| Flujo principal | El cliente consulta sus equipos y órdenes en el perfil. El administrador abre una orden para un equipo elegible, selecciona un tipo de servicio y asigna un empleado activo de un puesto autorizado del departamento Servicio Técnico. Al consumir refacciones registra cantidad y subtotal, descuenta stock del almacén 1 y anota la salida de servicio en el Kardex. |
| Flujos alternos o excepciones | Un equipo ajeno, una orden cerrada o un empleado fuera del departamento impiden registrar cambios. El consumo exige inventario suficiente. Reasignar un técnico dado de baja reactiva la fila y permite capturar las horas. |
| Postcondiciones | El cliente puede revisar el estatus de sus órdenes y el personal o consumos de las mismas. Los datos de la salida y operación permanecen relacionados con la pieza y el folio correspondiente. |
| Trazabilidad | RF-16, RNF-04 a RNF-07. `perfil.php`, `panel_admin.php?tab=servicio`, `equipos_cliente`, `ordenes_servicio`, `tecnicos_asignados`, `refacciones_usadas_servicio`, `historial_movimientos_inventario`. |

[INSERTAR CAPTURA: `perfil.php` en Mis Equipos y Servicios y `panel_admin.php?tab=servicio` con la misma orden, el técnico asignado y una refacción consumida. En phpMyAdmin o SSMS mostrar la relación por `ID_OrdenServicio` en `tecnicos_asignados` y `refacciones_usadas_servicio`, y la salida por `ID_Pieza` con `ID_TipoMovimiento = 3` en el historial.]

## 1.5 Trazabilidad de interfaces

| Grupo | Rutas principales | Evidencia |
| --- | --- | --- |
| Catálogo público | `index.php`, `catalogo.php`, `busqueda.php`, `detalle_producto.php` | Categorías, SKU, marca y modelos. |
| Acceso | `registro.php`, `login.php`, `panel_admin.php?tab=auditoria` | CU-01. |
| Producto y stock | `panel_admin.php?tab=productos`, `panel_admin.php?tab=inventario` | CU-02. |
| Compra y comprobante | `carrito.php`, `perfil.php`, `checkout.php`, `checkout.php?confirmado=1`, `panel_admin.php?tab=pedidos` | CU-03. |
| Abastecimiento | `panel_admin.php?tab=compras` | CU-04. |
| Servicio y personal | `perfil.php`, `panel_admin.php?tab=servicio`, `panel_admin.php?tab=empleados` | CU-05. |
