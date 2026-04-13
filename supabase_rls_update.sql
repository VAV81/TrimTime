-- Обновление RLS политик для исправления ошибки регистрации

-- Удаляем старые политики
DROP POLICY IF EXISTS "Users can insert own client data" ON clients;
DROP POLICY IF EXISTS "Users can insert barber data" ON barbers;

-- Создаем новые политики для вставки
CREATE POLICY "Users can insert client data" ON clients
    FOR INSERT WITH CHECK (auth.role() = 'authenticated');

CREATE POLICY "Users can insert barber data" ON barbers  
    FOR INSERT WITH CHECK (auth.role() = 'authenticated');

-- Проверяем, что политики созданы
SELECT schemaname, tablename, policyname, cmd, qual 
FROM pg_policies 
WHERE tablename IN ('clients', 'barbers') 
ORDER BY tablename, policyname;
