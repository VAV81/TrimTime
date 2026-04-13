-- Предотвращение двойного бронирования на уровне БД
-- Добавляем уникальное ограничение для активных записей

-- Создаем уникальный индекс для предотвращения двойного бронирования
-- Только активные записи (status = 'scheduled') не могут дублироваться по времени у одного мастера
CREATE UNIQUE INDEX IF NOT EXISTS unique_active_appointments 
ON appointments (barber_id, date_time) 
WHERE status = 'scheduled';

-- Комментарий для понимания
COMMENT ON INDEX unique_active_appointments IS 
'Предотвращает двойное бронирование: один мастер не может иметь две активные записи на одно время';

-- Также создадим функцию для проверки доступности слота
CREATE OR REPLACE FUNCTION check_slot_availability(
  p_barber_id UUID,
  p_date_time TIMESTAMP WITH TIME ZONE
) RETURNS BOOLEAN AS $$
BEGIN
  -- Проверяем, есть ли активная запись на это время
  RETURN NOT EXISTS (
    SELECT 1 FROM appointments 
    WHERE barber_id = p_barber_id 
      AND date_time = p_date_time 
      AND status = 'scheduled'
  );
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- Даем права на выполнение функции
GRANT EXECUTE ON FUNCTION check_slot_availability TO authenticated;
