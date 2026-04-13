-- Обновление логики обработки завершенных и отмененных записей

-- 1. Обновляем функцию check_slot_availability
-- Только активные записи (status = 'scheduled') блокируют слоты
-- Завершенные (completed) и отмененные (cancelled) записи НЕ блокируют
CREATE OR REPLACE FUNCTION check_slot_availability(
  p_barber_id UUID,
  p_date_time TIMESTAMP WITH TIME ZONE
) RETURNS BOOLEAN AS $$
BEGIN
  -- Проверяем, есть ли запись на это время
  -- Блокируют: 'scheduled' (активные) и 'completed' (завершенные)
  -- НЕ блокируют: 'cancelled' (отмененные) и 'no_show' (не пришел)
  IF EXISTS (
    SELECT 1 FROM appointments 
    WHERE barber_id = p_barber_id 
      AND date_time = p_date_time 
      AND status IN ('scheduled', 'completed')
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

  -- Если нет ни активных записей, ни блокировок - слот доступен
  RETURN TRUE;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- 2. Обновляем уникальный индекс - он уже учитывает только 'scheduled' записи
-- Этот индекс предотвращает двойное бронирование только для активных записей
-- Завершенные и отмененные записи не участвуют в уникальности
-- (индекс уже создан в supabase_prevent_double_booking.sql)

-- 3. Добавляем комментарий для понимания логики
COMMENT ON FUNCTION check_slot_availability IS 
'Проверяет доступность 15-минутного слота. Учитывает активные (scheduled) и завершенные (completed) записи, а также заблокированные интервалы. Только отмененные (cancelled) записи освобождают слот для повторного использования.';

-- 4. Создаем функцию для проверки, может ли клиент отменить запись
CREATE OR REPLACE FUNCTION can_client_cancel_appointment(
  p_appointment_id UUID,
  p_client_id UUID
) RETURNS BOOLEAN AS $$
DECLARE
  v_status TEXT;
  v_client_id UUID;
BEGIN
  -- Получаем статус и владельца записи
  SELECT status, client_id INTO v_status, v_client_id
  FROM appointments
  WHERE id = p_appointment_id;

  -- Проверяем, что запись существует
  IF NOT FOUND THEN
    RETURN FALSE;
  END IF;

  -- Проверяем, что пользователь - владелец записи
  IF v_client_id != p_client_id THEN
    RETURN FALSE;
  END IF;

  -- Запись можно отменить только если она в статусе 'scheduled'
  -- Завершенные, уже отмененные и пропущенные записи отменить нельзя
  RETURN v_status = 'scheduled';
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- Даем права на выполнение функций
GRANT EXECUTE ON FUNCTION can_client_cancel_appointment TO authenticated;

COMMENT ON FUNCTION can_client_cancel_appointment IS 
'Проверяет, может ли клиент отменить запись. Возвращает TRUE только для активных (scheduled) записей, принадлежащих клиенту.';
