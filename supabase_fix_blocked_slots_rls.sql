-- Исправляем RLS политики для blocked_time_slots
-- Клиенты должны видеть блокировки всех мастеров для записи

-- Удаляем старую политику чтения
DROP POLICY IF EXISTS "blocked_time_slots_select_policy" ON blocked_time_slots;

-- Создаем новую политику: аутентифицированные пользователи могут читать все блокировки
CREATE POLICY "blocked_time_slots_select_policy" ON blocked_time_slots
FOR SELECT USING (
  auth.role() = 'authenticated'
);

-- Политики вставки и удаления остаются только для мастеров
-- (они уже правильные)
