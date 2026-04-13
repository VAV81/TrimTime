-- Ручное обновление URL аватаров для существующих файлов
-- Используйте этот скрипт для обновления URL для уже загруженных аватаров

-- Обновление URL для мастера (файл в подпапке avatars/avatars/)
UPDATE barbers 
SET avatar_url = 'https://uvaxflkatflsekpymhds.supabase.co/storage/v1/object/public/avatars/avatars/barber_433e8786-5f2f-44e1-9ff6-14d32c3e8a9c_1763279484967.jpg'
WHERE id = '433e8786-5f2f-44e1-9ff6-14d32c3e8a9c';

-- Обновление URL для клиента (файл в подпапке avatars/avatars/)
UPDATE clients 
SET avatar_url = 'https://uvaxflkatflsekpymhds.supabase.co/storage/v1/object/public/avatars/avatars/client_5cdd8d92-ff98-49cf-aa58-b7344b8a7463_1763279672971.jpg'
WHERE id = '5cdd8d92-ff98-49cf-aa58-b7344b8a7463';

-- Проверка текущих значений
SELECT 'barbers' as table_name, id, name, avatar_url FROM barbers WHERE avatar_url IS NOT NULL;
SELECT 'clients' as table_name, id, name, avatar_url FROM clients WHERE avatar_url IS NOT NULL;

