-- Создаем функцию для получения роли пользователя
CREATE OR REPLACE FUNCTION get_user_role(user_id UUID)
RETURNS TEXT AS $$
BEGIN
  -- Проверяем, есть ли пользователь в таблице barbers
  IF EXISTS (SELECT 1 FROM barbers WHERE id = user_id) THEN
    RETURN 'barber';
  -- Проверяем, есть ли пользователь в таблице clients
  ELSIF EXISTS (SELECT 1 FROM clients WHERE id = user_id) THEN
    RETURN 'client';
  -- Если нет в обеих таблицах
  ELSE
    RETURN 'unknown';
  END IF;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

-- Обновляем RLS политики для appointments
DROP POLICY IF EXISTS "appointments_select_policy" ON appointments;
DROP POLICY IF EXISTS "appointments_insert_policy" ON appointments;
DROP POLICY IF EXISTS "appointments_update_policy" ON appointments;
DROP POLICY IF EXISTS "appointments_delete_policy" ON appointments;

-- Политики для appointments
CREATE POLICY "appointments_select_policy" ON appointments
FOR SELECT USING (
  -- Клиенты видят только свои записи
  (get_user_role(auth.uid()) = 'client' AND client_id = auth.uid()) OR
  -- Мастера видят только свои записи
  (get_user_role(auth.uid()) = 'barber' AND barber_id = auth.uid())
);

CREATE POLICY "appointments_insert_policy" ON appointments
FOR INSERT WITH CHECK (
  -- Только клиенты могут создавать записи к себе
  get_user_role(auth.uid()) = 'client' AND client_id = auth.uid()
);

CREATE POLICY "appointments_update_policy" ON appointments
FOR UPDATE USING (
  -- Клиенты могут обновлять свои записи
  (get_user_role(auth.uid()) = 'client' AND client_id = auth.uid()) OR
  -- Мастера могут обновлять свои записи
  (get_user_role(auth.uid()) = 'barber' AND barber_id = auth.uid())
);

CREATE POLICY "appointments_delete_policy" ON appointments
FOR DELETE USING (
  -- Клиенты могут отменять свои записи
  (get_user_role(auth.uid()) = 'client' AND client_id = auth.uid()) OR
  -- Мастера могут отменять свои записи
  (get_user_role(auth.uid()) = 'barber' AND barber_id = auth.uid())
);

-- Обновляем RLS политики для barbers
DROP POLICY IF EXISTS "barbers_select_policy" ON barbers;
DROP POLICY IF EXISTS "barbers_insert_policy" ON barbers;
DROP POLICY IF EXISTS "barbers_update_policy" ON barbers;

-- Политики для barbers
CREATE POLICY "barbers_select_policy" ON barbers
FOR SELECT USING (
  -- Клиенты видят всех мастеров
  get_user_role(auth.uid()) = 'client' OR
  -- Мастера видят только себя
  (get_user_role(auth.uid()) = 'barber' AND id = auth.uid())
);

CREATE POLICY "barbers_insert_policy" ON barbers
FOR INSERT WITH CHECK (
  -- Только сам пользователь может создать свой профиль мастера
  id = auth.uid()
);

CREATE POLICY "barbers_update_policy" ON barbers
FOR UPDATE USING (
  -- Мастера могут обновлять только свой профиль
  get_user_role(auth.uid()) = 'barber' AND id = auth.uid()
);

-- Обновляем RLS политики для clients
DROP POLICY IF EXISTS "clients_select_policy" ON clients;
DROP POLICY IF EXISTS "clients_insert_policy" ON clients;
DROP POLICY IF EXISTS "clients_update_policy" ON clients;

-- Политики для clients
CREATE POLICY "clients_select_policy" ON clients
FOR SELECT USING (
  -- Клиенты видят только себя
  (get_user_role(auth.uid()) = 'client' AND id = auth.uid()) OR
  -- Мастера видят только своих клиентов (через appointments)
  (get_user_role(auth.uid()) = 'barber' AND 
   EXISTS (SELECT 1 FROM appointments WHERE client_id = clients.id AND barber_id = auth.uid()))
);

CREATE POLICY "clients_insert_policy" ON clients
FOR INSERT WITH CHECK (
  -- Только сам пользователь может создать свой профиль клиента
  id = auth.uid()
);

CREATE POLICY "clients_update_policy" ON clients
FOR UPDATE USING (
  -- Клиенты могут обновлять только свой профиль
  get_user_role(auth.uid()) = 'client' AND id = auth.uid()
);

-- Включаем RLS для всех таблиц
ALTER TABLE appointments ENABLE ROW LEVEL SECURITY;
ALTER TABLE barbers ENABLE ROW LEVEL SECURITY;
ALTER TABLE clients ENABLE ROW LEVEL SECURITY;
ALTER TABLE services ENABLE ROW LEVEL SECURITY;
