-- Простые и надежные RLS политики

-- Включаем RLS
ALTER TABLE clients ENABLE ROW LEVEL SECURITY;
ALTER TABLE barbers ENABLE ROW LEVEL SECURITY;

-- Удаляем ВСЕ существующие политики
DROP POLICY IF EXISTS "Enable insert for authenticated users only" ON clients;
DROP POLICY IF EXISTS "Enable select for users based on user_id" ON clients;
DROP POLICY IF EXISTS "Enable update for users based on user_id" ON clients;
DROP POLICY IF EXISTS "Users can view own client data" ON clients;
DROP POLICY IF EXISTS "Users can insert own client data" ON clients;
DROP POLICY IF EXISTS "Users can insert client data" ON clients;
DROP POLICY IF EXISTS "Users can update own client data" ON clients;

DROP POLICY IF EXISTS "Enable insert for authenticated users only" ON barbers;
DROP POLICY IF EXISTS "Enable select for all users" ON barbers;
DROP POLICY IF EXISTS "Enable update for users based on user_id" ON barbers;
DROP POLICY IF EXISTS "Enable delete for users based on user_id" ON barbers;
DROP POLICY IF EXISTS "Barbers are viewable by everyone" ON barbers;
DROP POLICY IF EXISTS "Users can insert barber data" ON barbers;
DROP POLICY IF EXISTS "Only authenticated users can update barbers" ON barbers;
DROP POLICY IF EXISTS "Only authenticated users can delete barbers" ON barbers;

-- Создаем ОЧЕНЬ простые политики для clients
CREATE POLICY "clients_insert_policy" ON clients
    FOR INSERT WITH CHECK (true);

CREATE POLICY "clients_select_policy" ON clients
    FOR SELECT USING (auth.uid()::text = id::text);

CREATE POLICY "clients_update_policy" ON clients
    FOR UPDATE USING (auth.uid()::text = id::text);

-- Создаем ОЧЕНЬ простые политики для barbers
CREATE POLICY "barbers_insert_policy" ON barbers
    FOR INSERT WITH CHECK (true);

CREATE POLICY "barbers_select_policy" ON barbers
    FOR SELECT USING (true);

CREATE POLICY "barbers_update_policy" ON barbers
    FOR UPDATE USING (auth.uid()::text = id::text);

CREATE POLICY "barbers_delete_policy" ON barbers
    FOR DELETE USING (auth.uid()::text = id::text);

-- Проверяем созданные политики
SELECT schemaname, tablename, policyname, cmd, qual, with_check
FROM pg_policies 
WHERE tablename IN ('clients', 'barbers') 
ORDER BY tablename, policyname;
