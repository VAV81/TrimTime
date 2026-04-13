-- Исправление RLS политик для appointments
-- Клиенты должны видеть ВСЕ записи (для корректного отображения занятых слотов)
-- но редактировать только свои собственные

-- Удаляем старые политики для appointments
DROP POLICY IF EXISTS "appointments_select_policy" ON appointments;
DROP POLICY IF EXISTS "appointments_insert_policy" ON appointments;
DROP POLICY IF EXISTS "appointments_update_policy" ON appointments;
DROP POLICY IF EXISTS "appointments_delete_policy" ON appointments;

-- Новая политика SELECT: все аутентифицированные пользователи могут читать ВСЕ записи
-- Это необходимо для корректного отображения занятых слотов
CREATE POLICY "appointments_select_all_policy" ON appointments
FOR SELECT USING (
  auth.role() = 'authenticated'
);

-- Политика INSERT: клиенты могут создавать записи только для себя
CREATE POLICY "appointments_insert_policy" ON appointments
FOR INSERT WITH CHECK (
  -- Проверяем роль пользователя через RPC функцию
  CASE 
    WHEN get_user_role(auth.uid()) = 'client' THEN
      client_id = auth.uid()
    WHEN get_user_role(auth.uid()) = 'barber' THEN
      barber_id = auth.uid()
    ELSE FALSE
  END
);

-- Политика UPDATE: пользователи могут обновлять только свои записи
CREATE POLICY "appointments_update_policy" ON appointments
FOR UPDATE USING (
  -- Клиенты могут обновлять свои записи
  client_id = auth.uid() OR
  -- Мастера могут обновлять записи к себе
  barber_id = auth.uid()
);

-- Политика DELETE: пользователи могут удалять только свои записи
CREATE POLICY "appointments_delete_policy" ON appointments
FOR DELETE USING (
  -- Клиенты могут удалять свои записи
  client_id = auth.uid() OR
  -- Мастера могут удалять записи к себе
  barber_id = auth.uid()
);

-- Комментарий для понимания
COMMENT ON POLICY "appointments_select_all_policy" ON appointments IS 
'Все пользователи могут читать все записи для корректного отображения занятых слотов';
