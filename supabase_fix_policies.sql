-- Исправляем ошибку с существующими политиками

-- Сначала удаляем ВСЕ существующие политики для appointments
DROP POLICY IF EXISTS "appointments_insert_policy" ON appointments;
DROP POLICY IF EXISTS "appointments_select_policy" ON appointments;
DROP POLICY IF EXISTS "appointments_update_policy" ON appointments;
DROP POLICY IF EXISTS "appointments_delete_policy" ON appointments;
DROP POLICY IF EXISTS "Users can view own appointments" ON appointments;
DROP POLICY IF EXISTS "Users can create appointments" ON appointments;
DROP POLICY IF EXISTS "Users can update own appointments" ON appointments;
DROP POLICY IF EXISTS "Users can delete own appointments" ON appointments;

-- Удаляем ВСЕ существующие политики для services
DROP POLICY IF EXISTS "services_insert_policy" ON services;
DROP POLICY IF EXISTS "services_select_policy" ON services;
DROP POLICY IF EXISTS "services_update_policy" ON services;
DROP POLICY IF EXISTS "services_delete_policy" ON services;
DROP POLICY IF EXISTS "Services are viewable by everyone" ON services;
DROP POLICY IF EXISTS "Only authenticated users can manage services" ON services;

-- Включаем RLS если не включен
ALTER TABLE appointments ENABLE ROW LEVEL SECURITY;
ALTER TABLE services ENABLE ROW LEVEL SECURITY;

-- Создаем новые политики для appointments
CREATE POLICY "appointments_insert_new" ON appointments
    FOR INSERT WITH CHECK (auth.uid()::text = client_id::text);

CREATE POLICY "appointments_select_new" ON appointments
    FOR SELECT USING (
        auth.uid()::text = client_id::text OR 
        auth.uid()::text = barber_id::text
    );

CREATE POLICY "appointments_update_new" ON appointments
    FOR UPDATE USING (auth.uid()::text = client_id::text);

CREATE POLICY "appointments_delete_new" ON appointments
    FOR DELETE USING (auth.uid()::text = client_id::text);

-- Создаем новые политики для services
CREATE POLICY "services_insert_new" ON services
    FOR INSERT WITH CHECK (auth.uid()::text = barber_id::text);

CREATE POLICY "services_select_new" ON services
    FOR SELECT USING (true);

CREATE POLICY "services_update_new" ON services
    FOR UPDATE USING (auth.uid()::text = barber_id::text);

CREATE POLICY "services_delete_new" ON services
    FOR DELETE USING (auth.uid()::text = barber_id::text);

-- Проверяем созданные политики
SELECT schemaname, tablename, policyname, cmd
FROM pg_policies 
WHERE tablename IN ('appointments', 'services') 
ORDER BY tablename, policyname;
