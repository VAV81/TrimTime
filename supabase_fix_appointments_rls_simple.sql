-- Упрощенное исправление RLS политик для appointments
-- Все аутентифицированные пользователи могут читать ВСЕ записи

-- Удаляем все существующие политики для appointments
DROP POLICY IF EXISTS "appointments_select_policy" ON appointments;
DROP POLICY IF EXISTS "appointments_select_all_policy" ON appointments;
DROP POLICY IF EXISTS "appointments_insert_policy" ON appointments;
DROP POLICY IF EXISTS "appointments_update_policy" ON appointments;
DROP POLICY IF EXISTS "appointments_delete_policy" ON appointments;
DROP POLICY IF EXISTS "Users can view own appointments" ON appointments;
DROP POLICY IF EXISTS "Users can create appointments" ON appointments;

-- Новая политика SELECT: все аутентифицированные пользователи могут читать ВСЕ записи
-- Это необходимо для корректного отображения занятых слотов
CREATE POLICY "appointments_select_all_policy" ON appointments
FOR SELECT USING (
  auth.role() = 'authenticated'
);

-- Политика INSERT: только клиенты могут создавать записи для себя
CREATE POLICY "appointments_insert_policy" ON appointments
FOR INSERT WITH CHECK (
  -- Простая проверка: пользователь должен быть в таблице clients
  EXISTS (SELECT 1 FROM clients WHERE id = auth.uid()) AND
  client_id = auth.uid()
);

-- Политика UPDATE: пользователи могут обновлять только связанные с ними записи
CREATE POLICY "appointments_update_policy" ON appointments
FOR UPDATE USING (
  -- Клиенты могут обновлять свои записи
  client_id = auth.uid() OR
  -- Мастера могут обновлять записи к себе
  barber_id = auth.uid()
);

-- Политика DELETE: пользователи могут удалять только связанные с ними записи
CREATE POLICY "appointments_delete_policy" ON appointments
FOR DELETE USING (
  -- Клиенты могут удалять свои записи
  client_id = auth.uid() OR
  -- Мастера могут удалять записи к себе
  barber_id = auth.uid()
);

-- Комментарий для понимания
COMMENT ON POLICY "appointments_select_all_policy" ON appointments IS 
'Все аутентифицированные пользователи могут читать все записи для корректного отображения занятых слотов';
