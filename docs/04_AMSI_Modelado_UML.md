# Capítulo II. Arquitectura cliente-servidor y modelado

## 2.1 Descripción arquitectónica

El sistema utiliza tres capas lógicas. En el despliegue de práctica, Apache, PHP y los dos motores de datos se ejecutan en el equipo servidor. El navegador puede estar en el mismo equipo mediante `localhost` o en un dispositivo cliente con acceso HTTP al servidor. Las capas describen responsabilidades y conexiones. La práctica local utiliza dos servicios de persistencia en el mismo equipo.

| Capa | Componentes | Responsabilidad |
| --- | --- | --- |
| Cliente | Navegador, HTML5, CSS3 y JavaScript | Presentar formularios, renderizar la navegación y filtrar opciones. El servidor decide los permisos, importes y cambios válidos. |
| Aplicación | Apache de XAMPP e intérprete PHP 8.2 | Gestionar sesiones PHP, autenticación bcrypt, autorización por rol, CSRF, validaciones y transacciones. Las rutas consumen módulos de `includes/`. |
| Datos | MariaDB con `mysqli` y SQL Server Express con `sqlsrv` | MariaDB conserva la operación y las escrituras. SQL Server aloja una réplica por lotes para las lecturas portables. |

## 2.2 Diagrama general de casos de uso

```mermaid
flowchart LR
    V["Visitante"]
    C["Cliente · rol 2"]
    A["Administrador · rol 1"]
    O["Operador de despliegue"]
    subgraph Sistema["Refacciones TextilNet"]
        U1(["CU-01 · Registro, autenticación y bitácora"])
        U2(["CU-02 · Productos, compatibilidad y baja"])
        U3(["CU-03 · Compra, IVA y factura interna"])
        U4(["CU-04 · Compras a proveedores"])
        U5(["CU-05 · Servicio técnico"])
        L(["RF-17 · Conmutar motor de lectura"])
        S(["RF-17 · Sincronizar réplica"])
    end
    V --> U1
    C --> U1
    A --> U1
    A --> U2
    C --> U3
    A --> U4
    C --> U5
    A --> U5
    A --> L
    O --> S
```

## 2.3 Diagramas de secuencia

### 2.3.1 Registro, acceso y bitácora

```mermaid
sequenceDiagram
    actor U as Visitante
    participant R as registro.php
    participant L as login.php
    participant M as MariaDB
    U->>R: Capturar nombre, correo, clave y tipo
    R->>M: Crear usuario y cliente en una transacción
    M-->>R: IDs vinculados y autoría del cliente
    U->>L: Enviar correo y clave
    L->>M: Consultar usuario y rol activos
    alt Contraseña válida y perfil habilitado
        L->>L: Regenerar el ID de sesión
        L->>M: Registrar acceso permitido
        L-->>U: Redirigir según el rol
    else Acceso inválido
        L->>M: Registrar acceso denegado
        L-->>U: Mostrar Acceso denegado
    end
```

### 2.3.2 Productos y baja lógica

```mermaid
sequenceDiagram
    actor A as Administrador
    participant P as panel_admin.php
    participant C as admin_operaciones.php
    participant M as MariaDB
    A->>P: Seleccionar ficha, tipo y modelos
    P->>C: Validar sesión y token CSRF
    C->>M: Iniciar transacción
    alt Alta o edición
        C->>M: Verificar ficha y sincronizar compatibilidades
        C->>M: Clasificar o crear modelo si procede
    else Baja de producto
        C->>M: Actualizar producto, vínculos y existencias activas
        M->>M: Aplicar auditoría BEFORE UPDATE
    end
    M-->>C: Confirmar o revertir toda la transacción
    C-->>A: Actualizar el listado
```

### 2.3.3 Checkout y auditoría de inventario

```mermaid
sequenceDiagram
    actor C as Cliente
    participant P as checkout.php
    participant N as compra.php
    participant M as MariaDB
    C->>P: Elegir envío, medio de pago y domicilio fiscal opcional
    P->>N: Validar CSRF, identidad, opciones y resumen
    N->>M: Verificar IVA y bloquear existencias
    alt Stock y datos válidos
        N->>M: Insertar pedido, partidas y equipos elegibles
        N->>M: Insertar factura interna, guía y pago simulado
        N->>M: Descontar stock y registrar salida
        M->>M: Actualizar auditoría de inventario
        N->>M: Confirmar transacción
        P-->>C: Mostrar comprobante y vaciar carrito
    else El pedido no se puede confirmar
        N->>M: Revertir transacción
        P-->>C: Mostrar el motivo
    end
```

### 2.3.4 Abastecimiento y servicio técnico

```mermaid
sequenceDiagram
    actor A as Administrador
    participant P as panel_admin.php
    participant C as admin_compras.php
    participant S as servicio.php
    participant M as MariaDB
    alt Abastecimiento
        A->>P: Emitir orden de proveedor
        P->>C: Validar partidas, proveedor y moneda
        C->>M: Registrar orden y cuenta por pagar
        A->>P: Registrar remisión y recepción
        P->>C: Validar aceptadas, rechazadas y motivo
        C->>M: Confirmar la recepción y las entradas de stock
    else Servicio técnico
        A->>P: Seleccionar equipo adquirido y técnico
        P->>S: Verificar elegibilidad y personal del departamento
        S->>M: Registrar orden y asignación
        A->>P: Registrar consumo
        P->>S: Validar stock y estado de orden
        S->>M: Confirmar consumo y salida de inventario
    end
```

### 2.3.5 Conmutación de lecturas

```mermaid
sequenceDiagram
    actor A as Administrador
    participant P as panel_admin.php
    participant K as config/conexion.php
    participant M as MariaDB
    participant S as SQLEXPRESS
    A->>P: Cambiar motor de lectura
    P->>P: Validar token CSRF en PHP
    P->>M: Verificar administrador activo
    P->>K: Solicitar conexión SQL Server
    K->>S: Probar conexión y verificar campos de baja
    alt Copia accesible y compatible
        P->>P: Guardar sqlsrv en la sesión y redirigir
        P->>K: Ejecutar consulta_portable
        K->>S: Leer datos de la réplica
    else Fallo de conexión o de esquema
        P->>P: Conservar mysql y mostrar aviso
        K->>M: Ejecutar las lecturas portables
    end
```

## 2.4 Modelo lógico de seguridad y auditoría

El diagrama representa entidades y responsabilidades lógicas. El código PHP ejecuta la autorización usando sesión y el identificador de rol. Las clases del diagrama sirven para describir el modelo y las relaciones de negocio.

```mermaid
classDiagram
    class Rol {
        +ID_Rol
        +rol
    }
    class Usuario {
        +ID_Usuario
        +ID_Rol
        +ID_Cliente
        +password
    }
    class BitacoraAcceso {
        +ID_Bitacora
        +ID_Usuario
        +exito
        +fecha_evento
    }
    class AuditoriaPorFila {
        +creado_por
        +fecha_creacion
        +modificado_por
        +fecha_modificacion
        +estatus
        +borrado_por
        +fecha_borrado
    }
    Rol "1" --> "0..*" Usuario
    Usuario "0..1" --> "0..*" BitacoraAcceso
    AuditoriaPorFila "0..*" --> "1" Usuario : creado por
    AuditoriaPorFila "0..*" --> "0..1" Usuario : modificado o borrado por
```

## 2.5 Componentes y paquetes

```mermaid
flowchart LR
    Navegador["Navegador web"]
    subgraph Presentacion["Presentación"]
        Vistas["index.php · checkout.php · perfil.php · panel_admin.php"]
        Assets["assets/css · JavaScript de selectores"]
    end
    subgraph Logica["Lógica de negocio · includes/"]
        C["compra.php · admin_compras.php"]
        D["admin_operaciones.php · servicio.php"]
    end
    subgraph Acceso["Acceso a datos y configuración"]
        K["config/conexion.php · consulta_portable"]
        E["sincronizar_sqlserver.php · exportar_tsql.php"]
    end
    M[("MariaDB")]
    S[("SQL Server Express")]
    Navegador --> Vistas
    Vistas --> Assets
    Vistas --> C
    Vistas --> D
    C --> K
    D --> K
    K --> M
    K --> S
    E --> M
    E --> S
```

## 2.6 Diagrama de despliegue cliente-servidor

```mermaid
flowchart LR
    subgraph Cliente["1 · Capa cliente"]
        NB["Navegador web<br/>HTML5 · CSS3 · JavaScript<br/>Cliente y administrador"]
    end
    subgraph Equipo["Equipo servidor"]
        subgraph App["2 · Servidor de aplicación"]
            A["Apache · XAMPP"]
            P["PHP 8.2<br/>Sesiones · CSRF · lógica transaccional"]
            CLI["PHP CLI<br/>sincronizar_sqlserver.php"]
            A --> P
        end
        subgraph Data["3 · Capa de datos dual"]
            M[("MariaDB<br/>refacciones_textilnet")]
            S[("SQL Server Express<br/>RefaccionesTextilNet")]
        end
        P -->|"mysqli · operación transaccional"| M
        P -->|"sqlsrv · lecturas portables"| S
        CLI -->|"Corte consistente de solo lectura"| M
        CLI -->|"T-SQL · importación por lotes"| S
    end
    NB -->|"HTTP sobre IPv4"| A
```

Apache atiende las solicitudes HTTP y entrega a PHP la ejecución del flujo. Los controladores de base de datos se utilizan en el servidor. En la instalación local, MariaDB escucha en el puerto 3306 y SQL Server se identifica por la instancia `localhost\SQLEXPRESS`. El puerto TCP de una instancia SQL Server con nombre depende de su configuración. phpMyAdmin y SSMS son interfaces externas para administración y evidencias. El sistema se ejecuta a través de Apache, PHP y los servicios de persistencia.

## 2.7 Guía de evidencias de despliegue y conmutación

La sección 1.4 define la captura de la pantalla y la consulta de datos para cada caso de uso. Las capturas existentes de la entrega Word corresponden a la etapa anterior. Para el corte actual se debe utilizar la misma cuenta de demostración y relacionar las evidencias por folio, SKU o clave. Se recomienda omitir credenciales, hashes y domicilios completos.

[INSERTAR CAPTURA: en `panel_admin.php?tab=auditoria`, mostrar la consulta con MariaDB seleccionado y volver a capturar la misma sección con SQL Server seleccionado. En SSMS mostrar el nombre de la base y el conteo de las 54 tablas.]

## 2.8 Hot Swap y paridad

1. El administrador abre el panel y elige **MariaDB (MySQL)** o **SQL Server**. El formulario envía un POST con `accion=cambiar_motor` y token CSRF.
2. PHP verifica la sesión y la cuenta administrativa activa. Antes de seleccionar SQL Server comprueba el controlador, la conexión y los 162 campos de baja esperados. Si la prueba falla, conserva MariaDB y muestra el aviso de sincronización o conexión.
3. Si la prueba es válida, se guarda `$_SESSION['motor_activo']` y el panel redirige a la misma pestaña. `config/conexion.php` da prioridad a la selección válida de sesión, seguida de `TEXTILNET_MOTOR` y del valor por defecto `mysql`.
4. El cambio afecta las llamadas a `consulta_portable()` en auditoría y en las lecturas portables de técnicos y consumos. Las consultas escritas directamente para `mysqli` siguen leyendo MariaDB, y todas las escrituras de negocio permanecen en MariaDB. Cambiar el selector no reinicia servicios.
5. La paridad se obtiene preparando y cargando un corte consistente por lotes con `sincronizar_sqlserver.php`. El selector cambia a la última copia disponible y no inicia una transferencia. Tras nuevas escrituras, la paridad depende de una nueva carga en un destino vacío.

El **8 de diciembre de 2026** se cotejaron ambas bases por clave primaria y valores. Coincidieron **768 filas en 54 tablas**, incluidos dos registros dados de baja. Los motores coincidieron en 612 columnas, 230 FK y 54 triggers de auditoría. Para el procedimiento de instalación y sincronización por lotes, véase [el manual de FBD](02_FBD_Algebra_Relacional_MultiSGBD.md).
