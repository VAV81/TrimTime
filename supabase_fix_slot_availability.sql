-- Исправление функции check_slot_availability для учета заблокированных слотов

-- Обновляем функцию для проверки доступности слота
CREATE OR REPLACE FUNCTION check_slot_availability(
  p_barber_id UUID,
  p_date_time TIMESTAMP WITH TIME ZONE
) RETURNS BOOLEAN AS $$
BEGIN
  -- Проверяем, есть ли активная запись на это время
  IF EXISTS (
    SELECT 1 FROM appointments 
    WHERE barber_id = p_barber_id 
      AND date_time = p_date_time 
      AND status = 'scheduled'
  ) THEN
    RETURN FALSE;
  END IF;

  -- Проверяем, не попадает ли время в заблокированный интервал
  -- Слот длится 15 минут, поэтому проверяем пересечение интервалов
  IF EXISTS (
    SELECT 1 FROM blocked_time_slots 
    WHERE barber_id = p_barber_id 
      AND p_date_time < end_time 
      AND (p_date_time + INTERVAL '15 minutes') > start_time
  ) THEN
    RETURN FALSE;
  END IF;

  -- Если нет ни записей, ни блокировок - слот доступен
  RETURN TRUE;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- Комментарий для понимания
COMMENT ON FUNCTION check_slot_availability IS 
'Проверяет доступность 15-минутного слота: учитывает активные записи и заблокированные интервалы времени';
