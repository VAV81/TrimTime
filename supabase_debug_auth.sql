-- Отладка аутентификации в Supabase

-- Проверяем текущего пользователя
SELECT 
    auth.uid() as current_user_id,
    auth.role() as current_role,
    auth.email() as current_email;

-- Проверяем существующих пользователей в auth.users
SELECT id, email, created_at 
FROM auth.users 
ORDER BY created_at DESC 
LIMIT 5;

-- Проверяем данные в таблице clients
SELECT id, name, phone, email, created_at 
FROM clients 
ORDER BY created_at DESC 
LIMIT 5;

-- Если нужно - можно временно отключить RLS снова
-- ALTER TABLE clients DISABLE ROW LEVEL SECURITY;
-- ALTER TABLE barbers DISABLE ROW LEVEL SECURITY;
