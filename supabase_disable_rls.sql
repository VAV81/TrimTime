-- Временно отключаем RLS для отладки регистрации

-- Отключаем RLS для таблицы clients
ALTER TABLE clients DISABLE ROW LEVEL SECURITY;

-- Отключаем RLS для таблицы barbers  
ALTER TABLE barbers DISABLE ROW LEVEL SECURITY;

-- Проверяем статус RLS
SELECT schemaname, tablename, rowsecurity 
FROM pg_tables 
WHERE tablename IN ('clients', 'barbers');

-- После успешной регистрации можно будет включить обратно:
-- ALTER TABLE clients ENABLE ROW LEVEL SECURITY;
-- ALTER TABLE barbers ENABLE ROW LEVEL SECURITY;
