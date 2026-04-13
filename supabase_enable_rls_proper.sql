-- Включаем RLS обратно с правильными политиками

-- Включаем RLS для таблиц
ALTER TABLE clients ENABLE ROW LEVEL SECURITY;
ALTER TABLE barbers ENABLE ROW LEVEL SECURITY;

-- Удаляем все старые политики для clients
DROP POLICY IF EXISTS "Users can view own client data" ON clients;
DROP POLICY IF EXISTS "Users can insert own client data" ON clients;
DROP POLICY IF EXISTS "Users can insert client data" ON clients;
DROP POLICY IF EXISTS "Users can update own client data" ON clients;

-- Создаем новые правильные политики для clients
CREATE POLICY "Enable insert for authenticated users only" ON clients
    FOR INSERT WITH CHECK (auth.role() = 'authenticated');

CREATE POLICY "Enable select for users based on user_id" ON clients
    FOR SELECT USING (auth.uid()::text = id::text);

CREATE POLICY "Enable update for users based on user_id" ON clients
    FOR UPDATE USING (auth.uid()::text = id::text);

-- Удаляем все старые политики для barbers
DROP POLICY IF EXISTS "Barbers are viewable by everyone" ON barbers;
DROP POLICY IF EXISTS "Users can insert barber data" ON barbers;
DROP POLICY IF EXISTS "Only authenticated users can update barbers" ON barbers;
DROP POLICY IF EXISTS "Only authenticated users can delete barbers" ON barbers;

-- Создаем новые правильные политики для barbers
CREATE POLICY "Enable insert for authenticated users only" ON barbers
    FOR INSERT WITH CHECK (auth.role() = 'authenticated');

CREATE POLICY "Enable select for all users" ON barbers
    FOR SELECT USING (true);

CREATE POLICY "Enable update for users based on user_id" ON barbers
    FOR UPDATE USING (auth.uid()::text = id::text);

CREATE POLICY "Enable delete for users based on user_id" ON barbers
    FOR DELETE USING (auth.uid()::text = id::text);

-- Проверяем что политики созданы
SELECT schemaname, tablename, policyname, cmd 
FROM pg_policies 
WHERE tablename IN ('clients', 'barbers') 
ORDER BY tablename, policyname;
