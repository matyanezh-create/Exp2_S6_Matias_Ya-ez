-- =========================================
-- CASO 1: RECAUDACIÓN POR MÉDICOS
-- =========================================

-- Elimina la tabla si ya existe
BEGIN
   EXECUTE IMMEDIATE 'DROP TABLE RECAUDACION_BONOS_MEDICOS';
EXCEPTION
   WHEN OTHERS THEN NULL;
END;
/

-- Crear tabla
CREATE TABLE RECAUDACION_BONOS_MEDICOS AS
SELECT 
    m.rut_med || '-' || m.dv_run AS rut_medico,

    INITCAP(m.pnombre || ' ' || m.snombre || ' ' || m.apaterno || ' ' || m.amaterno) AS nombre_medico,

    u.nombre AS unidad_medica,

    ROUND(SUM(b.costo)) AS total_recaudado

FROM BONO_CONSULTA b

JOIN MEDICO m 
    ON b.rut_med = m.rut_med

JOIN UNIDAD_CONSULTA u 
    ON m.uni_id = u.uni_id

JOIN CARGO c 
    ON m.car_id = c.car_id

WHERE c.nombre NOT LIKE '%Director%'

GROUP BY 
    m.rut_med,
    m.dv_run,
    m.pnombre,
    m.snombre,
    m.apaterno,
    m.amaterno,
    u.nombre

ORDER BY total_recaudado ASC;

-- =========================================
-- CASO 2: BONOS NO PAGADOS (PÉRDIDAS)
-- =========================================

SELECT 
    e.nombre AS especialidad,

    COUNT(*) AS cantidad_bonos,

    ROUND(SUM(b.costo)) AS monto_total,

    MIN(b.fecha_bono) AS fecha_mas_antigua,

    CASE 
        WHEN MIN(b.fecha_bono) >= ADD_MONTHS(SYSDATE, -12)
            THEN 'COBRABLE'
        ELSE 'INCOBRABLE'
    END AS estado

FROM BONO_CONSULTA b

JOIN ESPECIALIDAD_MEDICA e 
    ON b.esp_id = e.esp_id

-- SUBCONSULTA: bonos que NO tienen pago
WHERE b.id_bono NOT IN (
    SELECT p.id_bono
    FROM PAGOS p
    WHERE p.fecha_pago IS NOT NULL
)

GROUP BY e.nombre

ORDER BY monto_total DESC;

-- =========================================
-- CASO 3: PROCESO COMPLETO PACIENTES
-- =========================================

-- Limpiar tabla (por si ya existe info)
TRUNCATE TABLE CANT_BONOS_PACIENTES_ANNIO;

-- Insertar datos calculados
INSERT INTO CANT_BONOS_PACIENTES_ANNIO
SELECT 
    EXTRACT(YEAR FROM SYSDATE) AS annio_calculo,

    p.pac_run,
    p.dv_run,

    -- Calcular edad
    TRUNC(MONTHS_BETWEEN(SYSDATE, p.fecha_nacimiento)/12) AS edad,

    COUNT(b.id_bono) AS cantidad_bonos,

    ROUND(SUM(b.costo)) AS monto_total_bonos,

    ss.descripcion AS sistema_salud

FROM PACIENTE p

JOIN BONO_CONSULTA b 
    ON p.pac_run = b.pac_run

JOIN SALUD s 
    ON p.sal_id = s.sal_id

JOIN SISTEMA_SALUD ss 
    ON s.tipo_sal_id = ss.tipo_sal_id

-- SOLO AÑO ACTUAL
WHERE EXTRACT(YEAR FROM b.fecha_bono) = EXTRACT(YEAR FROM SYSDATE)

GROUP BY 
    p.pac_run,
    p.dv_run,
    p.fecha_nacimiento,
    ss.descripcion

-- CONDICIÓN: menor o igual al promedio del año anterior
HAVING COUNT(b.id_bono) <= (
    SELECT ROUND(AVG(cant_bonos))
    FROM (
        SELECT COUNT(*) AS cant_bonos
        FROM BONO_CONSULTA
        WHERE EXTRACT(YEAR FROM fecha_bono) = EXTRACT(YEAR FROM SYSDATE) - 1
        GROUP BY pac_run
    )
);

--VERIFICACION FINAL
SELECT * FROM RECAUDACION_BONOS_MEDICOS;
SELECT * FROM CANT_BONOS_PACIENTES_ANNIO;