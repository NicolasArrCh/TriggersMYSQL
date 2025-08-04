delimiter //
create trigger prevenir_cambio_pais_ciudad
before update on city
for each row
begin
	if old.countrycode <> new.countrycode then
		signal sqlstate '45000'
		set message_text = 'No se permite cambiar el país de una ciudad.';
	end if;
end;
//
delimiter ;

update city set CountryCode = 'COL' where name = 'Santa Fé';


create table if not exists country_delete_log (
	id int auto_increment primary key,
	country_code char(3),
	country_name varchar(255),
	delete_attempt_time timestamp default current_timestamp
);

CREATE TABLE country_delete_log (
    country_code CHAR(3),
    country_name VARCHAR(255)
);

delimiter //
create trigger log_intento_delete_country
before delete on country
for each row
begin
	insert into country_delete_log (country_code, country_name)
	values (old.code, old.name);
end;
//
delimiter ;

DELETE FROM country WHERE Code = 'COL';


CREATE TABLE IF NOT EXISTS estadisticas_semanales (
  id INT AUTO_INCREMENT PRIMARY KEY,
  total_ciudades INT,
  fecha TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

DELIMITER $$
CREATE EVENT actualizar_estadisticas_semanales
ON SCHEDULE EVERY 1 WEEK
DO
BEGIN
  INSERT INTO estadisticas_semanales (total_ciudades)
  SELECT COUNT(*) FROM city;
END$$
DELIMITER ;

SHOW EVENTS LIKE 'actualizar_estadisticas_semanales';


DELIMITER $$
CREATE TRIGGER evitar_ciudades_duplicadas
BEFORE INSERT ON city
FOR EACH ROW
BEGIN
  IF EXISTS (
    SELECT 1 FROM city
    WHERE Name = NEW.Name AND CountryCode = NEW.CountryCode
  ) THEN
    SIGNAL SQLSTATE '45000'
    SET MESSAGE_TEXT = 'Ya existe una ciudad con ese nombre en el mismo país';
  END IF;
END$$
DELIMITER ;

-- Verificación:
INSERT INTO city (Name, CountryCode, District, Population)
VALUES ('Bucaramanga', 'COL', 'Santander', 500000);


CREATE TABLE IF NOT EXISTS total_ciudades_por_pais (
  country_code CHAR(3) PRIMARY KEY,
  cantidad INT
);

-- Trigger después de insertar
DELIMITER $$
CREATE TRIGGER actualizar_total_ciudades_insert
AFTER INSERT ON city
FOR EACH ROW
BEGIN
  INSERT INTO total_ciudades_por_pais (country_code, cantidad)
  VALUES (NEW.CountryCode, 1)
  ON DUPLICATE KEY UPDATE cantidad = cantidad + 1;
END$$
DELIMITER ;

-- Trigger después de eliminar
DELIMITER $$
CREATE TRIGGER actualizar_total_ciudades_delete
AFTER DELETE ON city
FOR EACH ROW
BEGIN
  UPDATE total_ciudades_por_pais
  SET cantidad = cantidad - 1
  WHERE country_code = OLD.CountryCode;
END$$
DELIMITER ;

-- Verificación:
INSERT INTO city (Name, CountryCode, District, Population)
VALUES ('CiudadNueva', 'COL', 'Santander', 5000);
DELETE FROM city WHERE Name = 'CiudadNueva';

DELIMITER $$
CREATE EVENT borrar_ciudades_pequenas
ON SCHEDULE EVERY 1 MONTH
DO
BEGIN
  DELETE FROM city WHERE Population < 1000;
END$$
DELIMITER ;

-- Verificación:
INSERT INTO city (Name, CountryCode, District, Population)
VALUES ('Pueblito', 'COL', 'Santander', 900);
CALL borrar_ciudades_pequenas();

CREATE TABLE IF NOT EXISTS country_changes_log (
  id INT AUTO_INCREMENT PRIMARY KEY,
  codigo CHAR(3),
  nombre_antiguo VARCHAR(255),
  nombre_nuevo VARCHAR(255),
  fecha TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

DELIMITER $$
CREATE TRIGGER log_cambios_country
AFTER UPDATE ON country
FOR EACH ROW
BEGIN
  IF OLD.Name <> NEW.Name THEN
    INSERT INTO country_changes_log (codigo, nombre_antiguo, nombre_nuevo)
    VALUES (OLD.Code, OLD.Name, NEW.Name);
  END IF;
END$$
DELIMITER ;

UPDATE country SET Name = 'Colombia Nueva' WHERE Code = 'COL';

DELIMITER $$
CREATE TRIGGER evitar_disminucion_poblacion
BEFORE UPDATE ON city
FOR EACH ROW
BEGIN
  IF NEW.Population < OLD.Population / 2 THEN
    SIGNAL SQLSTATE '45000'
    SET MESSAGE_TEXT = 'No se permite disminuir la población más del 50%';
  END IF;
END$$
DELIMITER ;

-- Verificación:
UPDATE city SET Population = 1000 WHERE Name = 'Bucaramanga';


CREATE TABLE IF NOT EXISTS reporte_urbano_diario (
  id INT AUTO_INCREMENT PRIMARY KEY,
  country_code CHAR(3),
  total_urbana INT,
  fecha TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

DELIMITER $$
CREATE EVENT generar_reporte_urbano
ON SCHEDULE EVERY 1 DAY
DO
BEGIN
  INSERT INTO reporte_urbano_diario (country_code, total_urbana)
  SELECT CountryCode, SUM(Population)
  FROM city
  GROUP BY CountryCode
  ORDER BY SUM(Population) DESC
  LIMIT 10;
END$$
DELIMITER ;

CALL generar_reporte_urbano();

DELIMITER $$
CREATE TRIGGER evitar_eliminar_pais_con_ciudades
BEFORE DELETE ON country
FOR EACH ROW
BEGIN
  IF EXISTS (
    SELECT 1 FROM city WHERE CountryCode = OLD.Code
  ) THEN
    SIGNAL SQLSTATE '45000'
    SET MESSAGE_TEXT = 'No se puede eliminar un país con ciudades registradas';
  END IF;
END$$
DELIMITER ;

-- Verificación:
DELETE FROM country WHERE Code = 'COL';