-- phpMyAdmin SQL Dump
-- version 5.2.1
-- https://www.phpmyadmin.net/
--
-- Servidor: 127.0.0.1
-- Tiempo de generación: 10-12-2026 a las 23:13:54
-- Versión del servidor: 10.4.32-MariaDB
-- Versión de PHP: 8.2.12

SET SQL_MODE = "NO_AUTO_VALUE_ON_ZERO";
START TRANSACTION;
SET time_zone = "+00:00";


/*!40101 SET @OLD_CHARACTER_SET_CLIENT=@@CHARACTER_SET_CLIENT */;
/*!40101 SET @OLD_CHARACTER_SET_RESULTS=@@CHARACTER_SET_RESULTS */;
/*!40101 SET @OLD_COLLATION_CONNECTION=@@COLLATION_CONNECTION */;
/*!40101 SET NAMES utf8mb4 */;

--
-- Base de datos: `refacciones_textilnet`
--

DELIMITER $$
--
-- Procedimientos
--
CREATE DEFINER=`root`@`localhost` PROCEDURE `sp_actualizar_triggers_borrado` ()   BEGIN
    DECLARE v_tabla VARCHAR(128);
    DECLARE v_old_trigger VARCHAR(128);
    DECLARE v_old_stmt LONGTEXT;
    DECLARE done INT DEFAULT FALSE;

    DECLARE cur_tablas CURSOR FOR
        SELECT TABLE_NAME
        FROM INFORMATION_SCHEMA.TABLES
        WHERE TABLE_SCHEMA = 'refacciones_textilnet'
          AND TABLE_TYPE = 'BASE TABLE';

    DECLARE CONTINUE HANDLER FOR NOT FOUND SET done = TRUE;

    OPEN cur_tablas;

    bucle_tablas: LOOP
        FETCH cur_tablas INTO v_tabla;
        IF done THEN
            LEAVE bucle_tablas;
        END IF;

        SET v_old_trigger = NULL;
        SET v_old_stmt = NULL;

        -- Recuperar trigger BEFORE UPDATE existente si lo hay
        SELECT TRIGGER_NAME, ACTION_STATEMENT
        INTO v_old_trigger, v_old_stmt
        FROM INFORMATION_SCHEMA.TRIGGERS
        WHERE EVENT_OBJECT_SCHEMA = 'refacciones_textilnet'
          AND EVENT_OBJECT_TABLE = v_tabla
          AND EVENT_MANIPULATION = 'UPDATE'
          AND ACTION_TIMING = 'BEFORE'
        LIMIT 1;

        IF v_old_trigger IS NOT NULL THEN
            SET @sql_drop = CONCAT('DROP TRIGGER IF EXISTS `', v_old_trigger, '`');
            PREPARE stmt_drop FROM @sql_drop;
            EXECUTE stmt_drop;
            DEALLOCATE PREPARE stmt_drop;

            IF RIGHT(TRIM(v_old_stmt), 1) <> ';' THEN
                SET v_old_stmt = CONCAT(v_old_stmt, ';');
            END IF;
        ELSE
            SET v_old_stmt = '';
        END IF;

        SET @trg_name = LEFT(CONCAT('trg_', v_tabla, '_auditoria_bu'), 64);

        SET @sql_create = CONCAT(
            'CREATE TRIGGER `', @trg_name, '` BEFORE UPDATE ON `', v_tabla, '` ',
            'FOR EACH ROW ',
            'BEGIN ',
                'IF NEW.estatus = 0 AND OLD.estatus = 1 THEN ',
                    'SET NEW.fecha_borrado = IFNULL(NEW.fecha_borrado, NOW()); ',
                'ELSEIF NEW.estatus = 1 AND OLD.estatus = 0 THEN ',
                    'SET NEW.borrado_por = NULL; ',
                    'SET NEW.fecha_borrado = NULL; ',
                'END IF; ',
                v_old_stmt,
            ' END'
        );

        PREPARE stmt_create FROM @sql_create;
        EXECUTE stmt_create;
        DEALLOCATE PREPARE stmt_create;

    END LOOP;

    CLOSE cur_tablas;
END$$

DELIMITER ;

-- --------------------------------------------------------

--
-- Estructura de tabla para la tabla `almacenes`
--

CREATE TABLE `almacenes` (
  `ID_Almacen` int(11) NOT NULL,
  `Nombre_Almacen` varchar(100) DEFAULT NULL,
  `ID_Municipio` int(11) DEFAULT NULL,
  `creado_por` int(11) NOT NULL DEFAULT 1,
  `fecha_creacion` datetime NOT NULL DEFAULT current_timestamp(),
  `modificado_por` int(11) DEFAULT NULL,
  `fecha_modificacion` datetime DEFAULT NULL,
  `estatus` tinyint(1) NOT NULL DEFAULT 1,
  `borrado_por` int(11) DEFAULT NULL,
  `fecha_borrado` datetime DEFAULT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

--
-- Volcado de datos para la tabla `almacenes`
--

INSERT INTO `almacenes` (`ID_Almacen`, `Nombre_Almacen`, `ID_Municipio`, `creado_por`, `fecha_creacion`, `modificado_por`, `fecha_modificacion`, `estatus`, `borrado_por`, `fecha_borrado`) VALUES
(1, 'Almacén Central', 26, 1, '2026-12-07 13:15:32', NULL, NULL, 1, NULL, NULL),
(2, 'Almacén Norte', 24, 1, '2026-12-07 13:15:32', NULL, NULL, 1, NULL, NULL),
(3, 'Almacén Sur', 15, 1, '2026-12-07 13:15:32', NULL, NULL, 1, NULL, NULL),
(4, 'Almacén de Refacciones Pesadas', 9, 1, '2026-12-07 13:15:32', NULL, NULL, 1, NULL, NULL),
(5, 'Almacén Sucursal Bajío', 33, 1, '2026-12-07 13:15:32', NULL, NULL, 1, NULL, NULL);

--
-- Disparadores `almacenes`
--
DELIMITER $$
CREATE TRIGGER `trg_almacenes_auditoria_bu` BEFORE UPDATE ON `almacenes` FOR EACH ROW BEGIN IF NEW.estatus = 0 AND OLD.estatus = 1 THEN SET NEW.fecha_borrado = IFNULL(NEW.fecha_borrado, NOW()); ELSEIF NEW.estatus = 1 AND OLD.estatus = 0 THEN SET NEW.borrado_por = NULL; SET NEW.fecha_borrado = NULL; END IF; BEGIN
            SET NEW.creado_por = OLD.creado_por;
            SET NEW.fecha_creacion = OLD.fecha_creacion;
            SET NEW.fecha_modificacion = NOW();
        END; END
$$
DELIMITER ;

-- --------------------------------------------------------

--
-- Estructura de tabla para la tabla `bitacora_acceso`
--

CREATE TABLE `bitacora_acceso` (
  `ID_Bitacora` int(11) NOT NULL,
  `ID_Usuario` int(11) DEFAULT NULL,
  `correo_intento` varchar(150) NOT NULL,
  `exito` tinyint(1) NOT NULL DEFAULT 0,
  `ip_origen` varchar(45) NOT NULL,
  `fecha_evento` datetime NOT NULL DEFAULT current_timestamp(),
  `creado_por` int(11) NOT NULL DEFAULT 1,
  `fecha_creacion` datetime NOT NULL DEFAULT current_timestamp(),
  `modificado_por` int(11) DEFAULT NULL,
  `fecha_modificacion` datetime DEFAULT NULL,
  `estatus` tinyint(1) NOT NULL DEFAULT 1,
  `borrado_por` int(11) DEFAULT NULL,
  `fecha_borrado` datetime DEFAULT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

--
-- Volcado de datos para la tabla `bitacora_acceso`
--

INSERT INTO `bitacora_acceso` (`ID_Bitacora`, `ID_Usuario`, `correo_intento`, `exito`, `ip_origen`, `fecha_evento`, `creado_por`, `fecha_creacion`, `modificado_por`, `fecha_modificacion`, `estatus`, `borrado_por`, `fecha_borrado`) VALUES
(1, 1, 'admin@textilnet.com', 0, '::1', '2026-12-07 21:24:32', 1, '2026-12-07 21:24:32', NULL, NULL, 1, NULL, NULL),
(2, 1, 'admin@textilnet.com', 0, '::1', '2026-12-07 21:24:39', 1, '2026-12-07 21:24:39', NULL, NULL, 1, NULL, NULL),
(3, 1, 'admin@textilnet.com', 0, '::1', '2026-12-07 21:25:10', 1, '2026-12-07 21:25:10', NULL, NULL, 1, NULL, NULL),
(4, 2, 'Alberto24@gmail.com', 1, '::1', '2026-12-07 21:26:34', 2, '2026-12-07 21:26:34', NULL, NULL, 1, NULL, NULL),
(5, 1, 'admin@textilnet.com', 0, '::1', '2026-12-07 21:27:15', 1, '2026-12-07 21:27:15', NULL, NULL, 1, NULL, NULL),
(6, 2, 'Alberto24@gmail.com', 1, '::1', '2026-12-07 21:27:18', 2, '2026-12-07 21:27:18', NULL, NULL, 1, NULL, NULL),
(7, 1, 'admin@textilnet.com', 0, '::1', '2026-12-07 21:27:34', 1, '2026-12-07 21:27:34', NULL, NULL, 1, NULL, NULL),
(8, 1, 'admin@textilnet.com', 0, '::1', '2026-12-07 21:27:43', 1, '2026-12-07 21:27:43', NULL, NULL, 1, NULL, NULL),
(9, 2, 'Alberto24@gmail.com', 1, '::1', '2026-12-07 21:27:44', 2, '2026-12-07 21:27:44', NULL, NULL, 1, NULL, NULL),
(10, 3, 'KetzyMadai24@gmail.com', 1, '::1', '2026-12-07 21:29:36', 3, '2026-12-07 21:29:36', NULL, NULL, 1, NULL, NULL),
(11, 2, 'Alberto24@gmail.com', 1, '::1', '2026-12-07 21:31:30', 2, '2026-12-07 21:31:30', NULL, NULL, 1, NULL, NULL),
(12, 1, 'admin@textilnet.com', 0, '::1', '2026-12-07 21:46:34', 1, '2026-12-07 21:46:34', NULL, NULL, 1, NULL, NULL),
(13, 1, 'admin@textilnet.com', 1, '::1', '2026-12-07 21:47:02', 1, '2026-12-07 21:47:02', NULL, NULL, 1, NULL, NULL),
(14, 2, 'Alberto24@gmail.com', 1, '::1', '2026-12-07 22:00:34', 2, '2026-12-07 22:00:34', NULL, NULL, 1, NULL, NULL),
(15, 1, 'admin@textilnet.com', 1, '::1', '2026-12-07 22:28:08', 1, '2026-12-07 22:28:08', NULL, NULL, 1, NULL, NULL),
(16, 2, 'Alberto24@gmail.com', 1, '::1', '2026-12-07 22:30:18', 2, '2026-12-07 22:30:18', NULL, NULL, 1, NULL, NULL),
(17, 3, 'KetzyMadai24@gmail.com', 1, '::1', '2026-12-07 22:31:03', 3, '2026-12-07 22:31:03', NULL, NULL, 1, NULL, NULL),
(18, 1, 'admin@textilnet.com', 1, '::1', '2026-12-07 22:44:37', 1, '2026-12-07 22:44:37', NULL, NULL, 1, NULL, NULL),
(19, 2, 'Alberto24@gmail.com', 1, '::1', '2026-12-07 23:04:05', 2, '2026-12-07 23:04:05', NULL, NULL, 1, NULL, NULL),
(20, 1, 'admin@textilnet.com', 1, '::1', '2026-12-07 23:05:41', 1, '2026-12-07 23:05:41', NULL, NULL, 1, NULL, NULL),
(21, 2, 'Alberto24@gmail.com', 1, '::1', '2026-12-07 23:44:54', 2, '2026-12-07 23:44:54', NULL, NULL, 1, NULL, NULL),
(22, 1, 'admin@textilnet.com', 1, '::1', '2026-12-07 23:45:18', 1, '2026-12-07 23:45:18', NULL, NULL, 1, NULL, NULL),
(23, 1, 'admin@textilnet.com', 1, '::1', '2026-12-08 10:33:41', 1, '2026-12-08 10:33:41', NULL, NULL, 1, NULL, NULL);

--
-- Disparadores `bitacora_acceso`
--
DELIMITER $$
CREATE TRIGGER `trg_bitacora_acceso_auditoria_bu` BEFORE UPDATE ON `bitacora_acceso` FOR EACH ROW BEGIN IF NEW.estatus = 0 AND OLD.estatus = 1 THEN SET NEW.fecha_borrado = IFNULL(NEW.fecha_borrado, NOW()); ELSEIF NEW.estatus = 1 AND OLD.estatus = 0 THEN SET NEW.borrado_por = NULL; SET NEW.fecha_borrado = NULL; END IF; BEGIN
            SET NEW.creado_por = OLD.creado_por;
            SET NEW.fecha_creacion = OLD.fecha_creacion;
            SET NEW.fecha_modificacion = NOW();
        END; END
$$
DELIMITER ;

-- --------------------------------------------------------

--
-- Estructura de tabla para la tabla `clientes`
--

CREATE TABLE `clientes` (
  `ID_Cliente` int(11) NOT NULL,
  `RazonSocial_o_Nombre` varchar(150) DEFAULT NULL,
  `RFC` varchar(20) DEFAULT NULL,
  `ID_TipoCliente` int(11) DEFAULT NULL,
  `ID_EstatusEntidad` int(11) DEFAULT NULL,
  `Limite_Credito` decimal(12,2) DEFAULT NULL,
  `creado_por` int(11) NOT NULL DEFAULT 1,
  `fecha_creacion` datetime NOT NULL DEFAULT current_timestamp(),
  `modificado_por` int(11) DEFAULT NULL,
  `fecha_modificacion` datetime DEFAULT NULL,
  `estatus` tinyint(1) NOT NULL DEFAULT 1,
  `borrado_por` int(11) DEFAULT NULL,
  `fecha_borrado` datetime DEFAULT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

--
-- Volcado de datos para la tabla `clientes`
--

INSERT INTO `clientes` (`ID_Cliente`, `RazonSocial_o_Nombre`, `RFC`, `ID_TipoCliente`, `ID_EstatusEntidad`, `Limite_Credito`, `creado_por`, `fecha_creacion`, `modificado_por`, `fecha_modificacion`, `estatus`, `borrado_por`, `fecha_borrado`) VALUES
(1, 'Alberto Dominguez Cerrano', NULL, 5, 1, 0.00, 2, '2026-12-07 21:26:27', NULL, NULL, 1, NULL, NULL),
(2, 'Ketzy Madai Castellanos Linares', NULL, 4, 1, 0.00, 3, '2026-12-07 21:29:30', NULL, NULL, 1, NULL, NULL);

--
-- Disparadores `clientes`
--
DELIMITER $$
CREATE TRIGGER `trg_clientes_auditoria_bu` BEFORE UPDATE ON `clientes` FOR EACH ROW BEGIN IF NEW.estatus = 0 AND OLD.estatus = 1 THEN SET NEW.fecha_borrado = IFNULL(NEW.fecha_borrado, NOW()); ELSEIF NEW.estatus = 1 AND OLD.estatus = 0 THEN SET NEW.borrado_por = NULL; SET NEW.fecha_borrado = NULL; END IF; BEGIN
            SET NEW.creado_por = OLD.creado_por;
            SET NEW.fecha_creacion = OLD.fecha_creacion;
            SET NEW.fecha_modificacion = NOW();
        END; END
$$
DELIMITER ;

-- --------------------------------------------------------

--
-- Estructura de tabla para la tabla `colonias`
--

CREATE TABLE `colonias` (
  `ID_Colonia` int(11) NOT NULL,
  `ID_Municipio` int(11) DEFAULT NULL,
  `Nombre_Colonia` varchar(100) DEFAULT NULL,
  `Codigo_Postal` varchar(10) DEFAULT NULL,
  `creado_por` int(11) NOT NULL DEFAULT 1,
  `fecha_creacion` datetime NOT NULL DEFAULT current_timestamp(),
  `modificado_por` int(11) DEFAULT NULL,
  `fecha_modificacion` datetime DEFAULT NULL,
  `estatus` tinyint(1) NOT NULL DEFAULT 1,
  `borrado_por` int(11) DEFAULT NULL,
  `fecha_borrado` datetime DEFAULT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

--
-- Volcado de datos para la tabla `colonias`
--

INSERT INTO `colonias` (`ID_Colonia`, `ID_Municipio`, `Nombre_Colonia`, `Codigo_Postal`, `creado_por`, `fecha_creacion`, `modificado_por`, `fecha_modificacion`, `estatus`, `borrado_por`, `fecha_borrado`) VALUES
(1, 30, 'Zona Industrial Norte', '04332', 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(2, 8, 'Jardines del Norte', '81960', 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(3, 6, 'Zona Industrial Norte', '13389', 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(4, 19, 'Santa Elena', '83863', 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(5, 24, 'Guadalupe', '94026-5423', 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(6, 13, 'Las Flores', '11615-5940', 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(7, 3, 'Mirasol', '81618-4959', 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(8, 19, 'Las Flores', '10341', 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(9, 15, 'Los Pinos', '16475', 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(10, 25, 'Lomas del Sol', '55341', 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(11, 30, 'Nuevo Amanecer', '83276', 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(12, 11, 'Nuevo Amanecer', '83503-0564', 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(13, 23, 'La Fuente', '39537', 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(14, 18, 'Las Flores', '72423-8849', 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(15, 11, 'Zona Industrial Norte', '96532-8710', 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(16, 16, 'Del Valle', '22691', 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(17, 30, 'Jardines del Norte', '69784-8018', 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(18, 18, 'Zona Industrial Norte', '51462-7048', 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(19, 15, 'Valle Verde', '81489', 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(20, 4, 'Mirasol', '25288', 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(21, 3, 'Valle Verde', '95701', 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(22, 26, 'Lomas del Sol', '43039-1171', 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(23, 5, 'La Fuente', '27824', 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(24, 21, 'La Fuente', '38346-5787', 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(25, 32, 'Jardines del Norte', '33150', 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(26, 30, 'San Miguel', '93010', 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(27, 17, 'San Miguel', '10518', 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(28, 16, 'Zona Industrial Norte', '47382', 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(29, 17, 'Guadalupe', '37631-1656', 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(30, 28, 'Guadalupe', '70106-5133', 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL);

--
-- Disparadores `colonias`
--
DELIMITER $$
CREATE TRIGGER `trg_colonias_auditoria_bu` BEFORE UPDATE ON `colonias` FOR EACH ROW BEGIN IF NEW.estatus = 0 AND OLD.estatus = 1 THEN SET NEW.fecha_borrado = IFNULL(NEW.fecha_borrado, NOW()); ELSEIF NEW.estatus = 1 AND OLD.estatus = 0 THEN SET NEW.borrado_por = NULL; SET NEW.fecha_borrado = NULL; END IF; BEGIN
            SET NEW.creado_por = OLD.creado_por;
            SET NEW.fecha_creacion = OLD.fecha_creacion;
            SET NEW.fecha_modificacion = NOW();
        END; END
$$
DELIMITER ;

-- --------------------------------------------------------

--
-- Estructura de tabla para la tabla `compatibilidad_pieza_modelo`
--

CREATE TABLE `compatibilidad_pieza_modelo` (
  `ID_Pieza` int(11) NOT NULL,
  `ID_ModeloMaquina` int(11) NOT NULL,
  `Notas_Compatibilidad` varchar(200) DEFAULT NULL,
  `creado_por` int(11) NOT NULL DEFAULT 1,
  `fecha_creacion` datetime NOT NULL DEFAULT current_timestamp(),
  `modificado_por` int(11) DEFAULT NULL,
  `fecha_modificacion` datetime DEFAULT NULL,
  `estatus` tinyint(1) NOT NULL DEFAULT 1,
  `borrado_por` int(11) DEFAULT NULL,
  `fecha_borrado` datetime DEFAULT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

--
-- Volcado de datos para la tabla `compatibilidad_pieza_modelo`
--

INSERT INTO `compatibilidad_pieza_modelo` (`ID_Pieza`, `ID_ModeloMaquina`, `Notas_Compatibilidad`, `creado_por`, `fecha_creacion`, `modificado_por`, `fecha_modificacion`, `estatus`, `borrado_por`, `fecha_borrado`) VALUES
(1, 4, 'Compatible directo', 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(1, 5, 'Verificar número de serie', 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(2, 6, 'Compatible directo', 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(2, 8, 'Instalación sin modificaciones', 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(3, 1, 'Compatible directo', 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(3, 6, 'Requiere adaptador', 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(4, 9, 'Verificar número de serie', 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(4, 15, 'Instalación sin modificaciones', 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(5, 1, 'Verificar número de serie', 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(5, 4, 'Verificar número de serie', 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(5, 6, 'Compatible desde 2015', 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(6, 9, 'Requiere adaptador', 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(6, 13, 'Verificar número de serie', 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(6, 14, 'Instalación sin modificaciones', 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(7, 6, 'Compatible desde 2015', 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(8, 5, 'Requiere adaptador', 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(8, 7, 'Compatible directo', 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(9, 11, 'Instalación sin modificaciones', 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(9, 13, 'Compatible directo', 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(9, 18, NULL, 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(10, 2, NULL, 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(10, 11, NULL, 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(10, 17, NULL, 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(11, 19, NULL, 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(12, 9, 'Verificar número de serie', 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(13, 13, 'Compatible desde 2015', 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(13, 14, 'Verificar número de serie', 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(14, 10, 'Compatible directo', 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(14, 15, 'Compatible directo', 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(15, 7, 'Verificar número de serie', 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(15, 11, 'Requiere adaptador', 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(16, 4, 'Compatible desde 2015', 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(16, 8, 'Compatible desde 2015', 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(18, 5, 'Instalación sin modificaciones', 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(18, 6, 'Instalación sin modificaciones', 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(19, 6, 'Requiere adaptador', 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(19, 11, 'Verificar número de serie', 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(19, 13, 'Requiere adaptador', 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(20, 4, 'Verificar número de serie', 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(20, 11, 'Compatible directo', 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(21, 16, NULL, 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(29, 26, NULL, 1, '2026-12-08 10:58:05', 1, '2026-12-08 10:58:31', 0, 1, '2026-12-08 10:58:31');

--
-- Disparadores `compatibilidad_pieza_modelo`
--
DELIMITER $$
CREATE TRIGGER `trg_compatibilidad_pieza_modelo_auditoria_bu` BEFORE UPDATE ON `compatibilidad_pieza_modelo` FOR EACH ROW BEGIN IF NEW.estatus = 0 AND OLD.estatus = 1 THEN SET NEW.fecha_borrado = IFNULL(NEW.fecha_borrado, NOW()); ELSEIF NEW.estatus = 1 AND OLD.estatus = 0 THEN SET NEW.borrado_por = NULL; SET NEW.fecha_borrado = NULL; END IF; BEGIN
            SET NEW.creado_por = OLD.creado_por;
            SET NEW.fecha_creacion = OLD.fecha_creacion;
            SET NEW.fecha_modificacion = NOW();
        END; END
$$
DELIMITER ;

-- --------------------------------------------------------

--
-- Estructura de tabla para la tabla `condiciones_pago`
--

CREATE TABLE `condiciones_pago` (
  `ID_Condicion` int(11) NOT NULL,
  `Descripcion` varchar(50) DEFAULT NULL,
  `Dias_Credito` int(11) DEFAULT NULL,
  `creado_por` int(11) NOT NULL DEFAULT 1,
  `fecha_creacion` datetime NOT NULL DEFAULT current_timestamp(),
  `modificado_por` int(11) DEFAULT NULL,
  `fecha_modificacion` datetime DEFAULT NULL,
  `estatus` tinyint(1) NOT NULL DEFAULT 1,
  `borrado_por` int(11) DEFAULT NULL,
  `fecha_borrado` datetime DEFAULT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

--
-- Volcado de datos para la tabla `condiciones_pago`
--

INSERT INTO `condiciones_pago` (`ID_Condicion`, `Descripcion`, `Dias_Credito`, `creado_por`, `fecha_creacion`, `modificado_por`, `fecha_modificacion`, `estatus`, `borrado_por`, `fecha_borrado`) VALUES
(1, 'Contado', 0, 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(2, 'Crédito 15 días', 15, 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(3, 'Crédito 30 días', 30, 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(4, 'Crédito 45 días', 45, 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(5, 'Crédito 60 días', 60, 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL);

--
-- Disparadores `condiciones_pago`
--
DELIMITER $$
CREATE TRIGGER `trg_condiciones_pago_auditoria_bu` BEFORE UPDATE ON `condiciones_pago` FOR EACH ROW BEGIN IF NEW.estatus = 0 AND OLD.estatus = 1 THEN SET NEW.fecha_borrado = IFNULL(NEW.fecha_borrado, NOW()); ELSEIF NEW.estatus = 1 AND OLD.estatus = 0 THEN SET NEW.borrado_por = NULL; SET NEW.fecha_borrado = NULL; END IF; BEGIN
            SET NEW.creado_por = OLD.creado_por;
            SET NEW.fecha_creacion = OLD.fecha_creacion;
            SET NEW.fecha_modificacion = NOW();
        END; END
$$
DELIMITER ;

-- --------------------------------------------------------

--
-- Estructura de tabla para la tabla `cuentas_por_pagar`
--

CREATE TABLE `cuentas_por_pagar` (
  `ID_CuentaPagar` int(11) NOT NULL,
  `ID_Proveedor` int(11) DEFAULT NULL,
  `ID_Orden` int(11) DEFAULT NULL,
  `Monto_Total` decimal(12,2) DEFAULT NULL,
  `Saldo_Pendiente` decimal(12,2) DEFAULT NULL,
  `Fecha_Vencimiento` date DEFAULT NULL,
  `ID_EstatusFinanciero` int(11) DEFAULT NULL,
  `creado_por` int(11) NOT NULL DEFAULT 1,
  `fecha_creacion` datetime NOT NULL DEFAULT current_timestamp(),
  `modificado_por` int(11) DEFAULT NULL,
  `fecha_modificacion` datetime DEFAULT NULL,
  `estatus` tinyint(1) NOT NULL DEFAULT 1,
  `borrado_por` int(11) DEFAULT NULL,
  `fecha_borrado` datetime DEFAULT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

--
-- Volcado de datos para la tabla `cuentas_por_pagar`
--

INSERT INTO `cuentas_por_pagar` (`ID_CuentaPagar`, `ID_Proveedor`, `ID_Orden`, `Monto_Total`, `Saldo_Pendiente`, `Fecha_Vencimiento`, `ID_EstatusFinanciero`, `creado_por`, `fecha_creacion`, `modificado_por`, `fecha_modificacion`, `estatus`, `borrado_por`, `fecha_borrado`) VALUES
(1, 5, 1, 11787.69, 0.00, '2026-07-07', 5, 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(2, 2, 2, 30258.86, 0.00, '2026-11-16', 5, 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(3, 4, 3, 56347.62, 36029.56, '2026-08-31', 6, 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(4, 10, 4, 18654.66, 0.00, '2026-05-12', 5, 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(5, 4, 6, 54012.02, 0.00, '2026-04-23', 5, 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(6, 1, 7, 29684.76, 29684.76, '2026-10-21', 6, 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(7, 2, 8, 7878.26, 0.00, '2026-12-04', 5, 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(8, 11, 9, 25299.45, 0.00, '2026-08-11', 5, 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(9, 5, 10, 93431.99, 93431.99, '2026-11-02', 6, 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(10, 9, 11, 26468.62, 26468.62, '2026-12-24', 4, 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(11, 12, 12, 9750.70, 0.00, '2026-07-17', 5, 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(12, 5, 13, 20942.92, 0.00, '2026-09-20', 5, 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(13, 1, 14, 7577.32, 0.00, '2026-12-04', 5, 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(14, 1, 15, 30677.57, 30677.57, '2026-10-27', 6, 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(15, 7, 16, 33271.48, 33271.48, '2026-10-07', 6, 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(16, 8, 17, 10827.53, 6430.89, '2026-11-26', 4, 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(17, 12, 18, 18045.17, 18045.17, '2026-07-06', 6, 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(18, 3, 19, 16191.26, 0.00, '2026-06-06', 5, 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(19, 9, 20, 23813.02, 0.00, '2026-06-20', 5, 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(20, 6, 21, 7243.23, 0.00, '2026-11-29', 5, 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(21, 11, 22, 63280.67, 0.00, '2026-10-08', 5, 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(22, 1, 23, 30058.86, 0.00, '2026-11-18', 5, 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(23, 7, 25, 37424.55, 21072.15, '2026-11-02', 6, 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL);

--
-- Disparadores `cuentas_por_pagar`
--
DELIMITER $$
CREATE TRIGGER `trg_cuentas_por_pagar_auditoria_bu` BEFORE UPDATE ON `cuentas_por_pagar` FOR EACH ROW BEGIN IF NEW.estatus = 0 AND OLD.estatus = 1 THEN SET NEW.fecha_borrado = IFNULL(NEW.fecha_borrado, NOW()); ELSEIF NEW.estatus = 1 AND OLD.estatus = 0 THEN SET NEW.borrado_por = NULL; SET NEW.fecha_borrado = NULL; END IF; BEGIN
            SET NEW.creado_por = OLD.creado_por;
            SET NEW.fecha_creacion = OLD.fecha_creacion;
            SET NEW.fecha_modificacion = NOW();
        END; END
$$
DELIMITER ;

-- --------------------------------------------------------

--
-- Estructura de tabla para la tabla `departamentos`
--

CREATE TABLE `departamentos` (
  `ID_Departamento` int(11) NOT NULL,
  `Nombre_Departamento` varchar(100) DEFAULT NULL,
  `creado_por` int(11) NOT NULL DEFAULT 1,
  `fecha_creacion` datetime NOT NULL DEFAULT current_timestamp(),
  `modificado_por` int(11) DEFAULT NULL,
  `fecha_modificacion` datetime DEFAULT NULL,
  `estatus` tinyint(1) NOT NULL DEFAULT 1,
  `borrado_por` int(11) DEFAULT NULL,
  `fecha_borrado` datetime DEFAULT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

--
-- Volcado de datos para la tabla `departamentos`
--

INSERT INTO `departamentos` (`ID_Departamento`, `Nombre_Departamento`, `creado_por`, `fecha_creacion`, `modificado_por`, `fecha_modificacion`, `estatus`, `borrado_por`, `fecha_borrado`) VALUES
(1, 'Ventas', 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(2, 'Compras', 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(3, 'Almacén', 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(4, 'Servicio Técnico', 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(5, 'Administración', 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(6, 'Logística', 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(7, 'Contabilidad', 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL);

--
-- Disparadores `departamentos`
--
DELIMITER $$
CREATE TRIGGER `trg_departamentos_auditoria_bu` BEFORE UPDATE ON `departamentos` FOR EACH ROW BEGIN IF NEW.estatus = 0 AND OLD.estatus = 1 THEN SET NEW.fecha_borrado = IFNULL(NEW.fecha_borrado, NOW()); ELSEIF NEW.estatus = 1 AND OLD.estatus = 0 THEN SET NEW.borrado_por = NULL; SET NEW.fecha_borrado = NULL; END IF; BEGIN
            SET NEW.creado_por = OLD.creado_por;
            SET NEW.fecha_creacion = OLD.fecha_creacion;
            SET NEW.fecha_modificacion = NOW();
        END; END
$$
DELIMITER ;

-- --------------------------------------------------------

--
-- Estructura de tabla para la tabla `detalle_orden_compra`
--

CREATE TABLE `detalle_orden_compra` (
  `ID_Orden` int(11) NOT NULL,
  `ID_Pieza` int(11) NOT NULL,
  `Cantidad_Solicitada` int(11) DEFAULT NULL,
  `Precio_Unitario` decimal(10,2) DEFAULT NULL,
  `creado_por` int(11) NOT NULL DEFAULT 1,
  `fecha_creacion` datetime NOT NULL DEFAULT current_timestamp(),
  `modificado_por` int(11) DEFAULT NULL,
  `fecha_modificacion` datetime DEFAULT NULL,
  `estatus` tinyint(1) NOT NULL DEFAULT 1,
  `borrado_por` int(11) DEFAULT NULL,
  `fecha_borrado` datetime DEFAULT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

--
-- Volcado de datos para la tabla `detalle_orden_compra`
--

INSERT INTO `detalle_orden_compra` (`ID_Orden`, `ID_Pieza`, `Cantidad_Solicitada`, `Precio_Unitario`, `creado_por`, `fecha_creacion`, `modificado_por`, `fecha_modificacion`, `estatus`, `borrado_por`, `fecha_borrado`) VALUES
(1, 8, 19, 220.27, 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(1, 10, 32, 237.58, 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(2, 5, 47, 10.49, 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(2, 16, 19, 465.04, 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(2, 19, 21, 996.67, 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(3, 1, 41, 75.86, 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(3, 9, 8, 131.42, 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(3, 13, 54, 58.16, 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(3, 20, 52, 943.18, 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(4, 6, 52, 99.02, 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(4, 9, 56, 97.82, 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(4, 10, 19, 228.75, 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(4, 16, 9, 409.05, 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(5, 3, 7, 30.68, 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(5, 8, 31, 173.17, 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(5, 15, 24, 39.15, 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(5, 20, 49, 875.14, 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(6, 5, 22, 10.61, 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(6, 14, 36, 55.61, 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(6, 18, 46, 574.18, 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(6, 19, 28, 905.87, 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(7, 7, 60, 72.38, 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(7, 18, 42, 603.38, 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(8, 1, 13, 72.81, 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(8, 2, 54, 57.01, 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(8, 6, 38, 74.62, 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(8, 9, 9, 113.07, 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(9, 4, 9, 16.86, 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(9, 13, 9, 61.21, 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(9, 14, 25, 55.46, 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(9, 15, 40, 35.67, 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(9, 16, 44, 495.08, 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(10, 3, 11, 28.71, 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(10, 14, 47, 45.86, 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(10, 18, 40, 689.73, 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(10, 19, 40, 846.93, 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(10, 20, 28, 1053.37, 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(11, 17, 35, 302.42, 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(11, 19, 18, 882.44, 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(12, 1, 26, 63.14, 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(12, 6, 16, 99.00, 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(12, 9, 41, 120.72, 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(12, 10, 9, 175.06, 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(13, 4, 36, 19.77, 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(13, 7, 32, 68.75, 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(13, 12, 24, 33.12, 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(13, 17, 48, 359.09, 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(14, 1, 41, 64.46, 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(14, 3, 12, 25.40, 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(14, 11, 25, 34.99, 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(14, 14, 44, 52.54, 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(14, 15, 45, 32.07, 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(15, 17, 17, 387.46, 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(15, 20, 27, 892.25, 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(16, 5, 27, 12.86, 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(16, 11, 45, 36.92, 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(16, 15, 24, 32.61, 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(16, 19, 9, 1000.18, 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(16, 20, 22, 976.30, 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(17, 2, 33, 60.61, 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(17, 8, 44, 176.32, 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(17, 15, 28, 38.19, 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(18, 3, 49, 29.53, 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(18, 5, 57, 11.06, 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(18, 10, 52, 238.99, 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(18, 11, 47, 38.70, 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(18, 13, 38, 45.30, 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(19, 5, 56, 14.74, 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(19, 13, 49, 58.68, 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(19, 20, 15, 832.70, 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(20, 7, 54, 76.81, 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(20, 12, 38, 38.63, 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(20, 15, 15, 36.96, 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(20, 16, 34, 518.91, 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(21, 1, 37, 63.71, 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(21, 2, 28, 53.95, 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(21, 13, 25, 61.83, 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(21, 14, 29, 63.09, 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(22, 3, 20, 28.46, 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(22, 4, 23, 19.06, 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(22, 15, 45, 33.26, 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(22, 16, 44, 446.10, 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(22, 20, 43, 956.93, 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(23, 6, 34, 72.14, 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(23, 15, 56, 28.60, 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(23, 16, 50, 520.09, 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(24, 6, 10, 94.40, 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(24, 11, 38, 36.38, 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(24, 13, 28, 61.71, 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(24, 16, 10, 459.70, 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(24, 17, 57, 296.96, 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(25, 6, 44, 103.14, 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(25, 12, 55, 46.43, 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(25, 14, 60, 61.45, 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(25, 15, 22, 34.78, 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(25, 20, 33, 784.26, 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL);

--
-- Disparadores `detalle_orden_compra`
--
DELIMITER $$
CREATE TRIGGER `trg_detalle_orden_compra_auditoria_bu` BEFORE UPDATE ON `detalle_orden_compra` FOR EACH ROW BEGIN IF NEW.estatus = 0 AND OLD.estatus = 1 THEN SET NEW.fecha_borrado = IFNULL(NEW.fecha_borrado, NOW()); ELSEIF NEW.estatus = 1 AND OLD.estatus = 0 THEN SET NEW.borrado_por = NULL; SET NEW.fecha_borrado = NULL; END IF; BEGIN
            SET NEW.creado_por = OLD.creado_por;
            SET NEW.fecha_creacion = OLD.fecha_creacion;
            SET NEW.fecha_modificacion = NOW();
        END; END
$$
DELIMITER ;

-- --------------------------------------------------------

--
-- Estructura de tabla para la tabla `detalle_pedidos`
--

CREATE TABLE `detalle_pedidos` (
  `ID_Detalle` int(11) NOT NULL,
  `ID_Pedido` int(11) NOT NULL,
  `ID_Producto` int(11) NOT NULL,
  `cantidad` int(11) NOT NULL,
  `precio_unitario` decimal(10,2) NOT NULL,
  `subtotal` decimal(10,2) NOT NULL,
  `creado_por` int(11) NOT NULL DEFAULT 1,
  `fecha_creacion` datetime NOT NULL DEFAULT current_timestamp(),
  `modificado_por` int(11) DEFAULT NULL,
  `fecha_modificacion` datetime DEFAULT NULL,
  `estatus` tinyint(1) NOT NULL DEFAULT 1,
  `borrado_por` int(11) DEFAULT NULL,
  `fecha_borrado` datetime DEFAULT NULL
) ;

--
-- Volcado de datos para la tabla `detalle_pedidos`
--

INSERT INTO `detalle_pedidos` (`ID_Detalle`, `ID_Pedido`, `ID_Producto`, `cantidad`, `precio_unitario`, `subtotal`, `creado_por`, `fecha_creacion`, `modificado_por`, `fecha_modificacion`, `estatus`, `borrado_por`, `fecha_borrado`) VALUES
(1, 1, 2, 5, 89.00, 445.00, 2, '2026-12-07 22:00:47', NULL, NULL, 1, NULL, NULL),
(2, 2, 18, 4, 999.00, 3996.00, 2, '2026-12-07 22:01:13', NULL, NULL, 1, NULL, NULL);

--
-- Disparadores `detalle_pedidos`
--
DELIMITER $$
CREATE TRIGGER `trg_detalle_pedidos_auditoria_bu` BEFORE UPDATE ON `detalle_pedidos` FOR EACH ROW BEGIN IF NEW.estatus = 0 AND OLD.estatus = 1 THEN SET NEW.fecha_borrado = IFNULL(NEW.fecha_borrado, NOW()); ELSEIF NEW.estatus = 1 AND OLD.estatus = 0 THEN SET NEW.borrado_por = NULL; SET NEW.fecha_borrado = NULL; END IF; BEGIN
            SET NEW.creado_por = OLD.creado_por;
            SET NEW.fecha_creacion = OLD.fecha_creacion;
            SET NEW.fecha_modificacion = NOW();
        END; END
$$
DELIMITER ;

-- --------------------------------------------------------

--
-- Estructura de tabla para la tabla `detalle_recepcion`
--

CREATE TABLE `detalle_recepcion` (
  `ID_Recepcion` int(11) NOT NULL,
  `ID_Pieza` int(11) NOT NULL,
  `Cantidad_Recibida` int(11) DEFAULT NULL,
  `Cantidad_Rechazada` int(11) DEFAULT NULL,
  `ID_MotivoRechazo` int(11) DEFAULT NULL,
  `creado_por` int(11) NOT NULL DEFAULT 1,
  `fecha_creacion` datetime NOT NULL DEFAULT current_timestamp(),
  `modificado_por` int(11) DEFAULT NULL,
  `fecha_modificacion` datetime DEFAULT NULL,
  `estatus` tinyint(1) NOT NULL DEFAULT 1,
  `borrado_por` int(11) DEFAULT NULL,
  `fecha_borrado` datetime DEFAULT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

--
-- Volcado de datos para la tabla `detalle_recepcion`
--

INSERT INTO `detalle_recepcion` (`ID_Recepcion`, `ID_Pieza`, `Cantidad_Recibida`, `Cantidad_Rechazada`, `ID_MotivoRechazo`, `creado_por`, `fecha_creacion`, `modificado_por`, `fecha_modificacion`, `estatus`, `borrado_por`, `fecha_borrado`) VALUES
(1, 8, 19, 0, NULL, 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(1, 10, 32, 0, NULL, 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(2, 5, 47, 0, NULL, 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(2, 16, 19, 0, NULL, 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(2, 19, 18, 3, 3, 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(3, 1, 41, 0, NULL, 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(3, 9, 8, 0, NULL, 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(3, 13, 54, 0, NULL, 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(3, 20, 52, 0, NULL, 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(4, 6, 52, 0, NULL, 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(4, 9, 56, 0, NULL, 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(4, 10, 19, 0, NULL, 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(4, 16, 9, 0, NULL, 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(5, 5, 22, 0, NULL, 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(5, 14, 36, 0, NULL, 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(5, 18, 46, 0, NULL, 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(5, 19, 27, 1, 4, 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(6, 7, 60, 0, NULL, 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(6, 18, 39, 3, 5, 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(7, 4, 8, 1, 5, 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(7, 13, 9, 0, NULL, 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(7, 14, 25, 0, NULL, 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(7, 15, 40, 0, NULL, 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(7, 16, 44, 0, NULL, 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(8, 17, 35, 0, NULL, 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(8, 19, 18, 0, NULL, 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(9, 1, 26, 0, NULL, 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(9, 6, 16, 0, NULL, 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(9, 9, 41, 0, NULL, 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(9, 10, 9, 0, NULL, 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(10, 4, 36, 0, NULL, 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(10, 7, 32, 0, NULL, 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(10, 12, 24, 0, NULL, 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(10, 17, 48, 0, NULL, 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(11, 17, 17, 0, NULL, 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(11, 20, 27, 0, NULL, 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(12, 5, 27, 0, NULL, 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(12, 11, 45, 0, NULL, 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(12, 15, 24, 0, NULL, 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(12, 19, 9, 0, NULL, 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(12, 20, 22, 0, NULL, 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(13, 2, 33, 0, NULL, 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(13, 8, 44, 0, NULL, 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(13, 15, 28, 0, NULL, 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(14, 3, 49, 0, NULL, 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(14, 5, 57, 0, NULL, 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(14, 10, 52, 0, NULL, 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(14, 11, 47, 0, NULL, 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(14, 13, 35, 3, 1, 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(15, 7, 54, 0, NULL, 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(15, 12, 38, 0, NULL, 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(15, 15, 12, 3, 3, 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(15, 16, 34, 0, NULL, 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(16, 1, 37, 0, NULL, 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(16, 2, 28, 0, NULL, 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(16, 13, 25, 0, NULL, 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(16, 14, 29, 0, NULL, 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(17, 3, 20, 0, NULL, 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(17, 4, 23, 0, NULL, 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(17, 15, 45, 0, NULL, 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(17, 16, 37, 7, 3, 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(17, 20, 43, 0, NULL, 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(18, 6, 34, 0, NULL, 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(18, 15, 56, 0, NULL, 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(18, 16, 50, 0, NULL, 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(19, 6, 44, 0, NULL, 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(19, 12, 55, 0, NULL, 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(19, 14, 60, 0, NULL, 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(19, 15, 22, 0, NULL, 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(19, 20, 28, 5, 2, 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL);

--
-- Disparadores `detalle_recepcion`
--
DELIMITER $$
CREATE TRIGGER `trg_detalle_recepcion_auditoria_bu` BEFORE UPDATE ON `detalle_recepcion` FOR EACH ROW BEGIN IF NEW.estatus = 0 AND OLD.estatus = 1 THEN SET NEW.fecha_borrado = IFNULL(NEW.fecha_borrado, NOW()); ELSEIF NEW.estatus = 1 AND OLD.estatus = 0 THEN SET NEW.borrado_por = NULL; SET NEW.fecha_borrado = NULL; END IF; BEGIN
            SET NEW.creado_por = OLD.creado_por;
            SET NEW.fecha_creacion = OLD.fecha_creacion;
            SET NEW.fecha_modificacion = NOW();
        END; END
$$
DELIMITER ;

-- --------------------------------------------------------

--
-- Estructura de tabla para la tabla `direcciones_envio`
--

CREATE TABLE `direcciones_envio` (
  `ID_Direcciones_Envio` int(11) NOT NULL,
  `ID_Cliente` int(11) DEFAULT NULL,
  `ID_Colonia` int(11) DEFAULT NULL,
  `CalleNumero` varchar(150) DEFAULT NULL,
  `Referencias` varchar(255) DEFAULT NULL,
  `creado_por` int(11) NOT NULL DEFAULT 1,
  `fecha_creacion` datetime NOT NULL DEFAULT current_timestamp(),
  `modificado_por` int(11) DEFAULT NULL,
  `fecha_modificacion` datetime DEFAULT NULL,
  `estatus` tinyint(1) NOT NULL DEFAULT 1,
  `borrado_por` int(11) DEFAULT NULL,
  `fecha_borrado` datetime DEFAULT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

--
-- Volcado de datos para la tabla `direcciones_envio`
--

INSERT INTO `direcciones_envio` (`ID_Direcciones_Envio`, `ID_Cliente`, `ID_Colonia`, `CalleNumero`, `Referencias`, `creado_por`, `fecha_creacion`, `modificado_por`, `fecha_modificacion`, `estatus`, `borrado_por`, `fecha_borrado`) VALUES
(1, 2, 6, 'Celestino #243', 'Casa verde', 3, '2026-12-07 21:30:45', NULL, '2026-12-07 21:32:41', 1, NULL, NULL),
(2, 1, 23, 'Venustiano Carranza #3564', NULL, 2, '2026-12-07 21:32:20', NULL, NULL, 1, NULL, NULL);

--
-- Disparadores `direcciones_envio`
--
DELIMITER $$
CREATE TRIGGER `trg_direcciones_envio_auditoria_bu` BEFORE UPDATE ON `direcciones_envio` FOR EACH ROW BEGIN IF NEW.estatus = 0 AND OLD.estatus = 1 THEN SET NEW.fecha_borrado = IFNULL(NEW.fecha_borrado, NOW()); ELSEIF NEW.estatus = 1 AND OLD.estatus = 0 THEN SET NEW.borrado_por = NULL; SET NEW.fecha_borrado = NULL; END IF; BEGIN
            SET NEW.creado_por = OLD.creado_por;
            SET NEW.fecha_creacion = OLD.fecha_creacion;
            SET NEW.fecha_modificacion = NOW();
        END; END
$$
DELIMITER ;

-- --------------------------------------------------------

--
-- Estructura de tabla para la tabla `direcciones_facturacion`
--

CREATE TABLE `direcciones_facturacion` (
  `ID_Direccion_Facturacion` int(11) NOT NULL,
  `ID_Cliente` int(11) DEFAULT NULL,
  `ID_Colonia` int(11) DEFAULT NULL,
  `CalleNumero` varchar(150) DEFAULT NULL,
  `creado_por` int(11) NOT NULL DEFAULT 1,
  `fecha_creacion` datetime NOT NULL DEFAULT current_timestamp(),
  `modificado_por` int(11) DEFAULT NULL,
  `fecha_modificacion` datetime DEFAULT NULL,
  `estatus` tinyint(1) NOT NULL DEFAULT 1,
  `borrado_por` int(11) DEFAULT NULL,
  `fecha_borrado` datetime DEFAULT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

--
-- Volcado de datos para la tabla `direcciones_facturacion`
--

INSERT INTO `direcciones_facturacion` (`ID_Direccion_Facturacion`, `ID_Cliente`, `ID_Colonia`, `CalleNumero`, `creado_por`, `fecha_creacion`, `modificado_por`, `fecha_modificacion`, `estatus`, `borrado_por`, `fecha_borrado`) VALUES
(1, 2, 6, 'Manuel de la Fuente#1004', 3, '2026-12-07 21:31:02', NULL, NULL, 1, NULL, NULL);

--
-- Disparadores `direcciones_facturacion`
--
DELIMITER $$
CREATE TRIGGER `trg_direcciones_facturacion_auditoria_bu` BEFORE UPDATE ON `direcciones_facturacion` FOR EACH ROW BEGIN IF NEW.estatus = 0 AND OLD.estatus = 1 THEN SET NEW.fecha_borrado = IFNULL(NEW.fecha_borrado, NOW()); ELSEIF NEW.estatus = 1 AND OLD.estatus = 0 THEN SET NEW.borrado_por = NULL; SET NEW.fecha_borrado = NULL; END IF; BEGIN
            SET NEW.creado_por = OLD.creado_por;
            SET NEW.fecha_creacion = OLD.fecha_creacion;
            SET NEW.fecha_modificacion = NOW();
        END; END
$$
DELIMITER ;

-- --------------------------------------------------------

--
-- Estructura de tabla para la tabla `empleados`
--

CREATE TABLE `empleados` (
  `ID_Empleado` int(11) NOT NULL,
  `Nombres` varchar(100) DEFAULT NULL,
  `App` varchar(100) DEFAULT NULL,
  `Apm` varchar(100) DEFAULT NULL,
  `RFC` varchar(20) DEFAULT NULL,
  `CURP` varchar(20) DEFAULT NULL,
  `NSS` varchar(20) DEFAULT NULL,
  `ID_Puesto` int(11) DEFAULT NULL,
  `ID_Turno` int(11) DEFAULT NULL,
  `ID_EstatusEntidad` int(11) DEFAULT NULL,
  `Fecha_Ingreso` date DEFAULT NULL,
  `creado_por` int(11) NOT NULL DEFAULT 1,
  `fecha_creacion` datetime NOT NULL DEFAULT current_timestamp(),
  `modificado_por` int(11) DEFAULT NULL,
  `fecha_modificacion` datetime DEFAULT NULL,
  `estatus` tinyint(1) NOT NULL DEFAULT 1,
  `borrado_por` int(11) DEFAULT NULL,
  `fecha_borrado` datetime DEFAULT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

--
-- Volcado de datos para la tabla `empleados`
--

INSERT INTO `empleados` (`ID_Empleado`, `Nombres`, `App`, `Apm`, `RFC`, `CURP`, `NSS`, `ID_Puesto`, `ID_Turno`, `ID_EstatusEntidad`, `Fecha_Ingreso`, `creado_por`, `fecha_creacion`, `modificado_por`, `fecha_modificacion`, `estatus`, `borrado_por`, `fecha_borrado`) VALUES
(1, 'Juan', 'Terán', 'Rangel', 'YADE291210AR4', 'MOTO680412MASFWY02', '24593540933', 11, 3, 1, '2026-04-20', 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(2, 'Eduardo', 'Quintero', 'Urbina', 'JOFO2403100GW', 'YEQD170930MNEYJE07', '84016915294', 10, 3, 1, '2026-09-29', 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(3, 'Nicolás', 'de la Crúz', 'Palomo', 'YUAT761216KV1', 'DIZJ760517HCCKXC01', '28075126988', 11, 1, 1, '2022-02-01', 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(4, 'Abelardo', 'Orellana', 'Jaimes', 'YUYE1707298UZ', 'FIQT170919MJCWJWA6', '59543691063', 14, 3, 1, '2024-06-29', 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(5, 'Inés', 'Correa', 'Espinal', 'LOQO5103317FE', 'CIAS400628HMCBDW01', '08947488840', 12, 1, 1, '2019-05-20', 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(6, 'Zeferino', 'Báez', 'Arteaga', 'KAQH900515HVD', 'REXS751003MMNTRG09', '65206709324', 16, 1, 1, '2023-03-08', 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(7, 'Emiliano', 'Escamilla', 'Barrientos', 'NOOX911106363', 'MIZD200211HHGJWO05', '87513019650', 10, 2, 1, '2026-06-09', 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(8, 'Mercedes', 'Gurule', 'Véliz', 'HAOZ911011Z63', 'UUAC160409HGTRTP02', '80531095638', 8, 2, 1, '2023-09-03', 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(9, 'Liliana', 'Mata', 'Ibarra', 'FOAM380830GTI', 'NUVW020105MDGJMGA6', '92304043521', 16, 1, 1, '2022-03-25', 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(10, 'Guillermo', 'Macías', 'Reyna', 'XIBB531123UWX', 'FAQC130311HCSYDVA6', '10580192259', 11, 2, 1, '2019-09-18', 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(11, 'Diego', 'Terrazas', 'Gallardo', 'SEST79091825Q', 'VUSQ461216MMSJNH04', '17084440035', 17, 3, 1, '2022-01-03', 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(12, 'Rufino', 'Cotto', 'Quezada', 'JOKY24050240T', 'TUDC841017HNELGL03', '91783886673', 12, 1, 1, '2018-12-06', 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(13, 'Virginia', 'Urrutia', 'Luna', 'FORW010224JX0', 'VUJV241217HCMLFD00', '18143317545', 10, 2, 1, '2025-03-06', 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(14, 'María Luisa', 'Cortés', 'Jurado', 'WIGV490318GWV', 'IACU930307MNTCBK07', '27439133367', 11, 2, 1, '2024-09-16', 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(15, 'Sandra', 'Jaime', 'Santiago', 'XORW770509RZ0', 'DAWE450115HSPXWE02', '07811169403', 8, 4, 1, '2025-12-01', 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(16, 'Rodolfo', 'Armendáriz', 'Acosta', 'ZALG560405F6M', 'YUNT151024HMNHHNA8', '17338126489', 9, 1, 1, '2025-03-02', 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(17, 'Esparta', 'Ureña', 'Ponce', 'ZOZV870315FHA', 'ZAMB120306MMCJSL02', '15880924434', 16, 3, 1, '2023-07-04', 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(18, 'Arturo', 'Negrón', 'Verduzco', 'HAVG860123PLH', 'CILU310107MQOBFI04', '56051650515', 15, 2, 1, '2021-12-18', 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(19, 'Aurelio', 'Muñiz', 'Gaitán', 'BATN030910MKR', 'TUDM441028HMSCRA07', '86451391741', 18, 2, 1, '2026-05-20', 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(20, 'Cristina', 'Correa', 'Granado', 'VITK3212247JW', 'JOKM190923MCMJRVA1', '23035229394', 2, 4, 1, '2025-02-16', 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(21, 'Ketzy Madai', 'Castellanos', 'Linares', '35172787BN3', 'KMCL74856675FSGQ', '35172663kdn', 15, 1, 1, '2018-04-12', 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(22, 'Gael', 'Martinez', 'Alvarado', 'GMA02122016', 'GMA021AH23', 'GAHFD5Q4657', 8, 1, 1, '2026-10-07', 1, '2026-12-07 13:15:33', 1, '2026-12-07 21:48:46', 1, NULL, NULL),
(23, 'Gael', 'Martinez', 'Alvarado', '15R3GSKUG7', 'AQWDEDYGHGD', 'QJWTF362HUQ', 7, 2, 1, '2026-12-02', 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL);

--
-- Disparadores `empleados`
--
DELIMITER $$
CREATE TRIGGER `trg_empleados_auditoria_bu` BEFORE UPDATE ON `empleados` FOR EACH ROW BEGIN IF NEW.estatus = 0 AND OLD.estatus = 1 THEN SET NEW.fecha_borrado = IFNULL(NEW.fecha_borrado, NOW()); ELSEIF NEW.estatus = 1 AND OLD.estatus = 0 THEN SET NEW.borrado_por = NULL; SET NEW.fecha_borrado = NULL; END IF; BEGIN
            SET NEW.creado_por = OLD.creado_por;
            SET NEW.fecha_creacion = OLD.fecha_creacion;
            SET NEW.fecha_modificacion = NOW();
        END; END
$$
DELIMITER ;

-- --------------------------------------------------------

--
-- Estructura de tabla para la tabla `equipos_cliente`
--

CREATE TABLE `equipos_cliente` (
  `ID_Equipo` int(11) NOT NULL,
  `ID_Cliente` int(11) DEFAULT NULL,
  `ID_MarcaMaquina` int(11) DEFAULT NULL,
  `ID_ModeloMaquina` int(11) DEFAULT NULL,
  `NumeroSerie` varchar(100) DEFAULT NULL,
  `creado_por` int(11) NOT NULL DEFAULT 1,
  `fecha_creacion` datetime NOT NULL DEFAULT current_timestamp(),
  `modificado_por` int(11) DEFAULT NULL,
  `fecha_modificacion` datetime DEFAULT NULL,
  `estatus` tinyint(1) NOT NULL DEFAULT 1,
  `borrado_por` int(11) DEFAULT NULL,
  `fecha_borrado` datetime DEFAULT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

--
-- Volcado de datos para la tabla `equipos_cliente`
--

INSERT INTO `equipos_cliente` (`ID_Equipo`, `ID_Cliente`, `ID_MarcaMaquina`, `ID_ModeloMaquina`, `NumeroSerie`, `creado_por`, `fecha_creacion`, `modificado_por`, `fecha_modificacion`, `estatus`, `borrado_por`, `fecha_borrado`) VALUES
(4, 1, 13, 23, 'PED-2-P18-U1', 2, '2026-12-07 23:30:07', NULL, NULL, 1, NULL, NULL),
(5, 1, 13, 23, 'PED-2-P18-U2', 2, '2026-12-07 23:30:07', NULL, NULL, 1, NULL, NULL),
(6, 1, 13, 23, 'PED-2-P18-U3', 2, '2026-12-07 23:30:07', NULL, NULL, 1, NULL, NULL),
(7, 1, 13, 23, 'PED-2-P18-U4', 2, '2026-12-07 23:30:07', NULL, NULL, 1, NULL, NULL);

--
-- Disparadores `equipos_cliente`
--
DELIMITER $$
CREATE TRIGGER `trg_equipos_cliente_auditoria_bu` BEFORE UPDATE ON `equipos_cliente` FOR EACH ROW BEGIN IF NEW.estatus = 0 AND OLD.estatus = 1 THEN SET NEW.fecha_borrado = IFNULL(NEW.fecha_borrado, NOW()); ELSEIF NEW.estatus = 1 AND OLD.estatus = 0 THEN SET NEW.borrado_por = NULL; SET NEW.fecha_borrado = NULL; END IF; BEGIN
            SET NEW.creado_por = OLD.creado_por;
            SET NEW.fecha_creacion = OLD.fecha_creacion;
            SET NEW.fecha_modificacion = NOW();
        END; END
$$
DELIMITER ;

-- --------------------------------------------------------

--
-- Estructura de tabla para la tabla `estados`
--

CREATE TABLE `estados` (
  `ID_Estado` int(11) NOT NULL,
  `ID_Pais` int(11) DEFAULT NULL,
  `Nombre_Estado` varchar(100) DEFAULT NULL,
  `creado_por` int(11) NOT NULL DEFAULT 1,
  `fecha_creacion` datetime NOT NULL DEFAULT current_timestamp(),
  `modificado_por` int(11) DEFAULT NULL,
  `fecha_modificacion` datetime DEFAULT NULL,
  `estatus` tinyint(1) NOT NULL DEFAULT 1,
  `borrado_por` int(11) DEFAULT NULL,
  `fecha_borrado` datetime DEFAULT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

--
-- Volcado de datos para la tabla `estados`
--

INSERT INTO `estados` (`ID_Estado`, `ID_Pais`, `Nombre_Estado`, `creado_por`, `fecha_creacion`, `modificado_por`, `fecha_modificacion`, `estatus`, `borrado_por`, `fecha_borrado`) VALUES
(1, 1, 'Coahuila', 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(2, 1, 'Nuevo León', 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(3, 1, 'Jalisco', 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(4, 1, 'Puebla', 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(5, 1, 'Tlaxcala', 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(6, 1, 'Guanajuato', 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(7, 1, 'Estado de México', 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(8, 1, 'Ciudad de México', 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(9, 1, 'Querétaro', 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(10, 2, 'Texas', 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL);

--
-- Disparadores `estados`
--
DELIMITER $$
CREATE TRIGGER `trg_estados_auditoria_bu` BEFORE UPDATE ON `estados` FOR EACH ROW BEGIN IF NEW.estatus = 0 AND OLD.estatus = 1 THEN SET NEW.fecha_borrado = IFNULL(NEW.fecha_borrado, NOW()); ELSEIF NEW.estatus = 1 AND OLD.estatus = 0 THEN SET NEW.borrado_por = NULL; SET NEW.fecha_borrado = NULL; END IF; BEGIN
            SET NEW.creado_por = OLD.creado_por;
            SET NEW.fecha_creacion = OLD.fecha_creacion;
            SET NEW.fecha_modificacion = NOW();
        END; END
$$
DELIMITER ;

-- --------------------------------------------------------

--
-- Estructura de tabla para la tabla `estatus_entidad`
--

CREATE TABLE `estatus_entidad` (
  `ID_EstatusEntidad` int(11) NOT NULL,
  `descripcion` varchar(50) NOT NULL,
  `creado_por` int(11) NOT NULL DEFAULT 1,
  `fecha_creacion` datetime NOT NULL DEFAULT current_timestamp(),
  `modificado_por` int(11) DEFAULT NULL,
  `fecha_modificacion` datetime DEFAULT NULL,
  `estatus` tinyint(1) NOT NULL DEFAULT 1,
  `borrado_por` int(11) DEFAULT NULL,
  `fecha_borrado` datetime DEFAULT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

--
-- Volcado de datos para la tabla `estatus_entidad`
--

INSERT INTO `estatus_entidad` (`ID_EstatusEntidad`, `descripcion`, `creado_por`, `fecha_creacion`, `modificado_por`, `fecha_modificacion`, `estatus`, `borrado_por`, `fecha_borrado`) VALUES
(1, 'Activo', 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(2, 'Inactivo', 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(3, 'Suspendido', 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL);

--
-- Disparadores `estatus_entidad`
--
DELIMITER $$
CREATE TRIGGER `trg_estatus_entidad_auditoria_bu` BEFORE UPDATE ON `estatus_entidad` FOR EACH ROW BEGIN IF NEW.estatus = 0 AND OLD.estatus = 1 THEN SET NEW.fecha_borrado = IFNULL(NEW.fecha_borrado, NOW()); ELSEIF NEW.estatus = 1 AND OLD.estatus = 0 THEN SET NEW.borrado_por = NULL; SET NEW.fecha_borrado = NULL; END IF; BEGIN
            SET NEW.creado_por = OLD.creado_por;
            SET NEW.fecha_creacion = OLD.fecha_creacion;
            SET NEW.fecha_modificacion = NOW();
        END; END
$$
DELIMITER ;

-- --------------------------------------------------------

--
-- Estructura de tabla para la tabla `estatus_envio`
--

CREATE TABLE `estatus_envio` (
  `ID_EstatusEnvio` int(11) NOT NULL,
  `Descripcion` varchar(50) DEFAULT NULL,
  `creado_por` int(11) NOT NULL DEFAULT 1,
  `fecha_creacion` datetime NOT NULL DEFAULT current_timestamp(),
  `modificado_por` int(11) DEFAULT NULL,
  `fecha_modificacion` datetime DEFAULT NULL,
  `estatus` tinyint(1) NOT NULL DEFAULT 1,
  `borrado_por` int(11) DEFAULT NULL,
  `fecha_borrado` datetime DEFAULT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

--
-- Volcado de datos para la tabla `estatus_envio`
--

INSERT INTO `estatus_envio` (`ID_EstatusEnvio`, `Descripcion`, `creado_por`, `fecha_creacion`, `modificado_por`, `fecha_modificacion`, `estatus`, `borrado_por`, `fecha_borrado`) VALUES
(1, 'Preparando', 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(2, 'En tránsito', 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(3, 'En reparto', 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(4, 'Entregado', 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(5, 'Devuelto', 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(6, 'Retrasado', 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL);

--
-- Disparadores `estatus_envio`
--
DELIMITER $$
CREATE TRIGGER `trg_estatus_envio_auditoria_bu` BEFORE UPDATE ON `estatus_envio` FOR EACH ROW BEGIN IF NEW.estatus = 0 AND OLD.estatus = 1 THEN SET NEW.fecha_borrado = IFNULL(NEW.fecha_borrado, NOW()); ELSEIF NEW.estatus = 1 AND OLD.estatus = 0 THEN SET NEW.borrado_por = NULL; SET NEW.fecha_borrado = NULL; END IF; BEGIN
            SET NEW.creado_por = OLD.creado_por;
            SET NEW.fecha_creacion = OLD.fecha_creacion;
            SET NEW.fecha_modificacion = NOW();
        END; END
$$
DELIMITER ;

-- --------------------------------------------------------

--
-- Estructura de tabla para la tabla `estatus_financiero`
--

CREATE TABLE `estatus_financiero` (
  `ID_EstatusFinanciero` int(11) NOT NULL,
  `descripcion` varchar(50) NOT NULL,
  `creado_por` int(11) NOT NULL DEFAULT 1,
  `fecha_creacion` datetime NOT NULL DEFAULT current_timestamp(),
  `modificado_por` int(11) DEFAULT NULL,
  `fecha_modificacion` datetime DEFAULT NULL,
  `estatus` tinyint(1) NOT NULL DEFAULT 1,
  `borrado_por` int(11) DEFAULT NULL,
  `fecha_borrado` datetime DEFAULT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

--
-- Volcado de datos para la tabla `estatus_financiero`
--

INSERT INTO `estatus_financiero` (`ID_EstatusFinanciero`, `descripcion`, `creado_por`, `fecha_creacion`, `modificado_por`, `fecha_modificacion`, `estatus`, `borrado_por`, `fecha_borrado`) VALUES
(4, 'Pendiente', 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(5, 'Pagada', 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(6, 'Vencida', 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(7, 'Cancelada', 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL);

--
-- Disparadores `estatus_financiero`
--
DELIMITER $$
CREATE TRIGGER `trg_estatus_financiero_auditoria_bu` BEFORE UPDATE ON `estatus_financiero` FOR EACH ROW BEGIN IF NEW.estatus = 0 AND OLD.estatus = 1 THEN SET NEW.fecha_borrado = IFNULL(NEW.fecha_borrado, NOW()); ELSEIF NEW.estatus = 1 AND OLD.estatus = 0 THEN SET NEW.borrado_por = NULL; SET NEW.fecha_borrado = NULL; END IF; BEGIN
            SET NEW.creado_por = OLD.creado_por;
            SET NEW.fecha_creacion = OLD.fecha_creacion;
            SET NEW.fecha_modificacion = NOW();
        END; END
$$
DELIMITER ;

-- --------------------------------------------------------

--
-- Estructura de tabla para la tabla `estatus_orden_compra`
--

CREATE TABLE `estatus_orden_compra` (
  `ID_EstatusOC` int(11) NOT NULL,
  `descripcion` varchar(50) NOT NULL,
  `creado_por` int(11) NOT NULL DEFAULT 1,
  `fecha_creacion` datetime NOT NULL DEFAULT current_timestamp(),
  `modificado_por` int(11) DEFAULT NULL,
  `fecha_modificacion` datetime DEFAULT NULL,
  `estatus` tinyint(1) NOT NULL DEFAULT 1,
  `borrado_por` int(11) DEFAULT NULL,
  `fecha_borrado` datetime DEFAULT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

--
-- Volcado de datos para la tabla `estatus_orden_compra`
--

INSERT INTO `estatus_orden_compra` (`ID_EstatusOC`, `descripcion`, `creado_por`, `fecha_creacion`, `modificado_por`, `fecha_modificacion`, `estatus`, `borrado_por`, `fecha_borrado`) VALUES
(4, 'Pendiente', 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(7, 'Cancelada', 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(8, 'Recibida', 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL);

--
-- Disparadores `estatus_orden_compra`
--
DELIMITER $$
CREATE TRIGGER `trg_estatus_orden_compra_auditoria_bu` BEFORE UPDATE ON `estatus_orden_compra` FOR EACH ROW BEGIN IF NEW.estatus = 0 AND OLD.estatus = 1 THEN SET NEW.fecha_borrado = IFNULL(NEW.fecha_borrado, NOW()); ELSEIF NEW.estatus = 1 AND OLD.estatus = 0 THEN SET NEW.borrado_por = NULL; SET NEW.fecha_borrado = NULL; END IF; BEGIN
            SET NEW.creado_por = OLD.creado_por;
            SET NEW.fecha_creacion = OLD.fecha_creacion;
            SET NEW.fecha_modificacion = NOW();
        END; END
$$
DELIMITER ;

-- --------------------------------------------------------

--
-- Estructura de tabla para la tabla `estatus_pedidos`
--

CREATE TABLE `estatus_pedidos` (
  `ID_EstatusPedido` int(11) NOT NULL,
  `descripcion` varchar(50) NOT NULL,
  `creado_por` int(11) NOT NULL DEFAULT 1,
  `fecha_creacion` datetime NOT NULL DEFAULT current_timestamp(),
  `modificado_por` int(11) DEFAULT NULL,
  `fecha_modificacion` datetime DEFAULT NULL,
  `estatus` tinyint(1) NOT NULL DEFAULT 1,
  `borrado_por` int(11) DEFAULT NULL,
  `fecha_borrado` datetime DEFAULT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

--
-- Volcado de datos para la tabla `estatus_pedidos`
--

INSERT INTO `estatus_pedidos` (`ID_EstatusPedido`, `descripcion`, `creado_por`, `fecha_creacion`, `modificado_por`, `fecha_modificacion`, `estatus`, `borrado_por`, `fecha_borrado`) VALUES
(1, 'Pendiente', 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(2, 'Pagado', 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(3, 'Enviado', 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(4, 'Entregado', 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(5, 'Cancelado', 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL);

--
-- Disparadores `estatus_pedidos`
--
DELIMITER $$
CREATE TRIGGER `trg_estatus_pedidos_auditoria_bu` BEFORE UPDATE ON `estatus_pedidos` FOR EACH ROW BEGIN IF NEW.estatus = 0 AND OLD.estatus = 1 THEN SET NEW.fecha_borrado = IFNULL(NEW.fecha_borrado, NOW()); ELSEIF NEW.estatus = 1 AND OLD.estatus = 0 THEN SET NEW.borrado_por = NULL; SET NEW.fecha_borrado = NULL; END IF; BEGIN
            SET NEW.creado_por = OLD.creado_por;
            SET NEW.fecha_creacion = OLD.fecha_creacion;
            SET NEW.fecha_modificacion = NOW();
        END; END
$$
DELIMITER ;

-- --------------------------------------------------------

--
-- Estructura de tabla para la tabla `estatus_servicio`
--

CREATE TABLE `estatus_servicio` (
  `ID_EstatusServicio` int(11) NOT NULL,
  `Descripcion` varchar(50) DEFAULT NULL,
  `creado_por` int(11) NOT NULL DEFAULT 1,
  `fecha_creacion` datetime NOT NULL DEFAULT current_timestamp(),
  `modificado_por` int(11) DEFAULT NULL,
  `fecha_modificacion` datetime DEFAULT NULL,
  `estatus` tinyint(1) NOT NULL DEFAULT 1,
  `borrado_por` int(11) DEFAULT NULL,
  `fecha_borrado` datetime DEFAULT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

--
-- Volcado de datos para la tabla `estatus_servicio`
--

INSERT INTO `estatus_servicio` (`ID_EstatusServicio`, `Descripcion`, `creado_por`, `fecha_creacion`, `modificado_por`, `fecha_modificacion`, `estatus`, `borrado_por`, `fecha_borrado`) VALUES
(1, 'Recibido', 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(2, 'En diagnóstico', 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(3, 'En reparación', 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(4, 'Esperando refacción', 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(5, 'Terminado', 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(6, 'Entregado', 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(7, 'Cancelado', 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL);

--
-- Disparadores `estatus_servicio`
--
DELIMITER $$
CREATE TRIGGER `trg_estatus_servicio_auditoria_bu` BEFORE UPDATE ON `estatus_servicio` FOR EACH ROW BEGIN IF NEW.estatus = 0 AND OLD.estatus = 1 THEN SET NEW.fecha_borrado = IFNULL(NEW.fecha_borrado, NOW()); ELSEIF NEW.estatus = 1 AND OLD.estatus = 0 THEN SET NEW.borrado_por = NULL; SET NEW.fecha_borrado = NULL; END IF; BEGIN
            SET NEW.creado_por = OLD.creado_por;
            SET NEW.fecha_creacion = OLD.fecha_creacion;
            SET NEW.fecha_modificacion = NOW();
        END; END
$$
DELIMITER ;

-- --------------------------------------------------------

--
-- Estructura de tabla para la tabla `facturas`
--

CREATE TABLE `facturas` (
  `ID_Factura` int(11) NOT NULL,
  `ID_Pedido` int(11) DEFAULT NULL,
  `ID_Cliente` int(11) NOT NULL,
  `ID_Impuesto` int(11) DEFAULT NULL,
  `Fecha_Facturacion` datetime DEFAULT NULL,
  `ID_Direccion_Facturacion` int(11) DEFAULT NULL,
  `SubTotal` decimal(12,2) DEFAULT NULL,
  `ID_EstatusFinanciero` int(11) DEFAULT NULL,
  `creado_por` int(11) NOT NULL DEFAULT 1,
  `fecha_creacion` datetime NOT NULL DEFAULT current_timestamp(),
  `modificado_por` int(11) DEFAULT NULL,
  `fecha_modificacion` datetime DEFAULT NULL,
  `estatus` tinyint(1) NOT NULL DEFAULT 1,
  `borrado_por` int(11) DEFAULT NULL,
  `fecha_borrado` datetime DEFAULT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

--
-- Volcado de datos para la tabla `facturas`
--

INSERT INTO `facturas` (`ID_Factura`, `ID_Pedido`, `ID_Cliente`, `ID_Impuesto`, `Fecha_Facturacion`, `ID_Direccion_Facturacion`, `SubTotal`, `ID_EstatusFinanciero`, `creado_por`, `fecha_creacion`, `modificado_por`, `fecha_modificacion`, `estatus`, `borrado_por`, `fecha_borrado`) VALUES
(1, 1, 1, 1, '2026-12-07 22:27:10', NULL, 445.00, 5, 2, '2026-12-07 22:27:10', NULL, NULL, 1, NULL, NULL),
(2, 2, 1, 1, '2026-12-07 22:27:10', NULL, 3996.00, 5, 2, '2026-12-07 22:27:10', NULL, NULL, 1, NULL, NULL);

--
-- Disparadores `facturas`
--
DELIMITER $$
CREATE TRIGGER `trg_facturas_auditoria_bu` BEFORE UPDATE ON `facturas` FOR EACH ROW BEGIN IF NEW.estatus = 0 AND OLD.estatus = 1 THEN SET NEW.fecha_borrado = IFNULL(NEW.fecha_borrado, NOW()); ELSEIF NEW.estatus = 1 AND OLD.estatus = 0 THEN SET NEW.borrado_por = NULL; SET NEW.fecha_borrado = NULL; END IF; BEGIN
            SET NEW.creado_por = OLD.creado_por;
            SET NEW.fecha_creacion = OLD.fecha_creacion;
            SET NEW.fecha_modificacion = NOW();
        END; END
$$
DELIMITER ;

-- --------------------------------------------------------

--
-- Estructura de tabla para la tabla `guias_envio`
--

CREATE TABLE `guias_envio` (
  `ID_Guia` int(11) NOT NULL,
  `ID_Pedido` int(11) DEFAULT NULL,
  `ID_Cliente` int(11) NOT NULL,
  `ID_Direcciones_Envio` int(11) DEFAULT NULL,
  `ID_Paqueteria` int(11) DEFAULT NULL,
  `Numero_Rastreo` varchar(100) DEFAULT NULL,
  `Costo_Envio` decimal(10,2) DEFAULT NULL,
  `Fecha_Envio` date DEFAULT NULL,
  `FechaEntrega_Estimada` date DEFAULT NULL,
  `ID_EstatusEnvio` int(11) DEFAULT NULL,
  `creado_por` int(11) NOT NULL DEFAULT 1,
  `fecha_creacion` datetime NOT NULL DEFAULT current_timestamp(),
  `modificado_por` int(11) DEFAULT NULL,
  `fecha_modificacion` datetime DEFAULT NULL,
  `estatus` tinyint(1) NOT NULL DEFAULT 1,
  `borrado_por` int(11) DEFAULT NULL,
  `fecha_borrado` datetime DEFAULT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

--
-- Volcado de datos para la tabla `guias_envio`
--

INSERT INTO `guias_envio` (`ID_Guia`, `ID_Pedido`, `ID_Cliente`, `ID_Direcciones_Envio`, `ID_Paqueteria`, `Numero_Rastreo`, `Costo_Envio`, `Fecha_Envio`, `FechaEntrega_Estimada`, `ID_EstatusEnvio`, `creado_por`, `fecha_creacion`, `modificado_por`, `fecha_modificacion`, `estatus`, `borrado_por`, `fecha_borrado`) VALUES
(1, 1, 1, 2, 1, NULL, 150.00, NULL, NULL, 1, 2, '2026-12-07 22:00:47', NULL, NULL, 1, NULL, NULL),
(2, 2, 1, 2, 1, NULL, 0.00, NULL, NULL, 1, 2, '2026-12-07 22:01:13', NULL, NULL, 1, NULL, NULL);

--
-- Disparadores `guias_envio`
--
DELIMITER $$
CREATE TRIGGER `trg_guias_envio_auditoria_bu` BEFORE UPDATE ON `guias_envio` FOR EACH ROW BEGIN IF NEW.estatus = 0 AND OLD.estatus = 1 THEN SET NEW.fecha_borrado = IFNULL(NEW.fecha_borrado, NOW()); ELSEIF NEW.estatus = 1 AND OLD.estatus = 0 THEN SET NEW.borrado_por = NULL; SET NEW.fecha_borrado = NULL; END IF; BEGIN
            SET NEW.creado_por = OLD.creado_por;
            SET NEW.fecha_creacion = OLD.fecha_creacion;
            SET NEW.fecha_modificacion = NOW();
        END; END
$$
DELIMITER ;

-- --------------------------------------------------------

--
-- Estructura de tabla para la tabla `historial_movimientos_inventario`
--

CREATE TABLE `historial_movimientos_inventario` (
  `ID_Movimiento` int(11) NOT NULL,
  `ID_Pieza` int(11) DEFAULT NULL,
  `ID_TipoMovimiento` int(11) DEFAULT NULL,
  `Cantidad` int(11) DEFAULT NULL,
  `Fecha_Movimiento` datetime DEFAULT NULL,
  `Observaciones` varchar(255) DEFAULT NULL,
  `creado_por` int(11) NOT NULL DEFAULT 1,
  `fecha_creacion` datetime NOT NULL DEFAULT current_timestamp(),
  `modificado_por` int(11) DEFAULT NULL,
  `fecha_modificacion` datetime DEFAULT NULL,
  `estatus` tinyint(1) NOT NULL DEFAULT 1,
  `borrado_por` int(11) DEFAULT NULL,
  `fecha_borrado` datetime DEFAULT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

--
-- Volcado de datos para la tabla `historial_movimientos_inventario`
--

INSERT INTO `historial_movimientos_inventario` (`ID_Movimiento`, `ID_Pieza`, `ID_TipoMovimiento`, `Cantidad`, `Fecha_Movimiento`, `Observaciones`, `creado_por`, `fecha_creacion`, `modificado_por`, `fecha_modificacion`, `estatus`, `borrado_por`, `fecha_borrado`) VALUES
(1, 2, 2, 5, '2026-12-07 22:00:47', 'Pedido 1, almacén 1', 1, '2026-12-07 22:00:47', NULL, NULL, 1, NULL, NULL),
(2, 18, 2, 4, '2026-12-07 22:01:13', 'Pedido 2, almacén 1', 1, '2026-12-07 22:01:13', NULL, NULL, 1, NULL, NULL),
(3, 3, 3, 1, '2026-12-07 23:01:10', 'Servicio #1, consumo #1, almacén 1', 1, '2026-12-07 23:01:10', NULL, NULL, 1, NULL, NULL),
(4, 3, 4, 1, '2026-12-07 23:30:06', 'Reversión de servicio de prueba #1, movimiento #3, almacén 1', 1, '2026-12-07 23:30:06', NULL, NULL, 1, NULL, NULL),
(5, 23, 3, 1, '2026-12-08 07:09:21', 'Servicio #2, consumo #1, almacén 1', 1, '2026-12-08 07:09:21', NULL, NULL, 1, NULL, NULL),
(6, 24, 3, 1, '2026-12-08 07:09:21', 'Servicio #2, consumo #2, almacén 1', 1, '2026-12-08 07:09:21', NULL, NULL, 1, NULL, NULL),
(7, 25, 3, 1, '2026-12-08 07:09:21', 'Servicio #2, consumo #3, almacén 1', 1, '2026-12-08 07:09:21', NULL, NULL, 1, NULL, NULL),
(8, 26, 3, 1, '2026-12-08 07:09:21', 'Servicio #2, consumo #4, almacén 1', 1, '2026-12-08 07:09:21', NULL, NULL, 1, NULL, NULL),
(9, 27, 3, 1, '2026-12-08 07:09:21', 'Servicio #2, consumo #5, almacén 1', 1, '2026-12-08 07:09:21', NULL, NULL, 1, NULL, NULL),
(10, 23, 3, 1, '2026-12-08 07:47:10', 'Servicio #2, consumo #6, almacén 1', 1, '2026-12-08 07:47:10', NULL, NULL, 1, NULL, NULL);

--
-- Disparadores `historial_movimientos_inventario`
--
DELIMITER $$
CREATE TRIGGER `trg_historial_movimientos_inventario_auditoria_bu` BEFORE UPDATE ON `historial_movimientos_inventario` FOR EACH ROW BEGIN IF NEW.estatus = 0 AND OLD.estatus = 1 THEN SET NEW.fecha_borrado = IFNULL(NEW.fecha_borrado, NOW()); ELSEIF NEW.estatus = 1 AND OLD.estatus = 0 THEN SET NEW.borrado_por = NULL; SET NEW.fecha_borrado = NULL; END IF; BEGIN
            SET NEW.creado_por = OLD.creado_por;
            SET NEW.fecha_creacion = OLD.fecha_creacion;
            SET NEW.fecha_modificacion = NOW();
        END; END
$$
DELIMITER ;

-- --------------------------------------------------------

--
-- Estructura de tabla para la tabla `impuestos`
--

CREATE TABLE `impuestos` (
  `ID_Impuesto` int(11) NOT NULL,
  `Nombre_Impuesto` varchar(50) DEFAULT NULL,
  `Porcentaje` decimal(5,2) DEFAULT NULL,
  `creado_por` int(11) NOT NULL DEFAULT 1,
  `fecha_creacion` datetime NOT NULL DEFAULT current_timestamp(),
  `modificado_por` int(11) DEFAULT NULL,
  `fecha_modificacion` datetime DEFAULT NULL,
  `estatus` tinyint(1) NOT NULL DEFAULT 1,
  `borrado_por` int(11) DEFAULT NULL,
  `fecha_borrado` datetime DEFAULT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

--
-- Volcado de datos para la tabla `impuestos`
--

INSERT INTO `impuestos` (`ID_Impuesto`, `Nombre_Impuesto`, `Porcentaje`, `creado_por`, `fecha_creacion`, `modificado_por`, `fecha_modificacion`, `estatus`, `borrado_por`, `fecha_borrado`) VALUES
(1, 'IVA 16%', 16.00, 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL);

--
-- Disparadores `impuestos`
--
DELIMITER $$
CREATE TRIGGER `trg_impuestos_auditoria_bu` BEFORE UPDATE ON `impuestos` FOR EACH ROW BEGIN IF NEW.estatus = 0 AND OLD.estatus = 1 THEN SET NEW.fecha_borrado = IFNULL(NEW.fecha_borrado, NOW()); ELSEIF NEW.estatus = 1 AND OLD.estatus = 0 THEN SET NEW.borrado_por = NULL; SET NEW.fecha_borrado = NULL; END IF; BEGIN
            SET NEW.creado_por = OLD.creado_por;
            SET NEW.fecha_creacion = OLD.fecha_creacion;
            SET NEW.fecha_modificacion = NOW();
        END; END
$$
DELIMITER ;

-- --------------------------------------------------------

--
-- Estructura de tabla para la tabla `inventario_fisico`
--

CREATE TABLE `inventario_fisico` (
  `ID_Inventario` int(11) NOT NULL,
  `ID_Pieza` int(11) DEFAULT NULL,
  `ID_Almacen` int(11) DEFAULT NULL,
  `Cantidad_Actual` int(11) DEFAULT NULL,
  `Stock_Minimo` int(11) DEFAULT NULL,
  `Stock_Maximo` int(11) DEFAULT NULL,
  `creado_por` int(11) NOT NULL DEFAULT 1,
  `fecha_creacion` datetime NOT NULL DEFAULT current_timestamp(),
  `modificado_por` int(11) DEFAULT NULL,
  `fecha_modificacion` datetime DEFAULT NULL,
  `estatus` tinyint(1) NOT NULL DEFAULT 1,
  `borrado_por` int(11) DEFAULT NULL,
  `fecha_borrado` datetime DEFAULT NULL
) ;

--
-- Volcado de datos para la tabla `inventario_fisico`
--

INSERT INTO `inventario_fisico` (`ID_Inventario`, `ID_Pieza`, `ID_Almacen`, `Cantidad_Actual`, `Stock_Minimo`, `Stock_Maximo`, `creado_por`, `fecha_creacion`, `modificado_por`, `fecha_modificacion`, `estatus`, `borrado_por`, `fecha_borrado`) VALUES
(1, 13, 1, 175, 17, 68, 1, '2026-11-23 14:52:10', NULL, NULL, 1, NULL, NULL),
(2, 7, 1, 44, 16, 112, 1, '2026-11-23 14:52:10', NULL, NULL, 1, NULL, NULL),
(3, 15, 1, 104, 10, 60, 1, '2026-11-23 14:52:10', NULL, NULL, 1, NULL, NULL),
(4, 3, 1, 70, 7, 35, 1, '2026-11-23 14:52:10', 1, '2026-12-07 23:30:06', 1, NULL, NULL),
(5, 17, 1, 14, 15, 75, 1, '2026-11-23 14:52:10', NULL, NULL, 1, NULL, NULL),
(6, 12, 1, 13, 14, 70, 1, '2026-11-23 14:52:10', NULL, NULL, 1, NULL, NULL),
(7, 2, 1, 73, 16, 80, 1, '2026-11-23 14:52:10', 1, '2026-12-07 22:00:47', 1, NULL, NULL),
(8, 9, 1, 103, 17, 136, 1, '2026-11-23 14:52:10', NULL, NULL, 1, NULL, NULL),
(9, 5, 1, 73, 9, 63, 1, '2026-11-23 14:52:10', NULL, NULL, 1, NULL, NULL),
(10, 8, 1, 23, 18, 126, 1, '2026-11-23 14:52:10', NULL, NULL, 1, NULL, NULL),
(11, 20, 1, 71, 10, 50, 1, '2026-11-23 14:52:10', NULL, NULL, 1, NULL, NULL),
(12, 10, 1, 36, 20, 100, 1, '2026-11-23 14:52:10', NULL, NULL, 1, NULL, NULL),
(13, 11, 1, 40, 10, 70, 1, '2026-11-23 14:52:10', NULL, NULL, 1, NULL, NULL),
(14, 18, 1, 106, 6, 36, 1, '2026-11-23 14:52:10', 1, '2026-12-07 22:01:13', 1, NULL, NULL),
(15, 19, 1, 61, 5, 25, 1, '2026-11-23 14:52:10', NULL, NULL, 1, NULL, NULL),
(16, 1, 2, 36, 12, 48, 1, '2026-11-23 14:52:10', NULL, NULL, 1, NULL, NULL),
(17, 20, 2, 28, 13, 104, 1, '2026-11-23 14:52:10', NULL, NULL, 1, NULL, NULL),
(18, 15, 2, 21, 14, 98, 1, '2026-11-23 14:52:10', NULL, NULL, 1, NULL, NULL),
(19, 12, 2, 72, 20, 160, 1, '2026-11-23 14:52:10', NULL, NULL, 1, NULL, NULL),
(20, 14, 2, 73, 8, 32, 1, '2026-11-23 14:52:10', NULL, NULL, 1, NULL, NULL),
(21, 2, 2, 99, 13, 104, 1, '2026-11-23 14:52:10', NULL, NULL, 1, NULL, NULL),
(22, 18, 2, 69, 16, 64, 1, '2026-11-23 14:52:10', NULL, NULL, 1, NULL, NULL),
(23, 9, 2, 69, 19, 95, 1, '2026-11-23 14:52:10', NULL, NULL, 1, NULL, NULL),
(24, 11, 2, 13, 18, 90, 1, '2026-11-23 14:52:10', NULL, NULL, 1, NULL, NULL),
(25, 13, 2, 111, 14, 56, 1, '2026-11-23 14:52:10', NULL, NULL, 1, NULL, NULL),
(26, 19, 2, 33, 19, 114, 1, '2026-11-23 14:52:10', NULL, NULL, 1, NULL, NULL),
(27, 6, 2, 56, 7, 28, 1, '2026-11-23 14:52:10', NULL, NULL, 1, NULL, NULL),
(28, 5, 2, 26, 12, 96, 1, '2026-11-23 14:52:10', NULL, NULL, 1, NULL, NULL),
(29, 8, 2, 110, 16, 128, 1, '2026-11-23 14:52:10', NULL, NULL, 1, NULL, NULL),
(30, 4, 2, 13, 18, 144, 1, '2026-11-23 14:52:10', NULL, NULL, 1, NULL, NULL),
(31, 8, 3, 17, 8, 56, 1, '2026-11-23 14:52:10', NULL, NULL, 1, NULL, NULL),
(32, 1, 3, 35, 6, 30, 1, '2026-11-23 14:52:10', NULL, NULL, 1, NULL, NULL),
(33, 13, 3, 31, 9, 45, 1, '2026-11-23 14:52:10', NULL, NULL, 1, NULL, NULL),
(34, 5, 3, 106, 15, 75, 1, '2026-11-23 14:52:10', NULL, NULL, 1, NULL, NULL),
(35, 17, 3, 62, 17, 85, 1, '2026-11-23 14:52:10', NULL, NULL, 1, NULL, NULL),
(36, 10, 3, 80, 13, 91, 1, '2026-11-23 14:52:10', NULL, NULL, 1, NULL, NULL),
(37, 2, 3, 57, 17, 68, 1, '2026-11-23 14:52:10', NULL, NULL, 1, NULL, NULL),
(38, 16, 3, 51, 7, 56, 1, '2026-11-23 14:52:10', NULL, NULL, 1, NULL, NULL),
(39, 11, 3, 88, 13, 78, 1, '2026-11-23 14:52:10', NULL, NULL, 1, NULL, NULL),
(40, 6, 3, 62, 19, 114, 1, '2026-11-23 14:52:10', NULL, NULL, 1, NULL, NULL),
(41, 3, 3, 111, 5, 20, 1, '2026-11-23 14:52:10', NULL, NULL, 1, NULL, NULL),
(42, 19, 3, 81, 19, 114, 1, '2026-11-23 14:52:10', NULL, NULL, 1, NULL, NULL),
(43, 14, 3, 101, 7, 56, 1, '2026-11-23 14:52:10', NULL, NULL, 1, NULL, NULL),
(44, 9, 3, 27, 17, 119, 1, '2026-11-23 14:52:10', NULL, NULL, 1, NULL, NULL),
(45, 18, 3, 63, 11, 66, 1, '2026-11-23 14:52:10', NULL, NULL, 1, NULL, NULL),
(46, 18, 4, 58, 19, 76, 1, '2026-11-23 14:52:10', NULL, NULL, 1, NULL, NULL),
(47, 16, 4, 25, 18, 90, 1, '2026-11-23 14:52:10', NULL, NULL, 1, NULL, NULL),
(48, 2, 4, 20, 14, 84, 1, '2026-11-23 14:52:10', NULL, NULL, 1, NULL, NULL),
(49, 8, 4, 83, 7, 42, 1, '2026-11-23 14:52:10', NULL, NULL, 1, NULL, NULL),
(50, 14, 4, 10, 13, 78, 1, '2026-11-23 14:52:10', NULL, NULL, 1, NULL, NULL),
(51, 20, 4, 6, 10, 70, 1, '2026-11-23 14:52:10', NULL, NULL, 1, NULL, NULL),
(52, 3, 4, 92, 14, 70, 1, '2026-11-23 14:52:10', NULL, NULL, 1, NULL, NULL),
(53, 15, 4, 83, 18, 72, 1, '2026-11-23 14:52:10', NULL, NULL, 1, NULL, NULL),
(54, 4, 4, 0, 8, 40, 1, '2026-11-23 14:52:10', NULL, NULL, 1, NULL, NULL),
(55, 17, 4, 9, 20, 100, 1, '2026-11-23 14:52:10', NULL, NULL, 1, NULL, NULL),
(56, 5, 4, 66, 12, 84, 1, '2026-11-23 14:52:10', NULL, NULL, 1, NULL, NULL),
(57, 9, 4, 1, 5, 30, 1, '2026-11-23 14:52:10', NULL, NULL, 1, NULL, NULL),
(58, 11, 4, 110, 8, 56, 1, '2026-11-23 14:52:10', NULL, NULL, 1, NULL, NULL),
(59, 10, 4, 61, 9, 36, 1, '2026-11-23 14:52:10', NULL, NULL, 1, NULL, NULL),
(60, 13, 4, 49, 12, 48, 1, '2026-11-23 14:52:10', NULL, NULL, 1, NULL, NULL),
(61, 7, 5, 56, 10, 60, 1, '2026-11-23 14:52:10', NULL, NULL, 1, NULL, NULL),
(62, 2, 5, 80, 11, 55, 1, '2026-11-23 14:52:10', NULL, NULL, 1, NULL, NULL),
(63, 18, 5, 78, 18, 126, 1, '2026-11-23 14:52:10', NULL, NULL, 1, NULL, NULL),
(64, 17, 5, 11, 11, 44, 1, '2026-11-23 14:52:10', NULL, NULL, 1, NULL, NULL),
(65, 16, 5, 96, 9, 36, 1, '2026-11-23 14:52:10', NULL, NULL, 1, NULL, NULL),
(66, 6, 5, 44, 17, 119, 1, '2026-11-23 14:52:10', NULL, NULL, 1, NULL, NULL),
(67, 1, 5, 101, 15, 75, 1, '2026-11-23 14:52:10', NULL, NULL, 1, NULL, NULL),
(68, 20, 5, 35, 12, 48, 1, '2026-11-23 14:52:10', NULL, NULL, 1, NULL, NULL),
(69, 11, 5, 70, 12, 96, 1, '2026-11-23 14:52:10', NULL, NULL, 1, NULL, NULL),
(70, 15, 5, 99, 14, 56, 1, '2026-11-23 14:52:10', NULL, NULL, 1, NULL, NULL),
(71, 12, 5, 26, 14, 112, 1, '2026-11-23 14:52:10', NULL, NULL, 1, NULL, NULL),
(72, 5, 5, 95, 11, 77, 1, '2026-11-23 14:52:10', NULL, NULL, 1, NULL, NULL),
(73, 4, 5, 82, 14, 56, 1, '2026-11-23 14:52:10', NULL, NULL, 1, NULL, NULL),
(74, 8, 5, 63, 12, 84, 1, '2026-11-23 14:52:10', NULL, NULL, 1, NULL, NULL),
(75, 3, 5, 30, 8, 56, 1, '2026-11-23 14:52:10', NULL, NULL, 1, NULL, NULL),
(76, 21, 1, 25, NULL, NULL, 1, '2026-12-01 15:01:24', NULL, NULL, 1, NULL, NULL),
(77, 23, 1, 28, 5, 50, 1, '2026-12-08 07:09:21', 1, '2026-12-08 07:47:10', 1, NULL, NULL),
(78, 24, 1, 29, 5, 50, 1, '2026-12-08 07:09:21', 1, '2026-12-08 07:09:21', 1, NULL, NULL),
(79, 25, 1, 29, 5, 50, 1, '2026-12-08 07:09:21', 1, '2026-12-08 07:09:21', 1, NULL, NULL),
(80, 26, 1, 29, 5, 50, 1, '2026-12-08 07:09:21', 1, '2026-12-08 07:09:21', 1, NULL, NULL),
(81, 27, 1, 29, 5, 50, 1, '2026-12-08 07:09:21', 1, '2026-12-08 07:09:21', 1, NULL, NULL);

--
-- Disparadores `inventario_fisico`
--
DELIMITER $$
CREATE TRIGGER `trg_inventario_fisico_auditoria_bu` BEFORE UPDATE ON `inventario_fisico` FOR EACH ROW BEGIN IF NEW.estatus = 0 AND OLD.estatus = 1 THEN SET NEW.fecha_borrado = IFNULL(NEW.fecha_borrado, NOW()); ELSEIF NEW.estatus = 1 AND OLD.estatus = 0 THEN SET NEW.borrado_por = NULL; SET NEW.fecha_borrado = NULL; END IF; BEGIN
            SET NEW.creado_por = OLD.creado_por;
            SET NEW.fecha_creacion = OLD.fecha_creacion;
            SET NEW.fecha_modificacion = NOW();
        END; END
$$
DELIMITER ;

-- --------------------------------------------------------

--
-- Estructura de tabla para la tabla `marcas_maquinas`
--

CREATE TABLE `marcas_maquinas` (
  `ID_MarcaMaquina` int(11) NOT NULL,
  `Nombre_Marca` varchar(100) DEFAULT NULL,
  `creado_por` int(11) NOT NULL DEFAULT 1,
  `fecha_creacion` datetime NOT NULL DEFAULT current_timestamp(),
  `modificado_por` int(11) DEFAULT NULL,
  `fecha_modificacion` datetime DEFAULT NULL,
  `estatus` tinyint(1) NOT NULL DEFAULT 1,
  `borrado_por` int(11) DEFAULT NULL,
  `fecha_borrado` datetime DEFAULT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

--
-- Volcado de datos para la tabla `marcas_maquinas`
--

INSERT INTO `marcas_maquinas` (`ID_MarcaMaquina`, `Nombre_Marca`, `creado_por`, `fecha_creacion`, `modificado_por`, `fecha_modificacion`, `estatus`, `borrado_por`, `fecha_borrado`) VALUES
(1, 'Picanol', 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(2, 'Itema', 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(3, 'Dornier', 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(4, 'Tsudakoma', 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(5, 'Toyota', 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(6, 'Karl Mayer', 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(7, 'Santoni', 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(8, 'Mayer & Cie', 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(9, 'Jakob Müller', 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(10, 'Juki', 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(11, 'TOWA', 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(12, 'Casa Diaz', 1, '2026-12-07 13:15:33', NULL, NULL, 1, NULL, NULL),
(13, 'KEQIDS', 1, '2026-12-07 23:30:06', NULL, NULL, 1, NULL, NULL),
(14, 'KOKA', 1, '2026-12-08 10:35:12', NULL, NULL, 1, NULL, NULL);

--
-- Disparadores `marcas_maquinas`
--
DELIMITER $$
CREATE TRIGGER `trg_marcas_maquinas_auditoria_bu` BEFORE UPDATE ON `marcas_maquinas` FOR EACH ROW BEGIN IF NEW.estatus = 0 AND OLD.estatus = 1 THEN SET NEW.fecha_borrado = IFNULL(NEW.fecha_borrado, NOW()); ELSEIF NEW.estatus = 1 AND OLD.estatus = 0 THEN SET NEW.borrado_por = NULL; SET NEW.fecha_borrado = NULL; END IF; BEGIN
            SET NEW.creado_por = OLD.creado_por;
            SET NEW.fecha_creacion = OLD.fecha_creacion;
            SET NEW.fecha_modificacion = NOW();
        END; END
$$
DELIMITER ;

-- --------------------------------------------------------

--
-- Estructura de tabla para la tabla `metodos_pago`
--

CREATE TABLE `metodos_pago` (
  `ID_MetodoPago` int(11) NOT NULL,
  `Descripcion` varchar(500) DEFAULT NULL,
  `creado_por` int(11) NOT NULL DEFAULT 1,
  `fecha_creacion` datetime NOT NULL DEFAULT current_timestamp(),
  `modificado_por` int(11) DEFAULT NULL,
  `fecha_modificacion` datetime DEFAULT NULL,
  `estatus` tinyint(1) NOT NULL DEFAULT 1,
  `borrado_por` int(11) DEFAULT NULL,
  `fecha_borrado` datetime DEFAULT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

--
-- Volcado de datos para la tabla `metodos_pago`
--

INSERT INTO `metodos_pago` (`ID_MetodoPago`, `Descripcion`, `creado_por`, `fecha_creacion`, `modificado_por`, `fecha_modificacion`, `estatus`, `borrado_por`, `fecha_borrado`) VALUES
(1, 'Efectivo', 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL),
(2, 'Transferencia SPEI', 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL),
(3, 'Tarjeta de crédito', 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL),
(4, 'Tarjeta de débito', 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL),
(5, 'Cheque', 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL),
(6, 'Depósito bancario', 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL);

--
-- Disparadores `metodos_pago`
--
DELIMITER $$
CREATE TRIGGER `trg_metodos_pago_auditoria_bu` BEFORE UPDATE ON `metodos_pago` FOR EACH ROW BEGIN IF NEW.estatus = 0 AND OLD.estatus = 1 THEN SET NEW.fecha_borrado = IFNULL(NEW.fecha_borrado, NOW()); ELSEIF NEW.estatus = 1 AND OLD.estatus = 0 THEN SET NEW.borrado_por = NULL; SET NEW.fecha_borrado = NULL; END IF; BEGIN
            SET NEW.creado_por = OLD.creado_por;
            SET NEW.fecha_creacion = OLD.fecha_creacion;
            SET NEW.fecha_modificacion = NOW();
        END; END
$$
DELIMITER ;

-- --------------------------------------------------------

--
-- Estructura de tabla para la tabla `modelos_maquina`
--

CREATE TABLE `modelos_maquina` (
  `ID_ModeloMaquina` int(11) NOT NULL,
  `ID_MarcaMaquina` int(11) DEFAULT NULL,
  `ID_TipoMaquina` int(11) DEFAULT NULL,
  `Nombre_Modelo` varchar(100) DEFAULT NULL,
  `anio_Lanzamiento` int(11) DEFAULT NULL,
  `creado_por` int(11) NOT NULL DEFAULT 1,
  `fecha_creacion` datetime NOT NULL DEFAULT current_timestamp(),
  `modificado_por` int(11) DEFAULT NULL,
  `fecha_modificacion` datetime DEFAULT NULL,
  `estatus` tinyint(1) NOT NULL DEFAULT 1,
  `borrado_por` int(11) DEFAULT NULL,
  `fecha_borrado` datetime DEFAULT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

--
-- Volcado de datos para la tabla `modelos_maquina`
--

INSERT INTO `modelos_maquina` (`ID_ModeloMaquina`, `ID_MarcaMaquina`, `ID_TipoMaquina`, `Nombre_Modelo`, `anio_Lanzamiento`, `creado_por`, `fecha_creacion`, `modificado_por`, `fecha_modificacion`, `estatus`, `borrado_por`, `fecha_borrado`) VALUES
(1, 3, 5, 'DO-9424', 2017, 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL),
(2, 9, 5, 'JA-106', 2014, 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL),
(3, 4, 6, 'TS-7143', 2019, 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL),
(4, 8, 4, 'MA-7344', 2021, 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL),
(5, 8, 2, 'MA-2880', 2014, 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL),
(6, 9, 2, 'JA-5591', 2012, 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL),
(7, 5, 4, 'TO-3780', 2009, 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL),
(8, 1, 4, 'PI-857', 2020, 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL),
(9, 10, 8, 'JU-1293', 2018, 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL),
(10, 10, 7, 'JU-3285', 2020, 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL),
(11, 7, 3, 'SA-4097', 2005, 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL),
(12, 2, 4, 'IT-7065', 2010, 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL),
(13, 9, 1, 'JA-7711', 2022, 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL),
(14, 4, 8, 'TS-2088', 2009, 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL),
(15, 8, 9, 'MA-8802', 2024, 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL),
(16, 11, 8, '601 T', 2019, 1, '2026-12-07 13:15:34', 1, '2026-12-08 07:56:14', 1, NULL, NULL),
(17, 12, 5, 'CD-4L', 2017, 1, '2026-12-07 13:15:34', 1, '2026-12-08 08:01:55', 1, NULL, NULL),
(18, 12, 1, 'CD-20L', 2021, 1, '2026-12-07 13:15:34', 1, '2026-12-08 08:01:35', 1, NULL, NULL),
(19, 10, 8, 'JU-4005', 2022, 1, '2026-12-07 13:15:34', 1, '2026-12-08 07:56:27', 1, NULL, NULL),
(20, 10, 8, 'JU-4473', 2024, 1, '2026-12-07 13:15:34', 1, '2026-12-08 07:56:38', 1, NULL, NULL),
(21, 13, 10, 'K-DS-1', NULL, 1, '2026-12-07 23:30:06', NULL, NULL, 1, NULL, NULL),
(22, 13, 10, 'K-DS-1-PT', NULL, 1, '2026-12-07 23:30:06', NULL, NULL, 1, NULL, NULL),
(23, 13, 10, 'K-DS-1-LN', NULL, 1, '2026-12-07 23:30:06', NULL, NULL, 1, NULL, NULL),
(24, 13, 11, 'K-DS-10DC', NULL, 1, '2026-12-07 23:30:06', NULL, NULL, 1, NULL, NULL),
(25, 13, 11, 'K-DS-10-OH', NULL, 1, '2026-12-07 23:30:06', NULL, NULL, 1, NULL, NULL),
(26, 14, 6, 'KO-000', 2002, 1, '2026-12-08 10:35:12', NULL, NULL, 1, NULL, NULL);

--
-- Disparadores `modelos_maquina`
--
DELIMITER $$
CREATE TRIGGER `trg_modelos_maquina_auditoria_bu` BEFORE UPDATE ON `modelos_maquina` FOR EACH ROW BEGIN IF NEW.estatus = 0 AND OLD.estatus = 1 THEN SET NEW.fecha_borrado = IFNULL(NEW.fecha_borrado, NOW()); ELSEIF NEW.estatus = 1 AND OLD.estatus = 0 THEN SET NEW.borrado_por = NULL; SET NEW.fecha_borrado = NULL; END IF; BEGIN
            SET NEW.creado_por = OLD.creado_por;
            SET NEW.fecha_creacion = OLD.fecha_creacion;
            SET NEW.fecha_modificacion = NOW();
        END; END
$$
DELIMITER ;

-- --------------------------------------------------------

--
-- Estructura de tabla para la tabla `monedas`
--

CREATE TABLE `monedas` (
  `ID_Moneda` int(11) NOT NULL,
  `Nombre_Moneda` varchar(50) DEFAULT NULL,
  `Simbolo` varchar(5) DEFAULT NULL,
  `creado_por` int(11) NOT NULL DEFAULT 1,
  `fecha_creacion` datetime NOT NULL DEFAULT current_timestamp(),
  `modificado_por` int(11) DEFAULT NULL,
  `fecha_modificacion` datetime DEFAULT NULL,
  `estatus` tinyint(1) NOT NULL DEFAULT 1,
  `borrado_por` int(11) DEFAULT NULL,
  `fecha_borrado` datetime DEFAULT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

--
-- Volcado de datos para la tabla `monedas`
--

INSERT INTO `monedas` (`ID_Moneda`, `Nombre_Moneda`, `Simbolo`, `creado_por`, `fecha_creacion`, `modificado_por`, `fecha_modificacion`, `estatus`, `borrado_por`, `fecha_borrado`) VALUES
(1, 'Peso mexicano', '$', 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL),
(2, 'Dólar estadounidense', 'US$', 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL),
(3, 'Euro', '€', 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL);

--
-- Disparadores `monedas`
--
DELIMITER $$
CREATE TRIGGER `trg_monedas_auditoria_bu` BEFORE UPDATE ON `monedas` FOR EACH ROW BEGIN IF NEW.estatus = 0 AND OLD.estatus = 1 THEN SET NEW.fecha_borrado = IFNULL(NEW.fecha_borrado, NOW()); ELSEIF NEW.estatus = 1 AND OLD.estatus = 0 THEN SET NEW.borrado_por = NULL; SET NEW.fecha_borrado = NULL; END IF; BEGIN
            SET NEW.creado_por = OLD.creado_por;
            SET NEW.fecha_creacion = OLD.fecha_creacion;
            SET NEW.fecha_modificacion = NOW();
        END; END
$$
DELIMITER ;

-- --------------------------------------------------------

--
-- Estructura de tabla para la tabla `motivos_rechazo`
--

CREATE TABLE `motivos_rechazo` (
  `ID_MotivoRechazo` int(11) NOT NULL,
  `Descripcion` varchar(100) DEFAULT NULL,
  `creado_por` int(11) NOT NULL DEFAULT 1,
  `fecha_creacion` datetime NOT NULL DEFAULT current_timestamp(),
  `modificado_por` int(11) DEFAULT NULL,
  `fecha_modificacion` datetime DEFAULT NULL,
  `estatus` tinyint(1) NOT NULL DEFAULT 1,
  `borrado_por` int(11) DEFAULT NULL,
  `fecha_borrado` datetime DEFAULT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

--
-- Volcado de datos para la tabla `motivos_rechazo`
--

INSERT INTO `motivos_rechazo` (`ID_MotivoRechazo`, `Descripcion`, `creado_por`, `fecha_creacion`, `modificado_por`, `fecha_modificacion`, `estatus`, `borrado_por`, `fecha_borrado`) VALUES
(1, 'Pieza dañada', 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL),
(2, 'Cantidad incorrecta', 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL),
(3, 'Pieza equivocada', 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL),
(4, 'Empaque dañado', 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL),
(5, 'Fuera de especificación', 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL);

--
-- Disparadores `motivos_rechazo`
--
DELIMITER $$
CREATE TRIGGER `trg_motivos_rechazo_auditoria_bu` BEFORE UPDATE ON `motivos_rechazo` FOR EACH ROW BEGIN IF NEW.estatus = 0 AND OLD.estatus = 1 THEN SET NEW.fecha_borrado = IFNULL(NEW.fecha_borrado, NOW()); ELSEIF NEW.estatus = 1 AND OLD.estatus = 0 THEN SET NEW.borrado_por = NULL; SET NEW.fecha_borrado = NULL; END IF; BEGIN
            SET NEW.creado_por = OLD.creado_por;
            SET NEW.fecha_creacion = OLD.fecha_creacion;
            SET NEW.fecha_modificacion = NOW();
        END; END
$$
DELIMITER ;

-- --------------------------------------------------------

--
-- Estructura de tabla para la tabla `municipios`
--

CREATE TABLE `municipios` (
  `ID_Municipio` int(11) NOT NULL,
  `ID_Estado` int(11) DEFAULT NULL,
  `Nombre_municipio` varchar(100) DEFAULT NULL,
  `creado_por` int(11) NOT NULL DEFAULT 1,
  `fecha_creacion` datetime NOT NULL DEFAULT current_timestamp(),
  `modificado_por` int(11) DEFAULT NULL,
  `fecha_modificacion` datetime DEFAULT NULL,
  `estatus` tinyint(1) NOT NULL DEFAULT 1,
  `borrado_por` int(11) DEFAULT NULL,
  `fecha_borrado` datetime DEFAULT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

--
-- Volcado de datos para la tabla `municipios`
--

INSERT INTO `municipios` (`ID_Municipio`, `ID_Estado`, `Nombre_municipio`, `creado_por`, `fecha_creacion`, `modificado_por`, `fecha_modificacion`, `estatus`, `borrado_por`, `fecha_borrado`) VALUES
(1, 1, 'Monclova', 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL),
(2, 1, 'Saltillo', 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL),
(3, 1, 'Torreón', 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL),
(4, 1, 'Frontera', 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL),
(5, 1, 'Castaños', 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL),
(6, 1, 'Ramos Arizpe', 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL),
(7, 2, 'Monterrey', 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL),
(8, 2, 'San Nicolás de los Garza', 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL),
(9, 2, 'Guadalupe', 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL),
(10, 2, 'Apodaca', 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL),
(11, 2, 'San Pedro Garza García', 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL),
(12, 3, 'Guadalajara', 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL),
(13, 3, 'Zapopan', 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL),
(14, 3, 'Tlaquepaque', 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL),
(15, 4, 'Puebla', 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL),
(16, 4, 'Tehuacán', 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL),
(17, 4, 'San Martín Texmelucan', 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL),
(18, 5, 'Tlaxcala', 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL),
(19, 5, 'Apizaco', 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL),
(20, 5, 'Chiautempan', 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL),
(21, 6, 'León', 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL),
(22, 6, 'Celaya', 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL),
(23, 6, 'Irapuato', 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL),
(24, 7, 'Toluca', 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL),
(25, 7, 'Naucalpan de Juárez', 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL),
(26, 7, 'Tlalnepantla de Baz', 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL),
(27, 8, 'Iztapalapa', 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL),
(28, 8, 'Benito Juárez', 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL),
(29, 8, 'Azcapotzalco', 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL),
(30, 9, 'Querétaro', 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL),
(31, 9, 'San Juan del Río', 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL),
(32, 10, 'Laredo', 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL),
(33, 10, 'San Antonio', 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL);

--
-- Disparadores `municipios`
--
DELIMITER $$
CREATE TRIGGER `trg_municipios_auditoria_bu` BEFORE UPDATE ON `municipios` FOR EACH ROW BEGIN IF NEW.estatus = 0 AND OLD.estatus = 1 THEN SET NEW.fecha_borrado = IFNULL(NEW.fecha_borrado, NOW()); ELSEIF NEW.estatus = 1 AND OLD.estatus = 0 THEN SET NEW.borrado_por = NULL; SET NEW.fecha_borrado = NULL; END IF; BEGIN
            SET NEW.creado_por = OLD.creado_por;
            SET NEW.fecha_creacion = OLD.fecha_creacion;
            SET NEW.fecha_modificacion = NOW();
        END; END
$$
DELIMITER ;

-- --------------------------------------------------------

--
-- Estructura de tabla para la tabla `ordenes_compra`
--

CREATE TABLE `ordenes_compra` (
  `ID_Orden` int(11) NOT NULL,
  `ID_Proveedor` int(11) DEFAULT NULL,
  `Fecha_Emision` date DEFAULT NULL,
  `ID_Moneda` int(11) DEFAULT NULL,
  `ID_EstatusOC` int(11) DEFAULT NULL,
  `Total_Orden` decimal(12,2) DEFAULT NULL,
  `creado_por` int(11) NOT NULL DEFAULT 1,
  `fecha_creacion` datetime NOT NULL DEFAULT current_timestamp(),
  `modificado_por` int(11) DEFAULT NULL,
  `fecha_modificacion` datetime DEFAULT NULL,
  `estatus` tinyint(1) NOT NULL DEFAULT 1,
  `borrado_por` int(11) DEFAULT NULL,
  `fecha_borrado` datetime DEFAULT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

--
-- Volcado de datos para la tabla `ordenes_compra`
--

INSERT INTO `ordenes_compra` (`ID_Orden`, `ID_Proveedor`, `Fecha_Emision`, `ID_Moneda`, `ID_EstatusOC`, `Total_Orden`, `creado_por`, `fecha_creacion`, `modificado_por`, `fecha_modificacion`, `estatus`, `borrado_por`, `fecha_borrado`) VALUES
(1, 5, '2026-05-08', 2, 8, 11787.69, 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL),
(2, 2, '2026-10-17', 2, 8, 30258.86, 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL),
(3, 4, '2026-08-01', 3, 8, 56347.62, 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL),
(4, 10, '2026-03-28', 2, 8, 18654.66, 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL),
(5, 4, '2026-07-10', 1, 7, 49404.49, 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL),
(6, 4, '2026-03-24', 1, 8, 54012.02, 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL),
(7, 1, '2026-09-06', 2, 8, 29684.76, 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL),
(8, 2, '2026-11-04', 1, 4, 7878.26, 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL),
(9, 11, '2026-07-12', 1, 8, 25299.45, 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL),
(10, 5, '2026-09-03', 1, 4, 93431.99, 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL),
(11, 9, '2026-10-25', 1, 8, 26468.62, 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL),
(12, 12, '2026-06-02', 1, 8, 9750.70, 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL),
(13, 5, '2026-07-22', 1, 8, 20942.92, 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL),
(14, 1, '2026-10-20', 1, 4, 7577.32, 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL),
(15, 1, '2026-09-12', 3, 8, 30677.57, 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL),
(16, 7, '2026-09-22', 1, 8, 33271.48, 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL),
(17, 8, '2026-10-12', 1, 8, 10827.53, 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL),
(18, 12, '2026-05-22', 1, 8, 18045.17, 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL),
(19, 3, '2026-05-22', 2, 4, 16191.26, 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL),
(20, 9, '2026-04-21', 2, 8, 23813.02, 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL),
(21, 6, '2026-10-15', 2, 8, 7243.23, 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL),
(22, 11, '2026-09-08', 1, 8, 63280.67, 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL),
(23, 1, '2026-10-04', 1, 8, 30058.86, 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL),
(24, 7, '2026-04-17', 1, 7, 25578.04, 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL),
(25, 7, '2026-10-18', 1, 8, 37424.55, 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL);

--
-- Disparadores `ordenes_compra`
--
DELIMITER $$
CREATE TRIGGER `trg_ordenes_compra_auditoria_bu` BEFORE UPDATE ON `ordenes_compra` FOR EACH ROW BEGIN IF NEW.estatus = 0 AND OLD.estatus = 1 THEN SET NEW.fecha_borrado = IFNULL(NEW.fecha_borrado, NOW()); ELSEIF NEW.estatus = 1 AND OLD.estatus = 0 THEN SET NEW.borrado_por = NULL; SET NEW.fecha_borrado = NULL; END IF; BEGIN
            SET NEW.creado_por = OLD.creado_por;
            SET NEW.fecha_creacion = OLD.fecha_creacion;
            SET NEW.fecha_modificacion = NOW();
        END; END
$$
DELIMITER ;

-- --------------------------------------------------------

--
-- Estructura de tabla para la tabla `ordenes_servicio`
--

CREATE TABLE `ordenes_servicio` (
  `ID_OrdenServicio` int(11) NOT NULL,
  `ID_Equipo` int(11) DEFAULT NULL,
  `ID_TipoServicios` int(11) DEFAULT NULL,
  `Fecha_Recepcion` datetime DEFAULT NULL,
  `FechaEntrega_Estimada` datetime DEFAULT NULL,
  `ID_EstatusServicio` int(11) DEFAULT NULL,
  `FallaReportada` varchar(255) DEFAULT NULL,
  `Costo_Mano_Obra` decimal(10,2) DEFAULT NULL,
  `creado_por` int(11) NOT NULL DEFAULT 1,
  `fecha_creacion` datetime NOT NULL DEFAULT current_timestamp(),
  `modificado_por` int(11) DEFAULT NULL,
  `fecha_modificacion` datetime DEFAULT NULL,
  `estatus` tinyint(1) NOT NULL DEFAULT 1,
  `borrado_por` int(11) DEFAULT NULL,
  `fecha_borrado` datetime DEFAULT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

--
-- Volcado de datos para la tabla `ordenes_servicio`
--

INSERT INTO `ordenes_servicio` (`ID_OrdenServicio`, `ID_Equipo`, `ID_TipoServicios`, `Fecha_Recepcion`, `FechaEntrega_Estimada`, `ID_EstatusServicio`, `FallaReportada`, `Costo_Mano_Obra`, `creado_por`, `fecha_creacion`, `modificado_por`, `fecha_modificacion`, `estatus`, `borrado_por`, `fecha_borrado`) VALUES
(2, 4, 4, '2026-12-08 07:09:21', '2026-12-15 00:00:00', 3, 'Ejemplo de taller: calibración de la proyección lineal y revisión del conjunto óptico.', 0.00, 1, '2026-12-08 07:09:21', 1, '2026-12-08 07:09:21', 1, NULL, NULL);

--
-- Disparadores `ordenes_servicio`
--
DELIMITER $$
CREATE TRIGGER `trg_ordenes_servicio_auditoria_bu` BEFORE UPDATE ON `ordenes_servicio` FOR EACH ROW BEGIN IF NEW.estatus = 0 AND OLD.estatus = 1 THEN SET NEW.fecha_borrado = IFNULL(NEW.fecha_borrado, NOW()); ELSEIF NEW.estatus = 1 AND OLD.estatus = 0 THEN SET NEW.borrado_por = NULL; SET NEW.fecha_borrado = NULL; END IF; BEGIN
            SET NEW.creado_por = OLD.creado_por;
            SET NEW.fecha_creacion = OLD.fecha_creacion;
            SET NEW.fecha_modificacion = NOW();
        END; END
$$
DELIMITER ;

-- --------------------------------------------------------

--
-- Estructura de tabla para la tabla `pagos_cliente`
--

CREATE TABLE `pagos_cliente` (
  `ID_Pago` int(11) NOT NULL,
  `ID_Factura` int(11) DEFAULT NULL,
  `FechaPago` datetime DEFAULT NULL,
  `Monto_Pagado` decimal(12,2) DEFAULT NULL,
  `ID_MetodoPago` int(11) DEFAULT NULL,
  `Comprobante` varchar(200) DEFAULT NULL,
  `creado_por` int(11) NOT NULL DEFAULT 1,
  `fecha_creacion` datetime NOT NULL DEFAULT current_timestamp(),
  `modificado_por` int(11) DEFAULT NULL,
  `fecha_modificacion` datetime DEFAULT NULL,
  `estatus` tinyint(1) NOT NULL DEFAULT 1,
  `borrado_por` int(11) DEFAULT NULL,
  `fecha_borrado` datetime DEFAULT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

--
-- Volcado de datos para la tabla `pagos_cliente`
--

INSERT INTO `pagos_cliente` (`ID_Pago`, `ID_Factura`, `FechaPago`, `Monto_Pagado`, `ID_MetodoPago`, `Comprobante`, `creado_por`, `fecha_creacion`, `modificado_por`, `fecha_modificacion`, `estatus`, `borrado_por`, `fecha_borrado`) VALUES
(1, 1, '2026-12-07 22:00:47', 666.20, 3, 'SIM-PED-1', 2, '2026-12-07 22:00:47', 1, '2026-12-07 22:27:10', 1, NULL, NULL),
(2, 2, '2026-12-07 22:01:13', 4635.36, 4, 'SIM-PED-2', 2, '2026-12-07 22:01:13', 1, '2026-12-07 22:27:10', 1, NULL, NULL);

--
-- Disparadores `pagos_cliente`
--
DELIMITER $$
CREATE TRIGGER `trg_pagos_cliente_auditoria_bu` BEFORE UPDATE ON `pagos_cliente` FOR EACH ROW BEGIN IF NEW.estatus = 0 AND OLD.estatus = 1 THEN SET NEW.fecha_borrado = IFNULL(NEW.fecha_borrado, NOW()); ELSEIF NEW.estatus = 1 AND OLD.estatus = 0 THEN SET NEW.borrado_por = NULL; SET NEW.fecha_borrado = NULL; END IF; BEGIN
            SET NEW.creado_por = OLD.creado_por;
            SET NEW.fecha_creacion = OLD.fecha_creacion;
            SET NEW.fecha_modificacion = NOW();
        END; END
$$
DELIMITER ;

-- --------------------------------------------------------

--
-- Estructura de tabla para la tabla `pagos_proveedor`
--

CREATE TABLE `pagos_proveedor` (
  `ID_Pago` int(11) NOT NULL,
  `ID_CuentaPagar` int(11) DEFAULT NULL,
  `Fecha_Pago` datetime DEFAULT NULL,
  `Monto_Pagado` decimal(12,2) DEFAULT NULL,
  `ID_MetodoPago` int(11) DEFAULT NULL,
  `Referencia_Pago` varchar(100) DEFAULT NULL,
  `creado_por` int(11) NOT NULL DEFAULT 1,
  `fecha_creacion` datetime NOT NULL DEFAULT current_timestamp(),
  `modificado_por` int(11) DEFAULT NULL,
  `fecha_modificacion` datetime DEFAULT NULL,
  `estatus` tinyint(1) NOT NULL DEFAULT 1,
  `borrado_por` int(11) DEFAULT NULL,
  `fecha_borrado` datetime DEFAULT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

--
-- Volcado de datos para la tabla `pagos_proveedor`
--

INSERT INTO `pagos_proveedor` (`ID_Pago`, `ID_CuentaPagar`, `Fecha_Pago`, `Monto_Pagado`, `ID_MetodoPago`, `Referencia_Pago`, `creado_por`, `fecha_creacion`, `modificado_por`, `fecha_modificacion`, `estatus`, `borrado_por`, `fecha_borrado`) VALUES
(1, 1, '2026-06-11 00:56:09', 4222.68, 4, 'REF-693418', 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL),
(2, 1, '2026-06-21 00:56:09', 7565.01, 2, 'REF-278240', 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL),
(3, 2, '2026-11-12 16:51:09', 30258.86, 4, 'REF-211834', 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL),
(4, 3, '2026-08-25 22:29:09', 8493.85, 4, 'REF-284171', 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL),
(5, 3, '2026-08-08 22:29:09', 11824.21, 2, 'REF-924718', 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL),
(6, 4, '2026-04-21 05:18:09', 18654.66, 1, 'REF-807617', 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL),
(7, 5, '2026-03-25 23:43:09', 54012.02, 1, 'REF-925013', 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL),
(8, 7, '2026-11-12 16:51:09', 7878.26, 6, 'REF-646781', 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL),
(9, 8, '2026-07-23 20:50:09', 25299.45, 4, 'REF-427704', 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL),
(10, 11, '2026-07-12 19:10:09', 3539.15, 1, 'REF-806707', 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL),
(11, 11, '2026-06-08 19:10:09', 6211.55, 3, 'REF-564637', 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL),
(12, 12, '2026-08-06 01:13:09', 10744.41, 5, 'REF-685864', 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL),
(13, 12, '2026-09-14 01:13:09', 10198.51, 6, 'REF-945362', 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL),
(14, 13, '2026-11-12 16:51:09', 3593.70, 5, 'REF-182467', 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL),
(15, 13, '2026-11-12 16:51:09', 3983.62, 3, 'REF-882033', 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL),
(16, 16, '2026-10-22 06:06:09', 4396.64, 3, 'REF-185461', 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL),
(17, 18, '2026-05-30 05:55:09', 16191.26, 5, 'REF-398768', 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL),
(18, 19, '2026-05-24 02:37:09', 23813.02, 2, 'REF-971415', 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL),
(19, 20, '2026-11-12 16:51:09', 4592.10, 6, 'REF-738457', 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL),
(20, 20, '2026-11-12 16:51:09', 2651.13, 4, 'REF-216587', 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL),
(21, 21, '2026-09-30 07:44:09', 25087.65, 6, 'REF-208699', 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL),
(22, 21, '2026-10-03 07:44:09', 38193.02, 5, 'REF-870899', 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL),
(23, 22, '2026-11-12 16:51:09', 30058.86, 3, 'REF-386488', 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL),
(24, 23, '2026-10-24 06:09:09', 16352.40, 3, 'REF-565504', 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL);

--
-- Disparadores `pagos_proveedor`
--
DELIMITER $$
CREATE TRIGGER `trg_pagos_proveedor_auditoria_bu` BEFORE UPDATE ON `pagos_proveedor` FOR EACH ROW BEGIN IF NEW.estatus = 0 AND OLD.estatus = 1 THEN SET NEW.fecha_borrado = IFNULL(NEW.fecha_borrado, NOW()); ELSEIF NEW.estatus = 1 AND OLD.estatus = 0 THEN SET NEW.borrado_por = NULL; SET NEW.fecha_borrado = NULL; END IF; BEGIN
            SET NEW.creado_por = OLD.creado_por;
            SET NEW.fecha_creacion = OLD.fecha_creacion;
            SET NEW.fecha_modificacion = NOW();
        END; END
$$
DELIMITER ;

-- --------------------------------------------------------

--
-- Estructura de tabla para la tabla `paises`
--

CREATE TABLE `paises` (
  `ID_Pais` int(11) NOT NULL,
  `Nombre_Pais` varchar(100) DEFAULT NULL,
  `Codigo_ISO` varchar(10) DEFAULT NULL,
  `creado_por` int(11) NOT NULL DEFAULT 1,
  `fecha_creacion` datetime NOT NULL DEFAULT current_timestamp(),
  `modificado_por` int(11) DEFAULT NULL,
  `fecha_modificacion` datetime DEFAULT NULL,
  `estatus` tinyint(1) NOT NULL DEFAULT 1,
  `borrado_por` int(11) DEFAULT NULL,
  `fecha_borrado` datetime DEFAULT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

--
-- Volcado de datos para la tabla `paises`
--

INSERT INTO `paises` (`ID_Pais`, `Nombre_Pais`, `Codigo_ISO`, `creado_por`, `fecha_creacion`, `modificado_por`, `fecha_modificacion`, `estatus`, `borrado_por`, `fecha_borrado`) VALUES
(1, 'México', 'MX', 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL),
(2, 'Estados Unidos', 'US', 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL),
(3, 'Alemania', 'DE', 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL),
(4, 'Italia', 'IT', 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL),
(5, 'China', 'CN', 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL),
(6, 'Japón', 'JP', 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL),
(7, 'España', 'ES', 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL);

--
-- Disparadores `paises`
--
DELIMITER $$
CREATE TRIGGER `trg_paises_auditoria_bu` BEFORE UPDATE ON `paises` FOR EACH ROW BEGIN IF NEW.estatus = 0 AND OLD.estatus = 1 THEN SET NEW.fecha_borrado = IFNULL(NEW.fecha_borrado, NOW()); ELSEIF NEW.estatus = 1 AND OLD.estatus = 0 THEN SET NEW.borrado_por = NULL; SET NEW.fecha_borrado = NULL; END IF; BEGIN
            SET NEW.creado_por = OLD.creado_por;
            SET NEW.fecha_creacion = OLD.fecha_creacion;
            SET NEW.fecha_modificacion = NOW();
        END; END
$$
DELIMITER ;

-- --------------------------------------------------------

--
-- Estructura de tabla para la tabla `paqueterias`
--

CREATE TABLE `paqueterias` (
  `ID_Paqueteria` int(11) NOT NULL,
  `Nombre_Empresa` varchar(100) DEFAULT NULL,
  `creado_por` int(11) NOT NULL DEFAULT 1,
  `fecha_creacion` datetime NOT NULL DEFAULT current_timestamp(),
  `modificado_por` int(11) DEFAULT NULL,
  `fecha_modificacion` datetime DEFAULT NULL,
  `estatus` tinyint(1) NOT NULL DEFAULT 1,
  `borrado_por` int(11) DEFAULT NULL,
  `fecha_borrado` datetime DEFAULT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

--
-- Volcado de datos para la tabla `paqueterias`
--

INSERT INTO `paqueterias` (`ID_Paqueteria`, `Nombre_Empresa`, `creado_por`, `fecha_creacion`, `modificado_por`, `fecha_modificacion`, `estatus`, `borrado_por`, `fecha_borrado`) VALUES
(1, 'Estafeta', 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL),
(2, 'DHL Express', 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL),
(3, 'FedEx', 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL),
(4, 'Paquetexpress', 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL),
(5, 'Redpack', 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL),
(6, 'Tres Guerras', 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL);

--
-- Disparadores `paqueterias`
--
DELIMITER $$
CREATE TRIGGER `trg_paqueterias_auditoria_bu` BEFORE UPDATE ON `paqueterias` FOR EACH ROW BEGIN IF NEW.estatus = 0 AND OLD.estatus = 1 THEN SET NEW.fecha_borrado = IFNULL(NEW.fecha_borrado, NOW()); ELSEIF NEW.estatus = 1 AND OLD.estatus = 0 THEN SET NEW.borrado_por = NULL; SET NEW.fecha_borrado = NULL; END IF; BEGIN
            SET NEW.creado_por = OLD.creado_por;
            SET NEW.fecha_creacion = OLD.fecha_creacion;
            SET NEW.fecha_modificacion = NOW();
        END; END
$$
DELIMITER ;

-- --------------------------------------------------------

--
-- Estructura de tabla para la tabla `pedidos`
--

CREATE TABLE `pedidos` (
  `ID_Pedido` int(11) NOT NULL,
  `ID_Usuario` int(11) NOT NULL,
  `ID_Cliente` int(11) NOT NULL,
  `total` decimal(10,2) NOT NULL,
  `fecha` datetime DEFAULT current_timestamp(),
  `ID_EstatusPedido` int(11) NOT NULL DEFAULT 1,
  `cantidad` int(11) NOT NULL,
  `subtotal` decimal(10,2) NOT NULL,
  `creado_por` int(11) NOT NULL DEFAULT 1,
  `fecha_creacion` datetime NOT NULL DEFAULT current_timestamp(),
  `modificado_por` int(11) DEFAULT NULL,
  `fecha_modificacion` datetime DEFAULT NULL,
  `estatus` tinyint(1) NOT NULL DEFAULT 1,
  `borrado_por` int(11) DEFAULT NULL,
  `fecha_borrado` datetime DEFAULT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

--
-- Volcado de datos para la tabla `pedidos`
--

INSERT INTO `pedidos` (`ID_Pedido`, `ID_Usuario`, `ID_Cliente`, `total`, `fecha`, `ID_EstatusPedido`, `cantidad`, `subtotal`, `creado_por`, `fecha_creacion`, `modificado_por`, `fecha_modificacion`, `estatus`, `borrado_por`, `fecha_borrado`) VALUES
(1, 2, 1, 666.20, '2026-12-07 22:00:47', 2, 5, 445.00, 2, '2026-12-07 22:00:47', NULL, NULL, 1, NULL, NULL),
(2, 2, 1, 4635.36, '2026-12-07 22:01:13', 2, 4, 3996.00, 2, '2026-12-07 22:01:13', NULL, NULL, 1, NULL, NULL);

--
-- Disparadores `pedidos`
--
DELIMITER $$
CREATE TRIGGER `trg_pedidos_auditoria_bu` BEFORE UPDATE ON `pedidos` FOR EACH ROW BEGIN IF NEW.estatus = 0 AND OLD.estatus = 1 THEN SET NEW.fecha_borrado = IFNULL(NEW.fecha_borrado, NOW()); ELSEIF NEW.estatus = 1 AND OLD.estatus = 0 THEN SET NEW.borrado_por = NULL; SET NEW.fecha_borrado = NULL; END IF; BEGIN
            SET NEW.creado_por = OLD.creado_por;
            SET NEW.fecha_creacion = OLD.fecha_creacion;
            SET NEW.fecha_modificacion = NOW();
        END; END
$$
DELIMITER ;

-- --------------------------------------------------------

--
-- Estructura de tabla para la tabla `productos`
--

CREATE TABLE `productos` (
  `ID_Producto` int(11) NOT NULL,
  `sku` varchar(50) DEFAULT NULL,
  `nombre` varchar(150) NOT NULL,
  `precio` decimal(10,2) NOT NULL,
  `categoria` varchar(50) NOT NULL,
  `descripcion` text NOT NULL,
  `imagen` varchar(100) NOT NULL,
  `creado_por` int(11) NOT NULL DEFAULT 1,
  `fecha_creacion` datetime NOT NULL DEFAULT current_timestamp(),
  `modificado_por` int(11) DEFAULT NULL,
  `fecha_modificacion` datetime DEFAULT NULL,
  `estatus` tinyint(1) NOT NULL DEFAULT 1,
  `borrado_por` int(11) DEFAULT NULL,
  `fecha_borrado` datetime DEFAULT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

--
-- Volcado de datos para la tabla `productos`
--

INSERT INTO `productos` (`ID_Producto`, `sku`, `nombre`, `precio`, `categoria`, `descripcion`, `imagen`, `creado_por`, `fecha_creacion`, `modificado_por`, `fecha_modificacion`, `estatus`, `borrado_por`, `fecha_borrado`) VALUES
(1, 'AP30E', 'Dosificador de silicon líquido para hilo (Marca: LUNA INDUSTRIAL)', 99.00, 'Refacciones máquinas de coser industriales', 'Dosificador de silicon líquido para hilo, con base imantada para colocar en cualquier modelo y marca de máquinas de coser industriales, rectas, over y collarete. (no incluye silicon)', 'dosificador.jpg', 1, '2026-11-23 14:52:10', NULL, NULL, 1, NULL, NULL),
(2, 'UMD-EA1506', 'Gauge de costura y regla calibre (Marca: LUNA INDUSTRIAL)', 89.00, 'Refacciones máquinas de coser industriales', 'Kit de gauge de costura y calibre /regla de costura. UMD: medida de 1/16\" A 1\" (metal). EA-1506: regla/calibre de 10 cm (metal).', 'regla_gauge.jpg', 1, '2026-11-23 14:52:10', NULL, NULL, 1, NULL, NULL),
(3, 'AP11E', 'Aparato tensor de elástico (Marca: LUNA INDUSTRIAL)', 39.00, 'Refacciones máquinas de coser industriales', 'Accesorio para tensar elástico, se coloca en la tabla para orientar la posición y tensarlo con 2 tornillos. Para máquina recta, over o collarete.', 'tensor.jpg', 1, '2026-11-23 14:52:10', NULL, NULL, 1, NULL, NULL),
(4, '2T-TOWA', 'Carretes De Metal Para Máquina Recta (Marca: TOWA)', 29.00, 'Refacciones máquinas de coser industriales', 'Paquete de 10 carretes metálicos original (Towa Japonesa) para bobinas de máquinas de coser rectas industriales Brother.', 'carretes.jpg', 1, '2026-11-23 14:52:10', NULL, NULL, 1, NULL, NULL),
(5, '329-H', 'Cangrejo Para Máquina De Coser Recta Industrial', 19.00, 'Refacciones máquinas de coser industriales', 'Cangrejo de acero reforzado de alta resistencia para costura recta.', 'cangrejo-hirose.jpg', 1, '2026-11-23 14:52:10', NULL, NULL, 1, NULL, NULL),
(6, '71400002', 'Aceitera Accesorios (Marca: TAJIMA)', 129.00, 'Aceites y lubricantes', 'Aceitera accesorios original Tajima.', 'aceitera.jpg', 1, '2026-11-23 14:52:10', NULL, NULL, 1, NULL, NULL),
(7, '75010102', 'Aceite Tajima 1 Litro', 119.00, 'Aceites y lubricantes', 'Aceite especial para bordadoras Tajima. Presentación de 1 litro.', 'aceite_tajima.jpg', 1, '2026-11-23 14:52:10', NULL, NULL, 1, NULL, NULL),
(8, 'ALB-3014', 'Aceite Zoom Spout Lubricante (Marca: ALBACHEM)', 299.00, 'Aceites y lubricantes', 'Aceite mineral transparente. No mancha ni deja residuos. Boquilla telescópica patentada que penetra en partes mecánicas.', 'aceite_zoom.jpg', 1, '2026-11-23 14:52:10', NULL, NULL, 1, NULL, NULL),
(9, 'CD-20L', 'Aceite Para Máquinas Casa Díaz 20 Litros', 169.00, 'Aceites y lubricantes', 'Aceite base parafínica de alta calidad para mejor estabilidad ante altas temperaturas por trabajo continuo. Transparente y brillante.', 'aceite_cd20.jpg', 1, '2026-11-23 14:52:10', NULL, NULL, 1, NULL, NULL),
(10, 'CD-4L', 'Aceite Para Máquinas Casa Díaz 4 Litros', 299.00, 'Aceites y lubricantes', 'Aceite base parafínica de alta calidad. Presentación de 1 Galón (4 Litros). Transparente y brillante.', 'aceite_cd4.jpg', 1, '2026-11-23 14:52:10', NULL, NULL, 1, NULL, NULL),
(11, 'TUK-100520', 'Cinta Masking Tape Rojo 10 Pack 6mmx50m', 59.00, 'Cintas Adhesivas', 'Cinta de papel crepado con adhesivo de hule-resina de alta adhesión. Color Rojo. 1 paquete con 10 unidades.', 'masking_rojo.jpg', 1, '2026-11-23 14:52:10', NULL, NULL, 1, NULL, NULL),
(12, 'TUK-101102', 'Cinta Masking Tape 18 Pack 12mmx50m', 59.00, 'Cintas Adhesivas', 'Cinta de uso general papelero y ferretero de alta adhesión y fuerza de retención. 18 unidades.', 'masking_12mm.jpg', 1, '2026-11-23 14:52:10', NULL, NULL, 1, NULL, NULL),
(13, 'TUK-231235', 'Cinta De Empaque Transparente 6 Pack 72mmx150m', 79.00, 'Cintas Adhesivas', 'Cinta de empaque de polipropileno muy resistente a la tensión. Para cerrado de cajas de cartón. 6 unidades.', 'cinta_empaque.jpg', 1, '2026-11-23 14:52:10', NULL, NULL, 1, NULL, NULL),
(14, 'TUK-101035', 'Cinta Masking Tape 48mmx50m', 79.00, 'Cintas Adhesivas', 'Cinta masking tape de uso general 48mm x 50m. Alta fuerza de retención.', 'masking_48mm.jpg', 1, '2026-11-23 14:52:10', NULL, NULL, 1, NULL, NULL),
(15, 'TUK-101166', 'Cinta Masking Tape 10 Pack 6mmx50m', 49.00, 'Cintas Adhesivas', 'Cinta masking tape uso general 6mm x 50m. 1 paquete con 10 unidades.', 'masking_6mm.jpg', 1, '2026-11-23 14:52:10', NULL, NULL, 1, NULL, NULL),
(16, 'K-DS-1', 'Guía Láser Forma De Cruz (Marca: KEQIDS)', 699.00, 'Lámparas LED y punteros láser', 'Láser de alineación en forma de cruz. Para luz monofásica o trifásica. Incrementa la calidad en la costura o bordado.', 'laser_cruz.jpg', 1, '2026-11-23 14:52:10', NULL, NULL, 1, NULL, NULL),
(17, 'K-DS-1-PT', 'Guía Láser Forma De Punto (Marca: KEQIDS)', 499.00, 'Lámparas LED y punteros láser', 'Láser de alineación en forma de punto. Su precisión incrementa la calidad en los procesos textiles.', 'laser_punto.jpg', 1, '2026-11-23 14:52:10', NULL, NULL, 1, NULL, NULL),
(18, 'K-DS-1-LN', 'Guía Láser Forma De Línea (Marca: KEQIDS)', 999.00, 'Lámparas LED y punteros láser', 'Láser de alineación en forma de línea. Ideal para alinear cortes y costuras rectas.', 'laser_linea.jpg', 1, '2026-11-23 14:52:10', NULL, NULL, 1, NULL, NULL),
(19, 'K-DS-10DC', 'Lámpara de Led c/brazo móvil (Marca: KEQIDS)', 1499.00, 'Lámparas LED y punteros láser', 'Ahorra hasta un 90% de consumo. Más de 60,000 horas, no emite calor. Base magnética.', 'lampara_led1.jpg', 1, '2026-11-23 14:52:10', NULL, NULL, 1, NULL, NULL),
(20, 'K-DS-10-OH', 'Lámpara de Led c/brazo móvil Modelo OH', 1399.00, 'Lámparas LED y punteros láser', 'Alta durabilidad, base magnética, encendido instantáneo a su máxima potencia.', 'lampara_led2.jpg', 1, '2026-11-23 14:52:10', NULL, NULL, 1, NULL, NULL),
(21, 'BCI-601', 'Bobina Para Máquinas De Coser Recta Industrial', 79.00, 'Refacciones máquinas de coser industriales', 'Bobina Towa original, para máquinas de coser rectas industriales.', 'producto-8078a043d0faa95f4919712ee735fd38.jpg', 1, '2026-11-26 13:35:19', NULL, NULL, 1, NULL, NULL),
(23, 'REF-LED-01', 'Diodo emisor láser rojo 650nm para guía óptica', 145.00, 'Refacciones para lámparas LED y láser', 'Refacción interna de servicio técnico para equipos LED y láser.', '', 1, '2026-12-08 07:09:21', NULL, NULL, 1, NULL, NULL),
(24, 'REF-LED-02', 'Driver regulador de voltaje 12V/24V para lámpara LED', 180.00, 'Refacciones para lámparas LED y láser', 'Refacción interna de servicio técnico para equipos LED y láser.', '', 1, '2026-12-08 07:09:21', NULL, NULL, 1, NULL, NULL),
(25, 'REF-LED-03', 'Lente óptico colimador de línea/cruz de precisión', 120.00, 'Refacciones para lámparas LED y láser', 'Refacción interna de servicio técnico para equipos LED y láser.', '', 1, '2026-12-08 07:09:21', NULL, NULL, 1, NULL, NULL),
(26, 'REF-LED-04', 'Brazo flexible cuello de ganso metálico de repuesto', 210.00, 'Refacciones para lámparas LED y láser', 'Refacción interna de servicio técnico para equipos LED y láser.', '', 1, '2026-12-08 07:09:21', NULL, NULL, 1, NULL, NULL),
(27, 'REF-LED-05', 'Base magnética con interruptor sellado para lámpara industrial', 165.00, 'Refacciones para lámparas LED y láser', 'Refacción interna de servicio técnico para equipos LED y láser.', '', 1, '2026-12-08 07:09:21', NULL, NULL, 1, NULL, NULL),
(29, 'hd384', 'sol', 222.00, 'Refacciones máquinas de coser industriales', 'frgnhwejmdfrihnwj', 'producto-a6a8feaacb80b6f32c4854fe66799d35.png', 1, '2026-12-08 10:58:05', 1, '2026-12-08 10:58:31', 0, 1, '2026-12-08 10:58:31');

--
-- Disparadores `productos`
--
DELIMITER $$
CREATE TRIGGER `trg_productos_auditoria_bu` BEFORE UPDATE ON `productos` FOR EACH ROW BEGIN IF NEW.estatus = 0 AND OLD.estatus = 1 THEN SET NEW.fecha_borrado = IFNULL(NEW.fecha_borrado, NOW()); ELSEIF NEW.estatus = 1 AND OLD.estatus = 0 THEN SET NEW.borrado_por = NULL; SET NEW.fecha_borrado = NULL; END IF; BEGIN
            SET NEW.creado_por = OLD.creado_por;
            SET NEW.fecha_creacion = OLD.fecha_creacion;
            SET NEW.fecha_modificacion = NOW();
        END; END
$$
DELIMITER ;

-- --------------------------------------------------------

--
-- Estructura de tabla para la tabla `proveedores`
--

CREATE TABLE `proveedores` (
  `ID_Proveedor` int(11) NOT NULL,
  `Razon_Social` varchar(150) DEFAULT NULL,
  `RFC` varchar(20) DEFAULT NULL,
  `ID_Condicion` int(11) DEFAULT NULL,
  `ID_EstatusEntidad` int(11) DEFAULT NULL,
  `creado_por` int(11) NOT NULL DEFAULT 1,
  `fecha_creacion` datetime NOT NULL DEFAULT current_timestamp(),
  `modificado_por` int(11) DEFAULT NULL,
  `fecha_modificacion` datetime DEFAULT NULL,
  `estatus` tinyint(1) NOT NULL DEFAULT 1,
  `borrado_por` int(11) DEFAULT NULL,
  `fecha_borrado` datetime DEFAULT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

--
-- Volcado de datos para la tabla `proveedores`
--

INSERT INTO `proveedores` (`ID_Proveedor`, `Razon_Social`, `RFC`, `ID_Condicion`, `ID_EstatusEntidad`, `creado_por`, `fecha_creacion`, `modificado_por`, `fecha_modificacion`, `estatus`, `borrado_por`, `fecha_borrado`) VALUES
(1, 'Refacciones Casares S. de R.L. de C.V.', 'PXN1112015E7', 4, 2, 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL),
(2, 'Comercializadora del Río S.A. de C.V.', 'MRW280611VIW', 3, 1, 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL),
(3, 'Distribuidora Godínez S. de R.L. de C.V.', 'RVZ781213FTZ', 2, 1, 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL),
(4, 'Maquinaria y Repuestos Moreno S.A. de C.V.', 'MXB2009024HQ', 3, 2, 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL),
(5, 'Maquinaria y Repuestos Pulido S. de R.L. de C.V.', 'OCK1305310IJ', 5, 1, 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL),
(6, 'Comercializadora Velásquez S. de R.L. de C.V.', 'SMW6904159SY', 4, 1, 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL),
(7, 'Maquinaria y Repuestos Perales S. de R.L. de C.V.', 'DMA500407TKC', 2, 1, 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL),
(8, 'Suministros Industriales Meléndez S. de R.L. de C.V.', 'ZTO3404032KU', 4, 1, 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL),
(9, 'Comercializadora Nájera S.A. de C.V.', 'NDH221109V28', 5, 2, 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL),
(10, 'Importadora Pulido S.A. de C.V.', 'MQC910103S6X', 4, 1, 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL),
(11, 'Suministros Industriales Ortiz S. de R.L. de C.V.', 'XKH53020294U', 3, 1, 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL),
(12, 'Comercializadora Merino S. de R.L. de C.V.', 'FCQ1611255LY', 4, 2, 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL);

--
-- Disparadores `proveedores`
--
DELIMITER $$
CREATE TRIGGER `trg_proveedores_auditoria_bu` BEFORE UPDATE ON `proveedores` FOR EACH ROW BEGIN IF NEW.estatus = 0 AND OLD.estatus = 1 THEN SET NEW.fecha_borrado = IFNULL(NEW.fecha_borrado, NOW()); ELSEIF NEW.estatus = 1 AND OLD.estatus = 0 THEN SET NEW.borrado_por = NULL; SET NEW.fecha_borrado = NULL; END IF; BEGIN
            SET NEW.creado_por = OLD.creado_por;
            SET NEW.fecha_creacion = OLD.fecha_creacion;
            SET NEW.fecha_modificacion = NOW();
        END; END
$$
DELIMITER ;

-- --------------------------------------------------------

--
-- Estructura de tabla para la tabla `puestos`
--

CREATE TABLE `puestos` (
  `ID_Puesto` int(11) NOT NULL,
  `ID_Departamento` int(11) DEFAULT NULL,
  `NombrePuesto` varchar(100) DEFAULT NULL,
  `SalarioBase` decimal(10,2) DEFAULT NULL,
  `creado_por` int(11) NOT NULL DEFAULT 1,
  `fecha_creacion` datetime NOT NULL DEFAULT current_timestamp(),
  `modificado_por` int(11) DEFAULT NULL,
  `fecha_modificacion` datetime DEFAULT NULL,
  `estatus` tinyint(1) NOT NULL DEFAULT 1,
  `borrado_por` int(11) DEFAULT NULL,
  `fecha_borrado` datetime DEFAULT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

--
-- Volcado de datos para la tabla `puestos`
--

INSERT INTO `puestos` (`ID_Puesto`, `ID_Departamento`, `NombrePuesto`, `SalarioBase`, `creado_por`, `fecha_creacion`, `modificado_por`, `fecha_modificacion`, `estatus`, `borrado_por`, `fecha_borrado`) VALUES
(1, 1, 'Gerente de ventas', 28000.00, 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL),
(2, 1, 'Ejecutivo de ventas', 14000.00, 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL),
(3, 1, 'Asesor de refacciones', 11000.00, 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL),
(4, 2, 'Jefe de compras', 25000.00, 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL),
(5, 2, 'Comprador', 15000.00, 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL),
(6, 3, 'Jefe de almacén', 18000.00, 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL),
(7, 3, 'Almacenista', 10000.00, 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL),
(8, 3, 'Montacarguista', 11000.00, 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL),
(9, 4, 'Supervisor de servicio', 24000.00, 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL),
(10, 4, 'Técnico mecánico', 16000.00, 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL),
(11, 4, 'Técnico electricista', 16500.00, 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL),
(12, 4, 'Técnico de telares', 17000.00, 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL),
(13, 5, 'Director general', 60000.00, 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL),
(14, 5, 'Asistente administrativo', 9500.00, 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL),
(15, 6, 'Coordinador de logística', 17000.00, 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL),
(16, 6, 'Chofer repartidor', 10500.00, 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL),
(17, 7, 'Contador general', 26000.00, 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL),
(18, 7, 'Auxiliar contable', 11500.00, 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL);

--
-- Disparadores `puestos`
--
DELIMITER $$
CREATE TRIGGER `trg_puestos_auditoria_bu` BEFORE UPDATE ON `puestos` FOR EACH ROW BEGIN IF NEW.estatus = 0 AND OLD.estatus = 1 THEN SET NEW.fecha_borrado = IFNULL(NEW.fecha_borrado, NOW()); ELSEIF NEW.estatus = 1 AND OLD.estatus = 0 THEN SET NEW.borrado_por = NULL; SET NEW.fecha_borrado = NULL; END IF; BEGIN
            SET NEW.creado_por = OLD.creado_por;
            SET NEW.fecha_creacion = OLD.fecha_creacion;
            SET NEW.fecha_modificacion = NOW();
        END; END
$$
DELIMITER ;

-- --------------------------------------------------------

--
-- Estructura de tabla para la tabla `recepciones_mercancia`
--

CREATE TABLE `recepciones_mercancia` (
  `ID_Recepcion` int(11) NOT NULL,
  `ID_Orden` int(11) DEFAULT NULL,
  `Fecha_Recepcion` datetime DEFAULT NULL,
  `ID_Almacen` int(11) DEFAULT NULL,
  `Numero_Remision_Proveedor` varchar(50) DEFAULT NULL,
  `creado_por` int(11) NOT NULL DEFAULT 1,
  `fecha_creacion` datetime NOT NULL DEFAULT current_timestamp(),
  `modificado_por` int(11) DEFAULT NULL,
  `fecha_modificacion` datetime DEFAULT NULL,
  `estatus` tinyint(1) NOT NULL DEFAULT 1,
  `borrado_por` int(11) DEFAULT NULL,
  `fecha_borrado` datetime DEFAULT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

--
-- Volcado de datos para la tabla `recepciones_mercancia`
--

INSERT INTO `recepciones_mercancia` (`ID_Recepcion`, `ID_Orden`, `Fecha_Recepcion`, `ID_Almacen`, `Numero_Remision_Proveedor`, `creado_por`, `fecha_creacion`, `modificado_por`, `fecha_modificacion`, `estatus`, `borrado_por`, `fecha_borrado`) VALUES
(1, 1, '2026-06-02 00:56:09', 1, 'REM-68153', 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL),
(2, 2, '2026-10-29 20:56:09', 5, 'REM-30706', 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL),
(3, 3, '2026-08-13 22:29:09', 2, 'REM-89569', 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL),
(4, 4, '2026-04-12 05:18:09', 5, 'REM-57942', 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL),
(5, 6, '2026-04-03 23:43:09', 3, 'REM-23022', 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL),
(6, 7, '2026-09-28 12:01:09', 1, 'REM-46342', 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL),
(7, 9, '2026-08-03 20:50:09', 5, 'REM-48652', 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL),
(8, 11, '2026-11-12 16:51:09', 3, 'REM-25058', 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL),
(9, 12, '2026-06-05 19:10:09', 1, 'REM-79531', 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL),
(10, 13, '2026-08-13 01:13:09', 1, 'REM-11007', 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL),
(11, 15, '2026-10-05 06:02:09', 2, 'REM-40968', 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL),
(12, 16, '2026-10-06 20:20:09', 3, 'REM-20057', 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL),
(13, 17, '2026-10-25 06:06:09', 5, 'REM-16863', 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL),
(14, 18, '2026-06-05 11:53:09', 3, 'REM-33627', 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL),
(15, 20, '2026-04-28 02:37:09', 3, 'REM-16839', 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL),
(16, 21, '2026-11-07 08:59:09', 3, 'REM-29142', 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL),
(17, 22, '2026-09-16 07:44:09', 1, 'REM-78614', 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL),
(18, 23, '2026-10-13 15:29:09', 1, 'REM-51365', 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL),
(19, 25, '2026-11-10 06:09:09', 4, 'REM-57619', 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL);

--
-- Disparadores `recepciones_mercancia`
--
DELIMITER $$
CREATE TRIGGER `trg_recepciones_mercancia_auditoria_bu` BEFORE UPDATE ON `recepciones_mercancia` FOR EACH ROW BEGIN IF NEW.estatus = 0 AND OLD.estatus = 1 THEN SET NEW.fecha_borrado = IFNULL(NEW.fecha_borrado, NOW()); ELSEIF NEW.estatus = 1 AND OLD.estatus = 0 THEN SET NEW.borrado_por = NULL; SET NEW.fecha_borrado = NULL; END IF; BEGIN
            SET NEW.creado_por = OLD.creado_por;
            SET NEW.fecha_creacion = OLD.fecha_creacion;
            SET NEW.fecha_modificacion = NOW();
        END; END
$$
DELIMITER ;

-- --------------------------------------------------------

--
-- Estructura de tabla para la tabla `refacciones_usadas_servicio`
--

CREATE TABLE `refacciones_usadas_servicio` (
  `ID_UsoRefaccion` int(11) NOT NULL,
  `ID_OrdenServicio` int(11) DEFAULT NULL,
  `ID_Pieza` int(11) DEFAULT NULL,
  `Cantidad` int(11) DEFAULT NULL,
  `subtotal` decimal(10,2) DEFAULT NULL,
  `creado_por` int(11) NOT NULL DEFAULT 1,
  `fecha_creacion` datetime NOT NULL DEFAULT current_timestamp(),
  `modificado_por` int(11) DEFAULT NULL,
  `fecha_modificacion` datetime DEFAULT NULL,
  `estatus` tinyint(1) NOT NULL DEFAULT 1,
  `borrado_por` int(11) DEFAULT NULL,
  `fecha_borrado` datetime DEFAULT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

--
-- Volcado de datos para la tabla `refacciones_usadas_servicio`
--

INSERT INTO `refacciones_usadas_servicio` (`ID_UsoRefaccion`, `ID_OrdenServicio`, `ID_Pieza`, `Cantidad`, `subtotal`, `creado_por`, `fecha_creacion`, `modificado_por`, `fecha_modificacion`, `estatus`, `borrado_por`, `fecha_borrado`) VALUES
(1, 2, 23, 1, 145.00, 1, '2026-12-08 07:09:21', NULL, NULL, 1, NULL, NULL),
(2, 2, 24, 1, 180.00, 1, '2026-12-08 07:09:21', NULL, NULL, 1, NULL, NULL),
(3, 2, 25, 1, 120.00, 1, '2026-12-08 07:09:21', NULL, NULL, 1, NULL, NULL),
(4, 2, 26, 1, 210.00, 1, '2026-12-08 07:09:21', NULL, NULL, 1, NULL, NULL),
(5, 2, 27, 1, 165.00, 1, '2026-12-08 07:09:21', NULL, NULL, 1, NULL, NULL),
(6, 2, 23, 1, 145.00, 1, '2026-12-08 07:47:10', NULL, NULL, 1, NULL, NULL);

--
-- Disparadores `refacciones_usadas_servicio`
--
DELIMITER $$
CREATE TRIGGER `trg_refacciones_usadas_servicio_auditoria_bu` BEFORE UPDATE ON `refacciones_usadas_servicio` FOR EACH ROW BEGIN IF NEW.estatus = 0 AND OLD.estatus = 1 THEN SET NEW.fecha_borrado = IFNULL(NEW.fecha_borrado, NOW()); ELSEIF NEW.estatus = 1 AND OLD.estatus = 0 THEN SET NEW.borrado_por = NULL; SET NEW.fecha_borrado = NULL; END IF; BEGIN
            SET NEW.creado_por = OLD.creado_por;
            SET NEW.fecha_creacion = OLD.fecha_creacion;
            SET NEW.fecha_modificacion = NOW();
        END; END
$$
DELIMITER ;

-- --------------------------------------------------------

--
-- Estructura de tabla para la tabla `roles`
--

CREATE TABLE `roles` (
  `ID_Rol` int(11) NOT NULL,
  `rol` varchar(50) DEFAULT NULL,
  `Descripcion` varchar(150) DEFAULT NULL,
  `creado_por` int(11) NOT NULL DEFAULT 1,
  `fecha_creacion` datetime NOT NULL DEFAULT current_timestamp(),
  `modificado_por` int(11) DEFAULT NULL,
  `fecha_modificacion` datetime DEFAULT NULL,
  `estatus` tinyint(1) NOT NULL DEFAULT 1,
  `borrado_por` int(11) DEFAULT NULL,
  `fecha_borrado` datetime DEFAULT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

--
-- Volcado de datos para la tabla `roles`
--

INSERT INTO `roles` (`ID_Rol`, `rol`, `Descripcion`, `creado_por`, `fecha_creacion`, `modificado_por`, `fecha_modificacion`, `estatus`, `borrado_por`, `fecha_borrado`) VALUES
(1, 'Admin', 'Acceso total: agrega, edita y elimina productos y usuarios', 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL),
(2, 'Cliente', 'Inicia sesión y compra refacciones en la tienda en línea', 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL);

--
-- Disparadores `roles`
--
DELIMITER $$
CREATE TRIGGER `trg_roles_auditoria_bu` BEFORE UPDATE ON `roles` FOR EACH ROW BEGIN IF NEW.estatus = 0 AND OLD.estatus = 1 THEN SET NEW.fecha_borrado = IFNULL(NEW.fecha_borrado, NOW()); ELSEIF NEW.estatus = 1 AND OLD.estatus = 0 THEN SET NEW.borrado_por = NULL; SET NEW.fecha_borrado = NULL; END IF; BEGIN
            SET NEW.creado_por = OLD.creado_por;
            SET NEW.fecha_creacion = OLD.fecha_creacion;
            SET NEW.fecha_modificacion = NOW();
        END; END
$$
DELIMITER ;

-- --------------------------------------------------------

--
-- Estructura de tabla para la tabla `tecnicos_asignados`
--

CREATE TABLE `tecnicos_asignados` (
  `ID_Asignacion` int(11) NOT NULL,
  `ID_OrdenServicio` int(11) DEFAULT NULL,
  `ID_Empleado` int(11) DEFAULT NULL,
  `FechaAsignacion` datetime DEFAULT NULL,
  `HorasTrabajadas` decimal(5,2) DEFAULT NULL,
  `creado_por` int(11) NOT NULL DEFAULT 1,
  `fecha_creacion` datetime NOT NULL DEFAULT current_timestamp(),
  `modificado_por` int(11) DEFAULT NULL,
  `fecha_modificacion` datetime DEFAULT NULL,
  `estatus` tinyint(1) NOT NULL DEFAULT 1,
  `borrado_por` int(11) DEFAULT NULL,
  `fecha_borrado` datetime DEFAULT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

--
-- Volcado de datos para la tabla `tecnicos_asignados`
--

INSERT INTO `tecnicos_asignados` (`ID_Asignacion`, `ID_OrdenServicio`, `ID_Empleado`, `FechaAsignacion`, `HorasTrabajadas`, `creado_por`, `fecha_creacion`, `modificado_por`, `fecha_modificacion`, `estatus`, `borrado_por`, `fecha_borrado`) VALUES
(1, 2, 1, '2026-12-08 07:09:21', 0.00, 1, '2026-12-08 07:09:21', NULL, NULL, 1, NULL, NULL),
(2, 2, 3, '2026-12-08 07:47:10', 1.50, 1, '2026-12-08 07:47:10', NULL, NULL, 1, NULL, NULL);

--
-- Disparadores `tecnicos_asignados`
--
DELIMITER $$
CREATE TRIGGER `trg_tecnicos_asignados_auditoria_bu` BEFORE UPDATE ON `tecnicos_asignados` FOR EACH ROW BEGIN IF NEW.estatus = 0 AND OLD.estatus = 1 THEN SET NEW.fecha_borrado = IFNULL(NEW.fecha_borrado, NOW()); ELSEIF NEW.estatus = 1 AND OLD.estatus = 0 THEN SET NEW.borrado_por = NULL; SET NEW.fecha_borrado = NULL; END IF; BEGIN
            SET NEW.creado_por = OLD.creado_por;
            SET NEW.fecha_creacion = OLD.fecha_creacion;
            SET NEW.fecha_modificacion = NOW();
        END; END
$$
DELIMITER ;

-- --------------------------------------------------------

--
-- Estructura de tabla para la tabla `tipos_cambio`
--

CREATE TABLE `tipos_cambio` (
  `ID_TipoCambio` int(11) NOT NULL,
  `ID_Moneda` int(11) DEFAULT NULL,
  `Valor_Cambio` decimal(10,4) DEFAULT NULL,
  `Fecha_Cambio` date DEFAULT NULL,
  `creado_por` int(11) NOT NULL DEFAULT 1,
  `fecha_creacion` datetime NOT NULL DEFAULT current_timestamp(),
  `modificado_por` int(11) DEFAULT NULL,
  `fecha_modificacion` datetime DEFAULT NULL,
  `estatus` tinyint(1) NOT NULL DEFAULT 1,
  `borrado_por` int(11) DEFAULT NULL,
  `fecha_borrado` datetime DEFAULT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

--
-- Volcado de datos para la tabla `tipos_cambio`
--

INSERT INTO `tipos_cambio` (`ID_TipoCambio`, `ID_Moneda`, `Valor_Cambio`, `Fecha_Cambio`, `creado_por`, `fecha_creacion`, `modificado_por`, `fecha_modificacion`, `estatus`, `borrado_por`, `fecha_borrado`) VALUES
(1, 1, 1.0000, '2026-11-12', 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL),
(2, 1, 1.0000, '2026-11-05', 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL),
(3, 1, 1.0000, '2026-10-29', 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL),
(4, 1, 1.0000, '2026-10-22', 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL),
(5, 1, 1.0000, '2026-10-15', 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL),
(6, 1, 1.0000, '2026-10-08', 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL),
(7, 1, 1.0000, '2026-10-01', 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL),
(8, 1, 1.0000, '2026-09-24', 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL),
(9, 2, 19.1348, '2026-11-12', 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL),
(10, 2, 18.1613, '2026-11-05', 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL),
(11, 2, 19.2678, '2026-10-29', 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL),
(12, 2, 19.9283, '2026-10-22', 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL),
(13, 2, 17.5195, '2026-10-15', 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL),
(14, 2, 19.9175, '2026-10-08', 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL),
(15, 2, 19.5944, '2026-10-01', 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL),
(16, 2, 18.5208, '2026-09-24', 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL),
(17, 3, 20.0442, '2026-11-12', 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL),
(18, 3, 22.8502, '2026-11-05', 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL),
(19, 3, 20.6781, '2026-10-29', 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL),
(20, 3, 19.8246, '2026-10-22', 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL),
(21, 3, 19.8385, '2026-10-15', 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL),
(22, 3, 22.4662, '2026-10-08', 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL),
(23, 3, 21.6130, '2026-10-01', 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL),
(24, 3, 22.3249, '2026-09-24', 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL);

--
-- Disparadores `tipos_cambio`
--
DELIMITER $$
CREATE TRIGGER `trg_tipos_cambio_auditoria_bu` BEFORE UPDATE ON `tipos_cambio` FOR EACH ROW BEGIN IF NEW.estatus = 0 AND OLD.estatus = 1 THEN SET NEW.fecha_borrado = IFNULL(NEW.fecha_borrado, NOW()); ELSEIF NEW.estatus = 1 AND OLD.estatus = 0 THEN SET NEW.borrado_por = NULL; SET NEW.fecha_borrado = NULL; END IF; BEGIN
            SET NEW.creado_por = OLD.creado_por;
            SET NEW.fecha_creacion = OLD.fecha_creacion;
            SET NEW.fecha_modificacion = NOW();
        END; END
$$
DELIMITER ;

-- --------------------------------------------------------

--
-- Estructura de tabla para la tabla `tipos_cliente`
--

CREATE TABLE `tipos_cliente` (
  `ID_TipoCliente` int(11) NOT NULL,
  `Descripcion` varchar(50) DEFAULT NULL,
  `creado_por` int(11) NOT NULL DEFAULT 1,
  `fecha_creacion` datetime NOT NULL DEFAULT current_timestamp(),
  `modificado_por` int(11) DEFAULT NULL,
  `fecha_modificacion` datetime DEFAULT NULL,
  `estatus` tinyint(1) NOT NULL DEFAULT 1,
  `borrado_por` int(11) DEFAULT NULL,
  `fecha_borrado` datetime DEFAULT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

--
-- Volcado de datos para la tabla `tipos_cliente`
--

INSERT INTO `tipos_cliente` (`ID_TipoCliente`, `Descripcion`, `creado_por`, `fecha_creacion`, `modificado_por`, `fecha_modificacion`, `estatus`, `borrado_por`, `fecha_borrado`) VALUES
(1, 'Maquilador', 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL),
(2, 'Taller de confección', 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL),
(3, 'Fábrica textil', 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL),
(4, 'Distribuidor', 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL),
(5, 'Particular', 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL);

--
-- Disparadores `tipos_cliente`
--
DELIMITER $$
CREATE TRIGGER `trg_tipos_cliente_auditoria_bu` BEFORE UPDATE ON `tipos_cliente` FOR EACH ROW BEGIN IF NEW.estatus = 0 AND OLD.estatus = 1 THEN SET NEW.fecha_borrado = IFNULL(NEW.fecha_borrado, NOW()); ELSEIF NEW.estatus = 1 AND OLD.estatus = 0 THEN SET NEW.borrado_por = NULL; SET NEW.fecha_borrado = NULL; END IF; BEGIN
            SET NEW.creado_por = OLD.creado_por;
            SET NEW.fecha_creacion = OLD.fecha_creacion;
            SET NEW.fecha_modificacion = NOW();
        END; END
$$
DELIMITER ;

-- --------------------------------------------------------

--
-- Estructura de tabla para la tabla `tipos_maquinas`
--

CREATE TABLE `tipos_maquinas` (
  `ID_TipoMaquina` int(11) NOT NULL,
  `Descripcion` varchar(100) DEFAULT NULL,
  `creado_por` int(11) NOT NULL DEFAULT 1,
  `fecha_creacion` datetime NOT NULL DEFAULT current_timestamp(),
  `modificado_por` int(11) DEFAULT NULL,
  `fecha_modificacion` datetime DEFAULT NULL,
  `estatus` tinyint(1) NOT NULL DEFAULT 1,
  `borrado_por` int(11) DEFAULT NULL,
  `fecha_borrado` datetime DEFAULT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

--
-- Volcado de datos para la tabla `tipos_maquinas`
--

INSERT INTO `tipos_maquinas` (`ID_TipoMaquina`, `Descripcion`, `creado_por`, `fecha_creacion`, `modificado_por`, `fecha_modificacion`, `estatus`, `borrado_por`, `fecha_borrado`) VALUES
(1, 'Telar de pinzas', 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL),
(2, 'Telar de aire', 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL),
(3, 'Telar de proyectil', 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL),
(4, 'Tejedora circular', 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL),
(5, 'Urdidora', 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL),
(6, 'Máquina de coser industrial', 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL),
(7, 'Overlock', 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL),
(8, 'Bordadora', 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL),
(9, 'Tricotosa', 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL),
(10, 'Puntero láser', 1, '2026-12-07 23:30:06', NULL, NULL, 1, NULL, NULL),
(11, 'Lámpara LED', 1, '2026-12-07 23:30:06', NULL, NULL, 1, NULL, NULL);

--
-- Disparadores `tipos_maquinas`
--
DELIMITER $$
CREATE TRIGGER `trg_tipos_maquinas_auditoria_bu` BEFORE UPDATE ON `tipos_maquinas` FOR EACH ROW BEGIN IF NEW.estatus = 0 AND OLD.estatus = 1 THEN SET NEW.fecha_borrado = IFNULL(NEW.fecha_borrado, NOW()); ELSEIF NEW.estatus = 1 AND OLD.estatus = 0 THEN SET NEW.borrado_por = NULL; SET NEW.fecha_borrado = NULL; END IF; BEGIN
            SET NEW.creado_por = OLD.creado_por;
            SET NEW.fecha_creacion = OLD.fecha_creacion;
            SET NEW.fecha_modificacion = NOW();
        END; END
$$
DELIMITER ;

-- --------------------------------------------------------

--
-- Estructura de tabla para la tabla `tipos_movimiento_inventario`
--

CREATE TABLE `tipos_movimiento_inventario` (
  `ID_TipoMovimiento` int(11) NOT NULL,
  `Descripcion` varchar(50) DEFAULT NULL,
  `creado_por` int(11) NOT NULL DEFAULT 1,
  `fecha_creacion` datetime NOT NULL DEFAULT current_timestamp(),
  `modificado_por` int(11) DEFAULT NULL,
  `fecha_modificacion` datetime DEFAULT NULL,
  `estatus` tinyint(1) NOT NULL DEFAULT 1,
  `borrado_por` int(11) DEFAULT NULL,
  `fecha_borrado` datetime DEFAULT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

--
-- Volcado de datos para la tabla `tipos_movimiento_inventario`
--

INSERT INTO `tipos_movimiento_inventario` (`ID_TipoMovimiento`, `Descripcion`, `creado_por`, `fecha_creacion`, `modificado_por`, `fecha_modificacion`, `estatus`, `borrado_por`, `fecha_borrado`) VALUES
(1, 'Entrada por compra', 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL),
(2, 'Salida por venta', 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL),
(3, 'Salida por servicio técnico', 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL),
(4, 'Ajuste de inventario', 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL),
(5, 'Devolución de cliente', 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL),
(6, 'Merma', 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL);

--
-- Disparadores `tipos_movimiento_inventario`
--
DELIMITER $$
CREATE TRIGGER `trg_tipos_movimiento_inventario_auditoria_bu` BEFORE UPDATE ON `tipos_movimiento_inventario` FOR EACH ROW BEGIN IF NEW.estatus = 0 AND OLD.estatus = 1 THEN SET NEW.fecha_borrado = IFNULL(NEW.fecha_borrado, NOW()); ELSEIF NEW.estatus = 1 AND OLD.estatus = 0 THEN SET NEW.borrado_por = NULL; SET NEW.fecha_borrado = NULL; END IF; BEGIN
            SET NEW.creado_por = OLD.creado_por;
            SET NEW.fecha_creacion = OLD.fecha_creacion;
            SET NEW.fecha_modificacion = NOW();
        END; END
$$
DELIMITER ;

-- --------------------------------------------------------

--
-- Estructura de tabla para la tabla `tipos_servicio_tecnico`
--

CREATE TABLE `tipos_servicio_tecnico` (
  `ID_TipoServicios` int(11) NOT NULL,
  `Descripcion` varchar(100) DEFAULT NULL,
  `creado_por` int(11) NOT NULL DEFAULT 1,
  `fecha_creacion` datetime NOT NULL DEFAULT current_timestamp(),
  `modificado_por` int(11) DEFAULT NULL,
  `fecha_modificacion` datetime DEFAULT NULL,
  `estatus` tinyint(1) NOT NULL DEFAULT 1,
  `borrado_por` int(11) DEFAULT NULL,
  `fecha_borrado` datetime DEFAULT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

--
-- Volcado de datos para la tabla `tipos_servicio_tecnico`
--

INSERT INTO `tipos_servicio_tecnico` (`ID_TipoServicios`, `Descripcion`, `creado_por`, `fecha_creacion`, `modificado_por`, `fecha_modificacion`, `estatus`, `borrado_por`, `fecha_borrado`) VALUES
(1, 'Mantenimiento preventivo', 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL),
(2, 'Reparación correctiva', 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL),
(3, 'Instalación y puesta en marcha', 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL),
(4, 'Calibración', 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL),
(5, 'Diagnóstico', 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL),
(6, 'Capacitación de operadores', 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL);

--
-- Disparadores `tipos_servicio_tecnico`
--
DELIMITER $$
CREATE TRIGGER `trg_tipos_servicio_tecnico_auditoria_bu` BEFORE UPDATE ON `tipos_servicio_tecnico` FOR EACH ROW BEGIN IF NEW.estatus = 0 AND OLD.estatus = 1 THEN SET NEW.fecha_borrado = IFNULL(NEW.fecha_borrado, NOW()); ELSEIF NEW.estatus = 1 AND OLD.estatus = 0 THEN SET NEW.borrado_por = NULL; SET NEW.fecha_borrado = NULL; END IF; BEGIN
            SET NEW.creado_por = OLD.creado_por;
            SET NEW.fecha_creacion = OLD.fecha_creacion;
            SET NEW.fecha_modificacion = NOW();
        END; END
$$
DELIMITER ;

-- --------------------------------------------------------

--
-- Estructura de tabla para la tabla `turnos`
--

CREATE TABLE `turnos` (
  `ID_Turno` int(11) NOT NULL,
  `Descripcion` varchar(50) DEFAULT NULL,
  `Hora_Entrada` time DEFAULT NULL,
  `Hora_Salida` time DEFAULT NULL,
  `creado_por` int(11) NOT NULL DEFAULT 1,
  `fecha_creacion` datetime NOT NULL DEFAULT current_timestamp(),
  `modificado_por` int(11) DEFAULT NULL,
  `fecha_modificacion` datetime DEFAULT NULL,
  `estatus` tinyint(1) NOT NULL DEFAULT 1,
  `borrado_por` int(11) DEFAULT NULL,
  `fecha_borrado` datetime DEFAULT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

--
-- Volcado de datos para la tabla `turnos`
--

INSERT INTO `turnos` (`ID_Turno`, `Descripcion`, `Hora_Entrada`, `Hora_Salida`, `creado_por`, `fecha_creacion`, `modificado_por`, `fecha_modificacion`, `estatus`, `borrado_por`, `fecha_borrado`) VALUES
(1, 'Matutino', '07:00:00', '15:00:00', 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL),
(2, 'Vespertino', '15:00:00', '23:00:00', 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL),
(3, 'Mixto', '09:00:00', '18:00:00', 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL),
(4, 'Nocturno', '23:00:00', '07:00:00', 1, '2026-12-07 13:15:34', NULL, NULL, 1, NULL, NULL);

--
-- Disparadores `turnos`
--
DELIMITER $$
CREATE TRIGGER `trg_turnos_auditoria_bu` BEFORE UPDATE ON `turnos` FOR EACH ROW BEGIN IF NEW.estatus = 0 AND OLD.estatus = 1 THEN SET NEW.fecha_borrado = IFNULL(NEW.fecha_borrado, NOW()); ELSEIF NEW.estatus = 1 AND OLD.estatus = 0 THEN SET NEW.borrado_por = NULL; SET NEW.fecha_borrado = NULL; END IF; BEGIN
            SET NEW.creado_por = OLD.creado_por;
            SET NEW.fecha_creacion = OLD.fecha_creacion;
            SET NEW.fecha_modificacion = NOW();
        END; END
$$
DELIMITER ;

-- --------------------------------------------------------

--
-- Estructura de tabla para la tabla `usuarios`
--

CREATE TABLE `usuarios` (
  `ID_Usuario` int(11) NOT NULL,
  `nombre` varchar(100) NOT NULL,
  `correo` varchar(100) NOT NULL,
  `password` varchar(255) NOT NULL,
  `ID_Rol` int(11) NOT NULL DEFAULT 2,
  `ID_Cliente` int(11) DEFAULT NULL,
  `creado_por` int(11) NOT NULL DEFAULT 1,
  `fecha_creacion` datetime NOT NULL DEFAULT current_timestamp(),
  `modificado_por` int(11) DEFAULT NULL,
  `fecha_modificacion` datetime DEFAULT NULL,
  `estatus` tinyint(1) NOT NULL DEFAULT 1,
  `borrado_por` int(11) DEFAULT NULL,
  `fecha_borrado` datetime DEFAULT NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;

--
-- Volcado de datos para la tabla `usuarios`
--

INSERT INTO `usuarios` (`ID_Usuario`, `nombre`, `correo`, `password`, `ID_Rol`, `ID_Cliente`, `creado_por`, `fecha_creacion`, `modificado_por`, `fecha_modificacion`, `estatus`, `borrado_por`, `fecha_borrado`) VALUES
(1, 'Administrador Principal', 'admin@textilnet.com', '$2y$10$RrWi6bWH3GSRoDJb4oxXh..p85X54woa3ata8S8WkghT.fKQdsiQ2', 1, NULL, 1, '2026-12-07 21:21:58', NULL, '2026-12-07 21:46:24', 1, NULL, NULL),
(2, 'Alberto Dominguez Cerrano', 'Alberto24@gmail.com', '$2y$10$c0SR1z/2ApCh5Fn.Ek80.uV1F6U/WPIFbj6JjA3FenxuRxCyEY/22', 2, 1, 2, '2026-12-07 21:26:27', NULL, '2026-12-07 21:26:27', 1, NULL, NULL),
(3, 'Ketzy Madai Castellanos Linares', 'KetzyMadai24@gmail.com', '$2y$10$0F9RMJrFOZyjnpCu4PwsXeAvfBaTUDXo9SJGWrErloSy0wz08hwU.', 2, 2, 3, '2026-12-07 21:29:30', NULL, '2026-12-07 21:29:30', 1, NULL, NULL);

--
-- Disparadores `usuarios`
--
DELIMITER $$
CREATE TRIGGER `trg_usuarios_auditoria_bu` BEFORE UPDATE ON `usuarios` FOR EACH ROW BEGIN IF NEW.estatus = 0 AND OLD.estatus = 1 THEN SET NEW.fecha_borrado = IFNULL(NEW.fecha_borrado, NOW()); ELSEIF NEW.estatus = 1 AND OLD.estatus = 0 THEN SET NEW.borrado_por = NULL; SET NEW.fecha_borrado = NULL; END IF; BEGIN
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
END; END
$$
DELIMITER ;

--
-- Índices para tablas volcadas
--

--
-- Indices de la tabla `almacenes`
--
ALTER TABLE `almacenes`
  ADD PRIMARY KEY (`ID_Almacen`),
  ADD KEY `Id_Municipio` (`ID_Municipio`),
  ADD KEY `fk_aud_c_almacenes` (`creado_por`),
  ADD KEY `fk_aud_m_almacenes` (`modificado_por`),
  ADD KEY `fk_almacenes_borrado_por` (`borrado_por`);

--
-- Indices de la tabla `bitacora_acceso`
--
ALTER TABLE `bitacora_acceso`
  ADD PRIMARY KEY (`ID_Bitacora`),
  ADD KEY `fk_bitacora_usuario` (`ID_Usuario`),
  ADD KEY `fk_aud_c_bitacora_acceso` (`creado_por`),
  ADD KEY `fk_aud_m_bitacora_acceso` (`modificado_por`),
  ADD KEY `fk_bitacora_acceso_borrado_por` (`borrado_por`);

--
-- Indices de la tabla `clientes`
--
ALTER TABLE `clientes`
  ADD PRIMARY KEY (`ID_Cliente`),
  ADD UNIQUE KEY `uk_clientes_rfc` (`RFC`),
  ADD KEY `IdTipoCliente` (`ID_TipoCliente`),
  ADD KEY `fk_clientes_estatus` (`ID_EstatusEntidad`),
  ADD KEY `fk_aud_c_clientes` (`creado_por`),
  ADD KEY `fk_aud_m_clientes` (`modificado_por`),
  ADD KEY `fk_clientes_borrado_por` (`borrado_por`);

--
-- Indices de la tabla `colonias`
--
ALTER TABLE `colonias`
  ADD PRIMARY KEY (`ID_Colonia`),
  ADD KEY `Id_Municipio` (`ID_Municipio`),
  ADD KEY `fk_aud_c_colonias` (`creado_por`),
  ADD KEY `fk_aud_m_colonias` (`modificado_por`),
  ADD KEY `fk_colonias_borrado_por` (`borrado_por`);

--
-- Indices de la tabla `compatibilidad_pieza_modelo`
--
ALTER TABLE `compatibilidad_pieza_modelo`
  ADD PRIMARY KEY (`ID_Pieza`,`ID_ModeloMaquina`),
  ADD KEY `Id_ModeloMaquina` (`ID_ModeloMaquina`),
  ADD KEY `fk_aud_c_compatibilidad_pieza_modelo` (`creado_por`),
  ADD KEY `fk_aud_m_compatibilidad_pieza_modelo` (`modificado_por`),
  ADD KEY `fk_compatibilidad_pieza_modelo_borrado_por` (`borrado_por`);

--
-- Indices de la tabla `condiciones_pago`
--
ALTER TABLE `condiciones_pago`
  ADD PRIMARY KEY (`ID_Condicion`),
  ADD KEY `fk_aud_c_condiciones_pago` (`creado_por`),
  ADD KEY `fk_aud_m_condiciones_pago` (`modificado_por`),
  ADD KEY `fk_condiciones_pago_borrado_por` (`borrado_por`);

--
-- Indices de la tabla `cuentas_por_pagar`
--
ALTER TABLE `cuentas_por_pagar`
  ADD PRIMARY KEY (`ID_CuentaPagar`),
  ADD KEY `ID_Proveedor` (`ID_Proveedor`),
  ADD KEY `ID_Orden` (`ID_Orden`),
  ADD KEY `fk_cxp_estatus` (`ID_EstatusFinanciero`),
  ADD KEY `fk_aud_c_cuentas_por_pagar` (`creado_por`),
  ADD KEY `fk_aud_m_cuentas_por_pagar` (`modificado_por`),
  ADD KEY `fk_cuentas_por_pagar_borrado_por` (`borrado_por`);

--
-- Indices de la tabla `departamentos`
--
ALTER TABLE `departamentos`
  ADD PRIMARY KEY (`ID_Departamento`),
  ADD KEY `fk_aud_c_departamentos` (`creado_por`),
  ADD KEY `fk_aud_m_departamentos` (`modificado_por`),
  ADD KEY `fk_departamentos_borrado_por` (`borrado_por`);

--
-- Indices de la tabla `detalle_orden_compra`
--
ALTER TABLE `detalle_orden_compra`
  ADD PRIMARY KEY (`ID_Orden`,`ID_Pieza`),
  ADD KEY `ID_Pieza` (`ID_Pieza`),
  ADD KEY `fk_aud_c_detalle_orden_compra` (`creado_por`),
  ADD KEY `fk_aud_m_detalle_orden_compra` (`modificado_por`),
  ADD KEY `fk_detalle_orden_compra_borrado_por` (`borrado_por`);

--
-- Indices de la tabla `detalle_pedidos`
--
ALTER TABLE `detalle_pedidos`
  ADD PRIMARY KEY (`ID_Detalle`),
  ADD KEY `id_pedido` (`ID_Pedido`),
  ADD KEY `id_producto` (`ID_Producto`),
  ADD KEY `fk_aud_c_detalle_pedidos` (`creado_por`),
  ADD KEY `fk_aud_m_detalle_pedidos` (`modificado_por`),
  ADD KEY `fk_detalle_pedidos_borrado_por` (`borrado_por`);

--
-- Indices de la tabla `detalle_recepcion`
--
ALTER TABLE `detalle_recepcion`
  ADD PRIMARY KEY (`ID_Recepcion`,`ID_Pieza`),
  ADD KEY `ID_Pieza` (`ID_Pieza`),
  ADD KEY `ID_MotivoRechazo` (`ID_MotivoRechazo`),
  ADD KEY `fk_aud_c_detalle_recepcion` (`creado_por`),
  ADD KEY `fk_aud_m_detalle_recepcion` (`modificado_por`),
  ADD KEY `fk_detalle_recepcion_borrado_por` (`borrado_por`);

--
-- Indices de la tabla `direcciones_envio`
--
ALTER TABLE `direcciones_envio`
  ADD PRIMARY KEY (`ID_Direcciones_Envio`),
  ADD UNIQUE KEY `uk_direnv_cliente` (`ID_Direcciones_Envio`,`ID_Cliente`),
  ADD KEY `IdCliente` (`ID_Cliente`),
  ADD KEY `IdColonia` (`ID_Colonia`),
  ADD KEY `fk_aud_c_direcciones_envio` (`creado_por`),
  ADD KEY `fk_aud_m_direcciones_envio` (`modificado_por`),
  ADD KEY `fk_direcciones_envio_borrado_por` (`borrado_por`);

--
-- Indices de la tabla `direcciones_facturacion`
--
ALTER TABLE `direcciones_facturacion`
  ADD PRIMARY KEY (`ID_Direccion_Facturacion`),
  ADD UNIQUE KEY `uk_dirfac_cliente` (`ID_Direccion_Facturacion`,`ID_Cliente`),
  ADD KEY `IdCliente` (`ID_Cliente`),
  ADD KEY `IdColonia` (`ID_Colonia`),
  ADD KEY `fk_aud_c_direcciones_facturacion` (`creado_por`),
  ADD KEY `fk_aud_m_direcciones_facturacion` (`modificado_por`),
  ADD KEY `fk_direcciones_facturacion_borrado_por` (`borrado_por`);

--
-- Indices de la tabla `empleados`
--
ALTER TABLE `empleados`
  ADD PRIMARY KEY (`ID_Empleado`),
  ADD KEY `IdPuesto` (`ID_Puesto`),
  ADD KEY `IdTurno` (`ID_Turno`),
  ADD KEY `fk_empleados_estatus` (`ID_EstatusEntidad`),
  ADD KEY `fk_aud_c_empleados` (`creado_por`),
  ADD KEY `fk_aud_m_empleados` (`modificado_por`),
  ADD KEY `fk_empleados_borrado_por` (`borrado_por`);

--
-- Indices de la tabla `equipos_cliente`
--
ALTER TABLE `equipos_cliente`
  ADD PRIMARY KEY (`ID_Equipo`),
  ADD KEY `IdCliente` (`ID_Cliente`),
  ADD KEY `IdMarcaMaquina` (`ID_MarcaMaquina`),
  ADD KEY `IdModeloMaquina` (`ID_ModeloMaquina`),
  ADD KEY `fk_aud_c_equiposcliente` (`creado_por`),
  ADD KEY `fk_aud_m_equiposcliente` (`modificado_por`),
  ADD KEY `fk_equipos_cliente_borrado_por` (`borrado_por`);

--
-- Indices de la tabla `estados`
--
ALTER TABLE `estados`
  ADD PRIMARY KEY (`ID_Estado`),
  ADD KEY `id_pais` (`ID_Pais`),
  ADD KEY `fk_aud_c_estados` (`creado_por`),
  ADD KEY `fk_aud_m_estados` (`modificado_por`),
  ADD KEY `fk_estados_borrado_por` (`borrado_por`);

--
-- Indices de la tabla `estatus_entidad`
--
ALTER TABLE `estatus_entidad`
  ADD PRIMARY KEY (`ID_EstatusEntidad`),
  ADD KEY `fk_aud_c_estatus_entidad` (`creado_por`),
  ADD KEY `fk_aud_m_estatus_entidad` (`modificado_por`),
  ADD KEY `fk_estatus_entidad_borrado_por` (`borrado_por`);

--
-- Indices de la tabla `estatus_envio`
--
ALTER TABLE `estatus_envio`
  ADD PRIMARY KEY (`ID_EstatusEnvio`),
  ADD KEY `fk_aud_c_estatusenvio` (`creado_por`),
  ADD KEY `fk_aud_m_estatusenvio` (`modificado_por`),
  ADD KEY `fk_estatus_envio_borrado_por` (`borrado_por`);

--
-- Indices de la tabla `estatus_financiero`
--
ALTER TABLE `estatus_financiero`
  ADD PRIMARY KEY (`ID_EstatusFinanciero`),
  ADD KEY `fk_aud_c_estatus_financiero` (`creado_por`),
  ADD KEY `fk_aud_m_estatus_financiero` (`modificado_por`),
  ADD KEY `fk_estatus_financiero_borrado_por` (`borrado_por`);

--
-- Indices de la tabla `estatus_orden_compra`
--
ALTER TABLE `estatus_orden_compra`
  ADD PRIMARY KEY (`ID_EstatusOC`),
  ADD KEY `fk_aud_c_estatus_orden_compra` (`creado_por`),
  ADD KEY `fk_aud_m_estatus_orden_compra` (`modificado_por`),
  ADD KEY `fk_estatus_orden_compra_borrado_por` (`borrado_por`);

--
-- Indices de la tabla `estatus_pedidos`
--
ALTER TABLE `estatus_pedidos`
  ADD PRIMARY KEY (`ID_EstatusPedido`),
  ADD KEY `fk_aud_c_estatus_pedidos` (`creado_por`),
  ADD KEY `fk_aud_m_estatus_pedidos` (`modificado_por`),
  ADD KEY `fk_estatus_pedidos_borrado_por` (`borrado_por`);

--
-- Indices de la tabla `estatus_servicio`
--
ALTER TABLE `estatus_servicio`
  ADD PRIMARY KEY (`ID_EstatusServicio`),
  ADD KEY `fk_aud_c_estatusservicio` (`creado_por`),
  ADD KEY `fk_aud_m_estatusservicio` (`modificado_por`),
  ADD KEY `fk_estatus_servicio_borrado_por` (`borrado_por`);

--
-- Indices de la tabla `facturas`
--
ALTER TABLE `facturas`
  ADD PRIMARY KEY (`ID_Factura`),
  ADD UNIQUE KEY `uk_factura_pedido` (`ID_Pedido`),
  ADD KEY `idImpuesto` (`ID_Impuesto`),
  ADD KEY `fk_factura_pedido_cliente` (`ID_Pedido`,`ID_Cliente`),
  ADD KEY `fk_factura_dir_cliente` (`ID_Direccion_Facturacion`,`ID_Cliente`),
  ADD KEY `fk_facturas_estatus` (`ID_EstatusFinanciero`),
  ADD KEY `fk_aud_c_facturas` (`creado_por`),
  ADD KEY `fk_aud_m_facturas` (`modificado_por`),
  ADD KEY `fk_facturas_borrado_por` (`borrado_por`);

--
-- Indices de la tabla `guias_envio`
--
ALTER TABLE `guias_envio`
  ADD PRIMARY KEY (`ID_Guia`),
  ADD KEY `IdPaqueteria` (`ID_Paqueteria`),
  ADD KEY `IdEstatusEnvio` (`ID_EstatusEnvio`),
  ADD KEY `fk_guia_pedido_cliente` (`ID_Pedido`,`ID_Cliente`),
  ADD KEY `fk_guia_dir_cliente` (`ID_Direcciones_Envio`,`ID_Cliente`),
  ADD KEY `fk_aud_c_guias_envio` (`creado_por`),
  ADD KEY `fk_aud_m_guias_envio` (`modificado_por`),
  ADD KEY `fk_guias_envio_borrado_por` (`borrado_por`);

--
-- Indices de la tabla `historial_movimientos_inventario`
--
ALTER TABLE `historial_movimientos_inventario`
  ADD PRIMARY KEY (`ID_Movimiento`),
  ADD KEY `Id_Pieza` (`ID_Pieza`),
  ADD KEY `Id_TipoMovimiento` (`ID_TipoMovimiento`),
  ADD KEY `fk_aud_c_historial_movimientos_inventario` (`creado_por`),
  ADD KEY `fk_aud_m_historial_movimientos_inventario` (`modificado_por`),
  ADD KEY `fk_historial_movimientos_inventario_borrado_por` (`borrado_por`);

--
-- Indices de la tabla `impuestos`
--
ALTER TABLE `impuestos`
  ADD PRIMARY KEY (`ID_Impuesto`),
  ADD KEY `fk_aud_c_impuestos` (`creado_por`),
  ADD KEY `fk_aud_m_impuestos` (`modificado_por`),
  ADD KEY `fk_impuestos_borrado_por` (`borrado_por`);

--
-- Indices de la tabla `inventario_fisico`
--
ALTER TABLE `inventario_fisico`
  ADD PRIMARY KEY (`ID_Inventario`),
  ADD UNIQUE KEY `uk_pieza_almacen` (`ID_Pieza`,`ID_Almacen`),
  ADD KEY `Id_Almacen` (`ID_Almacen`),
  ADD KEY `fk_aud_c_inventario_fisico` (`creado_por`),
  ADD KEY `fk_aud_m_inventario_fisico` (`modificado_por`),
  ADD KEY `fk_inventario_fisico_borrado_por` (`borrado_por`);

--
-- Indices de la tabla `marcas_maquinas`
--
ALTER TABLE `marcas_maquinas`
  ADD PRIMARY KEY (`ID_MarcaMaquina`),
  ADD KEY `fk_aud_c_marcas_maquinas` (`creado_por`),
  ADD KEY `fk_aud_m_marcas_maquinas` (`modificado_por`),
  ADD KEY `fk_marcas_maquinas_borrado_por` (`borrado_por`);

--
-- Indices de la tabla `metodos_pago`
--
ALTER TABLE `metodos_pago`
  ADD PRIMARY KEY (`ID_MetodoPago`),
  ADD KEY `fk_aud_c_metodos_pago` (`creado_por`),
  ADD KEY `fk_aud_m_metodos_pago` (`modificado_por`),
  ADD KEY `fk_metodos_pago_borrado_por` (`borrado_por`);

--
-- Indices de la tabla `modelos_maquina`
--
ALTER TABLE `modelos_maquina`
  ADD PRIMARY KEY (`ID_ModeloMaquina`),
  ADD KEY `Id_MarcaMaquina` (`ID_MarcaMaquina`),
  ADD KEY `Id_TipoMaquina` (`ID_TipoMaquina`),
  ADD KEY `fk_aud_c_modelos_maquina` (`creado_por`),
  ADD KEY `fk_aud_m_modelos_maquina` (`modificado_por`),
  ADD KEY `fk_modelos_maquina_borrado_por` (`borrado_por`);

--
-- Indices de la tabla `monedas`
--
ALTER TABLE `monedas`
  ADD PRIMARY KEY (`ID_Moneda`),
  ADD KEY `fk_aud_c_monedas` (`creado_por`),
  ADD KEY `fk_aud_m_monedas` (`modificado_por`),
  ADD KEY `fk_monedas_borrado_por` (`borrado_por`);

--
-- Indices de la tabla `motivos_rechazo`
--
ALTER TABLE `motivos_rechazo`
  ADD PRIMARY KEY (`ID_MotivoRechazo`),
  ADD KEY `fk_aud_c_motivos_rechazo` (`creado_por`),
  ADD KEY `fk_aud_m_motivos_rechazo` (`modificado_por`),
  ADD KEY `fk_motivos_rechazo_borrado_por` (`borrado_por`);

--
-- Indices de la tabla `municipios`
--
ALTER TABLE `municipios`
  ADD PRIMARY KEY (`ID_Municipio`),
  ADD KEY `id_Estado` (`ID_Estado`),
  ADD KEY `fk_aud_c_municipios` (`creado_por`),
  ADD KEY `fk_aud_m_municipios` (`modificado_por`),
  ADD KEY `fk_municipios_borrado_por` (`borrado_por`);

--
-- Indices de la tabla `ordenes_compra`
--
ALTER TABLE `ordenes_compra`
  ADD PRIMARY KEY (`ID_Orden`),
  ADD KEY `ID_Proveedor` (`ID_Proveedor`),
  ADD KEY `ID_Moneda` (`ID_Moneda`),
  ADD KEY `fk_oc_estatus` (`ID_EstatusOC`),
  ADD KEY `fk_aud_c_ordenes_compra` (`creado_por`),
  ADD KEY `fk_aud_m_ordenes_compra` (`modificado_por`),
  ADD KEY `fk_ordenes_compra_borrado_por` (`borrado_por`);

--
-- Indices de la tabla `ordenes_servicio`
--
ALTER TABLE `ordenes_servicio`
  ADD PRIMARY KEY (`ID_OrdenServicio`),
  ADD KEY `IdEquipo` (`ID_Equipo`),
  ADD KEY `IdTipoServicios` (`ID_TipoServicios`),
  ADD KEY `IdEstatusServicio` (`ID_EstatusServicio`),
  ADD KEY `fk_aud_c_ordenesservicio` (`creado_por`),
  ADD KEY `fk_aud_m_ordenesservicio` (`modificado_por`),
  ADD KEY `fk_ordenes_servicio_borrado_por` (`borrado_por`);

--
-- Indices de la tabla `pagos_cliente`
--
ALTER TABLE `pagos_cliente`
  ADD PRIMARY KEY (`ID_Pago`),
  ADD KEY `IdFactura` (`ID_Factura`),
  ADD KEY `Id_MetodoPago` (`ID_MetodoPago`),
  ADD KEY `fk_aud_c_pagos_cliente` (`creado_por`),
  ADD KEY `fk_aud_m_pagos_cliente` (`modificado_por`),
  ADD KEY `fk_pagos_cliente_borrado_por` (`borrado_por`);

--
-- Indices de la tabla `pagos_proveedor`
--
ALTER TABLE `pagos_proveedor`
  ADD PRIMARY KEY (`ID_Pago`),
  ADD KEY `ID_CuentaPagar` (`ID_CuentaPagar`),
  ADD KEY `ID_MetodoPago` (`ID_MetodoPago`),
  ADD KEY `fk_aud_c_pagos_proveedor` (`creado_por`),
  ADD KEY `fk_aud_m_pagos_proveedor` (`modificado_por`),
  ADD KEY `fk_pagos_proveedor_borrado_por` (`borrado_por`);

--
-- Indices de la tabla `paises`
--
ALTER TABLE `paises`
  ADD PRIMARY KEY (`ID_Pais`),
  ADD KEY `fk_aud_c_paises` (`creado_por`),
  ADD KEY `fk_aud_m_paises` (`modificado_por`),
  ADD KEY `fk_paises_borrado_por` (`borrado_por`);

--
-- Indices de la tabla `paqueterias`
--
ALTER TABLE `paqueterias`
  ADD PRIMARY KEY (`ID_Paqueteria`),
  ADD KEY `fk_aud_c_paqueterias` (`creado_por`),
  ADD KEY `fk_aud_m_paqueterias` (`modificado_por`),
  ADD KEY `fk_paqueterias_borrado_por` (`borrado_por`);

--
-- Indices de la tabla `pedidos`
--
ALTER TABLE `pedidos`
  ADD PRIMARY KEY (`ID_Pedido`),
  ADD UNIQUE KEY `uk_pedido_cliente` (`ID_Pedido`,`ID_Cliente`),
  ADD KEY `pedidos_ibfk_2` (`ID_Cliente`),
  ADD KEY `fk_pedidos_estatus` (`ID_EstatusPedido`),
  ADD KEY `fk_pedidos_usuario_cliente` (`ID_Usuario`,`ID_Cliente`),
  ADD KEY `fk_aud_c_pedidos` (`creado_por`),
  ADD KEY `fk_aud_m_pedidos` (`modificado_por`),
  ADD KEY `fk_pedidos_borrado_por` (`borrado_por`);

--
-- Indices de la tabla `productos`
--
ALTER TABLE `productos`
  ADD PRIMARY KEY (`ID_Producto`),
  ADD UNIQUE KEY `sku` (`sku`),
  ADD KEY `fk_aud_c_productos` (`creado_por`),
  ADD KEY `fk_aud_m_productos` (`modificado_por`),
  ADD KEY `fk_productos_borrado_por` (`borrado_por`);

--
-- Indices de la tabla `proveedores`
--
ALTER TABLE `proveedores`
  ADD PRIMARY KEY (`ID_Proveedor`),
  ADD KEY `ID_Condicion` (`ID_Condicion`),
  ADD KEY `fk_proveedores_estatus` (`ID_EstatusEntidad`),
  ADD KEY `fk_aud_c_proveedores` (`creado_por`),
  ADD KEY `fk_aud_m_proveedores` (`modificado_por`),
  ADD KEY `fk_proveedores_borrado_por` (`borrado_por`);

--
-- Indices de la tabla `puestos`
--
ALTER TABLE `puestos`
  ADD PRIMARY KEY (`ID_Puesto`),
  ADD KEY `IdDepartamento` (`ID_Departamento`),
  ADD KEY `fk_aud_c_puestos` (`creado_por`),
  ADD KEY `fk_aud_m_puestos` (`modificado_por`),
  ADD KEY `fk_puestos_borrado_por` (`borrado_por`);

--
-- Indices de la tabla `recepciones_mercancia`
--
ALTER TABLE `recepciones_mercancia`
  ADD PRIMARY KEY (`ID_Recepcion`),
  ADD KEY `ID_Orden` (`ID_Orden`),
  ADD KEY `ID_Almacen` (`ID_Almacen`),
  ADD KEY `fk_aud_c_recepciones_mercancia` (`creado_por`),
  ADD KEY `fk_aud_m_recepciones_mercancia` (`modificado_por`),
  ADD KEY `fk_recepciones_mercancia_borrado_por` (`borrado_por`);

--
-- Indices de la tabla `refacciones_usadas_servicio`
--
ALTER TABLE `refacciones_usadas_servicio`
  ADD PRIMARY KEY (`ID_UsoRefaccion`),
  ADD KEY `IdOrdenServicio` (`ID_OrdenServicio`),
  ADD KEY `IdPieza` (`ID_Pieza`),
  ADD KEY `fk_aud_c_refaccionesusadas_servicio` (`creado_por`),
  ADD KEY `fk_aud_m_refaccionesusadas_servicio` (`modificado_por`),
  ADD KEY `fk_refacciones_usadas_servicio_borrado_por` (`borrado_por`);

--
-- Indices de la tabla `roles`
--
ALTER TABLE `roles`
  ADD PRIMARY KEY (`ID_Rol`),
  ADD KEY `fk_aud_c_roles` (`creado_por`),
  ADD KEY `fk_aud_m_roles` (`modificado_por`),
  ADD KEY `fk_roles_borrado_por` (`borrado_por`);

--
-- Indices de la tabla `tecnicos_asignados`
--
ALTER TABLE `tecnicos_asignados`
  ADD PRIMARY KEY (`ID_Asignacion`),
  ADD KEY `IdOrdenServicio` (`ID_OrdenServicio`),
  ADD KEY `IdEmpleado` (`ID_Empleado`),
  ADD KEY `fk_aud_c_tecnicosasignados` (`creado_por`),
  ADD KEY `fk_aud_m_tecnicosasignados` (`modificado_por`),
  ADD KEY `fk_tecnicos_asignados_borrado_por` (`borrado_por`);

--
-- Indices de la tabla `tipos_cambio`
--
ALTER TABLE `tipos_cambio`
  ADD PRIMARY KEY (`ID_TipoCambio`),
  ADD UNIQUE KEY `uk_moneda_fecha` (`ID_Moneda`,`Fecha_Cambio`),
  ADD KEY `fk_aud_c_tipos_cambio` (`creado_por`),
  ADD KEY `fk_aud_m_tipos_cambio` (`modificado_por`),
  ADD KEY `fk_tipos_cambio_borrado_por` (`borrado_por`);

--
-- Indices de la tabla `tipos_cliente`
--
ALTER TABLE `tipos_cliente`
  ADD PRIMARY KEY (`ID_TipoCliente`),
  ADD KEY `fk_aud_c_tipos_cliente` (`creado_por`),
  ADD KEY `fk_aud_m_tipos_cliente` (`modificado_por`),
  ADD KEY `fk_tipos_cliente_borrado_por` (`borrado_por`);

--
-- Indices de la tabla `tipos_maquinas`
--
ALTER TABLE `tipos_maquinas`
  ADD PRIMARY KEY (`ID_TipoMaquina`),
  ADD KEY `fk_aud_c_tipos_maquinas` (`creado_por`),
  ADD KEY `fk_aud_m_tipos_maquinas` (`modificado_por`),
  ADD KEY `fk_tipos_maquinas_borrado_por` (`borrado_por`);

--
-- Indices de la tabla `tipos_movimiento_inventario`
--
ALTER TABLE `tipos_movimiento_inventario`
  ADD PRIMARY KEY (`ID_TipoMovimiento`),
  ADD KEY `fk_aud_c_tipos_movimiento_inventario` (`creado_por`),
  ADD KEY `fk_aud_m_tipos_movimiento_inventario` (`modificado_por`),
  ADD KEY `fk_tipos_movimiento_inventario_borrado_por` (`borrado_por`);

--
-- Indices de la tabla `tipos_servicio_tecnico`
--
ALTER TABLE `tipos_servicio_tecnico`
  ADD PRIMARY KEY (`ID_TipoServicios`),
  ADD KEY `fk_aud_c_tiposservicio_tecnico` (`creado_por`),
  ADD KEY `fk_aud_m_tiposservicio_tecnico` (`modificado_por`),
  ADD KEY `fk_tipos_servicio_tecnico_borrado_por` (`borrado_por`);

--
-- Indices de la tabla `turnos`
--
ALTER TABLE `turnos`
  ADD PRIMARY KEY (`ID_Turno`),
  ADD KEY `fk_aud_c_turnos` (`creado_por`),
  ADD KEY `fk_aud_m_turnos` (`modificado_por`),
  ADD KEY `fk_turnos_borrado_por` (`borrado_por`);

--
-- Indices de la tabla `usuarios`
--
ALTER TABLE `usuarios`
  ADD PRIMARY KEY (`ID_Usuario`),
  ADD UNIQUE KEY `correo` (`correo`),
  ADD UNIQUE KEY `uk_usuario_cliente` (`ID_Usuario`,`ID_Cliente`),
  ADD KEY `usuarios_ibfk_1` (`ID_Rol`),
  ADD KEY `fk_usuarios_cliente` (`ID_Cliente`),
  ADD KEY `fk_aud_c_usuarios` (`creado_por`),
  ADD KEY `fk_aud_m_usuarios` (`modificado_por`),
  ADD KEY `fk_usuarios_borrado_por` (`borrado_por`);

--
-- AUTO_INCREMENT de las tablas volcadas
--

--
-- AUTO_INCREMENT de la tabla `bitacora_acceso`
--
ALTER TABLE `bitacora_acceso`
  MODIFY `ID_Bitacora` int(11) NOT NULL AUTO_INCREMENT, AUTO_INCREMENT=24;

--
-- AUTO_INCREMENT de la tabla `clientes`
--
ALTER TABLE `clientes`
  MODIFY `ID_Cliente` int(11) NOT NULL AUTO_INCREMENT, AUTO_INCREMENT=3;

--
-- AUTO_INCREMENT de la tabla `cuentas_por_pagar`
--
ALTER TABLE `cuentas_por_pagar`
  MODIFY `ID_CuentaPagar` int(11) NOT NULL AUTO_INCREMENT, AUTO_INCREMENT=24;

--
-- AUTO_INCREMENT de la tabla `detalle_pedidos`
--
ALTER TABLE `detalle_pedidos`
  MODIFY `ID_Detalle` int(11) NOT NULL AUTO_INCREMENT;

--
-- AUTO_INCREMENT de la tabla `direcciones_envio`
--
ALTER TABLE `direcciones_envio`
  MODIFY `ID_Direcciones_Envio` int(11) NOT NULL AUTO_INCREMENT, AUTO_INCREMENT=3;

--
-- AUTO_INCREMENT de la tabla `direcciones_facturacion`
--
ALTER TABLE `direcciones_facturacion`
  MODIFY `ID_Direccion_Facturacion` int(11) NOT NULL AUTO_INCREMENT, AUTO_INCREMENT=2;

--
-- AUTO_INCREMENT de la tabla `empleados`
--
ALTER TABLE `empleados`
  MODIFY `ID_Empleado` int(11) NOT NULL AUTO_INCREMENT, AUTO_INCREMENT=24;

--
-- AUTO_INCREMENT de la tabla `equipos_cliente`
--
ALTER TABLE `equipos_cliente`
  MODIFY `ID_Equipo` int(11) NOT NULL AUTO_INCREMENT, AUTO_INCREMENT=8;

--
-- AUTO_INCREMENT de la tabla `estatus_entidad`
--
ALTER TABLE `estatus_entidad`
  MODIFY `ID_EstatusEntidad` int(11) NOT NULL AUTO_INCREMENT, AUTO_INCREMENT=4;

--
-- AUTO_INCREMENT de la tabla `estatus_financiero`
--
ALTER TABLE `estatus_financiero`
  MODIFY `ID_EstatusFinanciero` int(11) NOT NULL AUTO_INCREMENT, AUTO_INCREMENT=8;

--
-- AUTO_INCREMENT de la tabla `estatus_orden_compra`
--
ALTER TABLE `estatus_orden_compra`
  MODIFY `ID_EstatusOC` int(11) NOT NULL AUTO_INCREMENT, AUTO_INCREMENT=9;

--
-- AUTO_INCREMENT de la tabla `estatus_pedidos`
--
ALTER TABLE `estatus_pedidos`
  MODIFY `ID_EstatusPedido` int(11) NOT NULL AUTO_INCREMENT, AUTO_INCREMENT=6;

--
-- AUTO_INCREMENT de la tabla `facturas`
--
ALTER TABLE `facturas`
  MODIFY `ID_Factura` int(11) NOT NULL AUTO_INCREMENT, AUTO_INCREMENT=3;

--
-- AUTO_INCREMENT de la tabla `guias_envio`
--
ALTER TABLE `guias_envio`
  MODIFY `ID_Guia` int(11) NOT NULL AUTO_INCREMENT, AUTO_INCREMENT=3;

--
-- AUTO_INCREMENT de la tabla `ordenes_compra`
--
ALTER TABLE `ordenes_compra`
  MODIFY `ID_Orden` int(11) NOT NULL AUTO_INCREMENT, AUTO_INCREMENT=26;

--
-- AUTO_INCREMENT de la tabla `ordenes_servicio`
--
ALTER TABLE `ordenes_servicio`
  MODIFY `ID_OrdenServicio` int(11) NOT NULL AUTO_INCREMENT, AUTO_INCREMENT=3;

--
-- AUTO_INCREMENT de la tabla `pagos_cliente`
--
ALTER TABLE `pagos_cliente`
  MODIFY `ID_Pago` int(11) NOT NULL AUTO_INCREMENT, AUTO_INCREMENT=3;

--
-- AUTO_INCREMENT de la tabla `pagos_proveedor`
--
ALTER TABLE `pagos_proveedor`
  MODIFY `ID_Pago` int(11) NOT NULL AUTO_INCREMENT, AUTO_INCREMENT=25;

--
-- AUTO_INCREMENT de la tabla `pedidos`
--
ALTER TABLE `pedidos`
  MODIFY `ID_Pedido` int(11) NOT NULL AUTO_INCREMENT, AUTO_INCREMENT=3;

--
-- AUTO_INCREMENT de la tabla `productos`
--
ALTER TABLE `productos`
  MODIFY `ID_Producto` int(11) NOT NULL AUTO_INCREMENT, AUTO_INCREMENT=30;

--
-- AUTO_INCREMENT de la tabla `proveedores`
--
ALTER TABLE `proveedores`
  MODIFY `ID_Proveedor` int(11) NOT NULL AUTO_INCREMENT, AUTO_INCREMENT=13;

--
-- AUTO_INCREMENT de la tabla `recepciones_mercancia`
--
ALTER TABLE `recepciones_mercancia`
  MODIFY `ID_Recepcion` int(11) NOT NULL AUTO_INCREMENT, AUTO_INCREMENT=20;

--
-- AUTO_INCREMENT de la tabla `usuarios`
--
ALTER TABLE `usuarios`
  MODIFY `ID_Usuario` int(11) NOT NULL AUTO_INCREMENT, AUTO_INCREMENT=4;

--
-- Restricciones para tablas volcadas
--

--
-- Filtros para la tabla `almacenes`
--
ALTER TABLE `almacenes`
  ADD CONSTRAINT `almacenes_ibfk_1` FOREIGN KEY (`ID_Municipio`) REFERENCES `municipios` (`ID_Municipio`),
  ADD CONSTRAINT `fk_almacenes_borrado_por` FOREIGN KEY (`borrado_por`) REFERENCES `usuarios` (`ID_Usuario`),
  ADD CONSTRAINT `fk_aud_c_almacenes` FOREIGN KEY (`creado_por`) REFERENCES `usuarios` (`ID_Usuario`) ON UPDATE CASCADE,
  ADD CONSTRAINT `fk_aud_m_almacenes` FOREIGN KEY (`modificado_por`) REFERENCES `usuarios` (`ID_Usuario`) ON UPDATE CASCADE;

--
-- Filtros para la tabla `bitacora_acceso`
--
ALTER TABLE `bitacora_acceso`
  ADD CONSTRAINT `fk_aud_c_bitacora_acceso` FOREIGN KEY (`creado_por`) REFERENCES `usuarios` (`ID_Usuario`) ON UPDATE CASCADE,
  ADD CONSTRAINT `fk_aud_m_bitacora_acceso` FOREIGN KEY (`modificado_por`) REFERENCES `usuarios` (`ID_Usuario`) ON UPDATE CASCADE,
  ADD CONSTRAINT `fk_bitacora_acceso_borrado_por` FOREIGN KEY (`borrado_por`) REFERENCES `usuarios` (`ID_Usuario`),
  ADD CONSTRAINT `fk_bitacora_usuario` FOREIGN KEY (`ID_Usuario`) REFERENCES `usuarios` (`ID_Usuario`) ON DELETE SET NULL;

--
-- Filtros para la tabla `clientes`
--
ALTER TABLE `clientes`
  ADD CONSTRAINT `clientes_ibfk_1` FOREIGN KEY (`ID_TipoCliente`) REFERENCES `tipos_cliente` (`ID_TipoCliente`),
  ADD CONSTRAINT `fk_aud_c_clientes` FOREIGN KEY (`creado_por`) REFERENCES `usuarios` (`ID_Usuario`) ON UPDATE CASCADE,
  ADD CONSTRAINT `fk_aud_m_clientes` FOREIGN KEY (`modificado_por`) REFERENCES `usuarios` (`ID_Usuario`) ON UPDATE CASCADE,
  ADD CONSTRAINT `fk_clientes_borrado_por` FOREIGN KEY (`borrado_por`) REFERENCES `usuarios` (`ID_Usuario`),
  ADD CONSTRAINT `fk_clientes_estatus` FOREIGN KEY (`ID_EstatusEntidad`) REFERENCES `estatus_entidad` (`ID_EstatusEntidad`);

--
-- Filtros para la tabla `colonias`
--
ALTER TABLE `colonias`
  ADD CONSTRAINT `colonias_ibfk_1` FOREIGN KEY (`ID_Municipio`) REFERENCES `municipios` (`ID_Municipio`),
  ADD CONSTRAINT `fk_aud_c_colonias` FOREIGN KEY (`creado_por`) REFERENCES `usuarios` (`ID_Usuario`) ON UPDATE CASCADE,
  ADD CONSTRAINT `fk_aud_m_colonias` FOREIGN KEY (`modificado_por`) REFERENCES `usuarios` (`ID_Usuario`) ON UPDATE CASCADE,
  ADD CONSTRAINT `fk_colonias_borrado_por` FOREIGN KEY (`borrado_por`) REFERENCES `usuarios` (`ID_Usuario`);

--
-- Filtros para la tabla `compatibilidad_pieza_modelo`
--
ALTER TABLE `compatibilidad_pieza_modelo`
  ADD CONSTRAINT `compatibilidad_pieza_modelo_ibfk_1` FOREIGN KEY (`ID_Pieza`) REFERENCES `productos` (`ID_Producto`),
  ADD CONSTRAINT `compatibilidad_pieza_modelo_ibfk_2` FOREIGN KEY (`ID_ModeloMaquina`) REFERENCES `modelos_maquina` (`ID_ModeloMaquina`),
  ADD CONSTRAINT `fk_aud_c_compatibilidad_pieza_modelo` FOREIGN KEY (`creado_por`) REFERENCES `usuarios` (`ID_Usuario`) ON UPDATE CASCADE,
  ADD CONSTRAINT `fk_aud_m_compatibilidad_pieza_modelo` FOREIGN KEY (`modificado_por`) REFERENCES `usuarios` (`ID_Usuario`) ON UPDATE CASCADE,
  ADD CONSTRAINT `fk_compatibilidad_pieza_modelo_borrado_por` FOREIGN KEY (`borrado_por`) REFERENCES `usuarios` (`ID_Usuario`);

--
-- Filtros para la tabla `condiciones_pago`
--
ALTER TABLE `condiciones_pago`
  ADD CONSTRAINT `fk_aud_c_condiciones_pago` FOREIGN KEY (`creado_por`) REFERENCES `usuarios` (`ID_Usuario`) ON UPDATE CASCADE,
  ADD CONSTRAINT `fk_aud_m_condiciones_pago` FOREIGN KEY (`modificado_por`) REFERENCES `usuarios` (`ID_Usuario`) ON UPDATE CASCADE,
  ADD CONSTRAINT `fk_condiciones_pago_borrado_por` FOREIGN KEY (`borrado_por`) REFERENCES `usuarios` (`ID_Usuario`);

--
-- Filtros para la tabla `cuentas_por_pagar`
--
ALTER TABLE `cuentas_por_pagar`
  ADD CONSTRAINT `cuentas_por_pagar_ibfk_1` FOREIGN KEY (`ID_Proveedor`) REFERENCES `proveedores` (`ID_Proveedor`),
  ADD CONSTRAINT `cuentas_por_pagar_ibfk_2` FOREIGN KEY (`ID_Orden`) REFERENCES `ordenes_compra` (`ID_Orden`),
  ADD CONSTRAINT `fk_aud_c_cuentas_por_pagar` FOREIGN KEY (`creado_por`) REFERENCES `usuarios` (`ID_Usuario`) ON UPDATE CASCADE,
  ADD CONSTRAINT `fk_aud_m_cuentas_por_pagar` FOREIGN KEY (`modificado_por`) REFERENCES `usuarios` (`ID_Usuario`) ON UPDATE CASCADE,
  ADD CONSTRAINT `fk_cuentas_por_pagar_borrado_por` FOREIGN KEY (`borrado_por`) REFERENCES `usuarios` (`ID_Usuario`),
  ADD CONSTRAINT `fk_cxp_estatus` FOREIGN KEY (`ID_EstatusFinanciero`) REFERENCES `estatus_financiero` (`ID_EstatusFinanciero`);

--
-- Filtros para la tabla `departamentos`
--
ALTER TABLE `departamentos`
  ADD CONSTRAINT `fk_aud_c_departamentos` FOREIGN KEY (`creado_por`) REFERENCES `usuarios` (`ID_Usuario`) ON UPDATE CASCADE,
  ADD CONSTRAINT `fk_aud_m_departamentos` FOREIGN KEY (`modificado_por`) REFERENCES `usuarios` (`ID_Usuario`) ON UPDATE CASCADE,
  ADD CONSTRAINT `fk_departamentos_borrado_por` FOREIGN KEY (`borrado_por`) REFERENCES `usuarios` (`ID_Usuario`);

--
-- Filtros para la tabla `detalle_orden_compra`
--
ALTER TABLE `detalle_orden_compra`
  ADD CONSTRAINT `detalle_orden_compra_ibfk_1` FOREIGN KEY (`ID_Orden`) REFERENCES `ordenes_compra` (`ID_Orden`),
  ADD CONSTRAINT `detalle_orden_compra_ibfk_2` FOREIGN KEY (`ID_Pieza`) REFERENCES `productos` (`ID_Producto`),
  ADD CONSTRAINT `fk_aud_c_detalle_orden_compra` FOREIGN KEY (`creado_por`) REFERENCES `usuarios` (`ID_Usuario`) ON UPDATE CASCADE,
  ADD CONSTRAINT `fk_aud_m_detalle_orden_compra` FOREIGN KEY (`modificado_por`) REFERENCES `usuarios` (`ID_Usuario`) ON UPDATE CASCADE,
  ADD CONSTRAINT `fk_detalle_orden_compra_borrado_por` FOREIGN KEY (`borrado_por`) REFERENCES `usuarios` (`ID_Usuario`);

--
-- Filtros para la tabla `detalle_pedidos`
--
ALTER TABLE `detalle_pedidos`
  ADD CONSTRAINT `detalle_pedidos_ibfk_1` FOREIGN KEY (`ID_Pedido`) REFERENCES `pedidos` (`ID_Pedido`),
  ADD CONSTRAINT `detalle_pedidos_ibfk_2` FOREIGN KEY (`ID_Producto`) REFERENCES `productos` (`ID_Producto`),
  ADD CONSTRAINT `fk_aud_c_detalle_pedidos` FOREIGN KEY (`creado_por`) REFERENCES `usuarios` (`ID_Usuario`) ON UPDATE CASCADE,
  ADD CONSTRAINT `fk_aud_m_detalle_pedidos` FOREIGN KEY (`modificado_por`) REFERENCES `usuarios` (`ID_Usuario`) ON UPDATE CASCADE,
  ADD CONSTRAINT `fk_detalle_pedidos_borrado_por` FOREIGN KEY (`borrado_por`) REFERENCES `usuarios` (`ID_Usuario`);

--
-- Filtros para la tabla `detalle_recepcion`
--
ALTER TABLE `detalle_recepcion`
  ADD CONSTRAINT `detalle_recepcion_ibfk_1` FOREIGN KEY (`ID_Recepcion`) REFERENCES `recepciones_mercancia` (`ID_Recepcion`),
  ADD CONSTRAINT `detalle_recepcion_ibfk_2` FOREIGN KEY (`ID_Pieza`) REFERENCES `productos` (`ID_Producto`),
  ADD CONSTRAINT `detalle_recepcion_ibfk_3` FOREIGN KEY (`ID_MotivoRechazo`) REFERENCES `motivos_rechazo` (`ID_MotivoRechazo`),
  ADD CONSTRAINT `fk_aud_c_detalle_recepcion` FOREIGN KEY (`creado_por`) REFERENCES `usuarios` (`ID_Usuario`) ON UPDATE CASCADE,
  ADD CONSTRAINT `fk_aud_m_detalle_recepcion` FOREIGN KEY (`modificado_por`) REFERENCES `usuarios` (`ID_Usuario`) ON UPDATE CASCADE,
  ADD CONSTRAINT `fk_detalle_recepcion_borrado_por` FOREIGN KEY (`borrado_por`) REFERENCES `usuarios` (`ID_Usuario`);

--
-- Filtros para la tabla `direcciones_envio`
--
ALTER TABLE `direcciones_envio`
  ADD CONSTRAINT `direcciones_envio_ibfk_1` FOREIGN KEY (`ID_Cliente`) REFERENCES `clientes` (`ID_Cliente`),
  ADD CONSTRAINT `direcciones_envio_ibfk_2` FOREIGN KEY (`ID_Colonia`) REFERENCES `colonias` (`ID_Colonia`),
  ADD CONSTRAINT `fk_aud_c_direcciones_envio` FOREIGN KEY (`creado_por`) REFERENCES `usuarios` (`ID_Usuario`) ON UPDATE CASCADE,
  ADD CONSTRAINT `fk_aud_m_direcciones_envio` FOREIGN KEY (`modificado_por`) REFERENCES `usuarios` (`ID_Usuario`) ON UPDATE CASCADE,
  ADD CONSTRAINT `fk_direcciones_envio_borrado_por` FOREIGN KEY (`borrado_por`) REFERENCES `usuarios` (`ID_Usuario`);

--
-- Filtros para la tabla `direcciones_facturacion`
--
ALTER TABLE `direcciones_facturacion`
  ADD CONSTRAINT `direcciones_facturacion_ibfk_1` FOREIGN KEY (`ID_Cliente`) REFERENCES `clientes` (`ID_Cliente`),
  ADD CONSTRAINT `direcciones_facturacion_ibfk_2` FOREIGN KEY (`ID_Colonia`) REFERENCES `colonias` (`ID_Colonia`),
  ADD CONSTRAINT `fk_aud_c_direcciones_facturacion` FOREIGN KEY (`creado_por`) REFERENCES `usuarios` (`ID_Usuario`) ON UPDATE CASCADE,
  ADD CONSTRAINT `fk_aud_m_direcciones_facturacion` FOREIGN KEY (`modificado_por`) REFERENCES `usuarios` (`ID_Usuario`) ON UPDATE CASCADE,
  ADD CONSTRAINT `fk_direcciones_facturacion_borrado_por` FOREIGN KEY (`borrado_por`) REFERENCES `usuarios` (`ID_Usuario`);

--
-- Filtros para la tabla `empleados`
--
ALTER TABLE `empleados`
  ADD CONSTRAINT `empleados_ibfk_1` FOREIGN KEY (`ID_Puesto`) REFERENCES `puestos` (`ID_Puesto`),
  ADD CONSTRAINT `empleados_ibfk_2` FOREIGN KEY (`ID_Turno`) REFERENCES `turnos` (`ID_Turno`),
  ADD CONSTRAINT `fk_aud_c_empleados` FOREIGN KEY (`creado_por`) REFERENCES `usuarios` (`ID_Usuario`) ON UPDATE CASCADE,
  ADD CONSTRAINT `fk_aud_m_empleados` FOREIGN KEY (`modificado_por`) REFERENCES `usuarios` (`ID_Usuario`) ON UPDATE CASCADE,
  ADD CONSTRAINT `fk_empleados_borrado_por` FOREIGN KEY (`borrado_por`) REFERENCES `usuarios` (`ID_Usuario`),
  ADD CONSTRAINT `fk_empleados_estatus` FOREIGN KEY (`ID_EstatusEntidad`) REFERENCES `estatus_entidad` (`ID_EstatusEntidad`);

--
-- Filtros para la tabla `equipos_cliente`
--
ALTER TABLE `equipos_cliente`
  ADD CONSTRAINT `equiposcliente_ibfk_1` FOREIGN KEY (`ID_Cliente`) REFERENCES `clientes` (`ID_Cliente`),
  ADD CONSTRAINT `equiposcliente_ibfk_2` FOREIGN KEY (`ID_MarcaMaquina`) REFERENCES `marcas_maquinas` (`ID_MarcaMaquina`),
  ADD CONSTRAINT `equiposcliente_ibfk_3` FOREIGN KEY (`ID_ModeloMaquina`) REFERENCES `modelos_maquina` (`ID_ModeloMaquina`),
  ADD CONSTRAINT `fk_aud_c_equiposcliente` FOREIGN KEY (`creado_por`) REFERENCES `usuarios` (`ID_Usuario`) ON UPDATE CASCADE,
  ADD CONSTRAINT `fk_aud_m_equiposcliente` FOREIGN KEY (`modificado_por`) REFERENCES `usuarios` (`ID_Usuario`) ON UPDATE CASCADE,
  ADD CONSTRAINT `fk_equipos_cliente_borrado_por` FOREIGN KEY (`borrado_por`) REFERENCES `usuarios` (`ID_Usuario`);

--
-- Filtros para la tabla `estados`
--
ALTER TABLE `estados`
  ADD CONSTRAINT `estados_ibfk_1` FOREIGN KEY (`ID_Pais`) REFERENCES `paises` (`ID_Pais`),
  ADD CONSTRAINT `fk_aud_c_estados` FOREIGN KEY (`creado_por`) REFERENCES `usuarios` (`ID_Usuario`) ON UPDATE CASCADE,
  ADD CONSTRAINT `fk_aud_m_estados` FOREIGN KEY (`modificado_por`) REFERENCES `usuarios` (`ID_Usuario`) ON UPDATE CASCADE,
  ADD CONSTRAINT `fk_estados_borrado_por` FOREIGN KEY (`borrado_por`) REFERENCES `usuarios` (`ID_Usuario`);

--
-- Filtros para la tabla `estatus_entidad`
--
ALTER TABLE `estatus_entidad`
  ADD CONSTRAINT `fk_aud_c_estatus_entidad` FOREIGN KEY (`creado_por`) REFERENCES `usuarios` (`ID_Usuario`) ON UPDATE CASCADE,
  ADD CONSTRAINT `fk_aud_m_estatus_entidad` FOREIGN KEY (`modificado_por`) REFERENCES `usuarios` (`ID_Usuario`) ON UPDATE CASCADE,
  ADD CONSTRAINT `fk_estatus_entidad_borrado_por` FOREIGN KEY (`borrado_por`) REFERENCES `usuarios` (`ID_Usuario`);

--
-- Filtros para la tabla `estatus_envio`
--
ALTER TABLE `estatus_envio`
  ADD CONSTRAINT `fk_aud_c_estatusenvio` FOREIGN KEY (`creado_por`) REFERENCES `usuarios` (`ID_Usuario`) ON UPDATE CASCADE,
  ADD CONSTRAINT `fk_aud_m_estatusenvio` FOREIGN KEY (`modificado_por`) REFERENCES `usuarios` (`ID_Usuario`) ON UPDATE CASCADE,
  ADD CONSTRAINT `fk_estatus_envio_borrado_por` FOREIGN KEY (`borrado_por`) REFERENCES `usuarios` (`ID_Usuario`);

--
-- Filtros para la tabla `estatus_financiero`
--
ALTER TABLE `estatus_financiero`
  ADD CONSTRAINT `fk_aud_c_estatus_financiero` FOREIGN KEY (`creado_por`) REFERENCES `usuarios` (`ID_Usuario`) ON UPDATE CASCADE,
  ADD CONSTRAINT `fk_aud_m_estatus_financiero` FOREIGN KEY (`modificado_por`) REFERENCES `usuarios` (`ID_Usuario`) ON UPDATE CASCADE,
  ADD CONSTRAINT `fk_estatus_financiero_borrado_por` FOREIGN KEY (`borrado_por`) REFERENCES `usuarios` (`ID_Usuario`);

--
-- Filtros para la tabla `estatus_orden_compra`
--
ALTER TABLE `estatus_orden_compra`
  ADD CONSTRAINT `fk_aud_c_estatus_orden_compra` FOREIGN KEY (`creado_por`) REFERENCES `usuarios` (`ID_Usuario`) ON UPDATE CASCADE,
  ADD CONSTRAINT `fk_aud_m_estatus_orden_compra` FOREIGN KEY (`modificado_por`) REFERENCES `usuarios` (`ID_Usuario`) ON UPDATE CASCADE,
  ADD CONSTRAINT `fk_estatus_orden_compra_borrado_por` FOREIGN KEY (`borrado_por`) REFERENCES `usuarios` (`ID_Usuario`);

--
-- Filtros para la tabla `estatus_pedidos`
--
ALTER TABLE `estatus_pedidos`
  ADD CONSTRAINT `fk_aud_c_estatus_pedidos` FOREIGN KEY (`creado_por`) REFERENCES `usuarios` (`ID_Usuario`) ON UPDATE CASCADE,
  ADD CONSTRAINT `fk_aud_m_estatus_pedidos` FOREIGN KEY (`modificado_por`) REFERENCES `usuarios` (`ID_Usuario`) ON UPDATE CASCADE,
  ADD CONSTRAINT `fk_estatus_pedidos_borrado_por` FOREIGN KEY (`borrado_por`) REFERENCES `usuarios` (`ID_Usuario`);

--
-- Filtros para la tabla `estatus_servicio`
--
ALTER TABLE `estatus_servicio`
  ADD CONSTRAINT `fk_aud_c_estatusservicio` FOREIGN KEY (`creado_por`) REFERENCES `usuarios` (`ID_Usuario`) ON UPDATE CASCADE,
  ADD CONSTRAINT `fk_aud_m_estatusservicio` FOREIGN KEY (`modificado_por`) REFERENCES `usuarios` (`ID_Usuario`) ON UPDATE CASCADE,
  ADD CONSTRAINT `fk_estatus_servicio_borrado_por` FOREIGN KEY (`borrado_por`) REFERENCES `usuarios` (`ID_Usuario`);

--
-- Filtros para la tabla `facturas`
--
ALTER TABLE `facturas`
  ADD CONSTRAINT `facturas_ibfk_2` FOREIGN KEY (`ID_Impuesto`) REFERENCES `impuestos` (`ID_Impuesto`),
  ADD CONSTRAINT `fk_aud_c_facturas` FOREIGN KEY (`creado_por`) REFERENCES `usuarios` (`ID_Usuario`) ON UPDATE CASCADE,
  ADD CONSTRAINT `fk_aud_m_facturas` FOREIGN KEY (`modificado_por`) REFERENCES `usuarios` (`ID_Usuario`) ON UPDATE CASCADE,
  ADD CONSTRAINT `fk_factura_dir_cliente` FOREIGN KEY (`ID_Direccion_Facturacion`,`ID_Cliente`) REFERENCES `direcciones_facturacion` (`ID_Direccion_Facturacion`, `ID_Cliente`),
  ADD CONSTRAINT `fk_factura_pedido_cliente` FOREIGN KEY (`ID_Pedido`,`ID_Cliente`) REFERENCES `pedidos` (`ID_Pedido`, `ID_Cliente`),
  ADD CONSTRAINT `fk_facturas_borrado_por` FOREIGN KEY (`borrado_por`) REFERENCES `usuarios` (`ID_Usuario`),
  ADD CONSTRAINT `fk_facturas_estatus` FOREIGN KEY (`ID_EstatusFinanciero`) REFERENCES `estatus_financiero` (`ID_EstatusFinanciero`);

--
-- Filtros para la tabla `guias_envio`
--
ALTER TABLE `guias_envio`
  ADD CONSTRAINT `fk_aud_c_guias_envio` FOREIGN KEY (`creado_por`) REFERENCES `usuarios` (`ID_Usuario`) ON UPDATE CASCADE,
  ADD CONSTRAINT `fk_aud_m_guias_envio` FOREIGN KEY (`modificado_por`) REFERENCES `usuarios` (`ID_Usuario`) ON UPDATE CASCADE,
  ADD CONSTRAINT `fk_guia_dir_cliente` FOREIGN KEY (`ID_Direcciones_Envio`,`ID_Cliente`) REFERENCES `direcciones_envio` (`ID_Direcciones_Envio`, `ID_Cliente`),
  ADD CONSTRAINT `fk_guia_pedido_cliente` FOREIGN KEY (`ID_Pedido`,`ID_Cliente`) REFERENCES `pedidos` (`ID_Pedido`, `ID_Cliente`),
  ADD CONSTRAINT `fk_guias_envio_borrado_por` FOREIGN KEY (`borrado_por`) REFERENCES `usuarios` (`ID_Usuario`),
  ADD CONSTRAINT `guias_envio_ibfk_2` FOREIGN KEY (`ID_Paqueteria`) REFERENCES `paqueterias` (`ID_Paqueteria`),
  ADD CONSTRAINT `guias_envio_ibfk_3` FOREIGN KEY (`ID_EstatusEnvio`) REFERENCES `estatus_envio` (`ID_EstatusEnvio`);

--
-- Filtros para la tabla `historial_movimientos_inventario`
--
ALTER TABLE `historial_movimientos_inventario`
  ADD CONSTRAINT `fk_aud_c_historial_movimientos_inventario` FOREIGN KEY (`creado_por`) REFERENCES `usuarios` (`ID_Usuario`) ON UPDATE CASCADE,
  ADD CONSTRAINT `fk_aud_m_historial_movimientos_inventario` FOREIGN KEY (`modificado_por`) REFERENCES `usuarios` (`ID_Usuario`) ON UPDATE CASCADE,
  ADD CONSTRAINT `fk_historial_movimientos_inventario_borrado_por` FOREIGN KEY (`borrado_por`) REFERENCES `usuarios` (`ID_Usuario`),
  ADD CONSTRAINT `historial_movimientos_inventario_ibfk_1` FOREIGN KEY (`ID_Pieza`) REFERENCES `productos` (`ID_Producto`),
  ADD CONSTRAINT `historial_movimientos_inventario_ibfk_2` FOREIGN KEY (`ID_TipoMovimiento`) REFERENCES `tipos_movimiento_inventario` (`ID_TipoMovimiento`);

--
-- Filtros para la tabla `impuestos`
--
ALTER TABLE `impuestos`
  ADD CONSTRAINT `fk_aud_c_impuestos` FOREIGN KEY (`creado_por`) REFERENCES `usuarios` (`ID_Usuario`) ON UPDATE CASCADE,
  ADD CONSTRAINT `fk_aud_m_impuestos` FOREIGN KEY (`modificado_por`) REFERENCES `usuarios` (`ID_Usuario`) ON UPDATE CASCADE,
  ADD CONSTRAINT `fk_impuestos_borrado_por` FOREIGN KEY (`borrado_por`) REFERENCES `usuarios` (`ID_Usuario`);

--
-- Filtros para la tabla `inventario_fisico`
--
ALTER TABLE `inventario_fisico`
  ADD CONSTRAINT `fk_aud_c_inventario_fisico` FOREIGN KEY (`creado_por`) REFERENCES `usuarios` (`ID_Usuario`) ON UPDATE CASCADE,
  ADD CONSTRAINT `fk_aud_m_inventario_fisico` FOREIGN KEY (`modificado_por`) REFERENCES `usuarios` (`ID_Usuario`) ON UPDATE CASCADE,
  ADD CONSTRAINT `fk_inventario_fisico_borrado_por` FOREIGN KEY (`borrado_por`) REFERENCES `usuarios` (`ID_Usuario`),
  ADD CONSTRAINT `inventario_fisico_ibfk_1` FOREIGN KEY (`ID_Pieza`) REFERENCES `productos` (`ID_Producto`),
  ADD CONSTRAINT `inventario_fisico_ibfk_2` FOREIGN KEY (`ID_Almacen`) REFERENCES `almacenes` (`ID_Almacen`);

--
-- Filtros para la tabla `marcas_maquinas`
--
ALTER TABLE `marcas_maquinas`
  ADD CONSTRAINT `fk_aud_c_marcas_maquinas` FOREIGN KEY (`creado_por`) REFERENCES `usuarios` (`ID_Usuario`) ON UPDATE CASCADE,
  ADD CONSTRAINT `fk_aud_m_marcas_maquinas` FOREIGN KEY (`modificado_por`) REFERENCES `usuarios` (`ID_Usuario`) ON UPDATE CASCADE,
  ADD CONSTRAINT `fk_marcas_maquinas_borrado_por` FOREIGN KEY (`borrado_por`) REFERENCES `usuarios` (`ID_Usuario`);

--
-- Filtros para la tabla `metodos_pago`
--
ALTER TABLE `metodos_pago`
  ADD CONSTRAINT `fk_aud_c_metodos_pago` FOREIGN KEY (`creado_por`) REFERENCES `usuarios` (`ID_Usuario`) ON UPDATE CASCADE,
  ADD CONSTRAINT `fk_aud_m_metodos_pago` FOREIGN KEY (`modificado_por`) REFERENCES `usuarios` (`ID_Usuario`) ON UPDATE CASCADE,
  ADD CONSTRAINT `fk_metodos_pago_borrado_por` FOREIGN KEY (`borrado_por`) REFERENCES `usuarios` (`ID_Usuario`);

--
-- Filtros para la tabla `modelos_maquina`
--
ALTER TABLE `modelos_maquina`
  ADD CONSTRAINT `fk_aud_c_modelos_maquina` FOREIGN KEY (`creado_por`) REFERENCES `usuarios` (`ID_Usuario`) ON UPDATE CASCADE,
  ADD CONSTRAINT `fk_aud_m_modelos_maquina` FOREIGN KEY (`modificado_por`) REFERENCES `usuarios` (`ID_Usuario`) ON UPDATE CASCADE,
  ADD CONSTRAINT `fk_modelos_maquina_borrado_por` FOREIGN KEY (`borrado_por`) REFERENCES `usuarios` (`ID_Usuario`),
  ADD CONSTRAINT `modelos_maquina_ibfk_1` FOREIGN KEY (`ID_MarcaMaquina`) REFERENCES `marcas_maquinas` (`ID_MarcaMaquina`),
  ADD CONSTRAINT `modelos_maquina_ibfk_2` FOREIGN KEY (`ID_TipoMaquina`) REFERENCES `tipos_maquinas` (`ID_TipoMaquina`);

--
-- Filtros para la tabla `monedas`
--
ALTER TABLE `monedas`
  ADD CONSTRAINT `fk_aud_c_monedas` FOREIGN KEY (`creado_por`) REFERENCES `usuarios` (`ID_Usuario`) ON UPDATE CASCADE,
  ADD CONSTRAINT `fk_aud_m_monedas` FOREIGN KEY (`modificado_por`) REFERENCES `usuarios` (`ID_Usuario`) ON UPDATE CASCADE,
  ADD CONSTRAINT `fk_monedas_borrado_por` FOREIGN KEY (`borrado_por`) REFERENCES `usuarios` (`ID_Usuario`);

--
-- Filtros para la tabla `motivos_rechazo`
--
ALTER TABLE `motivos_rechazo`
  ADD CONSTRAINT `fk_aud_c_motivos_rechazo` FOREIGN KEY (`creado_por`) REFERENCES `usuarios` (`ID_Usuario`) ON UPDATE CASCADE,
  ADD CONSTRAINT `fk_aud_m_motivos_rechazo` FOREIGN KEY (`modificado_por`) REFERENCES `usuarios` (`ID_Usuario`) ON UPDATE CASCADE,
  ADD CONSTRAINT `fk_motivos_rechazo_borrado_por` FOREIGN KEY (`borrado_por`) REFERENCES `usuarios` (`ID_Usuario`);

--
-- Filtros para la tabla `municipios`
--
ALTER TABLE `municipios`
  ADD CONSTRAINT `fk_aud_c_municipios` FOREIGN KEY (`creado_por`) REFERENCES `usuarios` (`ID_Usuario`) ON UPDATE CASCADE,
  ADD CONSTRAINT `fk_aud_m_municipios` FOREIGN KEY (`modificado_por`) REFERENCES `usuarios` (`ID_Usuario`) ON UPDATE CASCADE,
  ADD CONSTRAINT `fk_municipios_borrado_por` FOREIGN KEY (`borrado_por`) REFERENCES `usuarios` (`ID_Usuario`),
  ADD CONSTRAINT `municipios_ibfk_1` FOREIGN KEY (`ID_Estado`) REFERENCES `estados` (`ID_Estado`);

--
-- Filtros para la tabla `ordenes_compra`
--
ALTER TABLE `ordenes_compra`
  ADD CONSTRAINT `fk_aud_c_ordenes_compra` FOREIGN KEY (`creado_por`) REFERENCES `usuarios` (`ID_Usuario`) ON UPDATE CASCADE,
  ADD CONSTRAINT `fk_aud_m_ordenes_compra` FOREIGN KEY (`modificado_por`) REFERENCES `usuarios` (`ID_Usuario`) ON UPDATE CASCADE,
  ADD CONSTRAINT `fk_oc_estatus` FOREIGN KEY (`ID_EstatusOC`) REFERENCES `estatus_orden_compra` (`ID_EstatusOC`),
  ADD CONSTRAINT `fk_ordenes_compra_borrado_por` FOREIGN KEY (`borrado_por`) REFERENCES `usuarios` (`ID_Usuario`),
  ADD CONSTRAINT `ordenes_compra_ibfk_1` FOREIGN KEY (`ID_Proveedor`) REFERENCES `proveedores` (`ID_Proveedor`),
  ADD CONSTRAINT `ordenes_compra_ibfk_2` FOREIGN KEY (`ID_Moneda`) REFERENCES `monedas` (`ID_Moneda`);

--
-- Filtros para la tabla `ordenes_servicio`
--
ALTER TABLE `ordenes_servicio`
  ADD CONSTRAINT `fk_aud_c_ordenesservicio` FOREIGN KEY (`creado_por`) REFERENCES `usuarios` (`ID_Usuario`) ON UPDATE CASCADE,
  ADD CONSTRAINT `fk_aud_m_ordenesservicio` FOREIGN KEY (`modificado_por`) REFERENCES `usuarios` (`ID_Usuario`) ON UPDATE CASCADE,
  ADD CONSTRAINT `fk_ordenes_servicio_borrado_por` FOREIGN KEY (`borrado_por`) REFERENCES `usuarios` (`ID_Usuario`),
  ADD CONSTRAINT `ordenesservicio_ibfk_1` FOREIGN KEY (`ID_Equipo`) REFERENCES `equipos_cliente` (`ID_Equipo`),
  ADD CONSTRAINT `ordenesservicio_ibfk_2` FOREIGN KEY (`ID_TipoServicios`) REFERENCES `tipos_servicio_tecnico` (`ID_TipoServicios`),
  ADD CONSTRAINT `ordenesservicio_ibfk_3` FOREIGN KEY (`ID_EstatusServicio`) REFERENCES `estatus_servicio` (`ID_EstatusServicio`);

--
-- Filtros para la tabla `pagos_cliente`
--
ALTER TABLE `pagos_cliente`
  ADD CONSTRAINT `fk_aud_c_pagos_cliente` FOREIGN KEY (`creado_por`) REFERENCES `usuarios` (`ID_Usuario`) ON UPDATE CASCADE,
  ADD CONSTRAINT `fk_aud_m_pagos_cliente` FOREIGN KEY (`modificado_por`) REFERENCES `usuarios` (`ID_Usuario`) ON UPDATE CASCADE,
  ADD CONSTRAINT `fk_pagos_cliente_borrado_por` FOREIGN KEY (`borrado_por`) REFERENCES `usuarios` (`ID_Usuario`),
  ADD CONSTRAINT `pagos_cliente_ibfk_1` FOREIGN KEY (`ID_Factura`) REFERENCES `facturas` (`ID_Factura`),
  ADD CONSTRAINT `pagos_cliente_ibfk_2` FOREIGN KEY (`ID_MetodoPago`) REFERENCES `metodos_pago` (`ID_MetodoPago`);

--
-- Filtros para la tabla `pagos_proveedor`
--
ALTER TABLE `pagos_proveedor`
  ADD CONSTRAINT `fk_aud_c_pagos_proveedor` FOREIGN KEY (`creado_por`) REFERENCES `usuarios` (`ID_Usuario`) ON UPDATE CASCADE,
  ADD CONSTRAINT `fk_aud_m_pagos_proveedor` FOREIGN KEY (`modificado_por`) REFERENCES `usuarios` (`ID_Usuario`) ON UPDATE CASCADE,
  ADD CONSTRAINT `fk_pagos_proveedor_borrado_por` FOREIGN KEY (`borrado_por`) REFERENCES `usuarios` (`ID_Usuario`),
  ADD CONSTRAINT `pagos_proveedor_ibfk_1` FOREIGN KEY (`ID_CuentaPagar`) REFERENCES `cuentas_por_pagar` (`ID_CuentaPagar`),
  ADD CONSTRAINT `pagos_proveedor_ibfk_2` FOREIGN KEY (`ID_MetodoPago`) REFERENCES `metodos_pago` (`ID_MetodoPago`);

--
-- Filtros para la tabla `paises`
--
ALTER TABLE `paises`
  ADD CONSTRAINT `fk_aud_c_paises` FOREIGN KEY (`creado_por`) REFERENCES `usuarios` (`ID_Usuario`) ON UPDATE CASCADE,
  ADD CONSTRAINT `fk_aud_m_paises` FOREIGN KEY (`modificado_por`) REFERENCES `usuarios` (`ID_Usuario`) ON UPDATE CASCADE,
  ADD CONSTRAINT `fk_paises_borrado_por` FOREIGN KEY (`borrado_por`) REFERENCES `usuarios` (`ID_Usuario`);

--
-- Filtros para la tabla `paqueterias`
--
ALTER TABLE `paqueterias`
  ADD CONSTRAINT `fk_aud_c_paqueterias` FOREIGN KEY (`creado_por`) REFERENCES `usuarios` (`ID_Usuario`) ON UPDATE CASCADE,
  ADD CONSTRAINT `fk_aud_m_paqueterias` FOREIGN KEY (`modificado_por`) REFERENCES `usuarios` (`ID_Usuario`) ON UPDATE CASCADE,
  ADD CONSTRAINT `fk_paqueterias_borrado_por` FOREIGN KEY (`borrado_por`) REFERENCES `usuarios` (`ID_Usuario`);

--
-- Filtros para la tabla `pedidos`
--
ALTER TABLE `pedidos`
  ADD CONSTRAINT `fk_aud_c_pedidos` FOREIGN KEY (`creado_por`) REFERENCES `usuarios` (`ID_Usuario`) ON UPDATE CASCADE,
  ADD CONSTRAINT `fk_aud_m_pedidos` FOREIGN KEY (`modificado_por`) REFERENCES `usuarios` (`ID_Usuario`) ON UPDATE CASCADE,
  ADD CONSTRAINT `fk_pedidos_borrado_por` FOREIGN KEY (`borrado_por`) REFERENCES `usuarios` (`ID_Usuario`),
  ADD CONSTRAINT `fk_pedidos_estatus` FOREIGN KEY (`ID_EstatusPedido`) REFERENCES `estatus_pedidos` (`ID_EstatusPedido`),
  ADD CONSTRAINT `fk_pedidos_usuario_cliente` FOREIGN KEY (`ID_Usuario`,`ID_Cliente`) REFERENCES `usuarios` (`ID_Usuario`, `ID_Cliente`),
  ADD CONSTRAINT `pedidos_ibfk_2` FOREIGN KEY (`ID_Cliente`) REFERENCES `clientes` (`ID_Cliente`);

--
-- Filtros para la tabla `productos`
--
ALTER TABLE `productos`
  ADD CONSTRAINT `fk_aud_c_productos` FOREIGN KEY (`creado_por`) REFERENCES `usuarios` (`ID_Usuario`) ON UPDATE CASCADE,
  ADD CONSTRAINT `fk_aud_m_productos` FOREIGN KEY (`modificado_por`) REFERENCES `usuarios` (`ID_Usuario`) ON UPDATE CASCADE,
  ADD CONSTRAINT `fk_productos_borrado_por` FOREIGN KEY (`borrado_por`) REFERENCES `usuarios` (`ID_Usuario`);

--
-- Filtros para la tabla `proveedores`
--
ALTER TABLE `proveedores`
  ADD CONSTRAINT `fk_aud_c_proveedores` FOREIGN KEY (`creado_por`) REFERENCES `usuarios` (`ID_Usuario`) ON UPDATE CASCADE,
  ADD CONSTRAINT `fk_aud_m_proveedores` FOREIGN KEY (`modificado_por`) REFERENCES `usuarios` (`ID_Usuario`) ON UPDATE CASCADE,
  ADD CONSTRAINT `fk_proveedores_borrado_por` FOREIGN KEY (`borrado_por`) REFERENCES `usuarios` (`ID_Usuario`),
  ADD CONSTRAINT `fk_proveedores_estatus` FOREIGN KEY (`ID_EstatusEntidad`) REFERENCES `estatus_entidad` (`ID_EstatusEntidad`),
  ADD CONSTRAINT `proveedores_ibfk_1` FOREIGN KEY (`ID_Condicion`) REFERENCES `condiciones_pago` (`ID_Condicion`);

--
-- Filtros para la tabla `puestos`
--
ALTER TABLE `puestos`
  ADD CONSTRAINT `fk_aud_c_puestos` FOREIGN KEY (`creado_por`) REFERENCES `usuarios` (`ID_Usuario`) ON UPDATE CASCADE,
  ADD CONSTRAINT `fk_aud_m_puestos` FOREIGN KEY (`modificado_por`) REFERENCES `usuarios` (`ID_Usuario`) ON UPDATE CASCADE,
  ADD CONSTRAINT `fk_puestos_borrado_por` FOREIGN KEY (`borrado_por`) REFERENCES `usuarios` (`ID_Usuario`),
  ADD CONSTRAINT `puestos_ibfk_1` FOREIGN KEY (`ID_Departamento`) REFERENCES `departamentos` (`ID_Departamento`);

--
-- Filtros para la tabla `recepciones_mercancia`
--
ALTER TABLE `recepciones_mercancia`
  ADD CONSTRAINT `fk_aud_c_recepciones_mercancia` FOREIGN KEY (`creado_por`) REFERENCES `usuarios` (`ID_Usuario`) ON UPDATE CASCADE,
  ADD CONSTRAINT `fk_aud_m_recepciones_mercancia` FOREIGN KEY (`modificado_por`) REFERENCES `usuarios` (`ID_Usuario`) ON UPDATE CASCADE,
  ADD CONSTRAINT `fk_recepciones_mercancia_borrado_por` FOREIGN KEY (`borrado_por`) REFERENCES `usuarios` (`ID_Usuario`),
  ADD CONSTRAINT `recepciones_mercancia_ibfk_1` FOREIGN KEY (`ID_Orden`) REFERENCES `ordenes_compra` (`ID_Orden`),
  ADD CONSTRAINT `recepciones_mercancia_ibfk_2` FOREIGN KEY (`ID_Almacen`) REFERENCES `almacenes` (`ID_Almacen`);

--
-- Filtros para la tabla `refacciones_usadas_servicio`
--
ALTER TABLE `refacciones_usadas_servicio`
  ADD CONSTRAINT `fk_aud_c_refaccionesusadas_servicio` FOREIGN KEY (`creado_por`) REFERENCES `usuarios` (`ID_Usuario`) ON UPDATE CASCADE,
  ADD CONSTRAINT `fk_aud_m_refaccionesusadas_servicio` FOREIGN KEY (`modificado_por`) REFERENCES `usuarios` (`ID_Usuario`) ON UPDATE CASCADE,
  ADD CONSTRAINT `fk_refacciones_usadas_servicio_borrado_por` FOREIGN KEY (`borrado_por`) REFERENCES `usuarios` (`ID_Usuario`),
  ADD CONSTRAINT `refaccionesusadas_servicio_ibfk_1` FOREIGN KEY (`ID_OrdenServicio`) REFERENCES `ordenes_servicio` (`ID_OrdenServicio`),
  ADD CONSTRAINT `refaccionesusadas_servicio_ibfk_2` FOREIGN KEY (`ID_Pieza`) REFERENCES `productos` (`ID_Producto`);

--
-- Filtros para la tabla `roles`
--
ALTER TABLE `roles`
  ADD CONSTRAINT `fk_aud_c_roles` FOREIGN KEY (`creado_por`) REFERENCES `usuarios` (`ID_Usuario`) ON UPDATE CASCADE,
  ADD CONSTRAINT `fk_aud_m_roles` FOREIGN KEY (`modificado_por`) REFERENCES `usuarios` (`ID_Usuario`) ON UPDATE CASCADE,
  ADD CONSTRAINT `fk_roles_borrado_por` FOREIGN KEY (`borrado_por`) REFERENCES `usuarios` (`ID_Usuario`);

--
-- Filtros para la tabla `tecnicos_asignados`
--
ALTER TABLE `tecnicos_asignados`
  ADD CONSTRAINT `fk_aud_c_tecnicosasignados` FOREIGN KEY (`creado_por`) REFERENCES `usuarios` (`ID_Usuario`) ON UPDATE CASCADE,
  ADD CONSTRAINT `fk_aud_m_tecnicosasignados` FOREIGN KEY (`modificado_por`) REFERENCES `usuarios` (`ID_Usuario`) ON UPDATE CASCADE,
  ADD CONSTRAINT `fk_tecnicos_asignados_borrado_por` FOREIGN KEY (`borrado_por`) REFERENCES `usuarios` (`ID_Usuario`),
  ADD CONSTRAINT `tecnicosasignados_ibfk_1` FOREIGN KEY (`ID_OrdenServicio`) REFERENCES `ordenes_servicio` (`ID_OrdenServicio`),
  ADD CONSTRAINT `tecnicosasignados_ibfk_2` FOREIGN KEY (`ID_Empleado`) REFERENCES `empleados` (`ID_Empleado`);

--
-- Filtros para la tabla `tipos_cambio`
--
ALTER TABLE `tipos_cambio`
  ADD CONSTRAINT `fk_aud_c_tipos_cambio` FOREIGN KEY (`creado_por`) REFERENCES `usuarios` (`ID_Usuario`) ON UPDATE CASCADE,
  ADD CONSTRAINT `fk_aud_m_tipos_cambio` FOREIGN KEY (`modificado_por`) REFERENCES `usuarios` (`ID_Usuario`) ON UPDATE CASCADE,
  ADD CONSTRAINT `fk_tipos_cambio_borrado_por` FOREIGN KEY (`borrado_por`) REFERENCES `usuarios` (`ID_Usuario`),
  ADD CONSTRAINT `tipos_cambio_ibfk_1` FOREIGN KEY (`ID_Moneda`) REFERENCES `monedas` (`ID_Moneda`);

--
-- Filtros para la tabla `tipos_cliente`
--
ALTER TABLE `tipos_cliente`
  ADD CONSTRAINT `fk_aud_c_tipos_cliente` FOREIGN KEY (`creado_por`) REFERENCES `usuarios` (`ID_Usuario`) ON UPDATE CASCADE,
  ADD CONSTRAINT `fk_aud_m_tipos_cliente` FOREIGN KEY (`modificado_por`) REFERENCES `usuarios` (`ID_Usuario`) ON UPDATE CASCADE,
  ADD CONSTRAINT `fk_tipos_cliente_borrado_por` FOREIGN KEY (`borrado_por`) REFERENCES `usuarios` (`ID_Usuario`);

--
-- Filtros para la tabla `tipos_maquinas`
--
ALTER TABLE `tipos_maquinas`
  ADD CONSTRAINT `fk_aud_c_tipos_maquinas` FOREIGN KEY (`creado_por`) REFERENCES `usuarios` (`ID_Usuario`) ON UPDATE CASCADE,
  ADD CONSTRAINT `fk_aud_m_tipos_maquinas` FOREIGN KEY (`modificado_por`) REFERENCES `usuarios` (`ID_Usuario`) ON UPDATE CASCADE,
  ADD CONSTRAINT `fk_tipos_maquinas_borrado_por` FOREIGN KEY (`borrado_por`) REFERENCES `usuarios` (`ID_Usuario`);

--
-- Filtros para la tabla `tipos_movimiento_inventario`
--
ALTER TABLE `tipos_movimiento_inventario`
  ADD CONSTRAINT `fk_aud_c_tipos_movimiento_inventario` FOREIGN KEY (`creado_por`) REFERENCES `usuarios` (`ID_Usuario`) ON UPDATE CASCADE,
  ADD CONSTRAINT `fk_aud_m_tipos_movimiento_inventario` FOREIGN KEY (`modificado_por`) REFERENCES `usuarios` (`ID_Usuario`) ON UPDATE CASCADE,
  ADD CONSTRAINT `fk_tipos_movimiento_inventario_borrado_por` FOREIGN KEY (`borrado_por`) REFERENCES `usuarios` (`ID_Usuario`);

--
-- Filtros para la tabla `tipos_servicio_tecnico`
--
ALTER TABLE `tipos_servicio_tecnico`
  ADD CONSTRAINT `fk_aud_c_tiposservicio_tecnico` FOREIGN KEY (`creado_por`) REFERENCES `usuarios` (`ID_Usuario`) ON UPDATE CASCADE,
  ADD CONSTRAINT `fk_aud_m_tiposservicio_tecnico` FOREIGN KEY (`modificado_por`) REFERENCES `usuarios` (`ID_Usuario`) ON UPDATE CASCADE,
  ADD CONSTRAINT `fk_tipos_servicio_tecnico_borrado_por` FOREIGN KEY (`borrado_por`) REFERENCES `usuarios` (`ID_Usuario`);

--
-- Filtros para la tabla `turnos`
--
ALTER TABLE `turnos`
  ADD CONSTRAINT `fk_aud_c_turnos` FOREIGN KEY (`creado_por`) REFERENCES `usuarios` (`ID_Usuario`) ON UPDATE CASCADE,
  ADD CONSTRAINT `fk_aud_m_turnos` FOREIGN KEY (`modificado_por`) REFERENCES `usuarios` (`ID_Usuario`) ON UPDATE CASCADE,
  ADD CONSTRAINT `fk_turnos_borrado_por` FOREIGN KEY (`borrado_por`) REFERENCES `usuarios` (`ID_Usuario`);

--
-- Filtros para la tabla `usuarios`
--
ALTER TABLE `usuarios`
  ADD CONSTRAINT `fk_aud_c_usuarios` FOREIGN KEY (`creado_por`) REFERENCES `usuarios` (`ID_Usuario`) ON UPDATE CASCADE,
  ADD CONSTRAINT `fk_aud_m_usuarios` FOREIGN KEY (`modificado_por`) REFERENCES `usuarios` (`ID_Usuario`) ON UPDATE CASCADE,
  ADD CONSTRAINT `fk_usuarios_borrado_por` FOREIGN KEY (`borrado_por`) REFERENCES `usuarios` (`ID_Usuario`),
  ADD CONSTRAINT `fk_usuarios_cliente` FOREIGN KEY (`ID_Cliente`) REFERENCES `clientes` (`ID_Cliente`),
  ADD CONSTRAINT `usuarios_ibfk_1` FOREIGN KEY (`ID_Rol`) REFERENCES `roles` (`ID_Rol`);
COMMIT;

/*!40101 SET CHARACTER_SET_CLIENT=@OLD_CHARACTER_SET_CLIENT */;
/*!40101 SET CHARACTER_SET_RESULTS=@OLD_CHARACTER_SET_RESULTS */;
/*!40101 SET COLLATION_CONNECTION=@OLD_COLLATION_CONNECTION */;
