-- Добавление поля avatar_url в таблицы barbers и clients
-- Этот скрипт добавляет поддержку аватаров для мастеров и клиентов

-- Добавляем колонку avatar_url в таблицу barbers (если её нет)
ALTER TABLE barbers 
ADD COLUMN IF NOT EXISTS avatar_url TEXT;

-- Добавляем колонку avatar_url в таблицу clients (если её нет)
ALTER TABLE clients 
ADD COLUMN IF NOT EXISTS avatar_url TEXT;

-- Проверяем структуру таблиц
SELECT 
    table_name, 
    column_name, 
    data_type, 
    is_nullable
FROM information_schema.columns 
WHERE table_name IN ('barbers', 'clients')
  AND column_name = 'avatar_url'
ORDER BY table_name, column_name;

-- Комментарий: 
-- Поле avatar_url будет хранить URL изображения из Supabase Storage
-- Формат: https://[project].supabase.co/storage/v1/object/public/avatars/[filename]

