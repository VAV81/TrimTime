-- Приводим поле date_time к appointment_date для единообразия
-- Если в вашей БД используется date_time, переименуем его в appointment_date

-- Проверяем текущую структуру
SELECT column_name, data_type 
FROM information_schema.columns 
WHERE table_name = 'appointments' 
  AND column_name IN ('date_time', 'appointment_date');

-- Если у вас поле date_time - переименуем его
-- ALTER TABLE appointments RENAME COLUMN date_time TO appointment_date;

-- Или наоборот, если у вас appointment_date - переименуем в date_time
-- ALTER TABLE appointments RENAME COLUMN appointment_date TO date_time;

-- Рекомендуется использовать date_time для совместимости с текущим кодом
